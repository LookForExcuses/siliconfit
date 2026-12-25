import SiliconFitCore
import SwiftUI

struct SafeLaunchView: View {
    @Bindable var state: AppState
    let model: LLMModelSpec

    var body: some View {
        let assessment = state.assessment(for: model, usingCustomOptions: true)
        let plan = state.launchPlan(for: model)

        VStack(alignment: .leading, spacing: 0) {
            topBar
            Rectangle()
                .fill(Theme.border)
                .frame(height: 1)

            HStack(spacing: 0) {
                configuratorRail(assessment: assessment, plan: plan)
                    .frame(minWidth: 360, idealWidth: 400, maxWidth: 440)
                Rectangle()
                    .fill(Theme.border)
                    .frame(width: 1)
                playgroundPane(assessment: assessment, plan: plan)
            }
        }
    }

    private var topBar: some View {
        HStack(spacing: 12) {
            Button {
                state.closeConfigurator()
            } label: {
                Label("Catalog", systemImage: "chevron.left")
                    .font(.callout.weight(.medium))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
            }
            .buttonStyle(HairlineButtonStyle())
            .keyboardShortcut(.escape, modifiers: [])

            Text("\(model.name) · Safe Launch")
                .font(.headline)

            Spacer()

            if let notice = state.copiedNotice {
                Text(notice)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(Theme.emerald)
            }

            if let hfRepo = model.mlxRepo ?? model.ggufRepo,
               let hfURL = URL(string: "https://huggingface.co/\(hfRepo)") {
                Link(destination: hfURL) {
                    Label("Model Card", systemImage: "arrow.up.right.square")
                        .font(.caption.weight(.medium))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                }
                .buttonStyle(HairlineButtonStyle())
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(Theme.bgSurface)
    }

    private func configuratorRail(assessment: ModelFitAssessment, plan: SafeLaunchPlan) -> some View {
        let budget = max(0.1, state.hardware.safeFreeBudgetGB)
        let vColor = verdictColor(assessment.verdict)

        return ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(model.name)
                        .font(.title3.weight(.bold))
                    HStack(spacing: 6) {
                        Circle()
                            .fill(vColor)
                            .frame(width: 7, height: 7)
                        Text("\(assessment.verdict.rawValue) · \(plan.engine.rawValue) · \(model.quantization)\(model.isUncensored ? " · Uncensored" : "")")
                            .font(.caption)
                            .foregroundStyle(Theme.textMuted)
                    }
                }

                Rectangle().fill(Theme.border).frame(height: 1)

                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Context Window")
                            .font(.subheadline.weight(.semibold))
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
                        .foregroundStyle(Theme.textMuted)
                }

                Rectangle().fill(Theme.border).frame(height: 1)

                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("Memory Allocation")
                            .font(.subheadline.weight(.semibold))
                        Spacer()
                        Text("\(String(format: "%.1f", assessment.totalRequiredGB)) / \(String(format: "%.1f", budget)) GB Safe")
                            .font(.caption.monospacedDigit())
                            .contentTransition(.numericText())
                            .foregroundStyle(assessment.totalRequiredGB <= budget ? Theme.emerald : Theme.coral)
                    }

                    GeometryReader { geo in
                        let denom = max(budget, assessment.totalRequiredGB)
                        ZStack(alignment: .leading) {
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
                            .clipShape(RoundedRectangle(cornerRadius: 4))
                            .animation(MotionSpec.smooth, value: assessment.totalRequiredGB)

                            // Vertical marker showing the live Safe Free Budget cap.
                            Rectangle()
                                .fill(Color.white.opacity(0.75))
                                .frame(width: 1.5, height: 14)
                                .offset(x: min(geo.size.width - 2, geo.size.width * (budget / denom)))
                        }
                    }
                    .frame(height: 14)

