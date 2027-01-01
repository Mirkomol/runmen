import SwiftUI

struct ProcessCell: View {
    let proc: Proc

    var body: some View {
        HStack(spacing: 7) {
            ProcessIcon(proc: proc)
            Text(proc.name).lineLimit(1)
            if !proc.folder.isEmpty, proc.folder != proc.name {
                Text(proc.folder).foregroundStyle(.secondary).lineLimit(1)
            }
        }
    }
}

// MARK: - Ports

struct PortsTable: View {
    enum Kind: String, CaseIterable, Identifiable { case all, tcp = "TCP", udp = "UDP"; var id: Self { self } }

    let monitor: Monitor
    @Binding var inspector: Bool
    let query: String
    @State private var kind = Kind.all
    @State private var localOnly = false
    @State private var order = [KeyPathComparator(\PortRow.port)]
    @State private var selection: PortRow.ID?

    private var rows: [PortRow] {
        monitor.ports.filter { (kind == .all || $0.proto == kind.rawValue) && (!localOnly || $0.socket.local) && $0.matches(query) }.sorted(using: order)
    }

    var body: some View {
        let rows = rows
        Table(rows, selection: $selection, sortOrder: $order) {
            TableColumn("Port", value: \.port) { Text(verbatim: "\($0.port)").monospacedDigit().fontWeight(.semibold) }.width(min: 55, ideal: 65, max: 90)
            TableColumn(L("Jarayon", "Process"), value: \.name) { ProcessCell(proc: $0.proc) }.width(min: 150, ideal: 250)
            TableColumn(L("Manzil", "Address"), value: \.address) { row in
                Text(row.socket.isAnyInterface ? L("Barcha interfeyslar", "All interfaces") + " · \(row.socket.family)" : row.address)
                    .foregroundStyle(.secondary).help("\(row.address) · \(row.socket.family)")
            }.width(min: 90, ideal: 185)
            TableColumn(L("Protokol", "Protocol"), value: \.proto) { row in
                Text(row.socket.web.isEmpty ? row.proto : "\(row.proto) · \(row.socket.web.uppercased())").foregroundStyle(.secondary)
            }.width(min: 70, ideal: 95)
            TableColumn("PID", value: \.pid) { Text(verbatim: "\($0.pid)").monospacedDigit().foregroundStyle(.secondary) }.width(min: 55, ideal: 65, max: 90)
        }
        .contextMenu(forSelectionType: PortRow.ID.self) { ids in
            if let row = rows.first(where: { ids.contains($0.id) }) {
                RowActions(monitor: monitor, proc: row.proc, url: row.socket.url, endpoint: row.socket.endpoint)
            }
        } primaryAction: { ids in
            if let row = rows.first(where: { ids.contains($0.id) }) { monitor.inspect(row.proc); inspector = true }
        }
        .overlay { EmptyList(monitor: monitor, isEmpty: rows.isEmpty, query: query) }
        .onChange(of: selection) { _, id in if let row = rows.first(where: { $0.id == id }) { monitor.inspect(row.proc) } }
        .toolbar {
            ToolbarItem {
                Picker(L("Protokol", "Protocol"), selection: $kind) {
                    ForEach(Kind.allCases) { Text($0 == .all ? L("Hammasi", "All") : $0.rawValue).tag($0) }
                }.pickerStyle(.segmented)
            }
            ToolbarItem {
                Toggle(isOn: $localOnly) { Label(L("Faqat localhost", "Localhost only"), systemImage: "house") }
                    .help(L("Faqat shu Mac’ning özi ulana oladigan portlar", "Only ports that nothing but this Mac can reach"))
            }
        }
        .navigationSubtitle(L("\(rows.count) ta", "\(rows.count) items"))
    }
}

// MARK: - Processes

struct ProcessesTable: View {
    let monitor: Monitor
    @Binding var inspector: Bool
    let query: String
    @State private var order = [KeyPathComparator(\Proc.kilobytes, order: .reverse)]
    @State private var selection: Proc.ID?

    var body: some View {
        let rows = monitor.processes.filter { $0.matches(query) }.sorted(using: order)
        Table(rows, selection: $selection, sortOrder: $order) {
            TableColumn(L("Jarayon", "Process"), value: \.name) { ProcessCell(proc: $0) }.width(min: 170, ideal: 300)
            TableColumn("CPU", value: \.cpu) { Text(cpuText($0.cpu)).monospacedDigit().frame(maxWidth: .infinity, alignment: .trailing) }.width(min: 55, ideal: 70, max: 100)
            TableColumn(L("Xotira", "Memory"), value: \.kilobytes) { Text(memoryText($0.bytes)).monospacedDigit().frame(maxWidth: .infinity, alignment: .trailing) }.width(min: 70, ideal: 85, max: 120)
            TableColumn(L("Portlar", "Ports")) { Text($0.portList).monospacedDigit().foregroundStyle(.secondary).lineLimit(1).help($0.portList) }.width(min: 70, ideal: 140)
            TableColumn("PID", value: \.pid) { Text(verbatim: "\($0.pid)").monospacedDigit().foregroundStyle(.secondary) }.width(min: 55, ideal: 65, max: 90)
        }
        .contextMenu(forSelectionType: Proc.ID.self) { ids in
            if let proc = rows.first(where: { ids.contains($0.id) }) { RowActions(monitor: monitor, proc: proc) }
        } primaryAction: { ids in
            if let proc = rows.first(where: { ids.contains($0.id) }) { monitor.inspect(proc); inspector = true }
        }
        .overlay { EmptyList(monitor: monitor, isEmpty: rows.isEmpty, query: query) }
        .onChange(of: selection) { _, id in if let proc = rows.first(where: { $0.id == id }) { monitor.inspect(proc) } }
        .navigationSubtitle(L("\(rows.count) ta", "\(rows.count) items"))
    }
}

