import Foundation

public struct ModelCatalogService: Sendable {
    private let calculator: MemoryFitCalculator

    public init(calculator: MemoryFitCalculator = MemoryFitCalculator()) {
        self.calculator = calculator
    }

    public func loadBundledCatalog() throws -> [LLMModelSpec] {
        guard let url = Bundle.module.url(forResource: "catalog", withExtension: "json") else {
            throw NSError(
                domain: "SiliconFitCore",
                code: 404,
                userInfo: [NSLocalizedDescriptionKey: "Bundled catalog.json not found"]
            )
        }
        let data = try Data(contentsOf: url)
        return try JSONDecoder().decode([LLMModelSpec].self, from: data)
    }

    public func recommend(
        models: [LLMModelSpec],
        for hardware: HardwareProfile,
        category: ModelCategory? = nil,
        uncensoredOnly: Bool = false,
        options: LaunchOptions? = nil
    ) -> [ModelFitAssessment] {
        let filtered = models.filter { model in
            if uncensoredOnly && !model.isUncensored {
                return false
            }
            if let category, !model.categories.contains(category) {
                return false
            }
            return true
        }

        return filtered
            .map { calculator.assess(model: $0, on: hardware, options: options) }
            .sorted { lhs, rhs in
                if lhs.fitScore != rhs.fitScore {
                    return lhs.fitScore > rhs.fitScore
                }
                return lhs.estimatedTokPerSec > rhs.estimatedTokPerSec
            }
    }
}
