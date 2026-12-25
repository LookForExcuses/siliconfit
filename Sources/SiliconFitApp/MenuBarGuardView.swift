import SiliconFitCore
import SwiftUI

struct MenuBarGuardView: View {
    @Bindable var state: AppState
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        let hw = state.hardware
        let pressureColor = hw.memoryPressure == .low ? Theme.emerald : (hw.memoryPressure == .warning ? Theme.amber : Theme.coral)

        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("SiliconFit Guard")
                    .font(.headline)
                Spacer()
                HStack(spacing: 5) {
                    Circle()
                        .fill(pressureColor)
                        .frame(width: 7, height: 7)
                    Text(hw.memoryPressure.rawValue)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(pressureColor)
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("\(String(format: "%.1f", hw.safeFreeBudgetGB)) / \(String(format: "%.0f", hw.totalRAMGB)) GB Safe RAM")
                    .font(.subheadline.weight(.semibold).monospacedDigit())
                    .contentTransition(.numericText())
                ProgressView(value: min(1.0, hw.safeFreeBudgetGB / max(1.0, hw.totalRAMGB)))
                    .tint(pressureColor)
                    .animation(MotionSpec.smooth, value: hw.safeFreeBudgetGB)
                HStack {
                    Text("Swap Used: \(Int(hw.swapUsedMB)) MB")
                        .contentTransition(.numericText())
                    Spacer()
                    Text("Metal Cap: \(String(format: "%.1f", hw.effectiveMetalLimitGB)) GB")
                }
                .font(.caption2.monospacedDigit())
                .foregroundStyle(Theme.textMuted)
            }
            .padding(10)
            .instrumentSurface(cornerRadius: 8)

            if let active = state.activeModel {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(active.name)
                            .font(.caption.weight(.semibold))
                        Text(state.activeEndpoint)
                            .font(.system(.caption2, design: .monospaced))
                            .foregroundStyle(Theme.textMuted)
                    }
                    Spacer()
                    Button {
                        state.stopActiveModel(reason: nil)
                    } label: {
                        Text("Stop")
                            .font(.caption2.weight(.semibold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                    }
                    .buttonStyle(HairlineButtonStyle())
                }
                .padding(10)
                .instrumentSurface(isHighlighted: true, cornerRadius: 8)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Quick Switch")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(Theme.textMuted)

                ForEach(state.assessments.prefix(3), id: \.model.id) { item in
                    HStack {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(item.model.name)
                                .font(.caption.weight(.medium))
                                .lineLimit(1)
                            Text("\(String(format: "%.1f", item.totalRequiredGB)) GB · \(item.verdict.rawValue)")
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(Theme.textMuted)
                        }
                        Spacer()
                        Button {
                            state.openConfigurator(for: item.model)
                            openWindow(id: "main")
                            NSApp.activate(ignoringOtherApps: true)
                        } label: {
                            Image(systemName: "play.fill")
                                .font(.caption2)
                                .padding(6)
                                .accessibilityLabel("Open \(item.model.name)")
                        }
                        .buttonStyle(HairlineButtonStyle())
                    }
                }
            }

            Rectangle()
                .fill(Theme.border)
                .frame(height: 1)

            Toggle("Auto-Stop on Critical Pressure", isOn: $state.launchOptions.autoStopOnYellowPressure)
                .font(.caption)

            HStack {
                Button {
                    openWindow(id: "main")
                    NSApp.activate(ignoringOtherApps: true)
                } label: {
                    Text("Open SiliconFit")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                }
                .buttonStyle(AmberPrimaryButtonStyle())

                Spacer()

                Button {
                    NSApp.terminate(nil)
                } label: {
                    Text("Quit")
                        .font(.caption.weight(.medium))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                }
                .buttonStyle(HairlineButtonStyle())
            }
        }
        .padding(14)
        .frame(width: 310)
        .background(Theme.bgPrimary)
        .foregroundStyle(Theme.textPrimary)
        .preferredColorScheme(.dark)
    }
}
