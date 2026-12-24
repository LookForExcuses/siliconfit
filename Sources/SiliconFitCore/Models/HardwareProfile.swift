import Foundation

public enum ChipGeneration: String, Codable, Sendable, CaseIterable {
    case m1 = "M1"
    case m2 = "M2"
    case m3 = "M3"
    case m4 = "M4"
    case m5 = "M5"
    case intel = "Intel"
    case unknown = "Unknown"
}

public enum ChipTier: String, Codable, Sendable, CaseIterable {
    case base = "Base"
    case pro = "Pro"
    case max = "Max"
    case ultra = "Ultra"
    case unknown = "Unknown"
}

public enum MemoryPressureLevel: String, Codable, Sendable {
    case low = "Low"
    case warning = "Warning"
    case critical = "Critical"
}

/// Snapshot of Apple Silicon hardware specs and real-time Unified Memory availability.
public struct HardwareProfile: Codable, Sendable, Equatable {
    public let chipName: String
    public let generation: ChipGeneration
    public let tier: ChipTier
    public let totalRAMGB: Double
    public let wiredRAMGB: Double
    public let activeRAMGB: Double
    public let freeAndReclaimableRAMGB: Double
    public let swapUsedMB: Double
    public let metalRecommendedMaxGB: Double
    public let metalWiredLimitOverrideMB: Int
    public let memoryBandwidthGBs: Double
    public let performanceCores: Int
    public let efficiencyCores: Int
    public let memoryPressure: MemoryPressureLevel
    public let capturedAt: Date

    public init(
        chipName: String,
        generation: ChipGeneration,
        tier: ChipTier,
        totalRAMGB: Double,
        wiredRAMGB: Double,
        activeRAMGB: Double,
        freeAndReclaimableRAMGB: Double,
        swapUsedMB: Double,
        metalRecommendedMaxGB: Double,
        metalWiredLimitOverrideMB: Int,
        memoryBandwidthGBs: Double,
        performanceCores: Int,
        efficiencyCores: Int,
        memoryPressure: MemoryPressureLevel,
        capturedAt: Date = Date()
    ) {
        self.chipName = chipName
        self.generation = generation
        self.tier = tier
        self.totalRAMGB = totalRAMGB
        self.wiredRAMGB = wiredRAMGB
        self.activeRAMGB = activeRAMGB
        self.freeAndReclaimableRAMGB = freeAndReclaimableRAMGB
        self.swapUsedMB = swapUsedMB
        self.metalRecommendedMaxGB = metalRecommendedMaxGB
        self.metalWiredLimitOverrideMB = metalWiredLimitOverrideMB
        self.memoryBandwidthGBs = memoryBandwidthGBs
        self.performanceCores = performanceCores
        self.efficiencyCores = efficiencyCores
        self.memoryPressure = memoryPressure
        self.capturedAt = capturedAt
    }

    /// Currently occupied memory by macOS kernel, GUI, and background user apps.
    public var osAndAppsUsedGB: Double {
        max(0, totalRAMGB - freeAndReclaimableRAMGB)
    }

    /// Effective GPU working set limit enforced by macOS Metal (in GB).
    public var effectiveMetalLimitGB: Double {
        if metalWiredLimitOverrideMB > 0 {
            return Double(metalWiredLimitOverrideMB) / 1024.0
        }
        return metalRecommendedMaxGB > 0 ? metalRecommendedMaxGB : totalRAMGB * 0.70
    }

    /// Safety reserve kept untouched so macOS WindowServer, browser, and UI never freeze.
    public var macOSSafetyReserveGB: Double {
        min(max(2.5, totalRAMGB * 0.14), 6.0)
    }

    /// Actual memory budget a local LLM can occupy right now without triggering SSD swap thrashing.
    public var safeFreeBudgetGB: Double {
        let headRoomFromFree = freeAndReclaimableRAMGB - (macOSSafetyReserveGB * 0.45)
        let headRoomFromTotal = totalRAMGB - osAndAppsUsedGB - 1.5
        let rawBudget = min(max(0, headRoomFromFree), max(0, headRoomFromTotal))
        return min(rawBudget, effectiveMetalLimitGB)
    }

    /// Theoretical upper budget if user closes heavy background apps (browsers, Docker, IDEs).
    public var cleanBootBudgetGB: Double {
        let reservedForCleanOS = max(3.5, totalRAMGB * 0.22)
        return min(max(0, totalRAMGB - reservedForCleanOS), effectiveMetalLimitGB)
    }

    /// Recommended safe `iogpu.wired_limit_mb` value leaving healthy OS headroom.
    public var recommendedWiredLimitOverrideMB: Int {
        let reserveGB = totalRAMGB <= 18 ? 4.0 : (totalRAMGB <= 36 ? 6.0 : 8.0)
        let targetGB = max(totalRAMGB * 0.72, totalRAMGB - reserveGB)
        return Int((targetGB * 1024.0).rounded())
    }
}
