import SwiftUI

struct InspectorView: View {
    let monitor: Monitor

    var body: some View {
        if let proc = monitor.inspected {
            details(proc)
        } else {
            ContentUnavailableView(L("Jarayon tanlanmagan", "Nothing selected"), systemImage: "sidebar.right",
                                   description: Text(L("Tafsilotlarni körish uchun röyxatdan birini tanlang.", "Choose an item to see its details.")))
        }
    }

    private func details(_ proc: Proc) -> some View {
        Form {
            Section {
                HStack(spacing: 12) {
                    ProcessIcon(proc: proc, size: 44)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(proc.name).font(.title3.weight(.semibold)).lineLimit(2).textSelection(.enabled)
                        if monitor.inspectedIsRunning {
                            Badge(text: L("Ishlayapti", "Running"), color: .green)
                        } else {
                            Badge(text: L("Tugagan", "Ended"))
                        }
                    }
                }
            }
            Section {
                row("PID", String(proc.pid))
                if let started = proc.started, monitor.inspectedIsRunning { row(L("Ishlagan vaqti", "Running for"), durationText(since: started)) }
                row("CPU", cpuText(proc.cpu)).help(L("Bir nechta yadroda 100% dan oshishi mumkin", "Can exceed 100% on several cores"))
                row(L("Xotira", "Memory"), memoryText(proc.bytes))
            }
            if !proc.directory.isEmpty {
                Section(L("Ish papkasi", "Working folder")) {
                    Text((proc.directory as NSString).abbreviatingWithTildeInPath).textSelection(.enabled).font(.callout)
                    Button(L("Finder’da ochish", "Show in Finder")) { openFolder(proc) }
                }
            }
            let rows = portRows([proc])
            if !rows.isEmpty {
                Section(L("Portlar", "Ports")) {
                    ForEach(rows) { port in
                        HStack(spacing: 8) {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(verbatim: "\(port.port)").monospacedDigit().fontWeight(.medium)
                                Text(verbatim: "\(port.proto) · \(port.address)").font(.caption).foregroundStyle(.secondary).lineLimit(1)
                            }
                            Spacer()
                            if let url = port.socket.url, monitor.inspectedIsRunning {
                                Button { NSWorkspace.shared.open(url) } label: { Image(systemName: "safari") }
                                    .help(L("Brauzerda ochish", "Open in browser")).accessibilityLabel(L("Brauzerda ochish", "Open in browser"))
                            }
                            Button { monitor.copy(port.socket.url?.absoluteString ?? port.socket.endpoint) } label: { Image(systemName: "doc.on.doc") }
                                .help(L("Nusxalash", "Copy")).accessibilityLabel(L("Nusxalash", "Copy"))
                        }
                        .buttonStyle(.borderless)
                    }
                }
            }
            if monitor.inspectedIsRunning {
                Section {
                    Button(L("Jarayonni töxtatish…", "Stop Process…"), role: .destructive) { monitor.stopCandidate = proc }
                        .disabled(!proc.canStop)
                } footer: {
                    if !proc.canStop {
                        Text(L("Bu tizim yoki boshqa foydalanuvchi jarayoni, Runmen uni töxtatmaydi.", "This belongs to the system or another user, so Runmen will not stop it."))
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .formStyle(.grouped)
    }

    private func row(_ title: String, _ value: String) -> some View {
        LabeledContent(title) { Text(verbatim: value).monospacedDigit().textSelection(.enabled) }
    }
}
