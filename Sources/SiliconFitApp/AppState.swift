import AppKit
import Foundation
import Observation
import SiliconFitCore
import SwiftUI

public enum SidebarSection: String, CaseIterable, Identifiable {
    case catalog = "Model Catalog"
    case hardware = "Hardware Guard"
    case installed = "Installed"
    case apiServer = "Local API Server"

    public var id: String { rawValue }

    public var systemImage: String {
        switch self {
        case .catalog: return "square.stack.3d.up.fill"
        case .hardware: return "cpu.fill"
        case .installed: return "arrow.down.circle.fill"
        case .apiServer: return "network"
        }
    }
}

@MainActor
@Observable
public final class AppState {
    public var hardware: HardwareProfile
    public var runtimes: InstalledRuntimes
    public var installedOllamaTags: Set<String> = []
    public var catalog: [LLMModelSpec] = []

    public var selectedSection: SidebarSection = .catalog
    public var selectedCategory: ModelCategory? = nil
    public var searchQuery: String = ""
    public var selectedModel: LLMModelSpec? = nil
    public var hoveredModelId: String? = nil
    public var catalogTransitionKey: Int = 0

    public var hfModels: [LLMModelSpec] = []
    public var isSearchingHF: Bool = false
    public var hfSearchError: String? = nil
    public var hfLastQuery: String = ""
    public var hasRunHFSearch: Bool = false

    public var launchOptions = LaunchOptions(
        contextLength: 8192,
        kvQuantization: .q8,
        preferMLX: true,
        autoStopOnYellowPressure: true
    )

    public var activeModel: LLMModelSpec? = nil
    public var activeEndpoint: String = "http://127.0.0.1:11434/v1"
    public var isLaunching: Bool = false
    public var isRefreshing: Bool = false
    public var catalogError: String? = nil
    public var launchStatusText: String = "Idle"
    public var downloadProgress: Double? = nil
    public var downloadStage: String? = nil
    public var consoleLogs: [String] = []
    public var watchdogAlert: String? = nil
    public var copiedNotice: String? = nil

    public var chatPrompt: String = "Summarize how Apple Silicon unified memory avoids PCIe bottlenecks."
    public var chatResponse: String = ""
    public var chatError: String? = nil
    public var isSendingChat: Bool = false

    private let inspector: any HardwareInspecting
    private let calculator = MemoryFitCalculator()
    private let catalogService = ModelCatalogService()
    private let hfService = HuggingFaceSearchService()
    private let runtimeManager = RuntimeManager()
    private let ollamaClient = OllamaDaemonClient()
    private let chatClient = LocalChatClient()

    private var activeProcess: Process?
    private var launchTask: Task<Void, Never>?
    private var searchTask: Task<Void, Never>?
    private var monitorTimer: Timer?

    public init(inspector: any HardwareInspecting = LiveHardwareInspector()) {
        self.inspector = inspector
        self.hardware = inspector.inspect()
        self.runtimes = runtimeManager.detectRuntimes()
        loadInitialData()
        startMonitoring()
    }

    public func loadInitialData() {
        do {
            catalog = try catalogService.loadBundledCatalog()
            catalogError = nil
        } catch {
            catalogError = "Unable to load model catalog: \(error.localizedDescription)"
            consoleLogs.append("Failed to load catalog: \(error.localizedDescription)")
        }
        refreshInstalled()
    }

    public func refreshHardware() {
        isRefreshing = true
        let updated = inspector.inspect()
        withAnimation(MotionSpec.smooth) {
            hardware = updated
        }
        if launchOptions.autoStopOnYellowPressure,
           (activeProcess != nil || isLaunching),
           hardware.memoryPressure == .critical {
            stopActiveModel(reason: "Stopped by Anti-Freeze Guard due to critical memory pressure.")
        }
        isRefreshing = false
    }

    public func refreshInstalled() {
        runtimes = runtimeManager.detectRuntimes()
        installedOllamaTags = runtimeManager.listInstalledOllamaTags(ollamaPath: runtimes.ollamaPath)
    }

    public func selectSection(_ section: SidebarSection) {
        withAnimation(MotionSpec.snappy) {
            selectedModel = nil
            selectedSection = section
            catalogTransitionKey += 1
        }
    }

    public func selectCategory(_ category: ModelCategory?) {
        withAnimation(MotionSpec.snappy) {
            selectedCategory = category
            selectedModel = nil
            selectedSection = .catalog
            catalogTransitionKey += 1
        }
    }

