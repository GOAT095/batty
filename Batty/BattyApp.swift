import SwiftUI

@main
struct BattyApp: App {
    @StateObject private var controller = ChargeController()

    var body: some Scene {
        MenuBarExtra {
            MenuBarPopoverView(controller: controller)
        } label: {
            Image(nsImage: MenuBarBatteryIcon.render(
                percentage: controller.status.percentage,
                flowState: controller.powerFlowState,
                showPercentage: controller.showPercentageInMenuBar
            ))
        }
        .menuBarExtraStyle(.window)

        Window("Batty", id: "dashboard") {
            DashboardWindowView(controller: controller)
        }
        .windowResizability(.contentSize)
    }
}
