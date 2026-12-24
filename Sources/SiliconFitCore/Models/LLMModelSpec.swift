import Foundation

public enum ModelCategory: String, Codable, Sendable, CaseIterable, Identifiable {
    case coding = "Coding"
    case chat = "Fast Chat"
    case uncensored = "Uncensored"
    case vision = "Vision"
    case reasoning = "Reasoning"

    public var id: String { rawValue }
}

public enum ModelRuntimeFormat: String, Codable, Sendable {
    case mlx = "MLX"
    case gguf = "GGUF"
}

public enum KVQuantization: String, Codable, Sendable, CaseIterable, Identifiable {
    case fp16 = "FP16"
    case q8 = "Q8"
    case q4 = "Q4"

    public var id: String { rawValue }

    public var bytesPerElement: Double {
        switch self {
        case .fp16: return 2.0
        case .q8: return 1.0
        case .q4: return 0.5
        }
    }

    public var llamaCppFlagValue: String {
        switch self {
        case .fp16: return "f16"
        case .q8: return "q8_0"
        case .q4: return "q4_0"
        }
    }
}

public struct LLMModelSpec: Codable, Sendable, Identifiable, Equatable {
    public let id: String
    public let name: String
    public let family: String
    public let parametersB: Double
    public let quantization: String
    public let format: ModelRuntimeFormat
    public let weightSizeGB: Double
    public let numLayers: Int
    public let numKVHeads: Int
    public let headDim: Int
    public let defaultContext: Int
    public let maxContext: Int
    public let categories: [ModelCategory]
    public let isUncensored: Bool
    public let mlxRepo: String?
    public let ollamaTag: String?
    public let ggufRepo: String?
    public let qualityScore: Int
    public let summary: String

    public init(
        id: String,
        name: String,
        family: String,
        parametersB: Double,
        quantization: String,
        format: ModelRuntimeFormat,
        weightSizeGB: Double,
        numLayers: Int,
        numKVHeads: Int,
        headDim: Int,
        defaultContext: Int,
        maxContext: Int,
        categories: [ModelCategory],
        isUncensored: Bool,
        mlxRepo: String?,
        ollamaTag: String?,
        ggufRepo: String?,
        qualityScore: Int,
        summary: String
    ) {
        self.id = id
        self.name = name
        self.family = family
        self.parametersB = parametersB
        self.quantization = quantization
        self.format = format
        self.weightSizeGB = weightSizeGB
        self.numLayers = numLayers
        self.numKVHeads = numKVHeads
        self.headDim = headDim
        self.defaultContext = defaultContext
        self.maxContext = maxContext
        self.categories = categories
        self.isUncensored = isUncensored
        self.mlxRepo = mlxRepo
        self.ollamaTag = ollamaTag
        self.ggufRepo = ggufRepo
        self.qualityScore = qualityScore
        self.summary = summary
    }
}
