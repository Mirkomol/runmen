import AppKit
import ServiceManagement
import SwiftUI

enum Page: String, CaseIterable, Identifiable {
    case overview, resources, history, ports, processes
    var id: Self { self }

    var title: String {
        switch self {
        case .overview: "Localhost"
        case .resources: L("Resurslar", "Resources")
        case .history: L("Portlar tarixi", "Port History")
        case .ports: L("Barcha portlar", "All Ports")
        case .processes: L("Jarayonlar", "Processes")
        }
    }

    var symbol: String {
        switch self {
        case .overview: "globe"
        case .resources: "waveform.path.ecg"
        case .history: "clock.arrow.circlepath"
        case .ports: "point.3.connected.trianglepath.dotted"
        case .processes: "square.stack.3d.up"
        }
    }

    var shortcut: KeyEquivalent { KeyEquivalent(Character(String(Page.allCases.firstIndex(of: self)! + 1))) }
}

// MARK: - Main window

struct MainView: View {
    @Bindable var monitor: Monitor
    @AppStorage("page") private var page = Page.overview
    @AppStorage("inspector") private var inspector = false
    @State private var query = ""
    @State private var keepQuery = false

    var body: some View {
        NavigationSplitView {
            List(selection: Binding(get: { page }, set: { if let new = $0 { page = new } })) {
                Section(L("Kuzatuv", "Monitor")) { ForEach([Page.overview, .resources, .history], content: link) }
                Section(L("Batafsil", "Details")) { ForEach([Page.ports, .processes], content: link) }
            }
            .navigationSplitViewColumnWidth(min: 180, ideal: 210, max: 300)
            .safeAreaInset(edge: .bottom) { StatusLine(monitor: monitor) }
        } detail: {
            detail
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .safeAreaInset(edge: .top, spacing: 0) { if let problem = monitor.problem { banner(problem) } }
                .overlay(alignment: .bottom) {
                    if let notice = monitor.notice { NoticeView(text: notice).transition(.move(edge: .bottom).combined(with: .opacity)) }
                }
                .animation(.smooth(duration: 0.25), value: monitor.notice)
                .navigationTitle(page.title)
                .toolbar { controls }
                .inspector(isPresented: $inspector) {
                    InspectorView(monitor: monitor).inspectorColumnWidth(min: 250, ideal: 280, max: 380)
                }
        }
        // One search field for the whole window. With one per page, AppKit finds two
        // in the toolbar while pages change and ends the app.
        .searchable(text: $query, prompt: L("Port, loyiha yoki PID", "Port, project or PID"))
        .onChange(of: page) { if keepQuery { keepQuery = false } else { query = "" } }
        .onChange(of: query) {
            guard page == .resources, !query.isEmpty else { return }
            keepQuery = true // the charts have nothing to search, so the servers are
            page = .overview
        }
        .alert(L("“\(monitor.stopCandidate?.name ?? "")” töxtatilsinmi?", "Stop “\(monitor.stopCandidate?.name ?? "")”?"),
               isPresented: Binding(get: { monitor.stopCandidate != nil }, set: { if !$0 { monitor.stopCandidate = nil } }),
               presenting: monitor.stopCandidate) { proc in
            Button(L("Töxtatish", "Stop"), role: .destructive) { Task { await monitor.stop(proc) } }
            Button(L("Bekor qilish", "Cancel"), role: .cancel) {}
        } message: { proc in
            Text(stopMessage(proc))
        }
    }

    private func link(_ page: Page) -> some View {
        Label(page.title, systemImage: page.symbol).tag(page)
            .badge(page == .overview ? monitor.servers.count : 0)
    }

    @ViewBuilder private var detail: some View {
        switch page {
        case .overview: Overview(monitor: monitor, page: $page, inspector: $inspector, query: query)
        case .resources: ResourcesPage(monitor: monitor)
        case .history: HistoryTable(monitor: monitor, inspector: $inspector, query: query)
        case .ports: PortsTable(monitor: monitor, inspector: $inspector, query: query)
        case .processes: ProcessesTable(monitor: monitor, inspector: $inspector, query: query)
        }
    }

    @ToolbarContentBuilder private var controls: some ToolbarContent {
        ToolbarItemGroup {
            Button { monitor.paused.toggle() } label: {
                Label(monitor.paused ? L("Davom ettirish", "Resume") : L("Pauza", "Pause"), systemImage: monitor.paused ? "play.fill" : "pause.fill")
            }
            .help(monitor.paused ? L("Kuzatuvni davom ettirish", "Resume monitoring") : L("Kuzatuvni töxtatib turish", "Pause monitoring"))
            Button { Task { await monitor.refresh() } } label: { Label(L("Yangilash", "Refresh"), systemImage: "arrow.clockwise") }
                .help(L("Yangilash (⌘R)", "Refresh (⌘R)"))
        }
        ToolbarItem {
            Button { inspector.toggle() } label: { Label(L("Tafsilotlar", "Details"), systemImage: "sidebar.right") }
                .help(L("Tafsilotlar paneli (⌥⌘I)", "Details panel (⌥⌘I)"))
        }
    }

