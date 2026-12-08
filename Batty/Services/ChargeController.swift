import Foundation
import IOKit.ps
import ServiceManagement
import SwiftUI

@MainActor
final class ChargeController: ObservableObject {
    @Published var status = BatteryStatus()
    @Published var history: [PowerSample] = []
    @Published var lastActionMessage: String?
    @Published var lastErrorMessage: String?

    @AppStorage("batty.isLimitEnabled") var isLimitEnabled: Bool = true
    @AppStorage("batty.maxChargeLimit") var maxChargeLimit: Int = 80
    @AppStorage("batty.sailingEnabled") var sailingEnabled: Bool = true
    @AppStorage("batty.sailingBuffer") var sailingBuffer: Int = 5
    @AppStorage("batty.heatProtectionEnabled") var heatProtectionEnabled: Bool = true
    @AppStorage("batty.heatStopTempC") var heatStopTempC: Double = 38.0
    @AppStorage("batty.holdAboveLimit") var holdAboveLimit: Bool = true
    @AppStorage("batty.showPercentageInMenuBar") var showPercentageInMenuBar: Bool = true

    @Published var isTopUpActive: Bool = false
    @Published var launchAtLogin: Bool = false
    @Published var sliderValue: Double = 80
    var isDraggingSlider: Bool = false

    private let reader = BatteryReader()
    private var timer: Timer?
    private var runLoopSource: CFRunLoopSource?
    private var isCoolingPaused: Bool = false
    private var isSailingHold: Bool = false
    private var lastAppliedTarget: Int?

    var effectiveResumeFloor: Int {
        max(20, maxChargeLimit - sailingBuffer)
    }

    var powerFlowState: PowerFlowState {
        if !status.isPluggedIn {
            return .onBattery
        }
        if isTopUpActive {
            return .topUpToFull
        }
        if !isLimitEnabled || maxChargeLimit >= 100 {
            return status.isCharging ? .charging(target: 100) : .unlimitedOnAC
        }
        if isCoolingPaused {
            return .coolingHold(tempC: status.temperatureC)
        }
        if status.isCharging {
            return .charging(target: maxChargeLimit)
        }
        let heldAt = status.mclLimitRaw < 100 ? status.mclLimitRaw : maxChargeLimit
        return .holdingOnAC(limit: heldAt)
    }

    init() {
        launchAtLogin = (SMAppService.mainApp.status == .enabled)
        sliderValue = Double(maxChargeLimit)
        refresh()
        startMonitoring()
    }

