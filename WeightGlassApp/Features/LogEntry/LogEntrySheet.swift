import SwiftData
import SwiftUI
import WeightCore

/// 零摩擦记重弹窗：采用设置中的体重单位，支持体脂率、5 项围度、内置与自定义标签
struct LogEntrySheet: View {
    @Environment(AppPreferences.self) private var preferences
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @Query(sort: \StoredCustomTag.createdAt, order: .forward) private var customTags: [StoredCustomTag]

    let existingEntry: StoredBodyEntry?
    let suggestedWeightKg: Double

    @State private var weightText: String = ""
    @State private var bodyFatText: String = ""
    @State private var waistText: String = ""
    @State private var hipText: String = ""
    @State private var chestText: String = ""
    @State private var armText: String = ""
    @State private var thighText: String = ""
    @State private var selectedTagNames: Set<String> = []
    @State private var recordedAt: Date = Date()
    @State private var note: String = ""
    @State private var showMeasurements: Bool = false
    @State private var showingNewTagSheet: Bool = false

    private var activeUnit: WeightUnit { preferences.weightUnit }
    private var lengthUnit: LengthUnit { preferences.lengthUnit }
    private var availableTags: [TagDefinition] { TagCatalog.allTags(customTags: customTags) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 12) {
                        Button {
                            nudgeWeight(by: -activeUnit.stepIncrement)
                        } label: {
                            Image(systemName: "minus.circle.fill")
                                .font(.title2)
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(.secondary)

                        TextField("0.0", text: $weightText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.center)
                            .font(.system(size: 36, weight: .bold, design: .rounded))

                        Text(activeUnit.symbol)
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(.secondary)

                        Button {
                            nudgeWeight(by: activeUnit.stepIncrement)
                        } label: {
                            Image(systemName: "plus.circle.fill")
                                .font(.title2)
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(.teal)
                    }
                    .padding(.vertical, 6)

                    DatePicker("记录时间", selection: $recordedAt)
                } header: {
                    Text("体重（\(activeUnit.symbol)，可在设置中切换单位）")
                }

                Section("体脂与身体围度（可选）") {
                    HStack {
                        Text("体脂率")
                        Spacer()
                        TextField("例如 18.5", text: $bodyFatText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                        Text("%")
                            .foregroundStyle(.secondary)
                    }

                    DisclosureGroup("身体围度（\(lengthUnit.symbol)）", isExpanded: $showMeasurements) {
                        measurementRow(label: "腰围", text: $waistText)
                        measurementRow(label: "臀围", text: $hipText)
                        measurementRow(label: "胸围", text: $chestText)
                        measurementRow(label: "臂围", text: $armText)
                        measurementRow(label: "大腿围", text: $thighText)
                    }
                }

                Section("情境与自定义标签") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 105), spacing: 8)], spacing: 8) {
                        ForEach(availableTags) { tag in
                            let isSelected = selectedTagNames.contains(tag.title)
                            Button {
                                if isSelected {
                                    selectedTagNames.remove(tag.title)
                                } else {
                                    selectedTagNames.insert(tag.title)
                                }
                            } label: {
                                Label(tag.title, systemImage: tag.systemImage)
                                    .font(.caption.weight(.medium))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 8)
                                    .padding(.horizontal, 6)
                                    .background(
                                        isSelected ? Color.teal.opacity(0.2) : Color(.tertiarySystemFill),
                                        in: .capsule
                                    )
                                    .foregroundStyle(isSelected ? .teal : .primary)
                            }
                            .buttonStyle(.plain)
                        }

                        Button {
                            showingNewTagSheet = true
                        } label: {
                            Label("自定义标签", systemImage: "plus")
                                .font(.caption.weight(.medium))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                                .padding(.horizontal, 6)
                                .background(Color(.tertiarySystemFill), in: .capsule)
                                .foregroundStyle(.teal)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.vertical, 4)
                }

                Section("备注") {
                    TextField("记录饮食、睡眠或训练感受...", text: $note, axis: .vertical)
                        .lineLimit(2...4)
                }
            }
            .navigationTitle(existingEntry == nil ? "记一笔体征" : "编辑记录")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                        .buttonStyle(.glass)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        saveEntry()
                    }
                    .buttonStyle(.glassProminent)
                    .tint(.teal)
                    .disabled(parsedWeightKg == nil)
                }
            }
            .sheet(isPresented: $showingNewTagSheet) {
                CustomTagEditorSheet(
                    existingTagTitles: Set(availableTags.map(\.title)),
                    onCreated: { newTitle in
                        selectedTagNames.insert(newTitle)
                    }
                )
            }
            .onAppear(perform: populateInitialValues)
        }
    }

    private func measurementRow(label: String, text: Binding<String>) -> some View {
        HStack {
            Text(label)
            Spacer()
            TextField("可选", text: text)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
            Text(lengthUnit.symbol)
                .foregroundStyle(.secondary)
        }
    }

    private var parsedWeightKg: Double? {
        guard let value = Double(weightText.replacingOccurrences(of: ",", with: ".")),
              value > 0
        else { return nil }
        return activeUnit.toKilograms(value)
    }

    private func populateInitialValues() {
        let initialKg = existingEntry?.weightKg ?? suggestedWeightKg
        weightText = activeUnit.format(initialKg, includeUnit: false)

        if let existingEntry {
            let domain = existingEntry.toDomain()
            recordedAt = domain.recordedAt
            note = domain.note
            selectedTagNames = Set(domain.tagNames)
            if let fat = domain.bodyFatPercent {
                bodyFatText = String(format: "%.1f", fat)
            }
            waistText = existingEntry.waistCm.map { lengthUnit.format($0, includeUnit: false) } ?? ""
            hipText = existingEntry.hipCm.map { lengthUnit.format($0, includeUnit: false) } ?? ""
            chestText = existingEntry.chestCm.map { lengthUnit.format($0, includeUnit: false) } ?? ""
            armText = existingEntry.armCm.map { lengthUnit.format($0, includeUnit: false) } ?? ""
            thighText = existingEntry.thighCm.map { lengthUnit.format($0, includeUnit: false) } ?? ""
            showMeasurements = existingEntry.waistCm != nil || existingEntry.hipCm != nil || existingEntry.chestCm != nil || existingEntry.armCm != nil || existingEntry.thighCm != nil
        }
    }

    private func nudgeWeight(by deltaDisplay: Double) {
        let currentDisplay = Double(weightText.replacingOccurrences(of: ",", with: ".")) ?? activeUnit.fromKilograms(suggestedWeightKg)
        let next = max(1.0, currentDisplay + deltaDisplay)
        weightText = String(format: "%.1f", next)
    }

    private func parseOptionalLengthCm(_ raw: String) -> Double? {
        guard let val = Double(raw.replacingOccurrences(of: ",", with: ".")), val > 0 else {
            return nil
        }
        return lengthUnit.toCentimeters(val)
    }

    private func saveEntry() {
        guard let weightKg = parsedWeightKg else { return }
        let bodyFat = Double(bodyFatText.replacingOccurrences(of: ",", with: "."))
        let measurements = BodyMeasurements(
            waistCm: parseOptionalLengthCm(waistText),
            hipCm: parseOptionalLengthCm(hipText),
            chestCm: parseOptionalLengthCm(chestText),
            armCm: parseOptionalLengthCm(armText),
            thighCm: parseOptionalLengthCm(thighText)
        )

        let orderedTags = availableTags
            .map(\.title)
            .filter { selectedTagNames.contains($0) }
        let extraTags = selectedTagNames.filter { !orderedTags.contains($0) }

        let domainEntry = BodyEntry(
            id: existingEntry?.entryID ?? UUID(),
            recordedAt: recordedAt,
            weightKg: weightKg,
            bodyFatPercent: bodyFat,
            measurements: measurements.isEmpty ? nil : measurements,
            tagNames: orderedTags + extraTags,
            note: note.trimmingCharacters(in: .whitespacesAndNewlines),
            healthKitUUID: existingEntry?.healthKitUUID
        )

        if let existingEntry {
            existingEntry.apply(from: domainEntry)
        } else {
            modelContext.insert(StoredBodyEntry(from: domainEntry))
        }
        try? modelContext.save()

        if preferences.healthKitEnabled {
            Task {
                try? await HealthSyncService.shared.saveEntry(domainEntry)
            }
        }
        dismiss()
    }
}