    private func banner(_ text: String) -> some View {
        HStack {
            Label(text, systemImage: "exclamationmark.triangle.fill").symbolRenderingMode(.multicolor)
            Spacer()
            Button(L("Qayta urinish", "Try Again")) { monitor.schedule() }
        }
        .padding(.horizontal, 16).padding(.vertical, 10).background(.bar)
    }

    private func stopMessage(_ proc: Proc) -> String {
        var lines = ["PID \(proc.pid)" + (proc.directory.isEmpty ? "" : " · \((proc.directory as NSString).abbreviatingWithTildeInPath)")]
        if !proc.ports.isEmpty { lines.append(L("Yopiladigan portlar: \(proc.portList)", "Ports that will close: \(proc.portList)")) }
        lines.append(L("Dastur yopiladi va undagi saqlanmagan ish yöqolishi mumkin.", "The program will close, and unsaved work in it may be lost."))
        return lines.joined(separator: "\n")
    }
}

private struct StatusLine: View {
    let monitor: Monitor

    var body: some View {
        HStack(spacing: 7) {
            Circle().fill(monitor.problem != nil ? Color.red : monitor.paused ? Color.orange : Color.green).frame(width: 7, height: 7).accessibilityHidden(true)
            Text(monitor.problem != nil ? L("Uzildi", "Disconnected") : monitor.paused ? L("Pauzada", "Paused") : L("Jonli", "Live"))
            if let updated = monitor.updated {
                Text(updated, format: .dateTime.hour(.twoDigits(amPM: .omitted)).minute().second()).monospacedDigit().foregroundStyle(.tertiary)
            }
            Spacer()
        }
        .font(.callout).foregroundStyle(.secondary).padding(.horizontal, 18).padding(.vertical, 12)
    }
}

// MARK: - Menu bar

struct MenuBarView: View {
    let monitor: Monitor
    @Environment(\.openWindow) private var openWindow
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Runmen").font(.headline)
                Spacer()
                let last = monitor.readings.last?.sample
                Text("CPU \(percentText(last?.cpu))   RAM \(percentText(last?.ram))").font(.callout).monospacedDigit().foregroundStyle(.secondary)
            }
            Divider()
            if monitor.servers.isEmpty {
                Text(monitor.updated == nil ? L("Ölchanyapti…", "Measuring…") : L("Veb-server ishlamayapti", "No web servers are running"))
                    .foregroundStyle(.secondary).frame(maxWidth: .infinity, minHeight: 60)
            } else {
                // Long lists scroll; short ones keep the panel small.
                ScrollView {
                    VStack(spacing: 2) { ForEach(monitor.servers) { MenuBarRow(monitor: monitor, server: $0) } }
                }
                .frame(height: min(CGFloat(monitor.servers.count) * 42, 340))
            }
            Divider()
            HStack {
                Button(L("Runmen oynasi", "Open Runmen")) {
                    dismiss()
                    openWindow(id: "main")
                    NSApp.activate()
                }
                Spacer()
                Button(L("Chiqish", "Quit")) { NSApp.terminate(nil) }
            }
        }
        .padding(14).frame(width: 320)
        .task { await monitor.refresh() }
    }
}

private struct MenuBarRow: View {
    let monitor: Monitor
    let server: WebServer
    @State private var hovering = false

    var body: some View {
        HStack(spacing: 9) {
            Button { NSWorkspace.shared.open(server.url) } label: {
                HStack(spacing: 9) {
                    ProcessIcon(proc: server.proc, size: 26)
                    Text(server.title).lineLimit(1)
                    Spacer()
                    Text(verbatim: ":\(server.socket.port)").monospacedDigit().foregroundStyle(.secondary)
                }.contentShape(Rectangle())
            }
            .help(L("Brauzerda ochish", "Open in browser"))
            Button { monitor.copy(server.url.absoluteString) } label: { Image(systemName: "doc.on.doc") }
                .help(L("Manzilni nusxalash", "Copy address")).accessibilityLabel(L("Manzilni nusxalash", "Copy address"))
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 8).frame(height: 40)
        .background(Color.primary.opacity(hovering ? 0.08 : 0), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .onHover { hovering = $0 }
    }
}

// MARK: - Settings

struct SettingsView: View {
    let monitor: Monitor
    @AppStorage("appearance") private var appearance = "auto"
    @AppStorage("interval") private var interval = 5.0
    @AppStorage("menuBar") private var menuBar = true
    @State private var atLogin = SMAppService.mainApp.status == .enabled
    @State private var problem: String?

