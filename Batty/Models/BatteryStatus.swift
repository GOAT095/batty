import Foundation

enum PowerFlowState: Equatable {
    case charging(target: Int)
    case holdingOnAC(limit: Int)
    case coolingHold(tempC: Double)
    case topUpToFull
    case onBattery
    case unlimitedOnAC

    var label: String {
        switch self {
        case .charging(let target):
            return "Charging to \(target)%"
        case .holdingOnAC(let limit):
            return "Running on AC • Held at \(limit)%"
        case .coolingHold(let tempC):
            return String(format: "Heat Pause • %.1f°C", tempC)
        case .topUpToFull:
            return "Topping Up to 100%"
        case .onBattery:
            return "On Battery"
        case .unlimitedOnAC:
            return "On AC • Uncapped"
        }
    }

    var shortLabel: String {
        switch self {
        case .charging:
            return "Charging"
        case .holdingOnAC:
            return "AC Bypass"
        case .coolingHold:
            return "Cooling"
        case .topUpToFull:
            return "Top Up"
        case .onBattery:
            return "Battery"
        case .unlimitedOnAC:
            return "AC Power"
        }
    }
}

struct BatteryStatus: Equatable {
    var percentage: Int = 0
    var isPluggedIn: Bool = false
    var isCharging: Bool = false
    var isFullyCharged: Bool = false
    var voltageV: Double = 0
    var amperageA: Double = 0
    var batteryWatts: Double = 0
    var systemLoadW: Double = 0
    var adapterPowerW: Double = 0
    var adapterName: String = "Power Adapter"
    var adapterMaxWatts: Int = 0
    var temperatureC: Double = 0
    var cycleCount: Int = 0
    var healthPercent: Int = 100
    var timeRemainingMinutes: Int? = nil
    var mclStateRaw: Int = 0
    var mclLimitRaw: Int = 100
    var mclSupported: Bool = true
    var lastUpdated: Date = .now

    var isMCLEnabled: Bool {
        mclStateRaw == 1
    }
}

struct PowerSample: Identifiable, Equatable {
    let id = UUID()
    let timestamp: Date
    let percentage: Int
    let systemWatts: Double
    let adapterWatts: Double
    let temperatureC: Double
}
