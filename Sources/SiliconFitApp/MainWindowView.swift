import SiliconFitCore
import SwiftUI

struct Theme {
    static let bgPrimary = Color(red: 0.051, green: 0.055, blue: 0.071)
    static let bgSurface = Color(red: 0.082, green: 0.088, blue: 0.110)
    static let bgElevated = Color(red: 0.112, green: 0.121, blue: 0.150)
    static let border = Color.white.opacity(0.08)
    static let emerald = Color(red: 0.18, green: 0.80, blue: 0.44)
    static let amber = Color(red: 0.96, green: 0.65, blue: 0.14)
    static let coral = Color(red: 0.92, green: 0.34, blue: 0.34)
    static let slateBlue = Color(red: 0.36, green: 0.56, blue: 0.86)
}

struct MainWindowView: View {
    @Bindable var state: AppState

    var body: some View {
        NavigationSplitView {
            sidebar
                .navigationSplitViewColumnWidth(min: 224, ideal: 244, max: 270)
        } detail: {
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
        .preferredColorScheme(.dark)
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 10) {
                Image(systemName: "cpu.fill")
                    .font(.title2)
                    .foregroundStyle(Theme.amber)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text("SiliconFit")
                        .font(.headline.bold())
                    Text("Anti-Freeze LLM Guard")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 10)

            VStack(spacing: 4) {
                ForEach(SidebarSection.allCases) { section in
                    let isActive = state.selectedSection == section && state.selectedModel == nil
                    Button {
                        state.selectSection(section)
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: section.systemImage)
                                .frame(width: 18)
                                .foregroundStyle(isActive ? Theme.amber : .secondary)
                            Text(section.rawValue)
                                .fontWeight(isActive ? .semibold : .regular)
                            Spacer()
                            if section == .installed {
                                Text("\(state.installedOllamaTags.count)")
                                    .font(.caption2.monospacedDigit())
                                    .contentTransition(.numericText())
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 4))
                            }
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(
                            isActive ? Color.white.opacity(0.09) : Color.clear,
                            in: RoundedRectangle(cornerRadius: 8)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(isActive ? Color.white.opacity(0.12) : Color.clear, lineWidth: 1)
                        )
                    }
                    .buttonStyle(TactileButtonStyle())
                }
            }
            .padding(.horizontal, 8)

            Divider().overlay(Theme.border)

            VStack(alignment: .leading, spacing: 8) {
                Text("Task Filters")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 12)

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 84), spacing: 6)], spacing: 6) {
                    filterChip(title: "All", category: nil)
                    ForEach(ModelCategory.allCases) { cat in
                        filterChip(title: cat.rawValue, category: cat)
                    }
                }
                .padding(.horizontal, 10)
            }

            Spacer()

            VStack(alignment: .leading, spacing: 8) {
                Text("Presets & CLI")
                    .font(.caption.bold())
                Text("Tested Apple Silicon configs and updates.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                HStack(spacing: 8) {
                    Link(destination: URL(string: "https://t.me/aidevsecopsbot")!) {
                        Label("Telegram", systemImage: "paperplane.fill")
                            .font(.caption2.bold())
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(Theme.amber.opacity(0.18), in: RoundedRectangle(cornerRadius: 6))
                            .foregroundStyle(Theme.amber)
                    }
                    Button {
                        state.copyToClipboard("siliconfit recommend", label: "CLI command copied")
                    } label: {
                        Label("Copy CLI", systemImage: "terminal")
                            .font(.caption2.bold())
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 6))
                    }
                    .buttonStyle(TactileButtonStyle())
                }
            }
            .padding(12)
            .precisionCard(cornerRadius: 10)
            .padding(10)
        }
        .background(Theme.bgPrimary)
    }

    private func filterChip(title: String, category: ModelCategory?) -> some View {
        let isSelected = state.selectedCategory == category && state.selectedSection == .catalog
        return Button {
            state.selectCategory(category)
        } label: {
            Text(title)
                .font(.caption2.weight(.medium))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
                .padding(.horizontal, 6)
                .background(
                    isSelected ? Theme.amber.opacity(0.20) : Theme.bgSurface,
                    in: RoundedRectangle(cornerRadius: 6)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(isSelected ? Theme.amber.opacity(0.65) : Theme.border, lineWidth: 1)
                )
                .foregroundStyle(isSelected ? Theme.amber : .primary)
        }
        .buttonStyle(TactileButtonStyle())
    }

    private var detailContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(spacing: 10) {
                    TextField("Search local or Hugging Face (Qwen, Dolphin, MLX, Abliterated)...", text: $state.searchQuery)
                        .textFieldStyle(.roundedBorder)
                        .onSubmit {
                            state.searchHuggingFace()
                        }

                    Button {
                        state.searchHuggingFace()
                    } label: {
                        Label(state.isSearchingHF ? "Searching..." : "Search HF", systemImage: "magnifyingglass")
                    }
                    .buttonStyle(TactileButtonStyle())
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
                        Label("Refresh", systemImage: "arrow.clockwise")
                    }
                    .buttonStyle(TactileButtonStyle())
                    .keyboardShortcut("r", modifiers: .command)
                    .help("Refresh hardware telemetry (Command+R)")
                }

                telemetryBanner

                if let error = state.catalogError {
                    alertCard(message: error, color: Theme.coral, actionTitle: "Retry") {
                        state.loadInitialData()
                    }
                }

                if let alert = state.watchdogAlert {
                    alertCard(message: alert, color: Theme.amber, actionTitle: "Dismiss") {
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
            .padding(20)
        }
    }

    private func alertCard(message: String, color: Color, actionTitle: String, action: @escaping () -> Void) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(color)
                .accessibilityHidden(true)
            Text(message)
                .font(.callout)
            Spacer()
            Button(actionTitle, action: action)
                .buttonStyle(.bordered)
        }
        .padding(12)
        .background(color.opacity(0.14), in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(color.opacity(0.35)))
    }

    private var telemetryBanner: some View {
        let hw = state.hardware
        let total = max(1, hw.totalRAMGB)
        let usedRatio = min(1.0, hw.osAndAppsUsedGB / total)
        let safeRatio = min(max(0, hw.safeFreeBudgetGB / total), 1.0 - usedRatio)

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(hw.chipName), \(String(format: "%.0f", hw.totalRAMGB)) GB Unified Memory")
                        .font(.title3.bold())
                    HStack(spacing: 8) {
                        Text("Bandwidth: \(Int(hw.memoryBandwidthGBs)) GB/s")
                        Text("Swap Used: \(Int(hw.swapUsedMB)) MB")
                            .contentTransition(.numericText())
                        Text("Metal Cap: \(String(format: "%.1f", hw.effectiveMetalLimitGB)) GB")
                    }
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                }
                Spacer()
                pressureBadge(hw.memoryPressure)
            }

            GeometryReader { geo in
                HStack(spacing: 2) {
                    Rectangle()
                        .fill(Theme.slateBlue)
                        .frame(width: geo.size.width * usedRatio)
                    Rectangle()
                        .fill(Theme.emerald)
                        .frame(width: geo.size.width * safeRatio)
                    Rectangle()
                        .fill(Color.white.opacity(0.08))
                }
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .animation(MotionSpec.smooth, value: usedRatio)
                .animation(MotionSpec.smooth, value: safeRatio)
            }
            .frame(height: 12)

            HStack(spacing: 18) {
                legendDot(color: Theme.slateBlue, text: "macOS & Apps: \(String(format: "%.1f", hw.osAndAppsUsedGB)) GB")
                legendDot(color: Theme.emerald, text: "Safe Free Budget: \(String(format: "%.1f", hw.safeFreeBudgetGB)) GB")
                legendDot(color: Color.white.opacity(0.28), text: "Reserve + Metal Limit: \(String(format: "%.1f", hw.effectiveMetalLimitGB)) GB")
            }
            .font(.caption.monospacedDigit())
            .contentTransition(.numericText())
        }
        .padding(16)
        .precisionCard(cornerRadius: 12)
    }

    private var catalogSection: some View {
        let items = state.assessments
        let showFeatured = state.selectedSection == .catalog
            && state.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && items.first?.verdict == .fitsComfortably

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(state.selectedSection == .installed ? "Installed Local Models" : "Recommended for Current Free RAM")
                    .font(.headline)
                Spacer()
                Text("\(items.count) models")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }

            if items.isEmpty {
                emptyCatalogState
            } else {
                ForEach(Array(items.enumerated()), id: \.element.model.id) { index, item in
                    let isTopPick = showFeatured && index == 0
                    modelCard(item, isFeatured: isTopPick)
                        .choreographed(index: index, triggerKey: state.catalogTransitionKey)
                }
            }

            if state.selectedSection == .catalog {
                huggingFaceLiveSection
            }
        }
    }

    @ViewBuilder
    private var huggingFaceLiveSection: some View {
        let hfItems = state.huggingFaceAssessments
        if state.isSearchingHF || state.hasRunHFSearch || state.hfSearchError != nil {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Hugging Face Live Hub (\(state.hfLastQuery))")
                        .font(.headline)
                    Spacer()
                    if !hfItems.isEmpty {
                        Text("\(hfItems.count) fitted")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.top, 8)

                if state.isSearchingHF {
                    HStack(spacing: 10) {
                        ProgressView()
                            .controlSize(.small)
                        Text("Querying Hugging Face Hub and calibrating against current free RAM...")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                    .precisionCard(cornerRadius: 12)
                } else if let error = state.hfSearchError {
                    alertCard(message: error, color: Theme.coral, actionTitle: "Retry") {
                        state.searchHuggingFace(queryOverride: state.hfLastQuery)
                    }
                } else if hfItems.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("No compatible MLX or GGUF text models matched '\(state.hfLastQuery)'")
                            .font(.subheadline.bold())
                        Text("Try querying by family name such as 'qwen', 'dolphin', 'abliterated', or 'mlx-community'.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Button("Clear Filters") {
                            state.clearFilters()
                        }
                        .buttonStyle(.bordered)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                    .precisionCard(cornerRadius: 12)
                } else {
                    ForEach(Array(hfItems.enumerated()), id: \.element.model.id) { index, item in
                        modelCard(item, isFeatured: false)
                            .choreographed(index: index, triggerKey: state.catalogTransitionKey)
                    }
                }
            }
        }
    }

    private var emptyCatalogState: some View {
        VStack(alignment: .leading, spacing: 10) {
            if state.selectedSection == .installed {
                Text("No local models detected yet")
                    .font(.subheadline.bold())
                Text("Pull an Ollama model or download Hugging Face MLX weights via Safe Launch to see them here.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Button("Browse Safe Models") {
                    state.selectSection(.catalog)
                }
                .buttonStyle(.borderedProminent)
                .tint(Theme.amber)
            } else {
                Text("No calibrated local models match '\(state.searchQuery)'")
                    .font(.subheadline.bold())
                Text("Search Hugging Face Hub live to calculate RAM fit and safe context for any open model, or reset filters.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                HStack(spacing: 10) {
                    Button("Search Hugging Face") {
                        state.searchHuggingFace()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.amber)

                    Button("Clear Search & Filters") {
                        state.clearFilters()
                    }
                    .buttonStyle(.bordered)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .precisionCard(cornerRadius: 12)
    }

    private func modelCard(_ item: ModelFitAssessment, isFeatured: Bool) -> some View {
        let model = item.model
        let installed = state.isInstalled(model)
        let isHovered = state.hoveredModelId == model.id

        return HStack(alignment: .center, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                if isFeatured {
                    Text("Best Match for Current Memory")
                        .font(.caption2.bold())
                        .foregroundStyle(Theme.amber)
                }

                HStack(spacing: 8) {
                    Text(model.name)
                        .font(isFeatured ? .title3.bold() : .headline)
                    pill(model.format.rawValue, color: .secondary)
                    if model.isUncensored {
                        pill("Uncensored", color: Theme.amber)
                    }
                    verdictBadge(item.verdict, maxCtx: item.recommendedMaxContext)
                    if installed {
                        pill("Installed", color: Theme.emerald)
                    }
                }

                Text(model.summary)
                    .font(.caption)
                    .foregroundStyle(.secondary)

                HStack(spacing: 14) {
                    Text("\(String(format: "%.1f", item.totalRequiredGB)) GB total")
                    Text("~\(Int(item.estimatedTokPerSec)) tok/s")
                    Text("Safe Ctx: \(item.recommendedMaxContext)")
                    Text("Score: \(item.fitScore)/100")
                }
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
            }

            Spacer()

            Button {
                state.openConfigurator(for: model)
            } label: {
                Text(item.verdict == .exceedsSafeRAM ? "Inspect / Cloud" : (installed ? "Safe Launch" : "Configure & Run"))
                    .font(.callout.weight(.semibold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
            }
            .buttonStyle(.borderedProminent)
            .tint(isFeatured ? Theme.amber : actionColor(for: item.verdict))
        }
        .padding(isFeatured ? 16 : 14)
        .precisionCard(isFeatured: isFeatured, isHovered: isHovered, cornerRadius: 12)
        .onHover { hovering in
            state.hoveredModelId = hovering ? model.id : (state.hoveredModelId == model.id ? nil : state.hoveredModelId)
        }
    }

    private var hardwareDiagnosticsSection: some View {
        let hw = state.hardware
        return VStack(alignment: .leading, spacing: 12) {
            Text("Apple Silicon Diagnostics & Anti-Freeze Tuning")
                .font(.headline)

            VStack(alignment: .leading, spacing: 10) {
                diagRow("Chip", "\(hw.chipName) (\(hw.generation.rawValue) \(hw.tier.rawValue))")
                diagRow("CPU Cores", "\(hw.performanceCores) Performance / \(hw.efficiencyCores) Efficiency")
                diagRow("Memory Bandwidth", "\(Int(hw.memoryBandwidthGBs)) GB/s")
                diagRow("Wired / Active RAM", "\(String(format: "%.1f", hw.wiredRAMGB)) GB wired / \(String(format: "%.1f", hw.activeRAMGB)) GB active")
                diagRow("Clean Boot Max Budget", "\(String(format: "%.1f", hw.cleanBootBudgetGB)) GB")
                diagRow("iogpu.wired_limit_mb", "\(hw.metalWiredLimitOverrideMB) (0 = macOS default ~70%)")
            }
            .padding(16)
            .precisionCard(cornerRadius: 12)

            VStack(alignment: .leading, spacing: 8) {
                Text("Optional: Expand macOS Metal VRAM Cap Safely")
                    .font(.subheadline.bold())
                Text("Leaves system reserve intact while letting larger quants stay in GPU memory without SSD swap:")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                let cmd = "sudo sysctl iogpu.wired_limit_mb=\(hw.recommendedWiredLimitOverrideMB)"
                HStack {
                    Text(cmd)
                        .font(.system(.caption, design: .monospaced))
                        .textSelection(.enabled)
                    Spacer()
                    Button("Copy") { state.copyToClipboard(cmd, label: "sysctl command copied") }
                        .buttonStyle(.bordered)
                }
                .padding(10)
                .background(Theme.bgElevated, in: RoundedRectangle(cornerRadius: 8))
            }
            .padding(16)
            .precisionCard(cornerRadius: 12)
        }
    }

    private var apiServerSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Local OpenAI-Compatible API & Runtimes")
                .font(.headline)

            VStack(alignment: .leading, spacing: 8) {
                diagRow("Active Endpoint", state.activeEndpoint)
                diagRow("Ollama Binary", state.runtimes.ollamaPath ?? "Not found (brew install ollama)")
                diagRow("Apple MLX Server", state.runtimes.mlxPythonPath ?? "Not found (pipx install mlx-lm)")
                diagRow("llama-server", state.runtimes.llamaServerPath ?? "Not found (brew install llama.cpp)")
                diagRow("Hugging Face CLI", state.runtimes.hfCLIPath ?? "Not found (pipx install huggingface_hub)")
                diagRow("Status", state.launchStatusText)

                if state.runtimes.mlxPythonPath == nil {
                    HStack {
                        Text("Install Apple MLX runtime for native GPU acceleration:")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button("Copy pipx install mlx-lm") {
                            state.copyToClipboard("pipx install mlx-lm", label: "MLX install command copied")
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                    .padding(.top, 4)
                }
            }
            .padding(16)
            .precisionCard(cornerRadius: 12)

            if state.consoleLogs.isEmpty {
                Text("No runtime commands executed in this session yet.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .precisionCard(cornerRadius: 10)
            } else {
                Text("Recent Runtime Output")
                    .font(.subheadline.bold())
                ScrollView {
                    Text(state.consoleLogs.joined(separator: "\n"))
                        .font(.system(.caption, design: .monospaced))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.enabled)
                }
                .frame(height: 180)
                .padding(12)
                .precisionCard(cornerRadius: 10)
            }
        }
    }

    private func diagRow(_ key: String, _ value: String) -> some View {
        HStack {
            Text(key).foregroundStyle(.secondary)
            Spacer()
            Text(value).font(.callout.monospacedDigit())
        }
    }

    private func pressureBadge(_ level: MemoryPressureLevel) -> some View {
        let color: Color = level == .low ? Theme.emerald : (level == .warning ? Theme.amber : Theme.coral)
        return HStack(spacing: 6) {
            Circle().fill(color).frame(width: 7, height: 7)
            Text("Memory Pressure: \(level.rawValue)")
                .font(.caption.bold())
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(color.opacity(0.15), in: RoundedRectangle(cornerRadius: 6))
        .foregroundStyle(color)
    }

    private func verdictBadge(_ verdict: FitVerdict, maxCtx: Int) -> some View {
        let color = actionColor(for: verdict)
        let label = verdict == .tightFit ? "Tight Fit (\(maxCtx / 1024)K Ctx)" : verdict.rawValue
        return pill(label, color: color)
    }

    private func actionColor(for verdict: FitVerdict) -> Color {
        switch verdict {
        case .fitsComfortably: return Theme.emerald
        case .tightFit: return Theme.amber
        case .exceedsSafeRAM: return Theme.coral
        }
    }

    private func pill(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.caption2.bold())
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(color.opacity(0.15), in: RoundedRectangle(cornerRadius: 5))
            .foregroundStyle(color)
    }

    private func legendDot(color: Color, text: String) -> some View {
        HStack(spacing: 6) {
            Circle().fill(color).frame(width: 8, height: 8)
            Text(text).foregroundStyle(.secondary)
        }
    }
}