    var body: some View {
        Form {
            Section {
                Picker(L("Til", "Language"), selection: Binding(get: { Words.shared.language }, set: { Words.shared.language = $0 })) { ForEach(Language.allCases) { Text($0.title).tag($0) } }
                Picker(L("Körinish", "Appearance"), selection: $appearance) {
                    Text(L("Tizimdagidek", "System")).tag("auto")
                    Text(L("Yorugʻ", "Light")).tag("light")
                    Text(L("Tungi", "Dark")).tag("dark")
                }
            }
            Section {
                Picker(L("Yangilanish oraligʻi", "Refresh every"), selection: $interval) {
                    ForEach([2.0, 5, 15, 30], id: \.self) { Text(L("\(Int($0)) soniya", "\(Int($0)) seconds")).tag($0) }
                }
            } footer: {
                Text(L("Oyna körinmay turganda batareyani tejash uchun 30 soniyada bir ölchanadi.", "While the window is hidden, it measures every 30 seconds to spare the battery.")).foregroundStyle(.secondary)
            }
            Section {
                Toggle(L("Menyu satrida körsatish", "Show in the menu bar"), isOn: $menuBar)
                Toggle(L("Mac yonganda ishga tushsin", "Start when you log in"), isOn: $atLogin)
            } footer: {
                Text(problem ?? L("Menyu satrida turganda Runmen oynasi yopilsa ham ishlayveradi.", "While in the menu bar, Runmen keeps running after its window closes."))
                    .foregroundStyle(problem == nil ? Color.secondary : Color.red)
            }
        }
        .formStyle(.grouped).frame(width: 440).fixedSize()
        .onChange(of: interval) { monitor.schedule() }
        .onChange(of: appearance) { applyAppearance() }
        .onChange(of: atLogin) { _, on in
            let service = SMAppService.mainApp
            guard on != (service.status == .enabled) else { return }
            do {
                if on { try service.register() } else { try service.unregister() }
                problem = nil
            } catch {
                problem = error.localizedDescription
                atLogin = service.status == .enabled
            }
        }
    }
}

@MainActor func applyAppearance() {
    switch UserDefaults.standard.string(forKey: "appearance") {
    case "light": NSApp.appearance = NSAppearance(named: .aqua)
    case "dark": NSApp.appearance = NSAppearance(named: .darkAqua)
    default: NSApp.appearance = nil
    }
}

// MARK: - Application

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let monitor = Monitor()

    func applicationDidFinishLaunching(_: Notification) {
        NSWindow.allowsAutomaticWindowTabbing = false
        applyAppearance()
        #if CLICK_TEST
        clickTest()
        #endif
    }

    // In the menu bar, Runmen goes on keeping the port history.
    func applicationShouldTerminateAfterLastWindowClosed(_: NSApplication) -> Bool {
        UserDefaults.standard.object(forKey: "menuBar") as? Bool == false
    }

    func applicationWillTerminate(_: Notification) { monitor.shutDown() }
}

@main
struct RunmenApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate
    @AppStorage("menuBar") private var menuBar = true
    @AppStorage("page") private var page = Page.overview
    @AppStorage("inspector") private var inspector = false

    var body: some Scene {
        Window("Runmen", id: "main") {
            MainView(monitor: delegate.monitor).frame(minWidth: 760, minHeight: 480)
        }
        .defaultSize(width: 1120, height: 740)
        .commands {
            SidebarCommands()
            CommandGroup(replacing: .help) {
                Link(L("Runmen GitHub’da", "Runmen on GitHub"), destination: URL(string: "https://github.com/Mirkomol/runmen")!)
            }
            CommandGroup(after: .textEditing) {
                Button(L("Qidirish", "Find"), action: focusSearch).keyboardShortcut("f")
            }
            CommandGroup(before: .sidebar) {
                ForEach(Page.allCases) { item in Button(item.title) { page = item }.keyboardShortcut(item.shortcut) }
                Divider()
                Button(L("Yangilash", "Refresh")) { Task { await delegate.monitor.refresh() } }.keyboardShortcut("r")
                Button(inspector ? L("Tafsilotlarni yashirish", "Hide Details") : L("Tafsilotlarni körsatish", "Show Details")) { inspector.toggle() }
                    .keyboardShortcut("i", modifiers: [.command, .option])
                Divider()
            }
        }

        MenuBarExtra(isInserted: $menuBar) {
            MenuBarView(monitor: delegate.monitor)
        } label: {
            Image(systemName: "waveform.path.ecg")
            if !delegate.monitor.servers.isEmpty { Text(verbatim: "\(delegate.monitor.servers.count)") }
        }
        .menuBarExtraStyle(.window)

        Settings { SettingsView(monitor: delegate.monitor) }
    }

    // SwiftUI can only focus a search field itself from macOS 15 on.
    private func focusSearch() {
        let window = NSApp.windows.first { $0.isMainWindowOfApp }
        window?.makeKeyAndOrderFront(nil)
        window?.toolbar?.items.compactMap { $0 as? NSSearchToolbarItem }.first?.beginSearchInteraction()
    }
}
