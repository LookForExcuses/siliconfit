import Foundation
import SiliconFitCore

@main
struct SiliconFitCLI {
    static func main() async {
        let args = Array(CommandLine.arguments.dropFirst())
        let command = args.first ?? "recommend"

        let inspector = LiveHardwareInspector()
        let calculator = MemoryFitCalculator()
        let catalogService = ModelCatalogService(calculator: calculator)
        let runtimeManager = RuntimeManager()

        let hardware = inspector.inspect()

        switch command {
        case "check":
            if args.contains("--json") {
                printJSON(hardware)
            } else {
                printHardware(hardware, runtimes: runtimeManager.detectRuntimes())
            }

        case "recommend":
            do {
                let models = try catalogService.loadBundledCatalog()
                let uncensoredOnly = args.contains("--uncensored")
                let category = parseCategory(from: args)
                let assessments = catalogService.recommend(
                    models: models,
                    for: hardware,
                    category: category,
                    uncensoredOnly: uncensoredOnly
                )

                if args.contains("--json") {
                    let summary = assessments.map {
                        [
                            "id": $0.model.id,
                            "name": $0.model.name,
                            "verdict": $0.verdict.rawValue,
                            "requiredGB": String(format: "%.2f", $0.totalRequiredGB),
                            "recommendedMaxContext": "\($0.recommendedMaxContext)",
                            "estimatedTokPerSec": String(format: "%.1f", $0.estimatedTokPerSec),
                            "fitScore": "\($0.fitScore)",
                            "uncensored": "\($0.model.isUncensored)"
                        ]
                    }
                    printJSON(summary)
                } else {
                    printHardware(hardware, runtimes: runtimeManager.detectRuntimes())
                    print("\nRecommended Models (Anti-Freeze Verified):")
                    print(String(repeating: "-", count: 78))
                    for item in assessments {
                        let tag = item.model.isUncensored ? " [Uncensored]" : ""
                        let req = String(format: "%.1f GB", item.totalRequiredGB)
                        let tps = String(format: "~%.0f tok/s", item.estimatedTokPerSec)
                        print("[\(item.fitScore)/100] \(item.model.name) (\(item.model.format.rawValue))\(tag)")
                        print("   Verdict: \(item.verdict.rawValue) | Needs: \(req) | Max Safe Ctx: \(item.recommendedMaxContext) | \(tps)")
                        if let warning = item.warnings.first {
                            print("   Note: \(warning)")
                        }
                    }
                }
            } catch {
                fputs("Error loading catalog: \(error.localizedDescription)\n", stderr)
                Foundation.exit(1)
            }

        case "plan":
            guard args.count >= 2 else {
                fputs("Usage: siliconfit plan <model-id> [--ctx 8192] [--kv fp16|q8|q4]\n", stderr)
                Foundation.exit(1)
            }
            let modelId = args[1]
            do {
                let models = try catalogService.loadBundledCatalog()
                guard let model = models.first(where: { $0.id == modelId }) else {
                    fputs("Unknown model id: \(modelId)\n", stderr)
                    Foundation.exit(1)
                }
                let ctx = parseIntFlag("--ctx", from: args) ?? model.defaultContext
                let kv = parseKV(from: args) ?? .q8
                let opts = LaunchOptions(contextLength: ctx, kvQuantization: kv, preferMLX: true, autoStopOnYellowPressure: true)
                let assessment = calculator.assess(model: model, on: hardware, options: opts)
                let plan = runtimeManager.buildSafeLaunchPlan(assessment: assessment, runtimes: runtimeManager.detectRuntimes())

                print("Model: \(model.name) (\(model.format.rawValue))")
                print("Verdict: \(assessment.verdict.rawValue)")
                print(String(format: "Memory Breakdown: Weights %.2f GB + KV %.2f GB + Runtime %.2f GB = %.2f GB (Safe budget: %.2f GB)",
                             assessment.weightsGB, assessment.kvCacheGB, assessment.runtimeOverheadGB, assessment.totalRequiredGB, hardware.safeFreeBudgetGB))
                print("Recommended Safe Context: \(assessment.recommendedMaxContext)")
                print("Engine: \(plan.engine.rawValue)")
                print("Safe Command:\n  \(plan.shellCommand)")
            } catch {
                fputs("Error: \(error.localizedDescription)\n", stderr)
                Foundation.exit(1)
            }

        case "search":
            let queryParts = args.dropFirst().filter { !$0.hasPrefix("--") }
            let query = queryParts.joined(separator: " ")
            let uncensoredOnly = args.contains("--uncensored")
            do {
                let found = try await HuggingFaceSearchService().searchModels(query: query, limit: 20)
                let ranked = catalogService.recommend(
                    models: found,
                    for: hardware,
                    uncensoredOnly: uncensoredOnly
                )
                if args.contains("--json") {
                    let summary = ranked.map {
                        [
                            "id": $0.model.id,
                            "name": $0.model.name,
                            "repo": $0.model.mlxRepo ?? $0.model.ggufRepo ?? $0.model.id,
                            "format": $0.model.format.rawValue,
                            "verdict": $0.verdict.rawValue,
                            "requiredGB": String(format: "%.2f", $0.totalRequiredGB),
                            "recommendedMaxContext": "\($0.recommendedMaxContext)",
                            "fitScore": "\($0.fitScore)"
                        ]
                    }
                    printJSON(summary)
                } else {
                    printHardware(hardware, runtimes: runtimeManager.detectRuntimes())
                    print("\nHugging Face Live Results for '\(query.isEmpty ? "mlx-community" : query)':")
                    print(String(repeating: "-", count: 78))
                    if ranked.isEmpty {
                        print("No compatible MLX or GGUF models matched your query.")
                    }
                    for item in ranked.prefix(10) {
                        let repo = item.model.mlxRepo ?? item.model.ggufRepo ?? item.model.id
                        let tag = item.model.isUncensored ? " [Uncensored]" : ""
                        let req = String(format: "%.1f GB", item.totalRequiredGB)
                        print("[\(item.fitScore)/100] \(repo) (\(item.model.format.rawValue), \(item.model.quantization))\(tag)")
                        print("   Verdict: \(item.verdict.rawValue) | Needs: \(req) | Safe Ctx: \(item.recommendedMaxContext)")
                    }
                }
            } catch {
                fputs("Search error: \(error.localizedDescription)\n", stderr)
                Foundation.exit(1)
            }

        default:
            print("""
            SiliconFit CLI: Apple Silicon Anti-Freeze LLM Hardware Planner

            Commands:
              siliconfit check [--json]                    Inspect Apple Silicon RAM, swap & Metal wired limit
              siliconfit recommend [--uncensored] [--category Coding|Vision|...] [--json]
              siliconfit search <query> [--uncensored] [--json]
              siliconfit plan <model-id> [--ctx 8192] [--kv q8|q4|fp16]
            """)
        }
    }

