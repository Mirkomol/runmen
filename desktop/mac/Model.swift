import Foundation
import Observation

// MARK: - Words

enum Language: String, CaseIterable, Identifiable {
    case uz, en
    var id: Self { self }
    var title: String { self == .uz ? "Özbekcha" : "English" }
}

/// The chosen language. Every view that shows a word watches it, so a change
/// updates the words in place and no window has to be made again.
@Observable
final class Words {
    static let shared = Words()
    var language = Language(rawValue: UserDefaults.standard.string(forKey: "language") ?? "") ?? .uz {
        didSet { UserDefaults.standard.set(language.rawValue, forKey: "language") }
    }
}

func L(_ uz: String, _ en: String) -> String { Words.shared.language == .uz ? uz : en }

// MARK: - What the service reports

struct Socket: Decodable, Hashable {
    let web, proto, address, family: String
    let port: Int
    let local: Bool

    enum CodingKeys: String, CodingKey {
        case web = "Web", proto = "Protocol", address = "Address", family = "Family", port = "Port", local = "Local"
    }

    var isAnyInterface: Bool { ["*", "0.0.0.0", "::"].contains(address) }
    var endpoint: String { (address.contains(":") ? "[\(address)]" : address) + ":\(port)" }

    /// Where a browser on this Mac reaches the port. Unknown protocols are a guess.
    var url: URL? {
        guard proto == "TCP" else { return nil }
        let scheme = web.isEmpty ? ([443, 8443].contains(port) ? "https" : "http") : web
        let host = isAnyInterface ? (family == "IPv6" ? "[::1]" : "127.0.0.1") + ":\(port)" : endpoint
        return URL(string: "\(scheme)://\(host)")
    }
}

struct Proc: Decodable, Hashable, Identifiable {
    let pid: Int
    let name, start, token: String // the token names this exact process and its ports to the service
    let cpu: Double
    let kilobytes: Int
    let directory: String
    let sockets: [Socket]
    let canStop: Bool

    enum CodingKeys: String, CodingKey {
        case pid = "PID", name = "Name", start = "Start", token = "ID", cpu = "CPU"
        case kilobytes = "KB", directory = "Directory", sockets = "Sockets", canStop = "CanStop"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        pid = try c.decode(Int.self, forKey: .pid)
        name = try c.decode(String.self, forKey: .name)
        start = try c.decode(String.self, forKey: .start)
        token = try c.decode(String.self, forKey: .token)
        cpu = try c.decode(Double.self, forKey: .cpu)
        kilobytes = try c.decode(Int.self, forKey: .kilobytes)
        directory = try c.decode(String.self, forKey: .directory)
        sockets = try c.decodeIfPresent([Socket].self, forKey: .sockets) ?? []
        canStop = try c.decode(Bool.self, forKey: .canStop)
    }

    var id: String { "\(pid)|\(start)" } // stays the same when its ports change
    /// The project's folder name. Apps keep their own data in the Library, which says nothing.
    var folder: String {
        directory.isEmpty || directory.contains("/Library/") || directory == NSHomeDirectory() ? "" : (directory as NSString).lastPathComponent
    }
    var bytes: Int64 { Int64(kilobytes) * 1024 }
    var ports: [Int] { Array(Set(sockets.map(\.port))).sorted() }
    var portList: String { ports.map(String.init).joined(separator: ", ") }
    var started: Date? { Self.startFormat.date(from: start) }

    private static let startFormat: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "EEE MMM d HH:mm:ss yyyy"
        return f
    }()
}

struct Snapshot: Decodable {
    let processes: [Proc]
    let at: Int64
    enum CodingKeys: String, CodingKey { case processes = "Processes", at = "At" }
}

struct Sample: Decodable {
    let at: Int64
    let cpu, gpu, appCPU: Double?
    let total, used, appRAM: UInt64
    enum CodingKeys: String, CodingKey { case at = "At", cpu = "CPU", gpu = "GPU", appCPU = "AppCPU", total = "Total", used = "Used", appRAM = "AppRAM" }

    var date: Date { Date(timeIntervalSince1970: Double(at) / 1000) }
    var ram: Double? { total > 0 ? Double(used) / Double(total) * 100 : nil }
}

// MARK: - Rows

struct PortRow: Identifiable, Hashable {
    let proc: Proc
    let socket: Socket
    var id: String { "\(proc.id)|\(proc.name)|\(socket.proto)|\(socket.family)|\(socket.endpoint)" }
    // Plain values for the sortable table columns.
    var port: Int { socket.port }
    var name: String { proc.name }
    var pid: Int { proc.pid }
    var address: String { socket.address }
    var proto: String { socket.proto }

    func matches(_ query: String) -> Bool {
        let words = [proc.name, proc.directory, String(proc.pid), socket.endpoint, socket.proto, socket.family, socket.web,
                     socket.local || !socket.web.isEmpty ? "localhost:\(socket.port)" : ""]
        return query.isEmpty || words.contains { $0.localizedCaseInsensitiveContains(query) }
    }
}

