import Charts
import SwiftUI

struct ResourcesPage: View {
    let monitor: Monitor
    @State private var minutes = 5
    @State private var hovered: Date? // shared, so all charts show the same moment

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                let now = monitor.readings.last
                let end = now?.sample.date ?? Date()
                let start = end.addingTimeInterval(Double(-minutes * 60))
                let shown = monitor.readings.filter { $0.sample.date >= start }
                LoadChart(title: "CPU", symbol: "cpu", color: .cpu, now: now?.sample.cpu, detail: L("Barcha yadrolarning örtacha yuki", "Average load of all cores"),
                          missing: L("Keyingi ölchov kutilmoqda…", "Waiting for the next measurement…"), points: points(shown, \.cpu), range: start...end, hovered: $hovered)
                LoadChart(title: "GPU", symbol: "square.stack.3d.up", color: .gpu, now: now?.sample.gpu, detail: L("Eng band grafik protsessor", "The busiest graphics processor"),
                          missing: L("Bu Mac GPU yukini bildirmayapti", "This Mac does not report GPU load"), points: points(shown, \.gpu), range: start...end, hovered: $hovered)
                LoadChart(title: "RAM", symbol: "memorychip", color: .ram, now: now?.sample.ram, detail: memoryDetail(now?.sample),
                          missing: L("Xotira ma’lumoti yöq", "No memory reading"), points: points(shown, \.ram), range: start...end, hovered: $hovered)
                cost(now)
            }
            .padding(20)
        }
        .toolbar {
            ToolbarItem {
                Picker(L("Davr", "Period"), selection: $minutes) {
                    ForEach([1, 5, 15], id: \.self) { Text(L("\($0) daq", "\($0) min")).tag($0) }
                }.pickerStyle(.segmented)
            }
        }
    }

    private func memoryDetail(_ sample: Sample?) -> String {
        guard let sample, sample.total > 0 else { return "" }
        let used = memoryText(Int64(sample.used)), total = memoryText(Int64(sample.total))
        return L("\(total) dan \(used) band", "\(used) of \(total) in use")
    }

    private func cost(_ reading: Reading?) -> some View {
        HStack(spacing: 20) {
            Label(L("Runmen’ning özi", "Runmen itself"), systemImage: "leaf").foregroundStyle(.secondary)
            Spacer()
            LabeledContent("CPU") { Text(reading?.appCPU.map(cpuText) ?? "—").monospacedDigit() }
                .help(L("Bitta yadroga nisbatan", "Share of one core"))
            LabeledContent("RAM") { Text(reading.map { memoryText(Int64($0.appRAM)) } ?? "—").monospacedDigit() }
        }
        .font(.callout).padding(14).card()
    }
}

private struct LoadChart: View {
    let title, symbol: String
    let color: Color
    let now: Double?
    let detail, missing: String
    let points: [Point]
    let range: ClosedRange<Date>
    @Binding var hovered: Date?

    private var marked: Point? {
        guard let hovered, let nearest = points.min(by: { abs($0.date.timeIntervalSince(hovered)) < abs($1.date.timeIntervalSince(hovered)) }),
              abs(nearest.date.timeIntervalSince(hovered)) < range.upperBound.timeIntervalSince(range.lowerBound) / 12 else { return nil }
        return nearest
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Label { Text(title) } icon: { Image(systemName: symbol).foregroundStyle(color) }.font(.headline)
                Text(detail).font(.callout).foregroundStyle(.secondary)
                Spacer()
                if let marked {
                    Text(marked.date, format: .dateTime.hour(.twoDigits(amPM: .omitted)).minute().second()).font(.callout).monospacedDigit().foregroundStyle(.secondary)
                }
                Text(percentText(marked?.value ?? now)).font(.system(.title, design: .rounded).weight(.semibold)).monospacedDigit()
            }
            if points.isEmpty {
                Text(missing).foregroundStyle(.secondary).frame(maxWidth: .infinity, minHeight: 130)
            } else {
                chart
            }
        }
        .padding(16).card()
    }

    private var chart: some View {
        Chart {
            ForEach(points) { point in
                AreaMark(x: .value(L("Vaqt", "Time"), point.date), y: .value(title, point.value), series: .value("", point.segment))
                    .foregroundStyle(color.opacity(0.14))
                LineMark(x: .value(L("Vaqt", "Time"), point.date), y: .value(title, point.value), series: .value("", point.segment))
                    .foregroundStyle(color).lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
            }
            if let marked {
                RuleMark(x: .value("", marked.date)).foregroundStyle(.secondary.opacity(0.5)).lineStyle(StrokeStyle(lineWidth: 1))
                PointMark(x: .value("", marked.date), y: .value("", marked.value)).foregroundStyle(color).symbolSize(70)
            }
        }
        .chartYScale(domain: 0...100)
        .chartXScale(domain: range)
        .chartYAxis {
            AxisMarks(values: [0, 50, 100]) { value in
                AxisGridLine().foregroundStyle(.quaternary)
                AxisValueLabel { if let n = value.as(Int.self) { Text("\(n)%").monospacedDigit() } }
            }
        }
        .chartXAxis {
            AxisMarks(values: timeTicks(range)) { value in
                AxisValueLabel(anchor: .top) {
                    if let date = value.as(Date.self) {
                        let time = Date.FormatStyle.dateTime.hour(.twoDigits(amPM: .omitted)).minute()
                        Text(date, format: range.upperBound.timeIntervalSince(range.lowerBound) > 60 ? time : time.second()).monospacedDigit()
                    }
                }.foregroundStyle(Color.secondary)
            }
        }
        .chartOverlay { proxy in
            GeometryReader { geometry in
                Rectangle().fill(.clear).contentShape(Rectangle()).onContinuousHover { phase in
                    guard case let .active(location) = phase, let plot = proxy.plotFrame else { hovered = nil; return }
                    hovered = proxy.value(atX: location.x - geometry[plot].minX, as: Date.self)
                }
            }
        }
        .frame(height: 130)
        .accessibilityLabel(title).accessibilityValue(percentText(now))
    }
}