    private static func printHardware(_ hw: HardwareProfile, runtimes: InstalledRuntimes) {
        print("Chip: \(hw.chipName) (\(hw.generation.rawValue) \(hw.tier.rawValue)) | Bandwidth: \(Int(hw.memoryBandwidthGBs)) GB/s")
        print(String(format: "Unified Memory: %.1f GB total | OS & Apps: %.1f GB | Safe Free Budget: %.1f GB",
                     hw.totalRAMGB, hw.osAndAppsUsedGB, hw.safeFreeBudgetGB))
        print(String(format: "Metal Limit: %.1f GB (wired_limit_mb=%d) | Swap Used: %.0f MB | Pressure: %@",
                     hw.effectiveMetalLimitGB, hw.metalWiredLimitOverrideMB, hw.swapUsedMB, hw.memoryPressure.rawValue))
        print("Runtimes: Ollama=\(runtimes.ollamaPath ?? "missing"), MLX=\(runtimes.mlxPythonPath ?? "missing"), llama-server=\(runtimes.llamaServerPath ?? "missing")")
        if hw.metalWiredLimitOverrideMB == 0 && hw.totalRAMGB >= 16 {
            print("Tip: Default Metal limit is ~70% RAM. Safe override: sudo sysctl iogpu.wired_limit_mb=\(hw.recommendedWiredLimitOverrideMB)")
        }
    }

    private static func parseCategory(from args: [String]) -> ModelCategory? {
        guard let idx = args.firstIndex(of: "--category"), idx + 1 < args.count else { return nil }
        let raw = args[idx + 1].lowercased()
        return ModelCategory.allCases.first { $0.rawValue.lowercased() == raw }
    }

    private static func parseIntFlag(_ flag: String, from args: [String]) -> Int? {
        guard let idx = args.firstIndex(of: flag), idx + 1 < args.count else { return nil }
        return Int(args[idx + 1])
    }

    private static func parseKV(from args: [String]) -> KVQuantization? {
        guard let idx = args.firstIndex(of: "--kv"), idx + 1 < args.count else { return nil }
        return KVQuantization(rawValue: args[idx + 1].uppercased())
    }

    private static func printJSON<T: Encodable>(_ value: T) {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? encoder.encode(value), let str = String(data: data, encoding: .utf8) {
            print(str)
        }
    }
}
