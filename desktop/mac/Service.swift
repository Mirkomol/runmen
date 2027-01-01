import Foundation

enum ServiceError: LocalizedError {
    case notStarted, scanFailed, changed, denied

    var errorDescription: String? {
        switch self {
        case .notStarted: L("Runmen xizmati ishga tushmadi.", "The Runmen service did not start.")
        case .scanFailed: L("Portlarni öqib bölmadi.", "The ports could not be read.")
        case .changed: L("Jarayon yoki uning portlari özgardi. Röyxat yangilandi, qayta urinib köring.", "The process or its ports changed. The list is up to date now, try again.")
        case .denied: L("Runmen xizmati sörovni rad etdi.", "The Runmen service refused the request.")
        }
    }
}

/// Runs the bundled Go service and talks to it over a loopback address that
/// only this app knows the key to. The service quits when this app does.
@MainActor
final class Service {
    private var process: Process?
    private var keepAlive: Pipe? // closing it makes the service exit
    private var base: URL?
    private var key = ""
    private var starting: Task<Void, Error>?

    private let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.connectionProxyDictionary = [:] // never through a proxy or VPN helper
        config.timeoutIntervalForRequest = 15
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        return URLSession(configuration: config)
    }()

    func get<T: Decodable>(_ path: String) async throws -> T {
        try JSONDecoder().decode(T.self, from: try await send(path, body: nil))
    }

    func stop(_ proc: Proc) async throws {
        struct Order: Encodable { let ID: String; let Confirm: Bool }
        _ = try await send("stop", body: try JSONEncoder().encode(Order(ID: proc.token, Confirm: true)))
    }

    func quit() {
        try? keepAlive?.fileHandleForWriting.close()
        process?.terminate()
        process = nil
        base = nil
    }

    private func send(_ path: String, body: Data?) async throws -> Data {
        try await startIfNeeded()
        guard let base else { throw ServiceError.notStarted }
        var request = URLRequest(url: base.appending(path: path))
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        if let body {
            request.httpMethod = "POST"
            request.httpBody = body
            request.setValue(base.absoluteString, forHTTPHeaderField: "Origin")
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        let (data, response) = try await session.data(for: request)
        switch (response as? HTTPURLResponse)?.statusCode {
        case 200, 204: return data
        case 409: throw ServiceError.changed
        case 503: throw ServiceError.scanFailed
        default: throw ServiceError.denied
        }
    }

    /// Starts the service, also again after it stopped. Simultaneous requests share one start.
    private func startIfNeeded() async throws {
        if process?.isRunning == true, base != nil { return }
        if let starting { return try await starting.value }
        let task = Task { try await start() }
        starting = task
        defer { starting = nil }
        try await task.value
    }

    private func start() async throws {
        quit()
        let process = Process(), stdin = Pipe(), stdout = Pipe()
        process.executableURL = Bundle.main.bundleURL.appending(path: "Contents/Helpers/runmen")
        process.arguments = ["-with-parent"]
        process.standardInput = stdin
        process.standardOutput = stdout
        do { try process.run() } catch { throw ServiceError.notStarted }
        // Its first line is the address, with the key after the hash sign.
        let line = await Task.detached { String(decoding: stdout.fileHandleForReading.availableData, as: UTF8.self) }.value
        guard let url = URLComponents(string: line.trimmingCharacters(in: .whitespacesAndNewlines)),
              let host = url.host, let port = url.port, let fragment = url.fragment else {
            process.terminate()
            throw ServiceError.notStarted
        }
        self.process = process
        keepAlive = stdin
        base = URL(string: "http://\(host):\(port)")
        key = fragment
    }
}
