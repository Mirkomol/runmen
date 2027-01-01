import Charts
import SwiftUI

/// The start page: how the Mac is doing, and the web servers running on it.
struct Overview: View {
    let monitor: Monitor
    @Binding var page: Page
    @Binding var inspector: Bool
    let query: String
    @State private var wide = true

    private var servers: [WebServer] {
        monitor.servers.filter { server in
            query.isEmpty || server.url.absoluteString.localizedCaseInsensitiveContains(query) || PortRow(proc: server.proc, socket: server.socket).matches(query)
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                if query.isEmpty { tiles }
                if servers.isEmpty {
                    empty.frame(maxWidth: .infinity, minHeight: 300)
                } else {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(L("Veb-serverlar", "Web servers")).font(.title3.weight(.semibold))
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 250, maximum: 420), spacing: 14)], spacing: 14) {
                            ForEach(servers) { server in
                                ServerCard(monitor: monitor, server: server, selected: inspector && monitor.inspected?.id == server.proc.id) {
                                    monitor.inspect(server.proc)
                                    inspector = true
                                }
                            }
                        }
                    }
                }
            }
            .padding(20)
            .onGeometryChange(for: Bool.self) { $0.size.width >= 700 } action: { wide = $0 }
        }
        .animation(.smooth(duration: 0.25), value: servers.map(\.id))
    }

    private var tiles: some View {
        LazyVGrid(columns: Array(repeating: GridItem(spacing: 14), count: wide ? 4 : 2), spacing: 14) {
            let last = monitor.readings.last?.sample
            let recent = Array(monitor.readings.suffix(40))
            Tile(title: L("Veb-serverlar", "Web servers"), symbol: "globe", color: .accentColor,
                 value: monitor.updated == nil ? "—" : String(monitor.servers.count), line: monitor.serverCounts, top: nil) { page = .history }
            Tile(title: L("Band portlar", "Ports in use"), symbol: "point.3.connected.trianglepath.dotted", color: .indigo,
                 value: monitor.updated == nil ? "—" : String(Set(monitor.ports.map(\.port)).count), line: monitor.portCounts, top: nil) { page = .ports }
            Tile(title: "CPU", symbol: "cpu", color: .cpu, value: percentText(last?.cpu), line: points(recent, \.cpu), top: 100) { page = .resources }
            Tile(title: "RAM", symbol: "memorychip", color: .ram, value: percentText(last?.ram), line: points(recent, \.ram), top: 100) { page = .resources }
        }
    }

    @ViewBuilder private var empty: some View {
        if !query.isEmpty {
            ContentUnavailableView(L("“\(query)” topilmadi", "No results for “\(query)”"), systemImage: "magnifyingglass")
        } else if monitor.updated == nil {
            if monitor.problem == nil { ProgressView().controlSize(.large) }
        } else {
            ContentUnavailableView {
                Label(L("Veb-server topilmadi", "No web servers"), systemImage: "globe")
            } description: {
                Text(L("Loyihangizni ishga tushiring, u shu yerda özi paydo böladi.", "Start your project and it will appear here by itself."))
            } actions: {
                Button(L("Barcha portlarni körish", "Show All Ports")) { page = .ports }
            }
        }
    }
}

private struct Tile: View {
    let title, symbol: String
    let color: Color
    let value: String
    let line: [Point]
    let top: Double?
    let action: () -> Void
    @State private var hovering = false

    private var ceiling: Double { top ?? max(1, (line.map(\.value).max() ?? 1) * 1.25) }

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 6) {
                Label { Text(title).foregroundStyle(.secondary) } icon: { Image(systemName: symbol).foregroundStyle(color) }
                    .font(.callout.weight(.medium)).lineLimit(1)
                HStack(alignment: .bottom, spacing: 12) {
                    Text(value).font(.system(size: 28, weight: .semibold, design: .rounded)).monospacedDigit().contentTransition(.numericText())
                        .lineLimit(1).fixedSize()
                    Chart(line) { point in
                        LineMark(x: .value("", point.date), y: .value("", point.value), series: .value("", point.segment))
                            .foregroundStyle(color).lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                    }
                    .chartXAxis(.hidden).chartYAxis(.hidden).chartYScale(domain: 0...ceiling)
                    .frame(height: 30).accessibilityHidden(true)
                }
            }
            .padding(14)
            .card(highlighted: hovering)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title).accessibilityValue(value).accessibilityAddTraits(.isButton)
    }
}

private struct ServerCard: View {
    let monitor: Monitor
    let server: WebServer
    let selected: Bool
    let select: () -> Void
    @State private var hovering = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Button(action: select) {
                HStack(spacing: 11) {
                    ProcessIcon(proc: server.proc, size: 38)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(server.title).font(.headline).lineLimit(1)
                        Text(detail).font(.callout).foregroundStyle(.secondary).lineLimit(1)
                    }
                    Spacer(minLength: 8)
                    Text(verbatim: ":\(server.socket.port)").font(.system(.title2, design: .rounded).weight(.semibold)).monospacedDigit().layoutPriority(1)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(L("Tafsilotlarni körsatish", "Show details"))
            .accessibilityLabel(Text(verbatim: "\(server.title), \(server.socket.port)"))
            HStack(spacing: 8) {
                Button(L("Ochish", "Open")) { NSWorkspace.shared.open(server.url) }
                    .help(server.url.absoluteString)
                Button { monitor.copy(server.url.absoluteString) } label: { Image(systemName: "doc.on.doc") }
                    .help(L("Manzilni nusxalash", "Copy address")).accessibilityLabel(L("Manzilni nusxalash", "Copy address"))
                Spacer()
                if server.socket.web == "https" { Badge(text: "HTTPS", color: .green) }
                if !server.socket.local {
                    Image(systemName: "wifi").foregroundStyle(.secondary)
                        .help(L("Tarmoqdagi boshqa qurilmalar ham ulana olishi mumkin", "Other devices on the network may be able to connect"))
                        .accessibilityLabel(L("Tarmoqqa ochiq", "Open to the network"))
                }
                Button { monitor.stopCandidate = server.proc } label: { Image(systemName: "stop.fill").foregroundStyle(server.proc.canStop ? Color.red : Color.secondary) }
                    .disabled(!server.proc.canStop)
                    .help(server.proc.canStop ? L("Jarayonni töxtatish", "Stop the process") : L("Himoyalangan jarayon", "Protected process"))
                    .accessibilityLabel(L("Jarayonni töxtatish", "Stop the process"))
            }
        }
        .padding(14)
        .card(selected: selected, highlighted: hovering)
        .onHover { hovering = $0 }
        .contextMenu { RowActions(monitor: monitor, proc: server.proc, url: server.url) }
    }

    private var detail: String {
        let age = server.proc.started.map { durationText(since: $0) }
        return [server.title == server.proc.name ? nil : server.proc.name, age].compactMap { $0 }.joined(separator: " · ")
    }
}
