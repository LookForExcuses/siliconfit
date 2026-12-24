import Foundation

public enum FitVerdict: String, Codable, Sendable, Equatable {
    case fitsComfortably = "Fits Comfortably"
    case tightFit = "Tight Fit"
    case exceedsSafeRAM = "Exceeds Safe RAM"
}

public struct LaunchOptions: Codable, Sendable, Equatable {
    public var contextLength: Int
    public var kvQuantization: KVQuantization
    public var preferMLX: Bool
    public var autoStopOnYellowPressure: Bool

    public init(
        contextLength: Int = 8192,
        kvQuantization: KVQuantization = .q8,
        preferMLX: Bool = true,
        autoStopOnYellowPressure: Bool = true
    ) {
        self.contextLength = contextLength
        self.kvQuantization = kvQuantization
        self.preferMLX = preferMLX
        self.autoStopOnYellowPressure = autoStopOnYellowPressure
    }
}

public struct ModelFitAssessment: Sendable, Equatable {
    public let model: LLMModelSpec
    public let hardware: HardwareProfile
    public let options: LaunchOptions
    public let verdict: FitVerdict
    public let weightsGB: Double
    public let kvCacheGB: Double
    public let runtimeOverheadGB: Double
    public let totalRequiredGB: Double
    public let recommendedMaxContext: Int
    public let estimatedTokPerSec: Double
    public let fitScore: Int
    public let warnings: [String]
}

/// Pure, deterministic Apple Silicon memory & KV-cache planner designed to prevent SSD swap freezes.
public struct MemoryFitCalculator: Sendable {
    public static let standardContextSteps = [2048, 4096, 8192, 16384, 32768, 65536]

    public init() {}

    /// Exact KV cache memory in GB: 2 (K+V) * layers * kv_heads * head_dim * bytes_per_elem * ctx / 1024^3.
    public func kvCacheSizeGB(
        for model: LLMModelSpec,
        contextLength: Int,
        kvQuantization: KVQuantization
    ) -> Double {
        let clampedCtx = max(512, min(contextLength, model.maxContext))
        let totalElements = 2.0
            * Double(model.numLayers)
            * Double(model.numKVHeads)
            * Double(model.headDim)
            * Double(clampedCtx)
        let bytes = totalElements * kvQuantization.bytesPerElement
        return bytes / 1_073_741_824.0
    }

    public func runtimeOverheadGB(for format: ModelRuntimeFormat) -> Double {
        switch format {
        case .mlx: return 0.55
        case .gguf: return 0.85
        }
    }

