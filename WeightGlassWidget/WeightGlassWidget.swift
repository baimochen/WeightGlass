import SwiftUI
import WeightCore
import WidgetKit

struct WeightTimelineEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot
}

struct WeightWidgetProvider: TimelineProvider {
    func placeholder(in context: Context) -> WeightTimelineEntry {
        WeightTimelineEntry(
            date: Date(),
            snapshot: WidgetSnapshot(
                trendWeightKg: 65.2,
                latestRawWeightKg: 65.5,
                sevenDayDeltaKg: -0.4,
                bodyFatPercent: 18.6,
                unitRawValue: WeightUnit.kilograms.rawValue
            )
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (WeightTimelineEntry) -> Void) {
        completion(WeightTimelineEntry(date: Date(), snapshot: loadSnapshot()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<WeightTimelineEntry>) -> Void) {
        let entry = WeightTimelineEntry(date: Date(), snapshot: loadSnapshot())
        let nextRefresh = Calendar.current.date(byAdding: .hour, value: 4, to: Date()) ?? Date()
        completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
    }

    private func loadSnapshot() -> WidgetSnapshot {
        let defaults = UserDefaults(suiteName: SharedStorageConstants.appGroupID) ?? .standard
        guard
            let data = defaults.data(forKey: SharedStorageConstants.snapshotKey),
            let decoded = try? JSONDecoder().decode(WidgetSnapshot.self, from: data)
        else {
            return WidgetSnapshot()
        }
        return decoded
    }
}

/// 适配 iOS 26 桌面「透明（Clear）」与「色调（Tinted）」液态玻璃小组件
struct WeightGlassWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var renderingMode

    let entry: WeightTimelineEntry

    private var unit: WeightUnit {
        WeightUnit(rawValue: entry.snapshot.unitRawValue) ?? .kilograms
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: "scalemass.fill")
                    .widgetAccentedRenderingMode(.accentedDesaturated)
                    .foregroundStyle(.teal)
                Text("平滑趋势")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
            }

            Spacer(minLength: 0)

            if let trendKg = entry.snapshot.trendWeightKg {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(unit.format(trendKg, includeUnit: false))
                        .font(.system(size: family == .systemSmall ? 30 : 34, weight: .bold, design: .rounded))
                        .widgetAccentable()
                    Text(unit.symbol)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }

                if let delta = entry.snapshot.sevenDayDeltaKg {
                    Text("7日趋势 \(unit.format(delta, signed: true))")
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(renderingMode == .fullColor ? .teal : .secondary)
                }

                if family == .systemMedium {
                    HStack(spacing: 12) {
                        if let rawKg = entry.snapshot.latestRawWeightKg {
                            Text("最近秤重 \(unit.format(rawKg))")
                        }
                        if let fat = entry.snapshot.bodyFatPercent {
                            Text("体脂 \(String(format: "%.1f%%", fat))")
                        }
                    }
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                }
            } else {
                Text("打开记录第一笔体重")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .containerBackground(for: .widget) {
            Color(.systemBackground)
        }
    }
}

@main
struct WeightGlassWidget: Widget {
    let kind: String = "WeightGlassWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: WeightWidgetProvider()) { entry in
            WeightGlassWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("体重趋势")
        .description("在主屏幕查看平滑趋势体重与 7 日变化，支持 iOS 26 液态玻璃模式。")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
