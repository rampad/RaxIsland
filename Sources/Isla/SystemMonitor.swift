import Foundation
import IOKit.ps
import CoreGraphics

/// Lee CPU, memoria, batería, temperatura (estado térmico) y actividad del usuario.
final class SystemMonitor {
    struct Snapshot {
        var cpu: Double = 0            // 0...1
        var memory: Double = 0         // 0...1
        var battery: Double? = nil     // 0...1, nil si no hay batería
        var charging = false
        var onAC = true
        var thermal: ProcessInfo.ThermalState = .nominal
        var idleSeconds: Double = 0    // desde la última interacción
        var typing = false             // tecleo reciente
    }

    private var prevTicks: (busy: UInt64, total: UInt64)?

    func sample() -> Snapshot {
        var s = Snapshot()
        s.cpu = cpuUsage()
        s.memory = memoryUsage()
        (s.battery, s.charging, s.onAC) = batteryInfo()
        s.thermal = ProcessInfo.processInfo.thermalState
        let anyInput = CGEventType(rawValue: UInt32.max)!
        s.idleSeconds = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: anyInput)
        let sinceKey = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .keyDown)
        s.typing = sinceKey < 1.2
        return s
    }

    private func cpuUsage() -> Double {
        var numCPUs: natural_t = 0
        var info: processor_info_array_t?
        var count: mach_msg_type_number_t = 0
        guard host_processor_info(mach_host_self(), PROCESSOR_CPU_LOAD_INFO, &numCPUs, &info, &count) == KERN_SUCCESS,
              let info else { return 0 }
        defer {
            vm_deallocate(mach_task_self_, vm_address_t(bitPattern: info),
                          vm_size_t(Int(count) * MemoryLayout<integer_t>.stride))
        }
        var busy: UInt64 = 0, total: UInt64 = 0
        for i in 0..<Int(numCPUs) {
            let base = Int(CPU_STATE_MAX) * i
            let user = UInt64(UInt32(bitPattern: info[base + Int(CPU_STATE_USER)]))
            let sys = UInt64(UInt32(bitPattern: info[base + Int(CPU_STATE_SYSTEM)]))
            let nice = UInt64(UInt32(bitPattern: info[base + Int(CPU_STATE_NICE)]))
            let idle = UInt64(UInt32(bitPattern: info[base + Int(CPU_STATE_IDLE)]))
            busy += user + sys + nice
            total += user + sys + nice + idle
        }
        defer { prevTicks = (busy, total) }
        guard let prev = prevTicks, total > prev.total else { return 0 }
        return Double(busy &- prev.busy) / Double(total - prev.total)
    }

    private func memoryUsage() -> Double {
        var stats = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64_data_t>.size / MemoryLayout<integer_t>.size)
        let kr = withUnsafeMutablePointer(to: &stats) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &count)
            }
        }
        // Presión de memoria: lo mismo que muestra `memory_pressure` ("free percentage"),
        // donde la caché y lo recuperable cuentan como libre.
        var level: Int32 = 0
        var size = MemoryLayout<Int32>.size
        if sysctlbyname("kern.memorystatus_level", &level, &size, nil, 0) == 0, level > 0 {
            return min(1, max(0, 1 - Double(level) / 100))
        }
        // Respaldo si no existe el sysctl: memoria de apps + wired + comprimida
        guard kr == KERN_SUCCESS else { return 0 }
        let page = UInt64(vm_kernel_page_size)
        // Int64 + max(0, …): purgeable puede superar a internal y la resta sin signo haría crash
        let apps = max(0, Int64(stats.internal_page_count) - Int64(stats.purgeable_count))
        let used = UInt64(apps + Int64(stats.wire_count) + Int64(stats.compressor_page_count)) * page
        return min(1, Double(used) / Double(ProcessInfo.processInfo.physicalMemory))
    }

    private func batteryInfo() -> (Double?, Bool, Bool) {
        guard let blob = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(blob)?.takeRetainedValue() as? [CFTypeRef] else {
            return (nil, false, true)
        }
        for src in list {
            guard let d = IOPSGetPowerSourceDescription(blob, src)?.takeUnretainedValue() as? [String: Any],
                  let cur = d["Current Capacity"] as? Int,
                  let max = d["Max Capacity"] as? Int, max > 0 else { continue }
            let charging = (d["Is Charging"] as? Bool) ?? false
            let onAC = (d["Power Source State"] as? String) == "AC Power"
            return (Double(cur) / Double(max), charging, onAC)
        }
        return (nil, false, true)
    }
}
