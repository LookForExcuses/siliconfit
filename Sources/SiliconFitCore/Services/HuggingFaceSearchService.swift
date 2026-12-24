import Foundation

public struct HuggingFaceRawModel: Decodable, Sendable {
    public struct SafetensorsInfo: Decodable, Sendable {
        public let total: Int64?
    }

    public let id: String
    public let downloads: Int?
    public let likes: Int?
    public let tags: [String]?
    public let pipeline_tag: String?
    public let safetensors: SafetensorsInfo?
}

public enum HuggingFaceModelMapper {
    private static let relevantPipelines: Set<String> = [
        "text-generation",
        "image-text-to-text",
        "conversational"
    ]

    private static let excludedTokens = [
        "diffusion", "flux", "sdxl", "whisper", "tts", "bark",
        "embedding", "reranker", "bge-", "clip-", "yolo"
    ]

    public static func map(_ raw: HuggingFaceRawModel) -> LLMModelSpec? {
        let lowerId = raw.id.lowercased()
        let lowerTags = Set((raw.tags ?? []).map { $0.lowercased() })

        if excludedTokens.contains(where: { lowerId.contains($0) }) {
            return nil
        }

        let isMLX = lowerTags.contains("mlx") || lowerId.contains("mlx-community/") || lowerId.contains("-mlx")
        let isGGUF = lowerTags.contains("gguf") || lowerId.contains("gguf")

        if let pipeline = raw.pipeline_tag?.lowercased(),
           !relevantPipelines.contains(pipeline),
           !isMLX, !isGGUF {
            return nil
        }

        guard isMLX || isGGUF || lowerTags.contains("text-generation") || lowerTags.contains("transformers") else {
            return nil
        }

        let paramsB = inferParametersB(id: raw.id, safetensorsTotal: raw.safetensors?.total)
        guard paramsB > 0 else { return nil }

        let format: ModelRuntimeFormat = isMLX ? .mlx : .gguf
        let quant = inferQuantization(id: lowerId, format: format)
        let weightGB = estimateWeightSizeGB(
            parametersB: paramsB,
            quantization: quant,
            safetensorsTotal: raw.safetensors?.total
        )

        let geometry = inferAttentionGeometry(parametersB: paramsB)
        let isUncensored = lowerId.contains("uncensored")
            || lowerId.contains("abliterated")
            || lowerId.contains("dolphin")
            || lowerId.contains("orthogonalized")
            || lowerTags.contains("uncensored")
            || lowerTags.contains("abliterated")

        var categories = inferCategories(id: lowerId, pipeline: raw.pipeline_tag, isUncensored: isUncensored)
        if categories.isEmpty {
            categories = [.chat]
        }

        let parts = raw.id.split(separator: "/")
        let shortName = parts.last.map(String.init) ?? raw.id
        let family = parts.first.map(String.init) ?? "HuggingFace"
        let maxCtx = inferMaxContext(id: lowerId, parametersB: paramsB)
        let defaultCtx = min(8192, maxCtx)
        let downloadsText = formatCount(raw.downloads ?? 0)
        let likesText = formatCount(raw.likes ?? 0)

        let score = min(98, max(52, 62 + Int(log10(Double(max(10, raw.downloads ?? 10))) * 5.0)))

        return LLMModelSpec(
            id: "hf-" + raw.id.replacingOccurrences(of: "/", with: "--"),
            name: shortName,
            family: family,
            parametersB: paramsB,
            quantization: quant.label,
            format: format,
            weightSizeGB: weightGB,
            numLayers: geometry.layers,
            numKVHeads: geometry.kvHeads,
            headDim: geometry.headDim,
            defaultContext: defaultCtx,
            maxContext: maxCtx,
            categories: categories,
            isUncensored: isUncensored,
            mlxRepo: format == .mlx ? raw.id : nil,
            ollamaTag: format == .gguf ? "hf.co/\(raw.id)" : nil,
            ggufRepo: format == .gguf ? raw.id : nil,
            qualityScore: score,
            summary: "\(raw.id) | \(downloadsText) downloads | \(likesText) likes"
        )
    }