    public func assess(
        model: LLMModelSpec,
        on hardware: HardwareProfile,
        options: LaunchOptions? = nil
    ) -> ModelFitAssessment {
        let resolvedOptions = options ?? LaunchOptions(
            contextLength: model.defaultContext,
            kvQuantization: .q8,
            preferMLX: true,
            autoStopOnYellowPressure: true
        )

        let targetCtx = min(resolvedOptions.contextLength, model.maxContext)
        let kvGB = kvCacheSizeGB(
            for: model,
            contextLength: targetCtx,
            kvQuantization: resolvedOptions.kvQuantization
        )
        let overheadGB = runtimeOverheadGB(for: model.format)
        let totalRequired = model.weightSizeGB + kvGB + overheadGB

        let liveBudget = hardware.safeFreeBudgetGB
        let metalLimit = hardware.effectiveMetalLimitGB
        let cleanBudget = hardware.cleanBootBudgetGB

        let recommendedCtx = maxSafeContext(
            for: model,
            budgetGB: max(liveBudget, cleanBudget * 0.85),
            kvQuantization: resolvedOptions.kvQuantization
        )

        var warnings: [String] = []
        let verdict: FitVerdict

        if totalRequired <= liveBudget * 0.88 && totalRequired <= metalLimit * 0.90 {
            verdict = .fitsComfortably
        } else if totalRequired <= cleanBudget && totalRequired <= metalLimit {
            verdict = .tightFit
            if totalRequired > liveBudget {
                warnings.append("Close heavy apps (browser/Docker) or cap context to \(recommendedCtx) tokens to avoid swap lag.")
            } else {
                warnings.append("Tight fit in current free RAM; keep KV Cache Q8 enabled.")
            }
        } else {
            verdict = .exceedsSafeRAM
            if totalRequired > metalLimit {
                warnings.append("Exceeds macOS Metal wired limit (\(String(format: "%.1f", metalLimit)) GB).")
            } else {
                warnings.append("Needs \(String(format: "%.1f", totalRequired)) GB, safe clean budget is \(String(format: "%.1f", cleanBudget)) GB.")
            }
        }

        if resolvedOptions.kvQuantization == .fp16 && targetCtx >= 16384 {
            warnings.append("FP16 KV cache at \(targetCtx) ctx consumes \(String(format: "%.1f", kvGB)) GB; Q8 halves KV footprint.")
        }

        let estimatedTPS = estimateTokPerSec(
            model: model,
            hardware: hardware,
            verdict: verdict
        )

        let score = computeScore(
            model: model,
            verdict: verdict,
            totalRequired: totalRequired,
            liveBudget: liveBudget,
            preferMLX: resolvedOptions.preferMLX,
            estimatedTPS: estimatedTPS
        )

        return ModelFitAssessment(
            model: model,
            hardware: hardware,
            options: resolvedOptions,
            verdict: verdict,
            weightsGB: model.weightSizeGB,
            kvCacheGB: kvGB,
            runtimeOverheadGB: overheadGB,
            totalRequiredGB: totalRequired,
            recommendedMaxContext: recommendedCtx,
            estimatedTokPerSec: estimatedTPS,
            fitScore: score,
            warnings: warnings
        )
    }

    public func maxSafeContext(
        for model: LLMModelSpec,
        budgetGB: Double,
        kvQuantization: KVQuantization
    ) -> Int {
        let overhead = runtimeOverheadGB(for: model.format)
        let allowedSteps = Self.standardContextSteps.filter { $0 <= model.maxContext }
        var best = allowedSteps.first ?? 2048

        for step in allowedSteps {
            let kv = kvCacheSizeGB(for: model, contextLength: step, kvQuantization: kvQuantization)
            if model.weightSizeGB + kv + overhead <= budgetGB {
                best = step
            }
        }
        return best
    }

    public func estimateTokPerSec(
        model: LLMModelSpec,
        hardware: HardwareProfile,
        verdict: FitVerdict
    ) -> Double {
        let baseEfficiency = model.format == .mlx ? 0.78 : 0.64
        let rawTPS = (hardware.memoryBandwidthGBs / max(0.8, model.weightSizeGB)) * baseEfficiency

        switch verdict {
        case .fitsComfortably:
            return min(rawTPS, 140.0)
        case .tightFit:
            return min(rawTPS * 0.78, 110.0)
        case .exceedsSafeRAM:
            // SSD swap thrashing drops Apple Silicon generation speed sharply
            return max(0.8, min(rawTPS * 0.12, 3.5))
        }
    }

    private func computeScore(
        model: LLMModelSpec,
        verdict: FitVerdict,
        totalRequired: Double,
        liveBudget: Double,
        preferMLX: Bool,
        estimatedTPS: Double
    ) -> Int {
        var score = Double(model.qualityScore) * 0.45

        switch verdict {
        case .fitsComfortably:
            score += 38.0
            let margin = max(0, liveBudget - totalRequired)
            score += min(margin * 1.2, 8.0)
        case .tightFit:
            score += 18.0
        case .exceedsSafeRAM:
            score -= 35.0
        }

        if preferMLX && model.format == .mlx {
            score += 6.0
        }

        score += min(estimatedTPS / 8.0, 8.0)
        return max(0, min(100, Int(score.rounded())))
    }
}
