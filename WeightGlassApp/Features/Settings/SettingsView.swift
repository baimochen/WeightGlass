import SwiftData
import SwiftUI
import WeightCore

struct SettingsView: View {
    @Environment(AppPreferences.self) private var preferences
    @Environment(\.modelContext) private var modelContext

    let entries: [BodyEntry]
    let goal: StoredGoalPlan?
    let customTags: [StoredCustomTag]

    @State private var startWeightText = ""
    @State private var targetWeightText = ""
    @State private var milestoneStepText = "2.0"
    @State private var targetBodyFatText = ""
    @State private var heightCmText = ""
    @State private var syncStatusMessage: String?
    @State private var showingNewTagSheet = false

    private var unit: WeightUnit { preferences.weightUnit }
    private var availableTags: [TagDefinition] { TagCatalog.allTags(customTags: customTags) }

    var body: some View {
        NavigationStack {
            Form {
                Section("单位与趋势算法") {
                    Picker("体重单位（kg / 斤）", selection: Binding(
                        get: { preferences.weightUnit },
                        set: { newUnit in
                            preferences.weightUnit = newUnit
                            loadGoalInputs()
                        }
                    )) {
                        ForEach(WeightUnit.allCases) { item in
                            Text(item.localizedName).tag(item)
                        }
                    }

                    Picker("围度单位", selection: Binding(
                        get: { preferences.lengthUnit },
                        set: { preferences.lengthUnit = $0 }
                    )) {
                        Text("厘米 (cm)").tag(LengthUnit.centimeters)
                        Text("英寸 (in)").tag(LengthUnit.inches)
                    }

                    Picker("平滑算法", selection: Binding(
                        get: { preferences.algorithmSelection },
                        set: { preferences.algorithmSelection = $0 }
                    )) {
                        ForEach(AppPreferences.AlgorithmSelection.allCases) { algo in
                            Text(algo.title).tag(algo)
                        }
                    }
                }

                Section("自定义标签管理") {
                    if customTags.isEmpty {
                        Text("暂无自定义标签，可点击下方按钮添加并在趋势图按标签筛选对比。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(customTags) { tag in
                            Label(tag.name, systemImage: tag.systemImage)
                        }
                        .onDelete(perform: deleteCustomTags)
                    }

                    Button {
                        showingNewTagSheet = true
                    } label: {
                        Label("新建自定义标签", systemImage: "plus.circle")
                    }
                }

                Section("目标与里程碑") {
                    numberRow("起始体重 (\(unit.symbol))", text: $startWeightText)
                    numberRow("目标体重 (\(unit.symbol))", text: $targetWeightText)
                    numberRow("阶段里程碑步长 (\(unit.symbol))", text: $milestoneStepText)
                    numberRow("目标体脂率 (%)", text: $targetBodyFatText)
                    numberRow("身高 (cm，用于计算 BMI)", text: $heightCmText)

                    Button("保存目标设置") {
                        saveGoal()
                    }
                    .buttonStyle(.glassProminent)
                    .tint(.teal)
                }

                Section("Apple Health 与提醒") {
                    Toggle("同步至 Apple Health（体重 / 体脂 / 腰围）", isOn: Binding(
                        get: { preferences.healthKitEnabled },
                        set: { enabled in
                            preferences.healthKitEnabled = enabled
                            if enabled {
                                Task { await authorizeHealthKit() }
                            }
                        }
                    ))

                    if let syncStatusMessage {
                        Text(syncStatusMessage)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Toggle("晨间温和称重提醒", isOn: Binding(
                        get: { preferences.reminderEnabled },
                        set: { enabled in
                            preferences.reminderEnabled = enabled
                            Task {
                                await ReminderService.updateSchedule(
                                    enabled: enabled,
                                    hour: preferences.reminderHour,
                                    minute: preferences.reminderMinute
                                )
                            }
                        }
                    ))
                }

                Section("数据备份与演示") {
                    ShareLink(
                        item: CSVExporter.export(entries: entries, unit: preferences.weightUnit),
                        preview: SharePreview("体重与体征记录.csv", icon: Image(systemName: "doc.text"))
                    ) {
                        Label("导出 CSV 备份", systemImage: "square.and.arrow.up")
                    }

                    if entries.isEmpty {
                        Button("生成 14 天演示数据（含多标签曲线示例）") {
                            seedSampleEntries()
                        }
                    }
                }
            }
            .navigationTitle("目标与设置")
            .sheet(isPresented: $showingNewTagSheet) {
                CustomTagEditorSheet(existingTagTitles: Set(availableTags.map(\.title)))
            }
            .onAppear(perform: loadGoalInputs)
        }
    }

    private func numberRow(_ title: String, text: Binding<String>) -> some View {
        HStack {
            Text(title)
            Spacer()
            TextField("未设置", text: text)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .frame(width: 110)
        }
    }

    private func deleteCustomTags(at offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(customTags[index])
        }
        try? modelContext.save()
    }

