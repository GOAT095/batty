import SwiftUI

struct DashboardWindowView: View {
    @ObservedObject var controller: ChargeController

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .center, spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(LinearGradient(colors: [.cyan, .blue], startPoint: .topLeading, endPoint: .bottomTrailing))
                            .frame(width: 44, height: 44)
                        Image(systemName: "battery.100percent.bolt")
                            .font(.system(size: 22, weight: .bold))
                            .foregroundStyle(.white)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Batty")
                            .font(.system(size: 22, weight: .bold, design: .rounded))
                        Text("Smart macOS Charge Limiter & AC Power Bypass")
                            .font(.system(size: 12.5))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("Refresh") {
                        controller.refresh()
                    }
                    .buttonStyle(.bordered)
                }

                BatteryGaugeView(
                    percentage: controller.status.percentage,
                    limit: controller.maxChargeLimit,
                    isLimitEnabled: controller.isLimitEnabled,
                    flowState: controller.powerFlowState,
                    systemWatts: controller.status.systemLoadW,
                    adapterWatts: controller.status.adapterPowerW
                )

                VStack(alignment: .leading, spacing: 10) {
                    Text("Power & Charge History")
                        .font(.system(size: 13.5, weight: .semibold))

                    if controller.history.count < 2 {
                        Text("Collecting live telemetry samples...")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, minHeight: 90)
                    } else {
                        PowerSparklineView(samples: controller.history)
                            .frame(height: 110)
                    }
                }
                .padding(14)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))

                VStack(alignment: .leading, spacing: 10) {
                    Text("Fine-Tune Settings")
                        .font(.system(size: 13.5, weight: .semibold))

                    Stepper("Sailing Buffer: \(controller.sailingBuffer)% (resumes below \(controller.effectiveResumeFloor)%)", value: $controller.sailingBuffer, in: 2...20)
                        .font(.system(size: 12.5))

                    Stepper(String(format: "Heat Stop Threshold: %.0f °C", controller.heatStopTempC), value: $controller.heatStopTempC, in: 32...45, step: 1)
                        .font(.system(size: 12.5))

                    Toggle("Hold above limit on AC without draining battery", isOn: $controller.holdAboveLimit)
                        .font(.system(size: 12.5))
                }
                .padding(14)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))

                VStack(alignment: .leading, spacing: 8) {
                    Text("Hardware & Firmware Diagnostics")
                        .font(.system(size: 13.5, weight: .semibold))

                    Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 6) {
                        GridRow {
                            Text("macOS Charge Limit API").foregroundStyle(.secondary)
                            Text(controller.status.mclSupported ? "Supported (PowerUISmartChargeClient)" : "Unavailable")
                                .fontWeight(.medium)
                        }
                        GridRow {
                            Text("Active Firmware Limit").foregroundStyle(.secondary)
                            Text(controller.status.isMCLEnabled ? "\(controller.status.mclLimitRaw)%" : "Disabled (100%)")
                                .fontWeight(.medium)
                        }
                        GridRow {
                            Text("Voltage / Current").foregroundStyle(.secondary)
                            Text(String(format: "%.2f V  •  %+.2f A", controller.status.voltageV, controller.status.amperageA))
                                .fontWeight(.medium)
                        }
                        GridRow {
                            Text("Last Action").foregroundStyle(.secondary)
                            Text(controller.lastActionMessage ?? "Monitoring")
                                .fontWeight(.medium)
                        }
                    }
                    .font(.system(size: 12))
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .padding(20)
        }
        .frame(minWidth: 460, minHeight: 560)
    }
}

private struct PowerSparklineView: View {
    let samples: [PowerSample]

    var body: some View {
        Canvas { context, size in
            let maxW = max(25.0, samples.map { max($0.systemWatts, $0.adapterWatts) }.max() ?? 25.0)
            let stepX = size.width / CGFloat(max(1, samples.count - 1))

            var sysPath = Path()
            var adpPath = Path()

            for (idx, sample) in samples.enumerated() {
                let x = CGFloat(idx) * stepX
                let ySys = size.height - (CGFloat(sample.systemWatts / maxW) * (size.height - 12)) - 6
                let yAdp = size.height - (CGFloat(sample.adapterWatts / maxW) * (size.height - 12)) - 6

                if idx == 0 {
                    sysPath.move(to: CGPoint(x: x, y: ySys))
                    adpPath.move(to: CGPoint(x: x, y: yAdp))
                } else {
                    sysPath.addLine(to: CGPoint(x: x, y: ySys))
                    adpPath.addLine(to: CGPoint(x: x, y: yAdp))
                }
            }

            context.stroke(adpPath, with: .color(.cyan.opacity(0.85)), lineWidth: 2)
            context.stroke(sysPath, with: .color(.orange.opacity(0.85)), lineWidth: 2)
        }
        .overlay(alignment: .topTrailing) {
            HStack(spacing: 10) {
                Label("Adapter W", systemImage: "circle.fill")
                    .font(.system(size: 10))
                    .foregroundStyle(.cyan)
                Label("System W", systemImage: "circle.fill")
                    .font(.system(size: 10))
                    .foregroundStyle(.orange)
            }
        }
    }
}
