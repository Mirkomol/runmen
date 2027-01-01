import AppKit
import SwiftUI

// MARK: - Colours

extension Color {
    /// A colour with its own step for each appearance.
    init(light: UInt32, dark: UInt32) {
        func color(_ hex: UInt32) -> NSColor {
            NSColor(srgbRed: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255, alpha: 1)
        }
        self.init(nsColor: NSColor(name: nil) { $0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? color(dark) : color(light) })
    }

    // Chosen to stay apart for colour-blind readers in both appearances.
    static let cpu = Color(light: 0x257de0, dark: 0x338ced)
    static let gpu = Color(light: 0xf47230, dark: 0xe76624)
    static let ram = Color(light: 0x00b894, dark: 0x00a888)
}

// MARK: - Surfaces

extension View {
    func card(selected: Bool = false, highlighted: Bool = false) -> some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        return background(.background.secondary, in: shape)
            .background(Color.primary.opacity(highlighted ? 0.06 : 0), in: shape)
            .overlay(shape.strokeBorder(selected ? Color.accentColor : Color.primary.opacity(0.08), lineWidth: selected ? 2 : 1))
            .contentShape(shape)
    }
}

// MARK: - Process icons

@MainActor
enum Icons {
    private static var found: [String: NSImage?] = [:] // by process
    private static var apps: [String: NSImage] = [:] // by path

    /// The icon of the app a process belongs to, also for its helpers.
    /// Command-line programs have none.
    static func app(_ proc: Proc) -> NSImage? {
        if let known = found[proc.id] { return known }
        if found.count > 3000 { found = [:] }
        let icon = appPath(pid_t(proc.pid)).map { path in
            if let known = apps[path] { return known }
            let icon = NSWorkspace.shared.icon(forFile: path)
            apps[path] = icon
            return icon
        }
        found[proc.id] = .some(icon)
        return icon
    }

    private static func appPath(_ pid: pid_t) -> String? {
        var buffer = [CChar](repeating: 0, count: 4 * Int(MAXPATHLEN))
        guard proc_pidpath(pid, &buffer, UInt32(buffer.count)) > 0 else { return nil }
        let path = String(cString: buffer)
        guard let end = path.range(of: ".app/")?.upperBound else { return nil }
        let app = String(path[..<end].dropLast())
        let info = Bundle(path: app)?.infoDictionary
        return info?["CFBundleIconFile"] != nil || info?["CFBundleIconName"] != nil ? app : nil // else macOS draws a blank tile
    }

    private static let kinds: [(words: [String], symbol: String, color: Color)] = [
        (["node", "deno", "bun", "next-server", "vite"], "shippingbox.fill", .green),
        (["python", "ruby", "java", "php", "uvicorn", "gunicorn"], "chevron.left.forwardslash.chevron.right", .blue),
        (["postgres", "mysql", "redis", "mongo", "memcached"], "cylinder.split.1x2.fill", .orange),
        (["docker", "container", "nginx", "httpd", "caddy"], "server.rack", .cyan),
        (["ssh"], "key.fill", .indigo),
    ]

    static func symbol(_ name: String) -> (String, Color) {
        let name = name.lowercased()
        let kind = kinds.first { $0.words.contains { name.contains($0) } }
        return (kind?.symbol ?? "terminal.fill", kind?.color ?? .gray)
    }
}

struct ProcessIcon: View {
    let proc: Proc
    var size: CGFloat = 20

    var body: some View {
        if let icon = Icons.app(proc) {
            Image(nsImage: icon).resizable().frame(width: size, height: size).accessibilityHidden(true)
        } else {
            let (symbol, color) = Icons.symbol(proc.name)
            Image(systemName: symbol)
                .font(.system(size: size * 0.45, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: size * 0.84, height: size * 0.84)
                .background(color.gradient, in: RoundedRectangle(cornerRadius: size * 0.22, style: .continuous))
                .frame(width: size, height: size)
                .accessibilityHidden(true)
        }
    }
}

// MARK: - Small pieces

struct Badge: View {
    let text: String
    var color: Color = .secondary

    var body: some View {
        Text(text).font(.caption.weight(.semibold)).foregroundStyle(color)
            .padding(.horizontal, 7).padding(.vertical, 2)
            .background(color.opacity(0.14), in: Capsule())
    }
}

struct NoticeView: View {
    let text: String

    var body: some View {
        Text(text).font(.callout).lineLimit(2).textSelection(.enabled)
            .padding(.horizontal, 16).padding(.vertical, 10)
            .background(.regularMaterial, in: Capsule())
            .overlay(Capsule().strokeBorder(Color.primary.opacity(0.1)))
            .shadow(color: .black.opacity(0.18), radius: 12, y: 4)
            .padding(20)
    }
}

/// What can be done with a process or its address, the same in every list.
struct RowActions: View {
    let monitor: Monitor
    let proc: Proc
    var url: URL?
    var endpoint: String?

    var body: some View {
        if let url {
            Button(L("Brauzerda ochish", "Open in Browser"), systemImage: "safari") { NSWorkspace.shared.open(url) }
        }
        if let address = url?.absoluteString ?? endpoint {
            Button(L("Manzilni nusxalash", "Copy Address"), systemImage: "doc.on.doc") { monitor.copy(address) }
        }
        Button(L("PID’ni nusxalash", "Copy PID"), systemImage: "number") { monitor.copy(String(proc.pid)) }
        if !proc.directory.isEmpty {
            Button(L("Papkani Finder’da ochish", "Show Folder in Finder"), systemImage: "folder") { openFolder(proc) }
        }
        Divider()
        Button(L("Töxtatish…", "Stop…"), systemImage: "stop.circle", role: .destructive) { monitor.stopCandidate = proc }
            .disabled(!proc.canStop)
    }
}

@MainActor func openFolder(_ proc: Proc) {
    NSWorkspace.shared.open(URL(fileURLWithPath: proc.directory, isDirectory: true))
}