    public func clearFilters() {
        withAnimation(MotionSpec.snappy) {
            searchQuery = ""
            selectedCategory = nil
            selectedSection = .catalog
            hfModels = []
            hfSearchError = nil
            hasRunHFSearch = false
            catalogTransitionKey += 1
        }
    }

    public func searchHuggingFace(queryOverride: String? = nil) {
        searchTask?.cancel()
        let rawQuery = (queryOverride ?? searchQuery).trimmingCharacters(in: .whitespacesAndNewlines)
        let effectiveQuery: String
        if !rawQuery.isEmpty {
            effectiveQuery = rawQuery
        } else if let category = selectedCategory {
            effectiveQuery = category == .uncensored ? "abliterated mlx" : "\(category.rawValue.lowercased()) mlx"
        } else {
            effectiveQuery = "mlx-community"
        }

        withAnimation(MotionSpec.snappy) {
            isSearchingHF = true
            hfSearchError = nil
            hfLastQuery = effectiveQuery
            hasRunHFSearch = true
        }

        searchTask = Task {
            do {
                let results = try await hfService.searchModels(query: effectiveQuery, limit: 24)
                guard !Task.isCancelled else { return }
                withAnimation(MotionSpec.snappy) {
                    self.hfModels = results
                    self.isSearchingHF = false
                    self.catalogTransitionKey += 1
                }
            } catch {
                guard !Task.isCancelled else { return }
                withAnimation(MotionSpec.snappy) {
                    self.hfModels = []
                    self.hfSearchError = "Hugging Face search failed: \(error.localizedDescription)"
                    self.isSearchingHF = false
                }
            }
        }
    }

    public var assessments: [ModelFitAssessment] {
        filterAndRank(models: catalog)
    }

    public var huggingFaceAssessments: [ModelFitAssessment] {
        catalogService.recommend(
            models: hfModels,
            for: hardware,
            category: selectedCategory,
            uncensoredOnly: false,
            options: nil
        )
    }

    private func filterAndRank(models: [LLMModelSpec]) -> [ModelFitAssessment] {
        let base = catalogService.recommend(
            models: models,
            for: hardware,
            category: selectedCategory,
            uncensoredOnly: false,
            options: nil
        )

        return base.filter { assessment in
            if selectedSection == .installed && !isInstalled(assessment.model) {
                return false
            }
            let q = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if !q.isEmpty {
                return assessment.model.name.lowercased().contains(q)
                    || assessment.model.family.lowercased().contains(q)
                    || assessment.model.summary.lowercased().contains(q)
                    || (q.contains("uncensored") && assessment.model.isUncensored)
            }
            return true
        }
    }

    public func assessment(for model: LLMModelSpec, usingCustomOptions: Bool = false) -> ModelFitAssessment {
        let opts = usingCustomOptions ? launchOptions : nil
        return calculator.assess(model: model, on: hardware, options: opts)
    }

    public func launchPlan(for model: LLMModelSpec) -> SafeLaunchPlan {
        let item = assessment(for: model, usingCustomOptions: true)
        return runtimeManager.buildSafeLaunchPlan(assessment: item, runtimes: runtimes)
    }

    public func isInstalled(_ model: LLMModelSpec) -> Bool {
        runtimeManager.isModelInstalled(model, ollamaTags: installedOllamaTags)
    }

    public func openConfigurator(for model: LLMModelSpec) {
        let initial = calculator.assess(model: model, on: hardware, options: nil)
        withAnimation(MotionSpec.snappy) {
            launchOptions.contextLength = min(model.defaultContext, initial.recommendedMaxContext)
            selectedModel = model
            chatResponse = ""
            chatError = nil
            downloadProgress = nil
            downloadStage = nil
        }
    }

    public func closeConfigurator() {
        withAnimation(MotionSpec.snappy) {
            selectedModel = nil
        }
    }