                    HStack(spacing: 12) {
                        Text("Weights \(String(format: "%.1f", assessment.weightsGB))G")
                        Text("KV \(String(format: "%.1f", assessment.kvCacheGB))G")
                        Text("Runtime \(String(format: "%.1f", assessment.runtimeOverheadGB))G")
                    }
                    .font(.caption2.monospacedDigit())
                    .contentTransition(.numericText())
                    .foregroundStyle(Theme.textMuted)
                }

                Rectangle().fill(Theme.border).frame(height: 1)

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
                .font(.callout)

                Rectangle().fill(Theme.border).frame(height: 1)

                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Safe Command")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Theme.textMuted)
                        Spacer()
                        Button {
                            state.copyToClipboard(plan.shellCommand, label: "Command copied")
                        } label: {
                            Text("Copy")
                                .font(.caption2.weight(.medium))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                        }
                        .buttonStyle(HairlineButtonStyle())
                    }
                    Text(plan.shellCommand)
                        .font(.system(.caption2, design: .monospaced))
                        .textSelection(.enabled)
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Theme.bgElevated, in: RoundedRectangle(cornerRadius: 7))
                }

                Button {
                    state.launchModel(model)
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "play.fill")
                        Text(state.isLaunching ? "Downloading & Starting..." : "Launch Model Without Lag")
                            .fontWeight(.semibold)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                }
                .buttonStyle(AmberPrimaryButtonStyle(isDisabled: state.isLaunching))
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
                                .foregroundStyle(Theme.textMuted)
                            Spacer()
                            if state.isLaunching {
                                Button {
                                    state.stopActiveModel(reason: nil)
                                } label: {
                                    Text("Stop")
                                        .font(.caption2.weight(.medium))
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                }
                                .buttonStyle(HairlineButtonStyle())
                            }
                        }
                    }
                    .padding(10)
                    .instrumentSurface(cornerRadius: 8)
                }
            }
            .padding(20)
        }
    }

    private func playgroundPane(assessment: ModelFitAssessment, plan: SafeLaunchPlan) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Local Playground & OpenAI Endpoint")
                    .font(.headline)
                Spacer()
                Button {
                    let curl = """
                    curl \(plan.apiBaseURL)/chat/completions \\
                      -H "Content-Type: application/json" \\
                      -d '{"model":"\(plan.modelIdentifier)","messages":[{"role":"user","content":"Hello"}]}'
                    """
                    state.copyToClipboard(curl, label: "curl copied")
                } label: {
                    Text("Copy curl")
                        .font(.caption.weight(.medium))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                }
                .buttonStyle(HairlineButtonStyle())
            }

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if state.isSendingChat {
                        HStack(spacing: 8) {
                            ProgressView()
                                .controlSize(.small)
                            Text("Generating local response...")
                                .font(.callout)
                                .foregroundStyle(Theme.textMuted)
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .instrumentSurface(cornerRadius: 10)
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
                            .instrumentSurface(cornerRadius: 10)
                            .transition(.opacity.combined(with: .offset(y: 4)))
                    } else {
                        Text("Launch this model on the left, then send a prompt below to verify token throughput and memory stability.")
                            .foregroundStyle(Theme.textMuted)
                            .padding(14)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .instrumentSurface(cornerRadius: 10)
                    }
                }
            }

            HStack(spacing: 10) {
                TextField("Send test prompt to local model...", text: $state.chatPrompt)
                    .textFieldStyle(.plain)
                    .font(.callout)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Theme.bgSurface, in: RoundedRectangle(cornerRadius: 8))
                    .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.border, lineWidth: 1))
                    .onSubmit { state.sendPlaygroundPrompt() }

                Button {
                    state.sendPlaygroundPrompt()
                } label: {
                    Image(systemName: "paperplane.fill")
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .accessibilityLabel("Send prompt")
                }
                .buttonStyle(AmberPrimaryButtonStyle(isDisabled: state.isSendingChat))
                .disabled(state.isSendingChat)
            }

            HStack(spacing: 8) {
                let isCurrentActive = state.activeModel?.id == model.id
                Circle()
                    .fill(isCurrentActive ? (state.isLaunching ? Theme.amber : Theme.emerald) : Color.white.opacity(0.28))
                    .frame(width: 7, height: 7)
                Text("Est. ~\(Int(assessment.estimatedTokPerSec)) tok/s · Swap: \(Int(state.hardware.swapUsedMB)) MB · Safe Ctx: \(plan.safeContextLength) · \(plan.apiBaseURL)")
                    .font(.caption.monospacedDigit())
                    .contentTransition(.numericText())
                    .foregroundStyle(Theme.textMuted)
            }
        }
        .padding(20)
    }

    private func verdictColor(_ verdict: FitVerdict) -> Color {
        switch verdict {
        case .fitsComfortably: return Theme.emerald
        case .tightFit: return Theme.amber
        case .exceedsSafeRAM: return Theme.coral
        }
    }
}
