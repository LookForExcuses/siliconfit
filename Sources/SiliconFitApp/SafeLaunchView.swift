import SiliconFitCore
import SwiftUI

struct SafeLaunchView: View {
    @Bindable var state: AppState
    let model: LLMModelSpec

    var body: some View {
        let assessment = state.assessment(for: model, usingCustomOptions: true)
        let plan = state.launchPlan(for: model)

        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Button {
                    state.closeConfigurator()
                } label: {
                    Label("Back to Catalog", systemImage: "chevron.left")
                }
                .buttonStyle(TactileButtonStyle())
                .keyboardShortcut(.escape, modifiers: [])

                Spacer()

                Text("\(model.name): Safe Launch & Local Playground")
                    .font(.headline)

                Spacer()

                if let notice = state.copiedNotice {
                    Text(notice)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(Theme.emerald)
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .background(Theme.bgSurface)

            Divider().overlay(Theme.border)

            HStack(spacing: 0) {
                configuratorPane(assessment: assessment, plan: plan)
                    .frame(minWidth: 360, idealWidth: 410, maxWidth: 450)
                Divider().overlay(Theme.border)
                playgroundPane(assessment: assessment, plan: plan)
            }
        }
    }

    private func configuratorPane(assessment: ModelFitAssessment, plan: SafeLaunchPlan) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(model.name)
                        .font(.title3.bold())
                    HStack(spacing: 8) {
                        if model.isUncensored {
                            badge("Uncensored / Abliterated", color: Theme.amber)
                        }
                        badge(plan.engine.rawValue, color: Theme.slateBlue)
                        badge(assessment.verdict.rawValue, color: verdictColor(assessment.verdict))
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Context Window (KV Cache)")
                            .font(.subheadline.bold())
                        Spacer()
                        Text("\(state.launchOptions.contextLength) tokens")
                            .font(.subheadline.monospacedDigit())
                            .contentTransition(.numericText())
                            .foregroundStyle(state.launchOptions.contextLength <= assessment.recommendedMaxContext ? Theme.emerald : Theme.coral)
                    }

                    Slider(
                        value: Binding(
                            get: { Double(state.launchOptions.contextLength) },
                            set: {
                                let snapped = Int($0 / 1024.0) * 1024
                                withAnimation(MotionSpec.micro) {
                                    state.launchOptions.contextLength = snapped
                                }
                            }
                        ),
                        in: 2048...Double(max(4096, model.maxContext)),
                        step: 2048
                    )
                    .tint(state.launchOptions.contextLength <= assessment.recommendedMaxContext ? Theme.emerald : Theme.coral)

                    Text("Recommended safe ceiling: \(assessment.recommendedMaxContext) tokens")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                .padding(14)
                .precisionCard(cornerRadius: 10)

                VStack(alignment: .leading, spacing: 10) {
                    let budget = max(0.1, state.hardware.safeFreeBudgetGB)
                    HStack {
                        Text("Memory Allocation")
                            .font(.subheadline.bold())
                        Spacer()
                        Text("\(String(format: "%.1f", assessment.totalRequiredGB)) / \(String(format: "%.1f", budget)) GB Safe")
                            .font(.caption.monospacedDigit())
                            .contentTransition(.numericText())
                            .foregroundStyle(assessment.totalRequiredGB <= budget ? Theme.emerald : Theme.coral)
                    }

                    GeometryReader { geo in
                        let denom = max(budget, assessment.totalRequiredGB)
                        HStack(spacing: 2) {
                            Rectangle()
                                .fill(Theme.emerald)
                                .frame(width: geo.size.width * (assessment.weightsGB / denom))
                            Rectangle()
                                .fill(Theme.slateBlue)
                                .frame(width: geo.size.width * (assessment.kvCacheGB / denom))
                            Rectangle()
                                .fill(Theme.amber)
                                .frame(width: geo.size.width * (assessment.runtimeOverheadGB / denom))
                            Spacer(minLength: 0)
                        }
                        .background(Color.white.opacity(0.08))
                        .clipShape(RoundedRectangle(cornerRadius: 5))
                        .animation(MotionSpec.smooth, value: assessment.totalRequiredGB)
                    }
                    .frame(height: 10)

                    HStack(spacing: 10) {
                        Text("Weights: \(String(format: "%.1f", assessment.weightsGB))G")
                        Text("KV: \(String(format: "%.1f", assessment.kvCacheGB))G")
                        Text("Runtime: \(String(format: "%.1f", assessment.runtimeOverheadGB))G")
                    }
                    .font(.caption2.monospacedDigit())
                    .contentTransition(.numericText())
                    .foregroundStyle(.secondary)
                }
                .padding(14)
                .precisionCard(cornerRadius: 10)