    public func launchModel(_ model: LLMModelSpec) {
        stopActiveModel(reason: nil)
        let plan = launchPlan(for: model)

        withAnimation(MotionSpec.snappy) {
            activeModel = model
            activeEndpoint = plan.apiBaseURL
            isLaunching = true
            watchdogAlert = nil
            downloadProgress = nil
            downloadStage = "Preparing \(plan.engine.rawValue)..."
            launchStatusText = "Starting \(model.name) via \(plan.engine.rawValue)..."
        }
        consoleLogs.append("$ \(plan.shellCommand)")

        switch plan.engine {
        case .ollama:
            guard let ollamaPath = runtimes.ollamaPath else {
                isLaunching = false
                downloadStage = "Ollama binary not found. Install via brew install ollama."
                launchStatusText = "Ollama missing. Command copied."
                copyToClipboard("brew install ollama && \(plan.shellCommand)", label: "Install & launch command copied")
                return
            }
            launchOllamaFlow(model: model, plan: plan, ollamaPath: ollamaPath)

        case .mlx:
            guard let mlxPath = runtimes.mlxPythonPath else {
                isLaunching = false
                downloadStage = "Apple MLX server not installed yet. Install with pipx install mlx-lm."
                launchStatusText = "mlx_lm.server not found. Install command copied."
                copyToClipboard("pipx install mlx-lm && \(plan.shellCommand)", label: "MLX install command copied")
                return
            }
            runProcess(
                executable: mlxPath,
                arguments: ["--model", plan.modelIdentifier, "--port", "11434", "--max-tokens", "2048"],
                environment: plan.environment,
                onOutput: { [weak self] line in
                    guard let self else { return }
                    Task { @MainActor in
                        if let pct = RuntimeManager.extractProgressPercent(from: line) {
                            self.downloadProgress = pct
                            self.downloadStage = "Downloading MLX weights: \(Int(pct * 100))%"
                        }
                        if line.localizedCaseInsensitiveContains("starting httpd") || line.localizedCaseInsensitiveContains("listening") {
                            self.isLaunching = false
                            self.downloadProgress = 1.0
                            self.downloadStage = "Apple MLX server ready on \(plan.apiBaseURL)"
                            self.launchStatusText = "Ready on \(plan.apiBaseURL)"
                            self.refreshInstalled()
                        }
                    }
                },
                onComplete: { [weak self] success in
                    guard let self else { return }
                    Task { @MainActor in
                        self.isLaunching = false
                        self.refreshInstalled()
                        self.launchStatusText = success ? "MLX session finished" : "MLX server exited (check Local API Server logs)."
                    }
                }
            )

        case .llamaCpp:
            guard let llamaPath = runtimes.llamaServerPath else {
                isLaunching = false
                downloadStage = "llama-server not installed yet. Install with brew install llama.cpp."
                launchStatusText = "llama-server not found. Install command copied."
                copyToClipboard("brew install llama.cpp && \(plan.shellCommand)", label: "llama.cpp command copied")
                return
            }
            let kv = launchOptions.kvQuantization.llamaCppFlagValue
            runProcess(
                executable: llamaPath,
                arguments: ["-hf", plan.modelIdentifier, "-c", "\(plan.safeContextLength)", "-ctk", kv, "-ctv", kv, "-ngl", "99", "--port", "11434"],
                environment: plan.environment,
                onOutput: { [weak self] line in
                    guard let self else { return }
                    Task { @MainActor in
                        if let pct = RuntimeManager.extractProgressPercent(from: line) {
                            self.downloadProgress = pct
                            self.downloadStage = "Downloading GGUF: \(Int(pct * 100))%"
                        }
                        if line.localizedCaseInsensitiveContains("listening") {
                            self.isLaunching = false
                            self.downloadProgress = 1.0
                            self.downloadStage = "llama-server ready on \(plan.apiBaseURL)"
                            self.launchStatusText = "Ready on \(plan.apiBaseURL)"
                        }
                    }
                },
                onComplete: { [weak self] success in
                    guard let self else { return }
                    Task { @MainActor in
                        self.isLaunching = false
                        self.launchStatusText = success ? "llama-server finished" : "llama-server exited (check Local API Server logs)."
                    }
                }
            )
        }
    }

    private func launchOllamaFlow(model: LLMModelSpec, plan: SafeLaunchPlan, ollamaPath: String) {
        launchTask = Task {
            let daemonReady = await ollamaClient.isDaemonReachable()
            if !daemonReady {
                self.downloadStage = "Starting Ollama background daemon..."
                self.consoleLogs.append("[SiliconFit] Starting ollama serve with safe context flags...")
                self.startBackgroundProcess(
                    executable: ollamaPath,
                    arguments: ["serve"],
                    environment: plan.environment
                )
                for _ in 0..<12 {
                    try? await Task.sleep(nanoseconds: 500_000_000)
                    if await ollamaClient.isDaemonReachable() { break }
                }
            }

            guard !Task.isCancelled else { return }

            do {
                self.downloadStage = "Pulling \(plan.modelIdentifier)..."
                try await ollamaClient.pullModel(modelTag: plan.modelIdentifier) { progress in
                    Task { @MainActor in
                        self.downloadProgress = progress.fractionCompleted
                        if progress.totalBytes > 0 {
                            let doneGB = Double(progress.completedBytes) / 1_073_741_824.0
                            let totalGB = Double(progress.totalBytes) / 1_073_741_824.0
                            let pct = Int((progress.fractionCompleted ?? 0) * 100)
                            self.downloadStage = String(format: "%@: %.1f / %.1f GB (%d%%)", progress.status, doneGB, totalGB, pct)
                        } else {
                            self.downloadStage = progress.status
                        }
                    }
                }
                guard !Task.isCancelled else { return }
                self.refreshInstalled()
                withAnimation(MotionSpec.snappy) {
                    self.isLaunching = false
                    self.downloadProgress = 1.0
                    self.downloadStage = "Ready on \(plan.apiBaseURL) (num_ctx capped at \(plan.safeContextLength))"
                    self.launchStatusText = "Ready on \(plan.apiBaseURL)"
                }
                self.consoleLogs.append("[SiliconFit] Model \(plan.modelIdentifier) ready on \(plan.apiBaseURL)")
            } catch {
                guard !Task.isCancelled else { return }
                withAnimation(MotionSpec.snappy) {
                    self.isLaunching = false
                    self.downloadProgress = nil
                    self.downloadStage = "Pull failed: \(error.localizedDescription)"
                    self.launchStatusText = "Ollama pull failed (see Local API Server logs)."
                }
                self.consoleLogs.append("[Ollama Error] \(error.localizedDescription)")
            }
        }
    }

