import AppKit
import Observation

/// Everything the windows show, measured on a timer.
@MainActor @Observable
final class Monitor {
    private(set) var processes: [Proc] = []
    private(set) var ports: [PortRow] = []
    private(set) var servers: [WebServer] = []
    private(set) var events: [PortEvent] = []
    private(set) var readings: [Reading] = []
    private(set) var serverCounts: [Point] = []
    private(set) var portCounts: [Point] = []
    private(set) var updated: Date?
    private(set) var problem: String?
    private(set) var refreshing = false
    private(set) var notice: String?
    var paused = false { didSet { if oldValue != paused { schedule() } } }
    var stopCandidate: Proc?

    /// The process in the inspector. It is kept after it ends, to show what it was.
    private(set) var inspected: Proc?
    private(set) var inspectedIsRunning = false

    @ObservationIgnored private let service = Service()
    @ObservationIgnored private var loop: Task<Void, Never>?
    @ObservationIgnored private var inFlight: Task<Void, Never>?
    @ObservationIgnored private var noticeTask: Task<Void, Never>?
    @ObservationIgnored private var eventNumber = 0
    @ObservationIgnored private var ownTime: (at: Date, seconds: Double)?
    @ObservationIgnored private var windowVisible = true

    static var interval: Double {
        let saved = UserDefaults.standard.double(forKey: "interval")
        return [2, 5, 15, 30].contains(saved) ? saved : 5
    }

    /// Without a visible window the lists are only for the menu bar and the
    /// history, so measuring slows down to spare the battery.
    private var currentInterval: Double { windowVisible ? Self.interval : max(30, Self.interval) }

    init() {
        NotificationCenter.default.addObserver(forName: NSWindow.didChangeOcclusionStateNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.checkVisibility() }
        }
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.schedule() }
        }
        schedule()
    }

    private func checkVisibility() {
        let visible = NSApp.windows.contains { $0.isMainWindowOfApp && $0.occlusionState.contains(.visible) }
        guard visible != windowVisible else { return }
        windowVisible = visible
        if visible { schedule() } // coming back shows fresh numbers at once
    }

    // MARK: Measuring

    /// Measures now and then again after every interval.
    func schedule() {
        loop?.cancel()
        guard !paused else { return }
        loop = Task { [weak self] in
            while !Task.isCancelled {
                await self?.refresh()
                guard let wait = self?.nextWait else { return }
                try? await Task.sleep(for: .seconds(wait), tolerance: .seconds(wait / 10))
            }
        }
    }

    // CPU load is the difference of two measurements, so the second follows soon.
    private var nextWait: Double { problem == nil && readings.count == 1 ? 1.2 : currentInterval }

    /// Callers that come while a measurement is running share its result.
    func refresh() async {
        if let inFlight { return await inFlight.value }
        let task = Task { await measure() }
        inFlight = task
        await task.value
        inFlight = nil
    }

    private func measure() async {
        refreshing = true
        defer { refreshing = false }
        do {
            async let snapshot: Snapshot = service.get("snapshot")
            async let sample: Sample = service.get("resources")
            add(try await sample)
            add(try await snapshot)
            problem = nil
        } catch {
            problem = (error as? ServiceError)?.errorDescription ?? L("Runmen xizmati javob bermayapti.", "The Runmen service is not responding.")
        }
    }

    private func add(_ snapshot: Snapshot) {
        let at = Date(timeIntervalSince1970: Double(snapshot.at) / 1000)
        guard at != updated else { return }
        let rows = portRows(snapshot.processes)
        if updated != nil {
            let found = changes(from: ports, to: rows).map { change in
                eventNumber += 1
                return PortEvent(id: eventNumber, row: change.row, opened: change.opened, at: at)
            }
            if !found.isEmpty { events = Array((found + events).prefix(500)) }
        }
        processes = snapshot.processes
        ports = rows
        servers = webServers(rows)
        updated = at
        serverCounts = (serverCounts + [Point(date: at, value: Double(servers.count), segment: 0)]).suffix(40)
        portCounts = (portCounts + [Point(date: at, value: Double(Set(rows.map(\.port)).count), segment: 0)]).suffix(40)
        if let inspected { resolve(inspected) }
    }

    private func add(_ sample: Sample) {
        if let last = readings.last {
            if last.sample.at == sample.at { return }
            if last.sample.at > sample.at { readings = [] } // the clock was set back
        }
        let own = ownUsage()
        let appCPU = sample.appCPU.flatMap { service in own.cpu.map { service + $0 } }
        readings.append(Reading(sample: sample, interval: currentInterval, appCPU: appCPU, appRAM: sample.appRAM + own.memory))
        readings.removeAll { $0.sample.at < sample.at - 900_000 }
    }

    /// What this process itself costs; the service reports its own share.
    private func ownUsage() -> (cpu: Double?, memory: UInt64) {
        var usage = rusage()
        getrusage(RUSAGE_SELF, &usage)
        func seconds(_ t: timeval) -> Double { Double(t.tv_sec) + Double(t.tv_usec) / 1e6 }
        let now = Date(), total = seconds(usage.ru_utime) + seconds(usage.ru_stime)
        let cpu = ownTime.map { (total - $0.seconds) / max(now.timeIntervalSince($0.at), 0.001) * 100 }
        ownTime = (now, total)

        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count) }
        }
        return (cpu, result == KERN_SUCCESS ? info.phys_footprint : 0)
    }

    // MARK: Actions

    func inspect(_ proc: Proc?) {
        guard let proc else { inspected = nil; return }
        resolve(proc)
    }

    private func resolve(_ proc: Proc) {
        let live = processes.first { $0.id == proc.id }
        inspected = live ?? proc
        inspectedIsRunning = live != nil
    }

    func stop(_ proc: Proc) async {
        do {
            // The token changes with the ports, so the newest one is used.
            try await service.stop(processes.first { $0.id == proc.id } ?? proc)
            try? await Task.sleep(for: .seconds(1))
            schedule()
            try? await Task.sleep(for: .seconds(1))
            if processes.contains(where: { $0.id == proc.id }) {
                say(L("\(proc.name) hali ishlayapti. U yopilish sörovini kechiktirishi mumkin.", "\(proc.name) is still running. It may take a while to close."))
            } else {
                say(L("\(proc.name) töxtatildi", "\(proc.name) stopped"))
            }
        } catch {
            say((error as? ServiceError)?.errorDescription ?? L("Töxtatib bölmadi.", "It could not be stopped."))
            schedule()
        }
    }

    func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        say(L("Nusxalandi: \(text)", "Copied: \(text)"))
    }

    private func say(_ text: String) {
        notice = text
        NSAccessibility.post(element: NSApp as Any, notification: .announcementRequested, userInfo: [.announcement: text])
        noticeTask?.cancel()
        noticeTask = Task {
            try? await Task.sleep(for: .seconds(4))
            if !Task.isCancelled { notice = nil }
        }
    }

    func shutDown() {
        loop?.cancel()
        service.quit()
    }
}

extension NSWindow {
    var isMainWindowOfApp: Bool { identifier?.rawValue.hasPrefix("main") == true }
}