    private func loadGoalInputs() {
        if let goal {
            startWeightText = unit.format(goal.startWeightKg, includeUnit: false)
            targetWeightText = unit.format(goal.targetWeightKg, includeUnit: false)
            milestoneStepText = unit.format(goal.milestoneStepKg, includeUnit: false)
            targetBodyFatText = goal.targetBodyFatPercent.map { String(format: "%.1f", $0) } ?? ""
            heightCmText = goal.heightCm.map { String(format: "%.0f", $0) } ?? ""
        } else {
            let latestKg = entries.last?.weightKg ?? 68.0
            startWeightText = unit.format(latestKg, includeUnit: false)
            targetWeightText = unit.format(max(40.0, latestKg - 4.0), includeUnit: false)
            milestoneStepText = unit.format(2.0, includeUnit: false)
        }
    }

    private func saveGoal() {
        guard
            let startDisplay = Double(startWeightText.replacingOccurrences(of: ",", with: ".")),
            let targetDisplay = Double(targetWeightText.replacingOccurrences(of: ",", with: "."))
        else { return }

        let stepDisplay = Double(milestoneStepText.replacingOccurrences(of: ",", with: ".")) ?? unit.fromKilograms(2.0)
        let startKg = unit.toKilograms(startDisplay)
        let targetKg = unit.toKilograms(targetDisplay)
        let stepKg = max(0.5, unit.toKilograms(stepDisplay))
        let targetFat = Double(targetBodyFatText.replacingOccurrences(of: ",", with: "."))
        let heightCm = Double(heightCmText.replacingOccurrences(of: ",", with: "."))

        if let goal {
            goal.startWeightKg = startKg
            goal.targetWeightKg = targetKg
            goal.milestoneStepKg = stepKg
            goal.targetBodyFatPercent = targetFat
            goal.heightCm = heightCm
        } else {
            let created = StoredGoalPlan(
                startWeightKg: startKg,
                targetWeightKg: targetKg,
                milestoneStepKg: stepKg,
                targetBodyFatPercent: targetFat,
                heightCm: heightCm
            )
            modelContext.insert(created)
        }
        try? modelContext.save()
        syncStatusMessage = "目标设置已保存"
    }

    private func authorizeHealthKit() async {
        do {
            try await HealthSyncService.shared.requestAuthorization()
            syncStatusMessage = "已连接 Apple Health，新增记录将自动同步"
        } catch {
            syncStatusMessage = "Apple Health 授权失败：\(error.localizedDescription)"
        }
    }

    private func seedSampleEntries() {
        let baseWeights = [68.4, 68.1, 68.5, 67.9, 67.7, 67.8, 68.3, 67.5, 67.3, 67.2, 67.0, 67.4, 66.8, 66.6]
        let now = Date()
        for (idx, weight) in baseWeights.enumerated() {
            let daysAgo = -(baseWeights.count - 1 - idx)
            let morningDate = Calendar.current.date(byAdding: .day, value: daysAgo, to: now) ?? now
            let morningEntry = StoredBodyEntry(
                recordedAt: morningDate,
                weightKg: weight,
                bodyFatPercent: idx % 3 == 0 ? 21.2 - Double(idx) * 0.08 : nil,
                waistCm: idx % 7 == 0 ? 78.0 - Double(idx) * 0.1 : nil,
                tagRawValues: idx % 2 == 0 ? [ContextTag.morningFasting.localizedTitle, ContextTag.workout.localizedTitle] : [ContextTag.morningFasting.localizedTitle]
            )
            modelContext.insert(morningEntry)

            if idx % 2 == 0 {
                let nightDate = morningDate.addingTimeInterval(36_000)
                let nightEntry = StoredBodyEntry(
                    recordedAt: nightDate,
                    weightKg: weight + 0.9,
                    tagRawValues: [ContextTag.beforeBed.localizedTitle]
                )
                modelContext.insert(nightEntry)
            }
        }
        if goal == nil {
            modelContext.insert(StoredGoalPlan(startWeightKg: 68.4, targetWeightKg: 62.0, milestoneStepKg: 2.0, heightCm: 172))
        }
        try? modelContext.save()
    }
}