// MARK: - History

struct HistoryTable: View {
    let monitor: Monitor
    @Binding var inspector: Bool
    let query: String
    @State private var webOnly = false
    @State private var order = [KeyPathComparator(\PortEvent.at, order: .reverse)]
    @State private var selection: PortEvent.ID?

    var body: some View {
        let rows = monitor.events.filter { (!webOnly || !$0.row.socket.web.isEmpty) && $0.row.matches(query) }.sorted(using: order)
        Table(rows, selection: $selection, sortOrder: $order) {
            TableColumn(L("Vaqt", "Time"), value: \.at) { Text($0.at, format: .dateTime.hour(.twoDigits(amPM: .omitted)).minute().second()).monospacedDigit() }.width(min: 70, ideal: 80, max: 110)
            TableColumn(L("Holat", "Change"), value: \.order) { event in
                Label(event.opened ? L("Ochildi", "Opened") : L("Yopildi", "Closed"), systemImage: event.opened ? "arrow.up.right.circle.fill" : "xmark.circle")
                    .foregroundStyle(event.opened ? Color.green : Color.secondary)
            }.width(min: 85, ideal: 100, max: 130)
            TableColumn("Port", value: \.port) { Text(verbatim: "\($0.port)").monospacedDigit().fontWeight(.semibold) }.width(min: 55, ideal: 65, max: 90)
            TableColumn(L("Jarayon", "Process"), value: \.name) { ProcessCell(proc: $0.row.proc) }.width(min: 150, ideal: 240)
            TableColumn(L("Manzil", "Address"), value: \.address) { Text($0.row.socket.endpoint).foregroundStyle(.secondary) }.width(min: 90, ideal: 150)
            TableColumn("PID", value: \.pid) { Text(verbatim: "\($0.pid)").monospacedDigit().foregroundStyle(.secondary) }.width(min: 55, ideal: 65, max: 90)
        }
        .contextMenu(forSelectionType: PortEvent.ID.self) { ids in
            if let event = rows.first(where: { ids.contains($0.id) }) {
                Button(L("Manzilni nusxalash", "Copy Address")) { monitor.copy(event.row.socket.endpoint) }
                Button(L("PID’ni nusxalash", "Copy PID")) { monitor.copy(String(event.pid)) }
            }
        } primaryAction: { ids in
            if let event = rows.first(where: { ids.contains($0.id) }) { monitor.inspect(event.row.proc); inspector = true }
        }
        .overlay {
            if monitor.events.isEmpty {
                ContentUnavailableView(L("Tarix hozircha bösh", "No history yet"), systemImage: "clock.arrow.circlepath",
                                       description: Text(L("Port ochilsa yoki yopilsa, shu yerda körinadi. Oxirgi 500 ta hodisa Runmen yopilguncha saqlanadi.",
                                                           "Ports that open or close appear here. The last 500 are kept until Runmen quits.")))
            } else {
                EmptyList(monitor: monitor, isEmpty: rows.isEmpty, query: query)
            }
        }
        .onChange(of: selection) { _, id in if let event = rows.first(where: { $0.id == id }) { monitor.inspect(event.row.proc) } }
        .toolbar {
            ToolbarItem {
                Toggle(isOn: $webOnly) { Label(L("Faqat veb-serverlar", "Web servers only"), systemImage: "globe") }
                    .help(L("Faqat veb-serverlar", "Web servers only"))
            }
        }
        .navigationSubtitle(L("\(rows.count) ta hodisa", "\(rows.count) events"))
    }
}

struct EmptyList: View {
    let monitor: Monitor
    let isEmpty: Bool
    let query: String

    var body: some View {
        if isEmpty {
            if monitor.updated == nil {
                if monitor.problem == nil { ProgressView().controlSize(.large) }
            } else if query.isEmpty {
                ContentUnavailableView(L("Mos natija yöq", "Nothing matches"), systemImage: "line.3.horizontal.decrease.circle",
                                       description: Text(L("Filtrlarni özgartirib köring.", "Try changing the filters.")))
            } else {
                ContentUnavailableView(L("“\(query)” topilmadi", "No results for “\(query)”"), systemImage: "magnifyingglass")
            }
        }
    }
}