                VStack(alignment: .leading, spacing: 10) {
                    Toggle("Prefer Native Apple MLX Engine", isOn: $state.launchOptions.preferMLX)
                    Picker("KV Cache Precision", selection: $state.launchOptions.kvQuantization) {
                        ForEach(KVQuantization.allCases) { q in
                            Text(q.rawValue).tag(q)
                        }
                    }
                    .pickerStyle(.segmented)
                    Toggle("Auto-Stop on Critical Memory Pressure", isOn: $state.launchOptions.autoStopOnYellowPressure)
                }
                .padding(14)
                .precisionCard(cornerRadius: 10)

                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Generated Safe Command")
                            .font(.caption.bold())
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button("Copy") { state.copyToClipboard(plan.shellCommand, label: "Command copied") }
                            .font(.caption2)
                            .buttonStyle(.bordered)
                    }
                    Text(plan.shellCommand)
                        .font(.system(.caption2, design: .monospaced))
                        .textSelection(.enabled)
                        .padding(8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Theme.bgElevated, in: RoundedRectangle(cornerRadius: 6))
                }

                if let hfRepo = model.mlxRepo ?? model.ggufRepo,
                   let hfURL = URL(string: "https://huggingface.co/\(hfRepo)") {
                    Link(destination: hfURL) {
                        Label("Open Hugging Face Model Card", systemImage: "arrow.up.right.square")
                            .font(.caption.weight(.medium))
                    }
                    .buttonStyle(.bordered)
                }

                Button {
                    state.launchModel(model)
                } label: {
                    HStack {
                        Image(systemName: "play.fill")
                        Text(state.isLaunching ? "Downloading & Starting..." : "Launch Model Without Lag")
                            .fontWeight(.bold)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                }
                .buttonStyle(.borderedProminent)
                .tint(Theme.amber)
                .disabled(state.isLaunching)

                if let stage = state.downloadStage, state.activeModel?.id == model.id {
                    VStack(alignment: .leading, spacing: 6) {
                        if let progress = state.downloadProgress {
                            ProgressView(value: progress)
                                .tint(progress >= 1.0 ? Theme.emerald : Theme.amber)
                        } else if state.isLaunching {
                            ProgressView()
                                .controlSize(.small)
                        }
                        HStack {
                            Text(stage)
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                            Spacer()
                            if state.isLaunching {
                                Button("Stop") {
                                    state.stopActiveModel(reason: nil)
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.mini)
                            }
                        }
                    }
                    .padding(10)
                    .precisionCard(cornerRadius: 8)
                }
            }
            .padding(18)
        }
    }

    private func playgroundPane(assessment: ModelFitAssessment, plan: SafeLaunchPlan) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Local Playground & API")
                    .font(.headline)
                Spacer()
                Button("Copy curl") {
                    let curl = """
                    curl \(plan.apiBaseURL)/chat/completions \\
                      -H "Content-Type: application/json" \\
                      -d '{"model":"\(plan.modelIdentifier)","messages":[{"role":"user","content":"Hello"}]}'
                    """
                    state.copyToClipboard(curl, label: "curl copied")
                }
                .buttonStyle(.bordered)
            }

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if state.isSendingChat {
                        HStack(spacing: 8) {
                            ProgressView()
                                .controlSize(.small)
                            Text("Generating local response...")
                                .font(.callout)
                                .foregroundStyle(.secondary)
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .precisionCard(cornerRadius: 10)
                    } else if let error = state.chatError {
                        Text(error)
                            .font(.callout)
                            .foregroundStyle(Theme.coral)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(14)
                            .background(Theme.coral.opacity(0.12), in: RoundedRectangle(cornerRadius: 10))
                    } else if !state.chatResponse.isEmpty {
                        Text(state.chatResponse)
                            .font(.body)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(14)
                            .precisionCard(cornerRadius: 10)
                            .transition(.opacity.combined(with: .offset(y: 4)))
                    } else {
                        Text("Launch this model on the left, then send a prompt below to verify speed and memory stability.")
                            .foregroundStyle(.secondary)
                            .padding(14)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .precisionCard(cornerRadius: 10)
                    }
                }
            }

            HStack(spacing: 10) {
                TextField("Ask local model...", text: $state.chatPrompt)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit { state.sendPlaygroundPrompt() }
                Button {
                    state.sendPlaygroundPrompt()
                } label: {
                    Image(systemName: "paperplane.fill")
                        .accessibilityLabel("Send prompt")
                }
                .buttonStyle(.borderedProminent)
                .tint(Theme.emerald)
                .disabled(state.isSendingChat)
            }

            HStack(spacing: 10) {
                let isCurrentActive = state.activeModel?.id == model.id
                Circle()
                    .fill(isCurrentActive ? (state.isLaunching ? Theme.amber : Theme.emerald) : Color.secondary.opacity(0.4))
                    .frame(width: 7, height: 7)
                Text("Est. ~\(Int(assessment.estimatedTokPerSec)) tok/s | Swap: \(Int(state.hardware.swapUsedMB)) MB | Safe Ctx: \(plan.safeContextLength) | \(plan.apiBaseURL)")
                    .font(.caption.monospacedDigit())
                    .contentTransition(.numericText())
                    .foregroundStyle(.secondary)
            }
        }
        .padding(18)
    }

    private func badge(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.caption2.bold())
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(color.opacity(0.16), in: RoundedRectangle(cornerRadius: 5))
            .foregroundStyle(color)
    }

    private func verdictColor(_ verdict: FitVerdict) -> Color {
        switch verdict {
        case .fitsComfortably: return Theme.emerald
        case .tightFit: return Theme.amber
        case .exceedsSafeRAM: return Theme.coral
        }
    }
}
