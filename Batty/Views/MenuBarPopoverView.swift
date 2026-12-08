import SwiftUI

struct MenuBarPopoverView: View {
    @ObservedObject var controller: ChargeController
    @Environment(\.openWindow) private var openWindow

    private let presets = [60, 75, 80, 90, 100]

    var body: some View {
        VStack(spacing: 12) {
            headerBar

            BatteryGaugeView(
                percentage: controller.status.percentage,
                limit: controller.maxChargeLimit,
                isLimitEnabled: controller.isLimitEnabled,
                flowState: controller.powerFlowState,
                systemWatts: controller.status.systemLoadW,
                adapterWatts: controller.status.adapterPowerW
            )

            limitControlCard

            smartModesCard

            telemetryGrid

            if let err = controller.lastErrorMessage {
                HStack(spacing: 6) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                    Text(err)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                    Spacer()
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 10))
            }

            footerBar
        }
        .padding(14)
        .frame(width: 372)
        .onAppear {
            controller.sliderValue = Double(controller.maxChargeLimit)
        }
        .onChange(of: controller.maxChargeLimit) { _, newValue in
            if !controller.isDraggingSlider {
                controller.sliderValue = Double(newValue)
            }
        }
    }

    private var headerBar: some View {
        HStack(spacing: 8) {
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(LinearGradient(colors: [.cyan, .blue], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 26, height: 26)
                Image(systemName: "battery.100percent.bolt")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(.white)
            }

            VStack(alignment: .leading, spacing: 0) {
                Text("Batty")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                Text("Apple Silicon Charge Guard")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Button {
                openWindow(id: "dashboard")
                NSApp.activate(ignoringOtherApps: true)
            } label: {
                Image(systemName: "macwindow")
                    .font(.system(size: 12, weight: .medium))
                    .frame(width: 26, height: 26)
                    .background(.quaternary.opacity(0.6), in: Circle())
            }
            .buttonStyle(.plain)
            .help("Open Batty Dashboard")

            Button {
                NSApplication.shared.terminate(nil)
            } label: {
                Image(systemName: "power")
                    .font(.system(size: 12, weight: .medium))
                    .frame(width: 26, height: 26)
                    .background(.quaternary.opacity(0.6), in: Circle())
            }
            .buttonStyle(.plain)
            .help("Quit Batty")
        }
    }

    private var limitControlCard: some View {
        VStack(spacing: 10) {
            HStack {
                Label("Max Charge Limit", systemImage: "shield.checkered")
                    .font(.system(size: 12.5, weight: .semibold))
                Spacer()
                Text("\(Int(controller.sliderValue))%")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(controller.isLimitEnabled ? .cyan : .secondary)
                Toggle("", isOn: Binding(
                    get: { controller.isLimitEnabled },
                    set: { controller.setLimitEnabled($0) }
                ))
                .toggleStyle(.switch)
                .controlSize(.mini)
                .labelsHidden()
            }

            Slider(
                value: $controller.sliderValue,
                in: 50...100,
                step: 1,
                onEditingChanged: { editing in
                    controller.isDraggingSlider = editing
                    if !editing {
                        controller.applyUserLimit(Int(controller.sliderValue))
                    }
                }
            )
            .tint(.cyan)
            .disabled(!controller.isLimitEnabled)

            HStack(spacing: 6) {
                ForEach(presets, id: \.self) { preset in
                    let isSelected = controller.isLimitEnabled && controller.maxChargeLimit == preset
                    Button {
                        controller.sliderValue = Double(preset)
                        if !controller.isLimitEnabled && preset < 100 {
                            controller.isLimitEnabled = true
                        }
                        controller.applyUserLimit(preset)
                    } label: {
                        Text("\(preset)%")
                            .font(.system(size: 11, weight: isSelected ? .bold : .medium, design: .rounded))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 5)
                            .background(
                                isSelected ? Color.cyan.opacity(0.22) : Color.secondary.opacity(0.1),
                                in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .stroke(isSelected ? Color.cyan.opacity(0.7) : Color.clear, lineWidth: 1)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(12)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Color.white.opacity(0.1), lineWidth: 1)
        )
    }

    private var smartModesCard: some View {
        VStack(spacing: 8) {
            HStack {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Sailing Mode (Hysteresis)")
                        .font(.system(size: 12, weight: .medium))
                    Text("Recharge only below \(controller.effectiveResumeFloor)%")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Toggle("", isOn: $controller.sailingEnabled)
                    .toggleStyle(.switch)
                    .controlSize(.mini)
                    .labelsHidden()
            }

            Divider().opacity(0.4)

            HStack {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Heat Protection")
                        .font(.system(size: 12, weight: .medium))
                    Text("Pause charging at \(Int(controller.heatStopTempC))°C")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Toggle("", isOn: $controller.heatProtectionEnabled)
                    .toggleStyle(.switch)
                    .controlSize(.mini)
                    .labelsHidden()
            }

            Divider().opacity(0.4)

            HStack {
                if controller.isTopUpActive {
                    Button {
                        controller.cancelTopUp()
                    } label: {
                        Label("Cancel 100% Top Up", systemImage: "xmark.circle.fill")
                            .font(.system(size: 12, weight: .semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                            .background(Color.blue.opacity(0.2), in: RoundedRectangle(cornerRadius: 8))
                    }
                    .buttonStyle(.plain)
                } else {
                    Button {
                        controller.startTopUpToFull()
                    } label: {
                        Label("Charge to 100% Once", systemImage: "bolt.badge.clock.fill")
                            .font(.system(size: 12, weight: .semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                            .background(Color.secondary.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
                    }
                    .buttonStyle(.plain)
                    .disabled(!controller.status.isPluggedIn || controller.status.percentage >= 100)
                }
            }
        }
        .padding(12)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Color.white.opacity(0.1), lineWidth: 1)
        )
    }

    private var telemetryGrid: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
            TelemetryTile(
                icon: "thermometer.medium",
                title: "Battery Temp",
                value: controller.status.temperatureC > 0 ? String(format: "%.1f °C", controller.status.temperatureC) : "—",
                tint: controller.status.temperatureC >= controller.heatStopTempC ? .orange : .cyan
            )
            TelemetryTile(
                icon: "heart.fill",
                title: "Health & Cycles",
                value: "\(controller.status.healthPercent)% • \(controller.status.cycleCount)",
                tint: .green
            )
            TelemetryTile(
                icon: "powerplug.fill",
                title: "Adapter",
                value: controller.status.isPluggedIn ? controller.status.adapterName : "Unplugged",
                tint: controller.status.isPluggedIn ? .blue : .secondary
            )
            TelemetryTile(
                icon: "bolt.horizontal.fill",
                title: "Battery Flow",
                value: String(format: "%+.1f W", controller.status.batteryWatts),
                tint: controller.status.batteryWatts > 0.2 ? .green : (controller.status.batteryWatts < -0.2 ? .orange : .secondary)
            )
        }
    }

    private var footerBar: some View {
        HStack {
            Toggle("Show % in Menu Bar", isOn: $controller.showPercentageInMenuBar)
                .toggleStyle(.checkbox)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)

            Spacer()

            Toggle("Launch at Login", isOn: Binding(
                get: { controller.launchAtLogin },
                set: { controller.toggleLaunchAtLogin($0) }
            ))
            .toggleStyle(.checkbox)
            .font(.system(size: 11))
            .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 2)
    }
}

private struct TelemetryTile: View {
    let icon: String
    let title: String
    let value: String
    let tint: Color

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 22)
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                Text(value)
                    .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            Spacer(minLength: 0)
        }
        .padding(9)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .stroke(Color.white.opacity(0.08), lineWidth: 1)
        )
    }
}