    public static func inferParametersB(id: String, safetensorsTotal: Int64?) -> Double {
        let lower = id.lowercased()

        // Match MoE patterns like 8x7b or 8x22b first.
        if let moeMatch = firstMatch(pattern: #"(\d+)\s*x\s*(\d+(?:\.\d+)?)\s*b\b"#, in: lower),
           moeMatch.count == 3,
           let experts = Double(moeMatch[1]),
           let size = Double(moeMatch[2]) {
            return (experts * size * 0.85 * 10).rounded() / 10
        }

        // Match standard parameter tags such as 7b, 8b, 14b, 32b, 70b, 1.5b, 0.5b.
        if let paramMatch = firstMatch(pattern: #"(?:^|[-_/])(\d+(?:\.\d+)?)\s*b(?:[-_/]|$)"#, in: lower),
           paramMatch.count >= 2,
           let parsed = Double(paramMatch[1]),
           parsed > 0.2, parsed <= 700 {
            return parsed
        }

        if let total = safetensorsTotal, total > 100_000_000 {
            // Safetensors total may report packed byte count or parameter count.
            // Most HF repos with > 2B entries encode parameter counts directly.
            let billions = Double(total) / 1_000_000_000.0
            if billions >= 0.4 && billions <= 405 {
                return (billions * 10).rounded() / 10
            }
        }

        return 0
    }

    private struct QuantInfo {
        let label: String
        let bytesPerParam: Double
    }

    private static func inferQuantization(id: String, format: ModelRuntimeFormat) -> QuantInfo {
        if id.contains("8bit") || id.contains("q8") || id.contains("fp8") {
            return QuantInfo(label: "8-bit", bytesPerParam: 1.05)
        }
        if id.contains("6bit") || id.contains("q6") {
            return QuantInfo(label: "6-bit", bytesPerParam: 0.82)
        }
        if id.contains("5bit") || id.contains("q5") {
            return QuantInfo(label: "5-bit", bytesPerParam: 0.70)
        }
        if id.contains("3bit") || id.contains("q3") {
            return QuantInfo(label: "3-bit", bytesPerParam: 0.44)
        }
        if id.contains("2bit") || id.contains("q2") {
            return QuantInfo(label: "2-bit", bytesPerParam: 0.34)
        }
        if id.contains("fp16") || id.contains("bf16") {
            return QuantInfo(label: "FP16", bytesPerParam: 2.05)
        }
        if id.contains("4bit") || id.contains("q4") || format == .mlx || format == .gguf {
            return QuantInfo(label: "4-bit", bytesPerParam: 0.58)
        }
        return QuantInfo(label: "4-bit", bytesPerParam: 0.58)
    }

    private static func estimateWeightSizeGB(
        parametersB: Double,
        quantization: QuantInfo,
        safetensorsTotal: Int64?
    ) -> Double {
        let estimated = parametersB * quantization.bytesPerParam + 0.35
        if let total = safetensorsTotal, total > 500_000_000 {
            let safetensorsGB = Double(total) / 1_073_741_824.0
            if safetensorsGB > 0.5 && safetensorsGB < parametersB * 2.5 {
                return (safetensorsGB * 10).rounded() / 10
            }
        }
        return (estimated * 10).rounded() / 10
    }

    private static func inferAttentionGeometry(parametersB: Double) -> (layers: Int, kvHeads: Int, headDim: Int) {
        switch parametersB {
        case ..<4.5:
            return (28, 4, 128)
        case ..<10.0:
            return (32, 8, 128)
        case ..<20.0:
            return (48, 8, 128)
        case ..<40.0:
            return (64, 8, 128)
        default:
            return (80, 8, 128)
        }
    }

    private static func inferMaxContext(id: String, parametersB: Double) -> Int {
        if id.contains("qwen2.5") || id.contains("qwen3") || id.contains("128k") {
            return 131_072
        }
        if parametersB >= 65 {
            return 65_536
        }
        return 32_768
    }

    private static func inferCategories(id: String, pipeline: String?, isUncensored: Bool) -> [ModelCategory] {
        var result: [ModelCategory] = []
        if isUncensored {
            result.append(.uncensored)
        }
        if id.contains("coder") || id.contains("code") || id.contains("devstral") {
            result.append(.coding)
        }
        if id.contains("r1") || id.contains("reasoning") || id.contains("qwq") || id.contains("think") {
            result.append(.reasoning)
        }
        if pipeline == "image-text-to-text" || id.contains("vl") || id.contains("vision") {
            result.append(.vision)
        }
        if result.isEmpty || (!id.contains("coder") && result.count == 1 && !isUncensored) {
            result.append(.chat)
        }
        return result
    }

    private static func firstMatch(pattern: String, in text: String) -> [String]? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: []) else { return nil }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        guard let match = regex.firstMatch(in: text, options: [], range: range) else { return nil }
        return (0..<match.numberOfRanges).compactMap { idx in
            let r = match.range(at: idx)
            guard r.location != NSNotFound, let swiftRange = Range(r, in: text) else { return nil }
            return String(text[swiftRange])
        }
    }

    private static func formatCount(_ count: Int) -> String {
        if count >= 1_000_000 {
            return String(format: "%.1fM", Double(count) / 1_000_000.0)
        }
        if count >= 1_000 {
            return String(format: "%.1fK", Double(count) / 1_000.0)
        }
        return "\(count)"
    }
}

public struct HuggingFaceSearchService: Sendable {
    public init() {}

    public func searchModels(query: String, limit: Int = 20) async throws -> [LLMModelSpec] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let effectiveQuery = trimmed.isEmpty ? "mlx-community" : trimmed

        var components = URLComponents(string: "https://huggingface.co/api/models")!
        components.queryItems = [
            URLQueryItem(name: "search", value: effectiveQuery),
            URLQueryItem(name: "sort", value: "downloads"),
            URLQueryItem(name: "direction", value: "-1"),
            URLQueryItem(name: "limit", value: "\(max(10, min(limit, 40)))")
        ]

        guard let url = components.url else {
            throw URLError(.badURL)
        }

        var request = URLRequest(url: url)
        request.timeoutInterval = 15
        request.setValue("SiliconFit/0.2.0 (macOS Apple Silicon)", forHTTPHeaderField: "User-Agent")

        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw NSError(
                domain: "HuggingFaceSearchService",
                code: http.statusCode,
                userInfo: [NSLocalizedDescriptionKey: "Hugging Face API returned HTTP \(http.statusCode)"]
            )
        }

        let rawModels = try JSONDecoder().decode([HuggingFaceRawModel].self, from: data)
        var seen = Set<String>()
        var mapped: [LLMModelSpec] = []
        for raw in rawModels {
            if let spec = HuggingFaceModelMapper.map(raw), !seen.contains(spec.id) {
                seen.insert(spec.id)
                mapped.append(spec)
            }
        }
        return mapped
    }
}
