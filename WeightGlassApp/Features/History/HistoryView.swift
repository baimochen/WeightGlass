import SwiftData
import SwiftUI
import WeightCore

struct HistoryView: View {
    private enum MetricFilter: String, CaseIterable, Identifiable {
        case all
        case withBodyFat
        case withMeasurements
        case withNote

        var id: String { rawValue }

        var title: String {
            switch self {
            case .all: "全部记录"
            case .withBodyFat: "仅含体脂率"
            case .withMeasurements: "仅含身体围度"
            case .withNote: "仅含备注"
            }
        }
    }

    @Environment(AppPreferences.self) private var preferences
    @Environment(\.modelContext) private var modelContext

    let storedEntries: [StoredBodyEntry]
    let customTags: [StoredCustomTag]
    let onSelectEntry: (StoredBodyEntry) -> Void
    let onQuickLog: () -> Void

    @State private var searchText = ""
    @State private var selectedTagFilter: String?
    @State private var selectedRange: TimeRangeFilter = .allTime
    @State private var metricFilter: MetricFilter = .all

    private var availableTags: [TagDefinition] {
        TagCatalog.allTags(customTags: customTags)
    }

    private var hasActiveFilter: Bool {
        selectedTagFilter != nil || selectedRange != .allTime || metricFilter != .all || !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var filteredEntries: [StoredBodyEntry] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let cutoff = selectedRange.startDate(relativeTo: Date())

        return storedEntries.filter { entry in
            let domain = entry.toDomain()

            if let cutoff, domain.recordedAt < cutoff {
                return false
            }

            if let selectedTagFilter, !domain.tagNames.contains(selectedTagFilter) {
                return false
            }

            switch metricFilter {
            case .all:
                break
            case .withBodyFat:
                if domain.bodyFatPercent == nil { return false }
            case .withMeasurements:
                if domain.measurements == nil || domain.measurements?.isEmpty == true { return false }
            case .withNote:
                if domain.note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return false }
            }

            if !query.isEmpty {
                let tagsText = domain.tagNames.joined(separator: " ")
                let matchesQuery = domain.note.localizedCaseInsensitiveContains(query) ||
                    tagsText.localizedCaseInsensitiveContains(query)
                if !matchesQuery { return false }
            }

            return true
        }
    }

    private var groupedSections: [(monthKey: String, entries: [StoredBodyEntry])] {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_Hans")
        formatter.dateFormat = "yyyy年M月"

        var buckets: [(monthKey: String, entries: [StoredBodyEntry])] = []
        for entry in filteredEntries {
            let key = formatter.string(from: entry.recordedAt)
            if let lastIndex = buckets.indices.last, buckets[lastIndex].monthKey == key {
                buckets[lastIndex].entries.append(entry)
            } else {
                buckets.append((monthKey: key, entries: [entry]))
            }
        }
        return buckets
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if !storedEntries.isEmpty {
                    tagFilterBar
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                }

                Group {
                    if filteredEntries.isEmpty {
                        ContentUnavailableView {
                            Label(storedEntries.isEmpty ? "暂无记录" : "未找到匹配记录", systemImage: "scalemass")
                        } description: {
                            Text(storedEntries.isEmpty ? "点击右上角 + 记下第一笔体重。" : "尝试更换关键词或清除当前筛选条件。")
                        } actions: {
                            if hasActiveFilter {
                                Button("重置筛选") {
                                    resetFilters()
                                }
                                .buttonStyle(.glass)
                            }
                        }
                    } else {
                        List {
                            ForEach(groupedSections, id: \.monthKey) { section in
                                Section {
                                    ForEach(section.entries) { entry in
                                        Button {
                                            onSelectEntry(entry)
                                        } label: {
                                            entryRow(entry)
                                        }
                                        .buttonStyle(.plain)
                                    }
                                    .onDelete { offsets in
                                        deleteEntries(in: section.entries, at: offsets)
                                    }
                                } header: {
                                    HStack {
                                        Text(section.monthKey)
                                        Spacer()
                                        Text("\(section.entries.count) 条")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                        .listStyle(.insetGrouped)
                    }
                }
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("历史记录")
            .searchable(text: $searchText, prompt: "搜索备注或标签")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Picker("时间范围", selection: $selectedRange) {
                            ForEach(TimeRangeFilter.allCases) { range in
                                Text(range.localizedTitle).tag(range)
                            }
                        }

                        Picker("记录维度", selection: $metricFilter) {
                            ForEach(MetricFilter.allCases) { filter in
                                Text(filter.title).tag(filter)
                            }
                        }

                        if hasActiveFilter {
                            Divider()
                            Button("重置所有筛选", role: .destructive) {
                                resetFilters()
                            }
                        }
                    } label: {
                        let isConditionFiltered = selectedRange != .allTime || metricFilter != .all
                        Image(systemName: isConditionFiltered ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
                    }
                    .buttonStyle(.glass)
                }

                ToolbarSpacer(.flexible, placement: .topBarTrailing)

                ToolbarItem(placement: .primaryAction) {
                    Button(action: onQuickLog) {
                        Image(systemName: "plus")
                    }
                    .buttonStyle(.glassProminent)
                    .tint(.teal)
                }
            }
        }
    }

    private var tagFilterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                let isAllSelected = selectedTagFilter == nil
                Button {
                    withAnimation(.snappy) {
                        selectedTagFilter = nil
                    }
                } label: {
                    Text("全部标签")
                        .font(.caption.weight(isAllSelected ? .semibold : .regular))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(
                            isAllSelected ? Color.teal.opacity(0.2) : Color(.secondarySystemGroupedBackground),
                            in: .capsule
                        )
                        .foregroundStyle(isAllSelected ? .teal : .primary)
                }
                .buttonStyle(.plain)

                ForEach(availableTags) { tag in
                    let isSelected = selectedTagFilter == tag.title
                    Button {
                        withAnimation(.snappy) {
                            selectedTagFilter = isSelected ? nil : tag.title
                        }
                    } label: {
                        Label(tag.title, systemImage: tag.systemImage)
                            .font(.caption.weight(isSelected ? .semibold : .regular))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(
                                isSelected ? Color.teal.opacity(0.2) : Color(.secondarySystemGroupedBackground),
                                in: .capsule
                            )
                            .foregroundStyle(isSelected ? .teal : .primary)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func entryRow(_ entry: StoredBodyEntry) -> some View {
        let domain = entry.toDomain()
        let unit = preferences.weightUnit

        return VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(unit.format(domain.weightKg))
                    .font(.headline.monospacedDigit())

                if let fat = domain.bodyFatPercent {
                    Text("体脂 \(String(format: "%.1f%%", fat))")
                        .font(.caption.weight(.medium))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(.teal.opacity(0.14), in: .capsule)
                        .foregroundStyle(.teal)
                }

                Spacer()

                Text(domain.recordedAt.formatted(.dateTime.month().day().hour().minute()))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if let measurements = domain.measurements, !measurements.isEmpty {
                let summary = measurements
                    .nonEmptyItems(unit: preferences.lengthUnit)
                    .map { "\($0.label) \($0.formattedValue)" }
                    .joined(separator: " · ")
                Text(summary)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if !domain.tagNames.isEmpty || !domain.note.isEmpty {
                HStack(spacing: 6) {
                    ForEach(domain.tagNames, id: \.self) { tagName in
                        Text(tagName)
                            .font(.caption2)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Color(.tertiarySystemFill), in: .capsule)
                    }
                    if !domain.note.isEmpty {
                        Text(domain.note)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
            }
        }
        .padding(.vertical, 4)
    }

    private func deleteEntries(in sectionEntries: [StoredBodyEntry], at offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(sectionEntries[index])
        }
        try? modelContext.save()
    }

    private func resetFilters() {
        searchText = ""
        selectedTagFilter = nil
        selectedRange = .allTime
        metricFilter = .all
    }
}
