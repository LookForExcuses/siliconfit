import Foundation
import Testing
@testable import SiliconFitCore

@Suite("SiliconFit Core Tests")
struct SiliconFitCoreTests {
    private func makeMac18GB(freeAndReclaimableGB: Double = 10.5, swapMB: Double = 0) -> HardwareProfile {
        HardwareProfile(
            chipName: "Apple M3 Pro",
            generation: .m3,
            tier: .pro,
            totalRAMGB: 18.0,
            wiredRAMGB: 4.5,
            activeRAMGB: 3.0,
            freeAndReclaimableRAMGB: freeAndReclaimableGB,
            swapUsedMB: swapMB,
            metalRecommendedMaxGB: 12.6,
            metalWiredLimitOverrideMB: 0,
            memoryBandwidthGBs: 150.0,
            performanceCores: 6,
            efficiencyCores: 6,
            memoryPressure: .low
        )
    }

    @Test("Chip parser identifies Apple Silicon generation and tier")
    func testChipParsing() {
        #expect(LiveHardwareInspector.parseChip("Apple M3 Pro") == (.m3, .pro))
        #expect(LiveHardwareInspector.parseChip("Apple M4 Max") == (.m4, .max))
        #expect(LiveHardwareInspector.parseChip("Apple M2 Ultra") == (.m2, .ultra))
        #expect(LiveHardwareInspector.parseChip("Apple M1") == (.m1, .base))
    }

    @Test("KV cache Q8 halves memory compared to FP16")
    func testKVCacheMath() throws {
        let catalog = try ModelCatalogService().loadBundledCatalog()
        let qwen14b = try #require(catalog.first { $0.id == "qwen2.5-coder-14b-mlx" })
        let calc = MemoryFitCalculator()

        let fp16 = calc.kvCacheSizeGB(for: qwen14b, contextLength: 16384, kvQuantization: .fp16)
        let q8 = calc.kvCacheSizeGB(for: qwen14b, contextLength: 16384, kvQuantization: .q8)
        let q4 = calc.kvCacheSizeGB(for: qwen14b, contextLength: 16384, kvQuantization: .q4)

        #expect(abs(fp16 - (q8 * 2.0)) < 0.0001)
        #expect(abs(q8 - (q4 * 2.0)) < 0.0001)
        #expect(q8 > 0.5 && q8 < 2.0)
    }

    @Test("Fit verdicts differentiate comfortable, tight, and oversized models on 18GB Mac")
    func testFitVerdicts() throws {
        let hw = makeMac18GB(freeAndReclaimableGB: 10.5)
        let catalog = try ModelCatalogService().loadBundledCatalog()
        let calc = MemoryFitCalculator()

        let small3b = try #require(catalog.first { $0.id == "llama-3.2-3b-mlx" })
        let qwen14b = try #require(catalog.first { $0.id == "qwen2.5-coder-14b-mlx" })
        let llama70b = try #require(catalog.first { $0.id == "llama-3.3-70b-gguf" })

        let smallAssess = calc.assess(model: small3b, on: hw)
        let midAssess = calc.assess(model: qwen14b, on: hw)
        let bigAssess = calc.assess(model: llama70b, on: hw)

        #expect(smallAssess.verdict == .fitsComfortably)
        #expect(midAssess.verdict == .tightFit)
        #expect(bigAssess.verdict == .exceedsSafeRAM)
        #expect(smallAssess.estimatedTokPerSec > bigAssess.estimatedTokPerSec)
    }

    @Test("Uncensored filter returns only abliterated/uncensored models")
    func testUncensoredFilter() throws {
        let hw = makeMac18GB()
        let service = ModelCatalogService()
        let catalog = try service.loadBundledCatalog()

        let uncensored = service.recommend(models: catalog, for: hw, uncensoredOnly: true)
        #expect(!uncensored.isEmpty)
        #expect(uncensored.allSatisfy { $0.model.isUncensored })
    }

    @Test("Safe launch plan sets OLLAMA_NUM_CTX and KV cache env flags")
    func testSafeLaunchPlan() throws {
        let hw = makeMac18GB(freeAndReclaimableGB: 10.5)
        let service = ModelCatalogService()
        let catalog = try service.loadBundledCatalog()
        let model = try #require(catalog.first { $0.id == "dolphin-3.0-llama3.1-8b-mlx" })

        let calc = MemoryFitCalculator()
        let assessment = calc.assess(
            model: model,
            on: hw,
            options: LaunchOptions(contextLength: 8192, kvQuantization: .q8, preferMLX: false, autoStopOnYellowPressure: true)
        )

        let runtimes = InstalledRuntimes(ollamaPath: "/usr/local/bin/ollama", mlxPythonPath: nil, llamaServerPath: nil)
        let plan = RuntimeManager().buildSafeLaunchPlan(assessment: assessment, runtimes: runtimes)

        #expect(plan.engine == .ollama)
        #expect(plan.environment["OLLAMA_NUM_CTX"] == "8192")
        #expect(plan.environment["OLLAMA_KV_CACHE_TYPE"] == "q8_0")
        #expect(plan.shellCommand.contains("ollama run dolphin3:8b"))
    }

    @Test("Live hardware inspector reads real Apple Silicon specs")
    func testLiveHardwareInspector() {
        let hw = LiveHardwareInspector().inspect()
        #expect(hw.totalRAMGB > 4.0)
        #expect(hw.memoryBandwidthGBs > 30.0)
        #expect(hw.effectiveMetalLimitGB > 2.0)
    }

    @Test("Hugging Face mapper extracts MLX params, quantization, and uncensored tag")
    func testHuggingFaceMapper() {
        let raw = HuggingFaceRawModel(
            id: "mlx-community/Dolphin3.0-Llama3.1-8B-4bit",
            downloads: 42000,
            likes: 185,
            tags: ["mlx", "text-generation", "uncensored"],
            pipeline_tag: "text-generation",
            safetensors: nil
        )
        let mapped = HuggingFaceModelMapper.map(raw)
        #expect(mapped != nil)
        #expect(mapped?.format == .mlx)
        #expect(mapped?.parametersB == 8.0)
        #expect(mapped?.quantization == "4-bit")
        #expect(mapped?.isUncensored == true)
        #expect(mapped?.mlxRepo == "mlx-community/Dolphin3.0-Llama3.1-8B-4bit")
        #expect((mapped?.weightSizeGB ?? 0) > 4.0 && (mapped?.weightSizeGB ?? 0) < 6.0)
    }

    @Test("Hugging Face mapper skips non-LLM models")
    func testHuggingFaceMapperFiltersDiffusion() {
        let raw = HuggingFaceRawModel(
            id: "black-forest-labs/FLUX.1-dev",
            downloads: 500000,
            likes: 9000,
            tags: ["diffusers", "text-to-image"],
            pipeline_tag: "text-to-image",
            safetensors: nil
        )
        #expect(HuggingFaceModelMapper.map(raw) == nil)
    }

    @Test("RuntimeManager extracts download percentage from stdout")
    func testExtractProgressPercent() {
        #expect(RuntimeManager.extractProgressPercent(from: "Fetching 8 files:  38%|███▊      | 3/8") == 0.38)
        #expect(RuntimeManager.extractProgressPercent(from: "pulling manifest 100%") == 1.0)
        #expect(RuntimeManager.extractProgressPercent(from: "Starting httpd at 127.0.0.1") == nil)
    }
}
