import SwiftUI

struct BatteryGaugeView: View {
    let percentage: Int
    let limit: Int
    let isLimitEnabled: Bool
    let flowState: PowerFlowState
    let systemWatts: Double
    let adapterWatts: Double

    private var accentColor: Color {
        switch flowState {
        case .charging:
            return .green
        case .holdingOnAC:
            return .cyan
        case .coolingHold:
            return .orange
        case .topUpToFull:
            return .blue
        case .onBattery:
            return percentage <= 20 ? .red : .primary
        case .unlimitedOnAC:
            return .mint
        }
    }

    private var limitAngle: Angle {
        .degrees(Double(limit) / 100.0 * 360.0 - 90.0)
    }

    var body: some View {
        HStack(spacing: 16) {
            ZStack {
                Circle()
                    .stroke(Color.secondary.opacity(0.16), lineWidth: 10)

                Circle()
                    .trim(from: 0, to: CGFloat(min(100, max(0, percentage))) / 100.0)
                    .stroke(
                        AngularGradient(
                            colors: [accentColor.opacity(0.7), accentColor],
                            center: .center
                        ),
                        style: StrokeStyle(lineWidth: 10, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .animation(.spring(response: 0.45, dampingFraction: 0.8), value: percentage)

                if isLimitEnabled && limit < 100 {
                    Circle()
                        .fill(Color.white)
                        .frame(width: 10, height: 10)
                        .shadow(color: .black.opacity(0.35), radius: 2, y: 1)
                        .overlay(
                            Circle()
                                .stroke(accentColor, lineWidth: 2)
                        )
                        .offset(x: cos(limitAngle.radians) * 43, y: sin(limitAngle.radians) * 43)
                        .animation(.spring(response: 0.35), value: limit)
                }

                VStack(spacing: 1) {
                    Text("\(percentage)%")
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .monospacedDigit()
                    Text(flowState.shortLabel.uppercased())
                        .font(.system(size: 9, weight: .semibold, design: .rounded))
                        .foregroundStyle(accentColor)
                        .tracking(0.6)
                }
            }
            .frame(width: 96, height: 96)

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Image(systemName: statusIcon)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(accentColor)
                    Text(flowState.label)
                        .font(.system(size: 13, weight: .semibold))
                        .lineLimit(1)
                }

                Text(flowDescription)
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 10) {
                    Label(String(format: "%.1f W load", systemWatts), systemImage: "cpu")
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundStyle(.secondary)
                    if adapterWatts > 0.1 {
                        Label(String(format: "%.1f W in", adapterWatts), systemImage: "powerplug.fill")
                            .font(.system(size: 11, weight: .medium, design: .rounded))
                            .foregroundStyle(accentColor)
                    }
                }
                .padding(.top, 2)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.white.opacity(0.12), lineWidth: 1)
        )
    }

    private var statusIcon: String {
        switch flowState {
        case .charging: return "bolt.fill"
        case .holdingOnAC: return "powerplug.fill"
        case .coolingHold: return "thermometer.high"
        case .topUpToFull: return "bolt.circle.fill"
        case .onBattery: return "battery.75percent"
        case .unlimitedOnAC: return "powerplug"
        }
    }

    private var flowDescription: String {
        switch flowState {
        case .charging(let target):
            return "Charging battery toward your \(target)% cap."
        case .holdingOnAC:
            return "Charging stopped. Mac is powered directly by the AC adapter."
        case .coolingHold:
            return "Charging paused to protect battery from heat."
        case .topUpToFull:
            return "Temporarily bypassing limit until 100% is reached."
        case .onBattery:
            return "Unplugged. Limit will re-engage automatically on AC."
        case .unlimitedOnAC:
            return "Charge limit is off. macOS manages charging."
        }
    }
}
