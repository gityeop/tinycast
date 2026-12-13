import Foundation
import IOKit.ps
import os

@MainActor @Observable
final class WidgetSystemMonitor {
    private(set) var snapshot: WidgetSystem?

    func observe() async {
        var previous: WidgetSystem.Ticks?
        repeat {
            let (ticks, sample) = await Task.detached(priority: .utility) { [previous] in
                let ticks = Self.ticks()
                let volume = URL(filePath: "/").standardizedFileURL
                var space: URLResourceValues?
                do {
                    space = try volume.resourceValues(forKeys: [.volumeAvailableCapacityKey, .volumeTotalCapacityKey])
                } catch {
                    Logger().error("Volume capacity: \(error.localizedDescription, privacy: .private)")
                }
                let sample = WidgetSystem(
                    cpu: previous.flatMap { ticks?.usage(since: $0) }, memory: Self.memory(), battery: Self.battery(),
                    free: space?.volumeAvailableCapacity.map(Int64.init), capacity: space?.volumeTotalCapacity.map(Int64.init))
                return (ticks, sample)
            }.value
            guard !Task.isCancelled else { return }
            if previous != nil || snapshot == nil { snapshot = sample }
            let interval: Duration = previous == nil ? .milliseconds(300) : .seconds(3)
            previous = ticks
            do { try await Task.sleep(for: interval) } catch { return }
        } while !Task.isCancelled
    }

    nonisolated private static func ticks() -> WidgetSystem.Ticks? {
        var load = host_cpu_load_info()
        var count = mach_msg_type_number_t(MemoryLayout.size(ofValue: load) / MemoryLayout<integer_t>.stride)
        let status = withUnsafeMutablePointer(to: &load) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, $0, &count)
            }
        }
        guard status == KERN_SUCCESS else { return nil }
        let (user, system, idle, nice) = load.cpu_ticks
        return .init(busy: user &+ system &+ nice, idle: idle)
    }

    nonisolated private static func memory() -> Double? {
        var stats = vm_statistics64_data_t()
        var count = mach_msg_type_number_t(MemoryLayout.size(ofValue: stats) / MemoryLayout<integer_t>.stride)
        let status = withUnsafeMutablePointer(to: &stats) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &count)
            }
        }
        guard status == KERN_SUCCESS else { return nil }
        let used = Double(stats.active_count + stats.wire_count + stats.compressor_page_count)
        return min(1, used * Double(getpagesize()) / Double(ProcessInfo.processInfo.physicalMemory))
    }

    nonisolated private static func battery() -> Double? {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
            let sources = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef]
        else { return nil }
        for source in sources {
            guard let values = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue() as? [String: Any],
                values[kIOPSTypeKey] as? String == kIOPSInternalBatteryType,
                let charge = values[kIOPSCurrentCapacityKey] as? Double,
                let maximum = values[kIOPSMaxCapacityKey] as? Double, maximum > 0
            else { continue }
            return charge / maximum
        }
        return nil
    }
}
