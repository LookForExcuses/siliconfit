import SiliconFitCore
import SwiftUI

struct MenuBarGuardView: View {
    @Bindable var state: AppState
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        let hw = state.hardware
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("SiliconFit Guard")
                    .font(.headline)
                Spacer()
                HStack(spacing: 5) {
                    Circle()
                        .fill(hw.memoryPressure == .low ? Theme.emerald : (hw.memoryPressure == .warning ? Theme.amber : Theme.coral))
                        .frame(width: 7, height: 7)
                    Text("Guard Active")
                        .font(.caption2.bold())
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Theme.emerald.opacity(0.14), in: RoundedRectangle(cornerRadius: 5))
                .foregroundStyle(Theme.emerald)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Safe Available RAM: \(String(format: "%.1f", hw.safeFreeBudgetGB)) / \(String(format: "%.0f", hw.totalRAMGB)) GB")
                    .font(.caption.monospacedDigit())
                    .contentTransition(.numericText())
                ProgressView(value: min(1.0, hw.safeFreeBudgetGB / max(1.0, hw.totalRAMGB)))
                    .tint(hw.memoryPressure == .low ? Theme.emerald : (hw.memoryPressure == .warning ? Theme.amber : Theme.coral))
                    .animation(MotionSpec.smooth, value: hw.safeFreeBudgetGB)
                HStack {
                    Text("Pressure: \(hw.memoryPressure.rawValue)")
                    Spacer()
                    Text("Swap Used: \(Int(hw.swapUsedMB)) MB")
                        .contentTransition(.numericText())
                }
                .font(.caption2.monospacedDigit())
                .foregroundStyle(.secondary)
            }
            .padding(10)
            .precisionCard(cornerRadius: 8)

            if let active = state.activeModel {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Active: \(active.name)")
                        .font(.caption.bold())
                    HStack {
                        Text(state.activeEndpoint)
                            .font(.system(.caption2, design: .monospaced))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button("Copy") { state.copyToClipboard(state.activeEndpoint, label: "Endpoint copied") }
                            .buttonStyle(.bordered)
                            .controlSize(.mini)
                        Button("Stop") { state.stopActiveModel(reason: nil) }
                            .buttonStyle(.borderedProminent)
                            .tint(Theme.coral)
                            .controlSize(.mini)
                    }
                }
                .padding(10)
                .background(Theme.emerald.opacity(0.10), in: RoundedRectangle(cornerRadius: 8))
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Quick Switch")
                    .font(.caption2.bold())
                    .foregroundStyle(.secondary)

                ForEach(state.assessments.prefix(3), id: \.model.id) { item in
                    HStack {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(item.model.name)
                                .font(.caption.weight(.medium))
                                .lineLimit(1)
                            Text("\(String(format: "%.1f", item.totalRequiredGB)) GB | \(item.verdict.rawValue)")
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button {
                            state.openConfigurator(for: item.model)
                            openWindow(id: "main")
                            NSApp.activate(ignoringOtherApps: true)
                        } label: {
                            Image(systemName: "play.fill")
                                .accessibilityLabel("Open \(item.model.name)")
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.mini)
                    }
                }
            }

            Divider()

            Toggle("Auto-Stop on Critical Pressure", isOn: $state.launchOptions.autoStopOnYellowPressure)
                .font(.caption)

            HStack {
                Button("Open SiliconFit") {
                    openWindow(id: "main")
                    NSApp.activate(ignoringOtherApps: true)
                }
                .buttonStyle(.borderedProminent)
                .tint(Theme.amber)
                Spacer()
                Button("Quit") {
                    NSApp.terminate(nil)
                }
                .buttonStyle(.bordered)
            }
        }
        .padding(14)
        .frame(width: 310)
        .preferredColorScheme(.dark)
    }
}
