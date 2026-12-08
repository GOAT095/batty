import SwiftUI

@main
struct BattyApp: App {
    @StateObject private var controller = ChargeController()

    var body: some Scene {
        MenuBarExtra {
            MenuBarPopoverView(controller: controller)
        } label: {
            HStack(spacing: 4) {
                Image(systemName: menuBarIconName)
                if controller.showPercentageInMenuBar {
                    Text("\(controller.status.percentage)%")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .monospacedDigit()
                }
            }
        }
        .menuBarExtraStyle(.window)

        Window("Batty", id: "dashboard") {
            DashboardWindowView(controller: controller)
        }
        .windowResizability(.contentSize)
    }

    private var menuBarIconName: String {
        switch controller.powerFlowState {
        case .holdingOnAC:
            return "powerplug.fill"
        case .charging, .topUpToFull:
            return "battery.100percent.bolt"
        case .coolingHold:
            return "thermometer.high"
        case .unlimitedOnAC:
            return "battery.100percent.bolt"
        case .onBattery:
            let pct = controller.status.percentage
            if pct >= 88 { return "battery.100percent" }
            if pct >= 63 { return "battery.75percent" }
            if pct >= 38 { return "battery.50percent" }
            if pct >= 15 { return "battery.25percent" }
            return "battery.0percent"
        }
    }
}