extension Proc {
    func matches(_ query: String) -> Bool {
        query.isEmpty || [name, directory, String(pid)].contains { $0.localizedCaseInsensitiveContains(query) }
            || sockets.contains { $0.endpoint.localizedCaseInsensitiveContains(query) }
    }
}

/// A web server as people think of it: one port of one process, however many
/// addresses it listens on.
struct WebServer: Identifiable, Hashable {
    let proc: Proc
    let socket: Socket
    let url: URL
    var id: String { "\(proc.id)|\(socket.port)" }
    var title: String { proc.folder.isEmpty ? proc.name : proc.folder }
}

struct PortEvent: Identifiable, Hashable {
    let id: Int
    let row: PortRow
    let opened: Bool
    let at: Date
    var port: Int { row.port }
    var name: String { row.name }
    var pid: Int { row.pid }
    var address: String { row.address }
    var order: Int { opened ? 1 : 0 }
}

/// One row per socket; a process may hold the same socket more than once.
func portRows(_ processes: [Proc]) -> [PortRow] {
    var seen = Set<String>()
    return processes.flatMap { p in p.sockets.map { PortRow(proc: p, socket: $0) } }.filter { seen.insert($0.id).inserted }
}

func webServers(_ rows: [PortRow]) -> [WebServer] {
    let web = rows.filter { !$0.socket.web.isEmpty }
    return Dictionary(grouping: web) { "\($0.proc.id)|\($0.port)" }.values.compactMap { group -> WebServer? in
        guard let best = group.min(by: { ($0.socket.family, $0.address) < ($1.socket.family, $1.address) }), let exact = best.socket.url else { return nil }
        // "localhost" is the address people and sign-in callbacks expect, but it is
        // ambiguous when another process answers on the same port.
        let shared = rows.contains { $0.port == best.port && $0.proto == "TCP" && $0.proc.id != best.proc.id }
        let url = shared ? exact : URL(string: "\(best.socket.web)://localhost:\(best.port)") ?? exact
        return WebServer(proc: best.proc, socket: best.socket, url: url)
    }.sorted { ($0.socket.port, $0.proc.pid) < ($1.socket.port, $1.proc.pid) }
}

/// Ports that closed and opened between two scans.
func changes(from old: [PortRow], to new: [PortRow]) -> [(row: PortRow, opened: Bool)] {
    let before = Set(old.map(\.id)), after = Set(new.map(\.id))
    return old.filter { !after.contains($0.id) }.map { ($0, false) } + new.filter { !before.contains($0.id) }.map { ($0, true) }
}

// MARK: - Charts

struct Reading {
    let sample: Sample
    let interval: Double // seconds between measurements when this one was taken
    let appCPU: Double?
    let appRAM: UInt64
}

struct Point: Identifiable {
    let date: Date
    let value: Double
    let segment: Int
    var id: Date { date }
}

/// Splits a series where measuring stopped, so the chart never draws a line
/// across time it knows nothing about.
func points(_ readings: [Reading], _ value: (Sample) -> Double?) -> [Point] {
    var result: [Point] = [], segment = 0
    var previous: Reading?
    for reading in readings {
        defer { previous = reading }
        guard let v = value(reading.sample) else { segment += 1; continue }
        if let p = previous, Double(reading.sample.at - p.sample.at) > max(reading.interval, p.interval) * 1800 + 1500 { segment += 1 }
        result.append(Point(date: reading.sample.date, value: v, segment: segment))
    }
    return result
}

/// Round times for the time axis, leaving out those whose labels would not fit at the edges.
func timeTicks(_ range: ClosedRange<Date>) -> [Date] {
    let length = range.upperBound.timeIntervalSince(range.lowerBound)
    let step: Double = length <= 60 ? 15 : length <= 300 ? 60 : 180
    let first = (range.lowerBound.timeIntervalSince1970 / step).rounded(.up) * step
    return stride(from: first, through: range.upperBound.timeIntervalSince1970, by: step).map(Date.init(timeIntervalSince1970:)).filter {
        $0.timeIntervalSince(range.lowerBound) > length * 0.05 && range.upperBound.timeIntervalSince($0) > length * 0.05
    }
}

// MARK: - Text

func memoryText(_ bytes: Int64) -> String { ByteCountFormatter.string(fromByteCount: bytes, countStyle: .memory) }
func cpuText(_ value: Double) -> String { value.formatted(.number.precision(.fractionLength(1)).grouping(.never)) + "%" }
func percentText(_ value: Double?) -> String { value.map { "\(Int($0.rounded()))%" } ?? "—" }

func durationText(since start: Date, now: Date = Date()) -> String {
    let minutes = max(0, Int(now.timeIntervalSince(start) / 60))
    switch minutes {
    case 0: return L("hozirgina", "just now")
    case ..<60: return L("\(minutes) daqiqa", "\(minutes) min")
    case ..<1440: return L("\(minutes / 60) soat \(minutes % 60) daq", "\(minutes / 60) h \(minutes % 60) min")
    default: return L("\(minutes / 1440) kun \(minutes % 1440 / 60) soat", "\(minutes / 1440) d \(minutes % 1440 / 60) h")
    }
}
