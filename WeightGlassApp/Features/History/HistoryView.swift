import SwiftData
import SwiftUI
import WeightCore

struct HistoryView: View {
    @Environment(AppPreferences.self) private var preferences
    @Environment(\.modelContext) private var modelContext

    let storedEntries: [StoredBodyEntry]
    let onSelectEntry: (StoredBodyEntry) -> Void
    let onQuickLog: () -> Void

    @State private var searchText = ""

    private var filteredEntries: [StoredBodyEntry] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return storedEntries }
        return storedEntries.filter { entry in
            let tagsText = entry.tagRawValues
                .compactMap(ContextTag.init(rawValue:))
                .map(\.localizedTitle)
                .joined(separator: " ")
            return entry.note.localizedCaseInsensitiveContains(query) ||
                tagsText.localizedCaseInsensitiveContains(query)
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if filteredEntries.isEmpty {
                    ContentUnavailableView(
                        storedEntries.isEmpty ? "暂无记录" : "未找到匹配记录",
                        systemImage: "scalemass",
                        description: Text(storedEntries.isEmpty ? "点击右下角或右上角按钮记下第一笔体重。" : "尝试更换备注或标签关键词。")
                    )
                } else {
                    List {
                        ForEach(filteredEntries) { entry in
                            Button {
                                onSelectEntry(entry)
                            } label: {
                                entryRow(entry)
                            }
                            .buttonStyle(.plain)
                        }
                        .onDelete(perform: deleteEntries)
                    }
                    .listStyle(.insetGrouped)
                }
            }
            .navigationTitle("历史记录")
            .searchable(text: $searchText, prompt: "搜索备注或情境标签")
            .toolbar {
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

            if !domain.tags.isEmpty || !domain.note.isEmpty {
                HStack(spacing: 6) {
                    ForEach(domain.tags) { tag in
                        Text(tag.localizedTitle)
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

    private func deleteEntries(at offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(filteredEntries[index])
        }
        try? modelContext.save()
    }
}