    public func stopActiveModel(reason: String?) {
        launchTask?.cancel()
        launchTask = nil
        activeProcess?.terminate()
        activeProcess = nil
        isLaunching = false
        downloadProgress = nil
        if let reason {
            withAnimation(MotionSpec.snappy) {
                watchdogAlert = reason
                downloadStage = reason
                launchStatusText = reason
            }
            consoleLogs.append("[Anti-Freeze Guard] \(reason)")
        } else {
            downloadStage = nil
            launchStatusText = "Stopped"
        }
    }

    public func sendPlaygroundPrompt() {
        guard let model = selectedModel ?? activeModel else { return }
        let plan = launchPlan(for: model)
        let prompt = chatPrompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !prompt.isEmpty else { return }

        withAnimation(MotionSpec.snappy) {
            isSendingChat = true
            chatError = nil
            chatResponse = ""
        }

        Task {
            do {
                let reply = try await chatClient.sendPrompt(
                    engine: plan.engine,
                    baseURL: plan.apiBaseURL,
                    model: plan.modelIdentifier,
                    prompt: prompt,
                    numCtx: plan.safeContextLength
                )
                withAnimation(MotionSpec.snappy) {
                    self.chatResponse = reply
                }
            } catch {
                withAnimation(MotionSpec.snappy) {
                    self.chatError = "Could not reach \(plan.apiBaseURL): \(error.localizedDescription). Launch the model first."
                }
            }
            self.isSendingChat = false
        }
    }

    public func copyToClipboard(_ text: String, label: String = "Copied") {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        withAnimation(MotionSpec.snappy) {
            copiedNotice = label
        }
        Task {
            try? await Task.sleep(nanoseconds: 1_800_000_000)
            if self.copiedNotice == label {
                withAnimation(MotionSpec.snappy) {
                    self.copiedNotice = nil
                }
            }
        }
    }

    private func startMonitoring() {
        monitorTimer = Timer.scheduledTimer(withTimeInterval: 3.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.refreshHardware()
            }
        }
    }

    private func startBackgroundProcess(
        executable: String,
        arguments: [String],
        environment: [String: String]
    ) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        var env = ProcessInfo.processInfo.environment
        for (k, v) in environment { env[k] = v }
        process.environment = env
        process.standardOutput = Pipe()
        process.standardError = Pipe()
        activeProcess = process
        try? process.run()
    }

    private func runProcess(
        executable: String,
        arguments: [String],
        environment: [String: String],
        onOutput: (@Sendable (String) -> Void)? = nil,
        onComplete: @escaping @Sendable (Bool) -> Void
    ) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        var env = ProcessInfo.processInfo.environment
        for (k, v) in environment { env[k] = v }
        process.environment = env

        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe
        activeProcess = process

        pipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            guard !data.isEmpty, let line = String(data: data, encoding: .utf8) else { return }
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return }
            onOutput?(trimmed)
            Task { @MainActor in
                self?.consoleLogs.append(trimmed)
                if (self?.consoleLogs.count ?? 0) > 120 {
                    self?.consoleLogs.removeFirst()
                }
            }
        }

        process.terminationHandler = { proc in
            pipe.fileHandleForReading.readabilityHandler = nil
            onComplete(proc.terminationStatus == 0)
        }

        do {
            try process.run()
        } catch {
            consoleLogs.append("Launch error: \(error.localizedDescription)")
            onComplete(false)
        }
    }
}
