import SiliconFitCore
import SwiftUI

struct Theme {
    static let bgPrimary = Color(red: 0.051, green: 0.055, blue: 0.071)
    static let bgSurface = Color(red: 0.082, green: 0.088, blue: 0.110)
    static let bgElevated = Color(red: 0.114, green: 0.124, blue: 0.152)
    static let border = Color.white.opacity(0.08)
    static let textPrimary = Color.white.opacity(0.94)
    static let textMuted = Color.white.opacity(0.68)
    static let emerald = Color(red: 0.18, green: 0.80, blue: 0.44)
    static let amber = Color(red: 0.96, green: 0.65, blue: 0.14)
    static let coral = Color(red: 0.92, green: 0.34, blue: 0.34)
    static let slateBlue = Color(red: 0.36, green: 0.56, blue: 0.86)
}

struct MainWindowView: View {
    @Bindable var state: AppState

    var body: some View {
        HStack(spacing: 0) {
            sidebar
                .frame(width: 228)
            Rectangle()
                .fill(Theme.border)
                .frame(width: 1)
            mainStage
        }
        .background(Theme.bgPrimary)
        .foregroundStyle(Theme.textPrimary)
        .preferredColorScheme(.dark)
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 10) {
                RoundedRectangle(cornerRadius: 7)
                    .fill(Theme.amber.opacity(0.16))
                    .frame(width: 30, height: 30)
                    .overlay(
                        Image(systemName: "memorychip")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(Theme.amber)
                            .accessibilityHidden(true)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 7)
                            .strokeBorder(Theme.amber.opacity(0.35), lineWidth: 1)
                    )
                VStack(alignment: .leading, spacing: 1) {
                    Text("SiliconFit")
                        .font(.headline.weight(.semibold))
                    Text("Unified Memory Guard")
                        .font(.caption2)
                        .foregroundStyle(Theme.textMuted)
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 14)

            VStack(alignment: .leading, spacing: 4) {
                Text("Workspace")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(Theme.textMuted)
                    .padding(.horizontal, 14)
                    .padding(.bottom, 2)

                ForEach(SidebarSection.allCases) { section in
                    sidebarRow(section)
                }
            }

            Rectangle()
                .fill(Theme.border)
                .frame(height: 1)
                .padding(.horizontal, 14)

            VStack(alignment: .leading, spacing: 4) {
                Text("Task Filter")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(Theme.textMuted)
                    .padding(.horizontal, 14)
                    .padding(.bottom, 2)

                categoryRow(title: "All Calibrated", category: nil)
                ForEach(ModelCategory.allCases) { cat in
                    categoryRow(title: cat.rawValue, category: cat)
                }
            }

            Spacer()

