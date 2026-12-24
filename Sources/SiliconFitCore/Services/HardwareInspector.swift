import Darwin
import Foundation
import Metal

public protocol HardwareInspecting: Sendable {
    func inspect() -> HardwareProfile
}

/// Reads real macOS Unified Memory, Mach VM statistics, Metal limits, and Apple Silicon specs.
public struct LiveHardwareInspector: HardwareInspecting {
    public init() {}

    public func inspect() -> HardwareProfile {
        let totalBytes = Self.sysctlUInt64("hw.memsize") ?? ProcessInfo.processInfo.physicalMemory
        let totalGB = Double(totalBytes) / 1_073_741_824.0

        let chipName = Self.sysctlString("machdep.cpu.brand_string") ?? "Apple Silicon"
        let (generation, tier) = Self.parseChip(chipName)

        let pCores = Int(Self.sysctlUInt64("hw.perflevel0.physicalcpu") ?? 0)
        let eCores = Int(Self.sysctlUInt64("hw.perflevel1.physicalcpu") ?? 0)
        let wiredLimitMB = Int(Self.sysctlInt64("iogpu.wired_limit_mb") ?? 0)

        let vmStats = Self.readVMStats()
        let swapUsedMB = Self.readSwapUsedMB()

        let metalMaxBytes = MTLCreateSystemDefaultDevice()?.recommendedMaxWorkingSetSize ?? UInt64(Double(totalBytes) * 0.70)
        let metalMaxGB = Double(metalMaxBytes) / 1_073_741_824.0

        let freeRatio = totalGB > 0 ? (vmStats.freeAndReclaimableGB / totalGB) : 0
        let pressure = Self.evaluatePressure(freeRatio: freeRatio, swapUsedMB: swapUsedMB)
        let bandwidth = Self.estimatedBandwidthGBs(generation: generation, tier: tier)

        return HardwareProfile(
            chipName: chipName,
            generation: generation,
            tier: tier,
            totalRAMGB: totalGB,
            wiredRAMGB: vmStats.wiredGB,
            activeRAMGB: vmStats.activeGB,
            freeAndReclaimableRAMGB: vmStats.freeAndReclaimableGB,
            swapUsedMB: swapUsedMB,
            metalRecommendedMaxGB: metalMaxGB,
            metalWiredLimitOverrideMB: wiredLimitMB,
            memoryBandwidthGBs: bandwidth,
            performanceCores: pCores,
            efficiencyCores: eCores,
            memoryPressure: pressure
        )
    }

    public static func parseChip(_ raw: String) -> (ChipGeneration, ChipTier) {
        let upper = raw.uppercased()
        let generation: ChipGeneration
        if upper.contains("M5") { generation = .m5 }
        else if upper.contains("M4") { generation = .m4 }
        else if upper.contains("M3") { generation = .m3 }
        else if upper.contains("M2") { generation = .m2 }
        else if upper.contains("M1") { generation = .m1 }
        else if upper.contains("INTEL") { generation = .intel }
        else { generation = .unknown }

        let tier: ChipTier
        if upper.contains("ULTRA") { tier = .ultra }
        else if upper.contains("MAX") { tier = .max }
        else if upper.contains("PRO") { tier = .pro }
        else if generation != .unknown && generation != .intel { tier = .base }
        else { tier = .unknown }

        return (generation, tier)
    }

    public static func estimatedBandwidthGBs(generation: ChipGeneration, tier: ChipTier) -> Double {
        switch (generation, tier) {
        case (.m1, .base): return 68.25
        case (.m1, .pro): return 200.0
        case (.m1, .max): return 400.0
        case (.m1, .ultra): return 800.0
        case (.m2, .base): return 100.0
        case (.m2, .pro): return 200.0
        case (.m2, .max): return 400.0
        case (.m2, .ultra): return 800.0
        case (.m3, .base): return 100.0
        case (.m3, .pro): return 150.0
        case (.m3, .max): return 400.0
        case (.m3, .ultra): return 800.0
        case (.m4, .base): return 120.0
        case (.m4, .pro): return 273.0
        case (.m4, .max): return 546.0
        case (.m4, .ultra): return 819.0
        case (.m5, .base): return 153.0
        case (.m5, .pro): return 300.0
        case (.m5, .max): return 600.0
        case (.m5, .ultra): return 900.0
        default: return 120.0
        }
    }

    public static func evaluatePressure(freeRatio: Double, swapUsedMB: Double) -> MemoryPressureLevel {
        if freeRatio < 0.14 || swapUsedMB > 4096 {
            return .critical
        }
        if freeRatio < 0.25 || swapUsedMB > 1024 {
            return .warning
        }
        return .low
    }

    // MARK: - Low-level Darwin / Mach readers

    private struct VMStatsSnapshot {
        let wiredGB: Double
        let activeGB: Double
        let freeAndReclaimableGB: Double
    }

    private static func readVMStats() -> VMStatsSnapshot {
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64_data_t>.size / MemoryLayout<integer_t>.size)
        var vmStat = vm_statistics64_data_t()
        let result = withUnsafeMutablePointer(to: &vmStat) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { intPtr in
                host_statistics64(mach_host_self(), HOST_VM_INFO64, intPtr, &count)
            }
        }

        guard result == KERN_SUCCESS else {
            return VMStatsSnapshot(wiredGB: 0, activeGB: 0, freeAndReclaimableGB: 0)
        }

        var pageSize: vm_size_t = 0
        host_page_size(mach_host_self(), &pageSize)
        let bytesPerPage = Double(pageSize)
        let toGB = 1_073_741_824.0

        let wired = Double(vmStat.wire_count) * bytesPerPage / toGB
        let active = Double(vmStat.active_count) * bytesPerPage / toGB
        let freePages = Double(vmStat.free_count + vmStat.inactive_count + vmStat.purgeable_count + vmStat.speculative_count)
        let freeAndReclaimable = freePages * bytesPerPage / toGB

        return VMStatsSnapshot(
            wiredGB: wired,
            activeGB: active,
            freeAndReclaimableGB: freeAndReclaimable
        )
    }

    private static func readSwapUsedMB() -> Double {
        var usage = xsw_usage()
        var size = MemoryLayout<xsw_usage>.size
        let res = sysctlbyname("vm.swapusage", &usage, &size, nil, 0)
        guard res == 0 else { return 0 }
        return Double(usage.xsu_used) / 1_048_576.0
    }

    private static func sysctlString(_ name: String) -> String? {
        var size = 0
        guard sysctlbyname(name, nil, &size, nil, 0) == 0, size > 0 else { return nil }
        var buffer = [CChar](repeating: 0, count: size)
        guard sysctlbyname(name, &buffer, &size, nil, 0) == 0 else { return nil }
        let bytes = buffer.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }
        return String(decoding: bytes, as: UTF8.self)
    }

    private static func sysctlUInt64(_ name: String) -> UInt64? {
        var value: UInt64 = 0
        var size = MemoryLayout<UInt64>.size
        guard sysctlbyname(name, &value, &size, nil, 0) == 0 else { return nil }
        return value
    }

    private static func sysctlInt64(_ name: String) -> Int64? {
        var value: Int64 = 0
        var size = MemoryLayout<Int64>.size
        guard sysctlbyname(name, &value, &size, nil, 0) == 0 else { return nil }
        return value
    }
}
