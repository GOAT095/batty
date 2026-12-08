import Foundation
import IOKit
import IOKit.ps

final class BatteryReader {
    private var cachedHealthPercent: Int = 100
    private var lastHealthCheck: Date = .distantPast

    func readStatus() -> BatteryStatus {
        var status = BatteryStatus()
        status.lastUpdated = Date()

        // 1. Read AppleSmartBattery IOKit registry
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSmartBattery"))
        if service != 0 {
            defer { IOObjectRelease(service) }
            var propsRef: Unmanaged<CFMutableDictionary>?
            if IORegistryEntryCreateCFProperties(service, &propsRef, kCFAllocatorDefault, 0) == kIOReturnSuccess,
               let dict = propsRef?.takeRetainedValue() as? [String: Any] {

                let currentCap = (dict["CurrentCapacity"] as? NSNumber)?.intValue ?? 0
                let maxCap = (dict["MaxCapacity"] as? NSNumber)?.intValue ?? 100
                if maxCap > 0 {
                    status.percentage = min(100, max(0, Int(round(Double(currentCap) / Double(maxCap) * 100.0))))
                }

                status.isPluggedIn = (dict["ExternalConnected"] as? Bool) ?? false
                status.isCharging = (dict["IsCharging"] as? Bool) ?? false
                status.isFullyCharged = (dict["FullyCharged"] as? Bool) ?? false
                status.cycleCount = (dict["CycleCount"] as? NSNumber)?.intValue ?? 0

                if let timeRem = (dict["TimeRemaining"] as? NSNumber)?.intValue, timeRem > 0, timeRem < 6000 {
                    status.timeRemainingMinutes = timeRem
                }

                // Voltage (mV -> V)
                if let mv = (dict["Voltage"] as? NSNumber)?.doubleValue {
                    status.voltageV = mv / 1000.0
                }

                // InstantAmperage (mA, signed 64-bit)
                if let maNum = dict["InstantAmperage"] as? NSNumber ?? dict["Amperage"] as? NSNumber {
                    let signedMa = Int64(bitPattern: maNum.uint64Value)
                    status.amperageA = Double(signedMa) / 1000.0
                    status.batteryWatts = status.voltageV * status.amperageA
                }

                // PowerTelemetryData (Apple Silicon)
                if let telemetry = dict["PowerTelemetryData"] as? [String: Any] {
                    if let sysLoadMw = (telemetry["SystemLoad"] as? NSNumber)?.doubleValue {
                        status.systemLoadW = max(0, sysLoadMw / 1000.0)
                    }
                    if let sysInMw = (telemetry["SystemPowerIn"] as? NSNumber)?.doubleValue {
                        status.adapterPowerW = max(0, sysInMw / 1000.0)
                    }
                }

                // AdapterDetails
                if let adapter = dict["AdapterDetails"] as? [String: Any] {
                    if let watts = (adapter["Watts"] as? NSNumber)?.intValue, watts > 0 {
                        status.adapterMaxWatts = watts
                    }
                    if let name = adapter["Name"] as? String, !name.isEmpty {
                        status.adapterName = name
                    } else if let desc = adapter["Description"] as? String, !desc.isEmpty {
                        status.adapterName = desc
                    } else if status.isPluggedIn {
                        status.adapterName = status.adapterMaxWatts > 0 ? "USB-C PD (\(status.adapterMaxWatts)W)" : "AC Power Adapter"
                    }
                }

                // Health calculation (AppleRawMaxCapacity / DesignCapacity or NominalChargeCapacity)
                if let nominal = (dict["NominalChargeCapacity"] as? NSNumber)?.doubleValue,
                   let design = (dict["DesignCapacity"] as? NSNumber)?.doubleValue,
                   design > 0, nominal > 0 {
                    let computed = Int(round((nominal / design) * 100.0))
                    if computed > 0 && computed <= 110 {
                        status.healthPercent = min(100, computed)
                        cachedHealthPercent = status.healthPercent
                        lastHealthCheck = Date()
                    }
                } else if let rawMax = (dict["AppleRawMaxCapacity"] as? NSNumber)?.doubleValue,
                          let design = (dict["DesignCapacity"] as? NSNumber)?.doubleValue,
                          design > 0, rawMax > 0 {
                    let computed = Int(round((rawMax / design) * 100.0))
                    if computed > 0 && computed <= 110 {
                        status.healthPercent = min(100, computed)
                        cachedHealthPercent = status.healthPercent
                        lastHealthCheck = Date()
                    }
                } else {
                    status.healthPercent = cachedHealthPercent
                }

                // Fallback temperature from AppleSmartBattery (deciKelvin or 0.1°C)
                if let rawTemp = (dict["Temperature"] as? NSNumber)?.doubleValue, rawTemp > 0 {
                    // AppleSmartBattery Temperature is typically in 0.01 °C (e.g. 2950 -> 29.5°C) or deciKelvin
                    let c = rawTemp > 2000 ? (rawTemp / 100.0) : (rawTemp / 10.0 - 273.15)
                    if c > 0 && c < 100 {
                        status.temperatureC = c
                    }
                }
            }
        }

        // 2. Fallback to IOPS for percentage/charging if needed
        if let blob = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
           let sources = IOPSCopyPowerSourcesList(blob)?.takeRetainedValue() as? [CFTypeRef] {
            for ps in sources {
                if let desc = IOPSGetPowerSourceDescription(blob, ps)?.takeUnretainedValue() as? [String: Any],
                   (desc[kIOPSTypeKey] as? String) == kIOPSInternalBatteryType {
                    if status.percentage == 0, let cap = desc[kIOPSCurrentCapacityKey] as? Int {
                        status.percentage = cap
                    }
                    if let charging = desc[kIOPSIsChargingKey] as? Bool {
                        status.isCharging = charging
                    }
                    if let state = desc[kIOPSPowerSourceStateKey] as? String {
                        status.isPluggedIn = (state == kIOPSACPowerValue)
                    }
                }
            }
        }

        // 3. Read SMC battery temperature (preferred: TB0T / TB1T / TB2T)
        var smcTemp: Double = 0
        if smc_read_battery_temperature(&smcTemp) {
            status.temperatureC = smcTemp
        }

        // 4. Read PowerUI MCL status
        status.mclSupported = PowerUIBridge.isAvailable() && PowerUIBridge.isMCLSupported()
        var err: NSError?
        let mclState = PowerUIBridge.mclState(&err)
        if mclState >= 0 {
            status.mclStateRaw = mclState
        }
        let mclLim = PowerUIBridge.mclLimit(&err)
        if mclLim > 0 {
            status.mclLimitRaw = mclLim
        }

        // 5. Fallback health via system_profiler once every 6 hours if registry lacked DesignCapacity
        if Date().timeIntervalSince(lastHealthCheck) > 21600 {
            refreshHealthFromSystemProfiler()
        }
        if status.healthPercent == 100 && cachedHealthPercent != 100 {
            status.healthPercent = cachedHealthPercent
        }

        return status
    }

    private func refreshHealthFromSystemProfiler() {
        lastHealthCheck = Date()
        DispatchQueue.global(qos: .utility).async { [weak self] in
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: "/usr/sbin/system_profiler")
            proc.arguments = ["SPPowerDataType"]
            let pipe = Pipe()
            proc.standardOutput = pipe
            do {
                try proc.run()
                let data = pipe.fileHandleForReading.readDataToEndOfFile()
                proc.waitUntilExit()
                if let output = String(data: data, encoding: .utf8) {
                    // Look for "Maximum Capacity: 94%"
                    for line in output.components(separatedBy: .newlines) {
                        let trimmed = line.trimmingCharacters(in: .whitespaces)
                        if trimmed.hasPrefix("Maximum Capacity:") {
                            let digits = trimmed.components(separatedBy: CharacterSet.decimalDigits.inverted).joined()
                            if let val = Int(digits), val > 0, val <= 100 {
                                self?.cachedHealthPercent = val
                            }
                        }
                    }
                }
            } catch {
                // Ignore
            }
        }
    }
}