    deinit {
        timer?.invalidate()
        if let src = runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), src, .defaultMode)
        }
    }

    func startMonitoring() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 3.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.refresh()
            }
        }

        // Instant notification on plug/unplug or charging state change
        let context = UnsafeMutableRawPointer(Unmanaged.passUnretained(self).toOpaque())
        if let src = IOPSNotificationCreateRunLoopSource({ ctx in
            guard let ctx else { return }
            let controller = Unmanaged<ChargeController>.fromOpaque(ctx).takeUnretainedValue()
            Task { @MainActor in
                controller.refresh()
            }
        }, context)?.takeRetainedValue() {
            runLoopSource = src
            CFRunLoopAddSource(CFRunLoopGetMain(), src, .defaultMode)
        }
    }

    func refresh() {
        let newStatus = reader.readStatus()
        status = newStatus

        let sample = PowerSample(
            timestamp: newStatus.lastUpdated,
            percentage: newStatus.percentage,
            systemWatts: newStatus.systemLoadW,
            adapterWatts: newStatus.adapterPowerW,
            temperatureC: newStatus.temperatureC
        )
        history.append(sample)
        if history.count > 60 {
            history.removeFirst(history.count - 60)
        }

        evaluateChargePolicy()
    }

    func applyUserLimit(_ newLimit: Int) {
        let clamped = min(100, max(50, newLimit))
        maxChargeLimit = clamped
        sliderValue = Double(clamped)
        isTopUpActive = false
        isSailingHold = false
        lastAppliedTarget = nil
        evaluateChargePolicy(force: true)
    }

    func setLimitEnabled(_ enabled: Bool) {
        isLimitEnabled = enabled
        if !enabled {
            isTopUpActive = false
            isSailingHold = false
            isCoolingPaused = false
        }
        lastAppliedTarget = nil
        evaluateChargePolicy(force: true)
    }

    func startTopUpToFull() {
        isTopUpActive = true
        lastAppliedTarget = nil
        do {
            do {
                try PowerUIBridge.temporarilyDisableMCL()
            } catch {
                try PowerUIBridge.setMCLLimit(100)
            }
            lastActionMessage = "Topping up to 100% — limit will auto-resume."
            lastErrorMessage = nil
        } catch {
            lastErrorMessage = error.localizedDescription
        }
        refreshStatusOnly()
    }

    func cancelTopUp() {
        isTopUpActive = false
        lastAppliedTarget = nil
        evaluateChargePolicy(force: true)
    }

    func toggleLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            launchAtLogin = (SMAppService.mainApp.status == .enabled)
            lastErrorMessage = nil
        } catch {
            launchAtLogin = (SMAppService.mainApp.status == .enabled)
            lastErrorMessage = "Login item error: \(error.localizedDescription)"
        }
    }

    private func refreshStatusOnly() {
        status = reader.readStatus()
    }

    private func evaluateChargePolicy(force: Bool = false) {
        guard status.mclSupported else { return }

        // Auto-complete Top Up when 100% is reached
        if isTopUpActive {
            if status.percentage >= 100 || status.isFullyCharged {
                isTopUpActive = false
                lastAppliedTarget = nil
                lastActionMessage = "100% reached — charge limit restored."
            } else {
                return
            }
        }

        // If limiter is disabled or set to 100%, release macOS limit
        if !isLimitEnabled || maxChargeLimit >= 100 {
            if force || lastAppliedTarget != 100 || status.isMCLEnabled {
                do {
                    do {
                        try PowerUIBridge.disableMCL()
                    } catch {
                        try PowerUIBridge.setMCLLimit(100)
                    }
                    lastAppliedTarget = 100
                    lastActionMessage = "Charge limit disabled (100%)."
                    lastErrorMessage = nil
                } catch {
                    lastErrorMessage = error.localizedDescription
                }
            }
            return
        }

        // Heat protection hysteresis
        if heatProtectionEnabled {
            if status.temperatureC >= heatStopTempC {
                isCoolingPaused = true
            } else if status.temperatureC <= (heatStopTempC - 4.0) {
                isCoolingPaused = false
            }
        } else {
            isCoolingPaused = false
        }

        var targetLimit = min(99, max(50, maxChargeLimit))

        if isCoolingPaused {
            // Pause charging at current percentage
            targetLimit = min(99, max(50, status.percentage))
        } else if holdAboveLimit && status.percentage > maxChargeLimit {
            // Hold at current level on AC instead of draining battery
            targetLimit = min(99, max(50, status.percentage))
            isSailingHold = true
        } else if sailingEnabled {
            if status.percentage >= maxChargeLimit {
                isSailingHold = true
                targetLimit = min(99, maxChargeLimit)
            } else if status.percentage <= effectiveResumeFloor {
                isSailingHold = false
                targetLimit = min(99, maxChargeLimit)
            } else if isSailingHold {
                // In between floor and max while sailing: hold at current %
                targetLimit = min(99, max(50, status.percentage))
            }
        }

        let needsUpdate = force || lastAppliedTarget != targetLimit || !status.isMCLEnabled || status.mclLimitRaw != targetLimit
        if needsUpdate {
            do {
                try PowerUIBridge.setMCLLimit(UInt8(targetLimit))
                lastAppliedTarget = targetLimit
                lastErrorMessage = nil
                if isCoolingPaused {
                    lastActionMessage = String(format: "Heat protection paused charging at %d%% (%.1f°C).", targetLimit, status.temperatureC)
                } else if status.percentage >= maxChargeLimit {
                    lastActionMessage = "Limit reached — running on AC power at \(targetLimit)%."
                } else {
                    lastActionMessage = "Max charge limit set to \(targetLimit)%."
                }
            } catch {
                lastErrorMessage = error.localizedDescription
            }
        }
    }
}