            Rectangle()
                .fill(Theme.border)
                .frame(height: 1)
                .padding(.horizontal, 14)

            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(state.runtimes.hasAnyRuntime ? Theme.emerald : Theme.amber)
                        .frame(width: 6, height: 6)
                    Text(runtimeSummaryText)
                        .font(.caption2)
                        .foregroundStyle(Theme.textMuted)
                }

                HStack(spacing: 8) {
                    Link(destination: URL(string: "https://t.me/aidevsecopsbot")!) {
                        Text("Telegram Bot")
                            .font(.caption2.weight(.semibold))
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .foregroundStyle(Theme.amber)
                            .background(Theme.amber.opacity(0.14), in: RoundedRectangle(cornerRadius: 6))
                    }
                    Button {
                        state.copyToClipboard("siliconfit recommend", label: "CLI copied")
                    } label: {
                        Text("Copy CLI")
                            .font(.caption2.weight(.medium))
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                    }
                    .buttonStyle(HairlineButtonStyle())
                }
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 14)
        }
        .background(Theme.bgPrimary)
    }

    private var runtimeSummaryText: String {
        if state.runtimes.mlxPythonPath != nil && state.runtimes.ollamaPath != nil {
            return "MLX & Ollama ready"
        }
        if state.runtimes.ollamaPath != nil {
            return "Ollama ready"
        }
        if state.runtimes.mlxPythonPath != nil {
            return "Apple MLX ready"
        }
        return "No local runtime detected"
    }

    private func sidebarRow(_ section: SidebarSection) -> some View {
        let isActive = state.selectedSection == section && state.selectedModel == nil
        return Button {
            state.selectSection(section)
        } label: {
            HStack(spacing: 10) {
                RoundedRectangle(cornerRadius: 2)
                    .fill(isActive ? Theme.amber : Color.clear)
                    .frame(width: 3, height: 14)
                Image(systemName: section.systemImage)
                    .font(.system(size: 13))
                    .frame(width: 16)
                    .foregroundStyle(isActive ? Theme.amber : Theme.textMuted)
                Text(section.rawValue)
                    .font(.callout.weight(isActive ? .semibold : .regular))
                    .foregroundStyle(isActive ? Theme.textPrimary : Theme.textMuted)
                Spacer()
                if section == .installed {
                    Text("\(state.installedOllamaTags.count)")
                        .font(.caption2.monospacedDigit())
                        .contentTransition(.numericText())
                        .foregroundStyle(Theme.textMuted)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(
                isActive ? Theme.bgSurface : Color.clear,
                in: RoundedRectangle(cornerRadius: 7)
            )
            .padding(.horizontal, 8)
        }
        .buttonStyle(TactileButtonStyle())
    }

    private func categoryRow(title: String, category: ModelCategory?) -> some View {
        let isSelected = state.selectedCategory == category && state.selectedSection == .catalog && state.selectedModel == nil
        return Button {
            state.selectCategory(category)
        } label: {
            HStack(spacing: 8) {
                Circle()
                    .fill(isSelected ? Theme.amber : Color.white.opacity(0.20))
                    .frame(width: 5, height: 5)
                Text(title)
                    .font(.caption.weight(isSelected ? .semibold : .regular))
                    .foregroundStyle(isSelected ? Theme.textPrimary : Theme.textMuted)
                Spacer()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 5)
            .background(
                isSelected ? Theme.bgSurface.opacity(0.85) : Color.clear,
                in: RoundedRectangle(cornerRadius: 6)
            )
            .padding(.horizontal, 8)
        }
        .buttonStyle(TactileButtonStyle())
    }

    private var mainStage: some View {
        ZStack {
            Theme.bgPrimary.ignoresSafeArea()
            if let model = state.selectedModel {
                SafeLaunchView(state: state, model: model)
                    .transition(.opacity.combined(with: .move(edge: .trailing)))
            } else {
                detailContent
                    .transition(.opacity)
            }
        }
        .animation(MotionSpec.snappy, value: state.selectedModel?.id)
    }

    private var detailContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                toolbarRow
                telemetryInstrument

                if let error = state.catalogError {
                    alertBanner(message: error, color: Theme.coral, actionTitle: "Retry") {
                        state.loadInitialData()
                    }
                }

                if let alert = state.watchdogAlert {
                    alertBanner(message: alert, color: Theme.amber, actionTitle: "Dismiss") {
                        withAnimation(MotionSpec.snappy) { state.watchdogAlert = nil }
                    }
                }

                switch state.selectedSection {
                case .catalog, .installed:
                    catalogSection
                case .hardware:
                    hardwareDiagnosticsSection
                case .apiServer:
                    apiServerSection
                }
            }
            .padding(24)
        }
    }

    private var toolbarRow: some View {
        HStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.textMuted)
                    .accessibilityHidden(true)

                TextField("Search local catalog or Hugging Face (Qwen, Dolphin, MLX)...", text: $state.searchQuery)
                    .textFieldStyle(.plain)
                    .font(.callout)
                    .onSubmit {
                        state.searchHuggingFace()
                    }

                if !state.searchQuery.isEmpty {
                    Button {
                        state.clearFilters()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 13))
                            .foregroundStyle(Theme.textMuted)
                            .accessibilityLabel("Clear search")
                    }
                    .buttonStyle(TactileButtonStyle())
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Theme.bgSurface, in: RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.border, lineWidth: 1))

            Button {
                state.searchHuggingFace()
            } label: {
                Text(state.isSearchingHF ? "Searching..." : "Search HF")
                    .font(.callout.weight(.semibold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
            }
            .buttonStyle(AmberPrimaryButtonStyle(isDisabled: state.isSearchingHF))
            .disabled(state.isSearchingHF)

            if let notice = state.copiedNotice {
                Text(notice)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(Theme.emerald)
                    .transition(.opacity.combined(with: .scale(scale: 0.96)))
            }

            Button {
                state.refreshHardware()
                state.refreshInstalled()
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 13, weight: .medium))
                    .padding(8)
                    .accessibilityLabel("Refresh hardware telemetry")
            }
            .buttonStyle(HairlineButtonStyle())
            .keyboardShortcut("r", modifiers: .command)
            .help("Refresh hardware telemetry (Command+R)")
        }
    }

    private var telemetryInstrument: some View {
        let hw = state.hardware
        let total = max(1, hw.totalRAMGB)
        let usedRatio = min(1.0, hw.osAndAppsUsedGB / total)
        let safeRatio = min(max(0, hw.safeFreeBudgetGB / total), 1.0 - usedRatio)
        let pressureColor = pressureColor(for: hw.memoryPressure)

        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("\(String(format: "%.1f", hw.safeFreeBudgetGB)) GB free for weights & KV cache")
                        .font(.title2.weight(.bold).monospacedDigit())
                        .contentTransition(.numericText())
                    Text("\(hw.chipName) · \(String(format: "%.0f", hw.totalRAMGB)) GB Unified · \(Int(hw.memoryBandwidthGBs)) GB/s · Swap \(Int(hw.swapUsedMB)) MB")
                        .font(.caption.monospacedDigit())
                        .contentTransition(.numericText())
                        .foregroundStyle(Theme.textMuted)
                }

                Spacer()

                HStack(spacing: 6) {
                    Circle()
                        .fill(pressureColor)
                        .frame(width: 7, height: 7)
                    Text("Pressure: \(hw.memoryPressure.rawValue)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(pressureColor)
                }
            }

            GeometryReader { geo in
                HStack(spacing: 2) {
                    Rectangle()
                        .fill(Color.white.opacity(0.24))
                        .frame(width: geo.size.width * usedRatio)
                    Rectangle()
                        .fill(Theme.emerald)
                        .frame(width: geo.size.width * safeRatio)
                    Rectangle()
                        .fill(Color.white.opacity(0.06))
                }
                .clipShape(RoundedRectangle(cornerRadius: 4))
                .animation(MotionSpec.smooth, value: usedRatio)
                .animation(MotionSpec.smooth, value: safeRatio)
            }
            .frame(height: 8)

            HStack(spacing: 20) {
                metricLegend(color: Color.white.opacity(0.32), label: "macOS & Apps", value: "\(String(format: "%.1f", hw.osAndAppsUsedGB)) GB")
                metricLegend(color: Theme.emerald, label: "Safe LLM Budget", value: "\(String(format: "%.1f", hw.safeFreeBudgetGB)) GB")
                metricLegend(color: Color.white.opacity(0.14), label: "Metal Ceiling", value: "\(String(format: "%.1f", hw.effectiveMetalLimitGB)) GB")
            }
            .font(.caption.monospacedDigit())
            .contentTransition(.numericText())
        }
        .padding(18)
        .instrumentSurface(cornerRadius: 12)
    }

    private var catalogSection: some View {
        let items = state.assessments
        let showTopMatch = state.selectedSection == .catalog
            && state.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && items.first?.verdict == .fitsComfortably

        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text(state.selectedSection == .installed ? "Installed Local Models" : "Calibrated Models")
                    .font(.headline)
                Spacer()
                Text("\(items.count) total")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(Theme.textMuted)
            }

            if items.isEmpty {
                emptyCatalogState
            } else {
                if showTopMatch, let featured = items.first {
                    featuredMatchBlock(featured)
                        .choreographed(index: 0, triggerKey: state.catalogTransitionKey)
                }

                let listItems = showTopMatch ? Array(items.dropFirst()) : items
                if !listItems.isEmpty {
                    VStack(spacing: 0) {
                        ForEach(Array(listItems.enumerated()), id: \.element.model.id) { index, item in
                            modelTableRow(item)
                                .choreographed(index: index + (showTopMatch ? 1 : 0), triggerKey: state.catalogTransitionKey)
                            if index < listItems.count - 1 {
                                Rectangle()
                                    .fill(Theme.border)
                                    .frame(height: 1)
                            }
                        }
                    }
                    .instrumentSurface(cornerRadius: 10)
                }
            }

            if state.selectedSection == .catalog {
                huggingFaceLiveSection
            }
        }
    }

    private func featuredMatchBlock(_ item: ModelFitAssessment) -> some View {
        let model = item.model
        let installed = state.isInstalled(model)
        return HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Best Match for Current Free RAM")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(Theme.amber)

                Text(model.name)
                    .font(.title3.weight(.bold))

                Text("\(String(format: "%.0f", model.parametersB))B · \(model.quantization) · \(model.format.rawValue)\(model.isUncensored ? " · Uncensored" : "")\(installed ? " · Installed" : "")")
                    .font(.caption)
                    .foregroundStyle(Theme.textMuted)

                Text(model.summary)
                    .font(.caption)
                    .foregroundStyle(Theme.textMuted)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 4) {
                Text("\(String(format: "%.1f", item.totalRequiredGB)) GB")
                    .font(.headline.monospacedDigit())
                Text("~\(Int(item.estimatedTokPerSec)) tok/s · \(item.recommendedMaxContext / 1024)K ctx")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(Theme.textMuted)
            }
            .padding(.trailing, 8)

            Button {
                state.openConfigurator(for: model)
            } label: {
                Text(installed ? "Safe Launch" : "Configure & Run")
                    .font(.callout.weight(.semibold))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
            }
            .buttonStyle(AmberPrimaryButtonStyle())
        }
        .padding(16)
        .instrumentSurface(isHighlighted: true, cornerRadius: 10)
    }

    private func modelTableRow(_ item: ModelFitAssessment) -> some View {
        let model = item.model
        let installed = state.isInstalled(model)
        let isHovered = state.hoveredModelId == model.id
        let vColor = verdictColor(item.verdict)

        return HStack(alignment: .center, spacing: 14) {
            Circle()
                .fill(vColor)
                .frame(width: 8, height: 8)
                .help(item.verdict.rawValue)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Text(model.name)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                    Text(verdictShortLabel(item))
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(vColor)
                }

                Text("\(model.quantization) · \(model.format.rawValue)\(model.isUncensored ? " · Uncensored" : "")\(installed ? " · Installed" : "") · \(model.summary)")
                    .font(.caption)
                    .foregroundStyle(Theme.textMuted)
                    .lineLimit(1)
            }

            Spacer()

            HStack(spacing: 16) {
                Text("\(String(format: "%.1f", item.totalRequiredGB)) GB")
                    .frame(width: 56, alignment: .trailing)
                Text("~\(Int(item.estimatedTokPerSec)) t/s")
                    .frame(width: 62, alignment: .trailing)
                Text("\(item.recommendedMaxContext / 1024)K ctx")
                    .frame(width: 54, alignment: .trailing)
            }
            .font(.caption.monospacedDigit())
            .foregroundStyle(Theme.textMuted)

            Button {
                state.openConfigurator(for: model)
            } label: {
                Text(item.verdict == .exceedsSafeRAM ? "Inspect" : (installed ? "Launch" : "Configure"))
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6)
            }
            .buttonStyle(HairlineButtonStyle(isActive: isHovered))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(isHovered ? Color.white.opacity(0.03) : Color.clear)
        .onHover { hovering in
            state.hoveredModelId = hovering ? model.id : (state.hoveredModelId == model.id ? nil : state.hoveredModelId)
        }
    }

    @ViewBuilder
    private var huggingFaceLiveSection: some View {
        let hfItems = state.huggingFaceAssessments
        if state.isSearchingHF || state.hasRunHFSearch || state.hfSearchError != nil {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Hugging Face Live Hub (\(state.hfLastQuery))")
                        .font(.headline)
                    Spacer()
                    if !hfItems.isEmpty {
                        Text("\(hfItems.count) fitted")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(Theme.textMuted)
                    }
                }
                .padding(.top, 6)

                if state.isSearchingHF {
                    HStack(spacing: 10) {
                        ProgressView()
                            .controlSize(.small)
                        Text("Querying Hugging Face Hub and calibrating against current free RAM...")
                            .font(.callout)
                            .foregroundStyle(Theme.textMuted)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                    .instrumentSurface(cornerRadius: 10)
                } else if let error = state.hfSearchError {
                    alertBanner(message: error, color: Theme.coral, actionTitle: "Retry") {
                        state.searchHuggingFace(queryOverride: state.hfLastQuery)
                    }
                } else if hfItems.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("No compatible MLX or GGUF text models matched '\(state.hfLastQuery)'")
                            .font(.subheadline.weight(.semibold))
                        Text("Try querying by model family such as 'qwen', 'dolphin', 'abliterated', or 'mlx-community'.")
                            .font(.caption)
                            .foregroundStyle(Theme.textMuted)
                        Button {
                            state.clearFilters()
                        } label: {
                            Text("Clear Filters")
                                .font(.caption.weight(.medium))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                        }
                        .buttonStyle(HairlineButtonStyle())
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                    .instrumentSurface(cornerRadius: 10)
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(hfItems.enumerated()), id: \.element.model.id) { index, item in
                            modelTableRow(item)
                                .choreographed(index: index, triggerKey: state.catalogTransitionKey)
                            if index < hfItems.count - 1 {
                                Rectangle()
                                    .fill(Theme.border)
                                    .frame(height: 1)
                            }
                        }
                    }
                    .instrumentSurface(cornerRadius: 10)
                }
            }
        }
    }

    private var emptyCatalogState: some View {
        VStack(alignment: .leading, spacing: 10) {
            if state.selectedSection == .installed {
                Text("No local models installed yet")
                    .font(.subheadline.weight(.semibold))
                Text("Pull an Ollama model or download MLX weights from the catalog to run locally without swap lag.")
                    .font(.caption)
                    .foregroundStyle(Theme.textMuted)
                Button {
                    state.selectSection(.catalog)
                } label: {
                    Text("Browse Safe Models")
                        .font(.callout.weight(.semibold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                }
                .buttonStyle(AmberPrimaryButtonStyle())
            } else {
                Text("No calibrated local models match '\(state.searchQuery)'")
                    .font(.subheadline.weight(.semibold))
                Text("Search Hugging Face Hub live to measure RAM fit and safe context for any open model, or reset filters.")
                    .font(.caption)
                    .foregroundStyle(Theme.textMuted)
                HStack(spacing: 10) {
                    Button {
                        state.searchHuggingFace()
                    } label: {
                        Text("Search Hugging Face")
                            .font(.callout.weight(.semibold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                    }
                    .buttonStyle(AmberPrimaryButtonStyle())

                    Button {
                        state.clearFilters()
                    } label: {
                        Text("Clear Search & Filters")
                            .font(.callout.weight(.medium))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                    }
                    .buttonStyle(HairlineButtonStyle())
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .instrumentSurface(cornerRadius: 10)
    }

    private var hardwareDiagnosticsSection: some View {
        let hw = state.hardware
        let cmd = "sudo sysctl iogpu.wired_limit_mb=\(hw.recommendedWiredLimitOverrideMB)"

        return VStack(alignment: .leading, spacing: 16) {
            Text("Apple Silicon Diagnostics & Metal Guard")
                .font(.headline)

            VStack(spacing: 0) {
                diagRow("Chip", "\(hw.chipName) (\(hw.generation.rawValue) \(hw.tier.rawValue))")
                rowDivider
                diagRow("CPU Cores", "\(hw.performanceCores) Performance / \(hw.efficiencyCores) Efficiency")
                rowDivider
                diagRow("Memory Bandwidth", "\(Int(hw.memoryBandwidthGBs)) GB/s")
                rowDivider
                diagRow("Wired / Active RAM", "\(String(format: "%.1f", hw.wiredRAMGB)) GB wired / \(String(format: "%.1f", hw.activeRAMGB)) GB active")
                rowDivider
                diagRow("Clean Boot Max Budget", "\(String(format: "%.1f", hw.cleanBootBudgetGB)) GB")
                rowDivider
                diagRow("iogpu.wired_limit_mb", "\(hw.metalWiredLimitOverrideMB) (0 = macOS default ~70%)")
            }
            .instrumentSurface(cornerRadius: 10)

            VStack(alignment: .leading, spacing: 8) {
                Text("Optional: Expand macOS Metal VRAM Ceiling")
                    .font(.subheadline.weight(.semibold))
                Text("Keeps OS reserve intact while permitting larger weights to remain pinned in GPU memory:")
                    .font(.caption)
                    .foregroundStyle(Theme.textMuted)
                HStack {
                    Text(cmd)
                        .font(.system(.caption, design: .monospaced))
                        .textSelection(.enabled)
                    Spacer()
                    Button {
                        state.copyToClipboard(cmd, label: "sysctl copied")
                    } label: {
                        Text("Copy")
                            .font(.caption.weight(.medium))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                    }
                    .buttonStyle(HairlineButtonStyle())
                }
                .padding(10)
                .background(Theme.bgElevated, in: RoundedRectangle(cornerRadius: 7))
            }
            .padding(16)
            .instrumentSurface(cornerRadius: 10)
        }
    }

    private var apiServerSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Local OpenAI-Compatible API & Runtimes")
                .font(.headline)

            VStack(spacing: 0) {
                diagRow("Active Endpoint", state.activeEndpoint)
                rowDivider
                diagRow("Ollama Binary", state.runtimes.ollamaPath ?? "Not found (brew install ollama)")
                rowDivider
                diagRow("Apple MLX Server", state.runtimes.mlxPythonPath ?? "Not found (pipx install mlx-lm)")
                rowDivider
                diagRow("llama-server", state.runtimes.llamaServerPath ?? "Not found (brew install llama.cpp)")
                rowDivider
                diagRow("Hugging Face CLI", state.runtimes.hfCLIPath ?? "Not found (pipx install huggingface_hub)")
                rowDivider
                diagRow("Status", state.launchStatusText)
            }
            .instrumentSurface(cornerRadius: 10)

            if state.runtimes.mlxPythonPath == nil {
                HStack {
                    Text("Install Apple MLX runtime for native GPU weights:")
                        .font(.caption)
                        .foregroundStyle(Theme.textMuted)
                    Spacer()
                    Button {
                        state.copyToClipboard("pipx install mlx-lm", label: "MLX install copied")
                    } label: {
                        Text("Copy pipx install mlx-lm")
                            .font(.caption.weight(.medium))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                    }
                    .buttonStyle(HairlineButtonStyle())
                }
                .padding(.horizontal, 4)
            }

            if state.consoleLogs.isEmpty {
                Text("No runtime commands executed in this session yet.")
                    .font(.caption)
                    .foregroundStyle(Theme.textMuted)
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .instrumentSurface(cornerRadius: 10)
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Recent Runtime Output")
                        .font(.subheadline.weight(.semibold))
                    ScrollView {
                        Text(state.consoleLogs.joined(separator: "\n"))
                            .font(.system(.caption, design: .monospaced))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .textSelection(.enabled)
                    }
                    .frame(height: 180)
                    .padding(12)
                    .instrumentSurface(cornerRadius: 10)
                }
            }
        }
    }

    private func alertBanner(message: String, color: Color, actionTitle: String, action: @escaping () -> Void) -> some View {
        HStack(spacing: 10) {
            Circle()
                .fill(color)
                .frame(width: 7, height: 7)
            Text(message)
                .font(.callout)
            Spacer()
            Button(actionTitle, action: action)
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .buttonStyle(HairlineButtonStyle())
        }
        .padding(12)
        .background(color.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(color.opacity(0.32), lineWidth: 1))
    }

    private var rowDivider: some View {
        Rectangle()
            .fill(Theme.border)
            .frame(height: 1)
    }

    private func diagRow(_ key: String, _ value: String) -> some View {
        HStack {
            Text(key)
                .font(.callout)
                .foregroundStyle(Theme.textMuted)
            Spacer()
            Text(value)
                .font(.callout.monospacedDigit())
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 11)
    }

    private func metricLegend(color: Color, label: String, value: String) -> some View {
        HStack(spacing: 6) {
            Circle()
                .fill(color)
                .frame(width: 7, height: 7)
            Text(label)
                .foregroundStyle(Theme.textMuted)
            Text(value)
                .foregroundStyle(Theme.textPrimary)
        }
    }

    private func pressureColor(for level: MemoryPressureLevel) -> Color {
        switch level {
        case .low: return Theme.emerald
        case .warning: return Theme.amber
        case .critical: return Theme.coral
        }
    }

    private func verdictColor(_ verdict: FitVerdict) -> Color {
        switch verdict {
        case .fitsComfortably: return Theme.emerald
        case .tightFit: return Theme.amber
        case .exceedsSafeRAM: return Theme.coral
        }
    }

    private func verdictShortLabel(_ item: ModelFitAssessment) -> String {
        switch item.verdict {
        case .fitsComfortably: return "Fits Safely"
        case .tightFit: return "Tight Fit"
        case .exceedsSafeRAM: return "Exceeds RAM"
        }
    }
}
