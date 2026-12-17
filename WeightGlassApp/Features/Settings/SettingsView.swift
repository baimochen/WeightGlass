import SwiftData
import SwiftUI
import WeightCore

struct SettingsView: View {
    private enum GoalField: Identifiable {
        case startWeight
        case targetWeight
        case milestoneStep
        case targetBodyFat
        case heightCm

        var id: Self { self }

        func title(unit: WeightUnit) -> String {
            switch self {
            case .startWeight: "起始体重 (\(unit.symbol))"
            case .targetWeight: "目标体重 (\(unit.symbol))"
            case .milestoneStep: "阶段里程碑步长 (\(unit.symbol))"
            case .targetBodyFat: "目标体脂率 (%)"
            case .heightCm: "身高 (cm)"
            }
        }

        var rowLabel: String {
            switch self {
            case .startWeight: "起始体重"
            case .targetWeight: "目标体重"
            case .milestoneStep: "阶段里程碑步长"
            case .targetBodyFat: "目标体脂率"
            case .heightCm: "身高（用于计算 BMI）"
            }
        }

        var isOptional: Bool {
            switch self {
            case .targetBodyFat, .heightCm: true
            case .startWeight, .targetWeight, .milestoneStep: false
            }
        }

        var placeholder: String {
            switch self {
            case .startWeight, .targetWeight, .milestoneStep: "请输入数值"
            case .targetBodyFat: "例如 18.0（留空可清除）"
            case .heightCm: "例如 172（留空可清除）"
            }
        }
    }

    @Environment(AppPreferences.self) private var preferences
    @Environment(\.modelContext) private var modelContext

    let entries: [BodyEntry]
    let goal: StoredGoalPlan?
    let customTags: [StoredCustomTag]

    @State private var syncStatusMessage: String?
    @State private var showingNewTagSheet = false
    @State private var editingGoalField: GoalField?
    @State private var editingInputText = ""

    private var unit: WeightUnit { preferences.weightUnit }
    private var availableTags: [TagDefinition] { TagCatalog.allTags(customTags: customTags) }

    var body: some View {
        NavigationStack {
            Form {
                Section("单位与趋势算法") {
                    Picker("体重单位（kg / 斤）", selection: Binding(
                        get: { preferences.weightUnit },
                        set: { preferences.weightUnit = $0 }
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
                        Text("暂无自定义标签，可点击下方按钮添加并在趋势图与历史记录按标签筛选。")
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

                Section {
                    goalRow(for: .startWeight)
                    goalRow(for: .targetWeight)
                    goalRow(for: .milestoneStep)
                    goalRow(for: .targetBodyFat)
                    goalRow(for: .heightCm)
                } header: {
                    Text("目标与里程碑")
                } footer: {
                    Text("点击任意一项即可弹窗输入数值，确认后自动保存。")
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
            .alert(
                editingGoalField?.title(unit: unit) ?? "",
                isPresented: Binding(
                    get: { editingGoalField != nil },
                    set: { isPresented in
                        if !isPresented {
                            editingGoalField = nil
                        }
                    }
                )
            ) {
                TextField(editingGoalField?.placeholder ?? "请输入数值", text: $editingInputText)
                    .keyboardType(.decimalPad)

                Button("取消", role: .cancel) {
                    editingGoalField = nil
                }

                if editingGoalField?.isOptional == true {
                    Button("清除", role: .destructive) {
                        if let field = editingGoalField {
                            clearOptionalGoalField(field)
                        }
                        editingGoalField = nil
                    }
                }

                Button("确定") {
                    if let field = editingGoalField {
                        applyGoalInput(for: field)
                    }
                    editingGoalField = nil
                }
            } message: {
                if let field = editingGoalField {
                    Text(field.isOptional ? "输入新数值后点击确定即可生效，也可选择清除。" : "输入数值后点击确定将自动保存并更新进度。")
                }
            }
        }
    }

    private func goalRow(for field: GoalField) -> some View {
        Button {
            editingInputText = initialEditorText(for: field)
            editingGoalField = field
        } label: {
            HStack {
                Text(field.rowLabel)
                    .foregroundStyle(.primary)
                Spacer()
                Text(displayValue(for: field))
                    .foregroundStyle(.secondary)
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
        }
    }

    private func displayValue(for field: GoalField) -> String {
        switch field {
        case .startWeight:
            if let goal { return unit.format(goal.startWeightKg) }
            return "未设置"
        case .targetWeight:
            if let goal { return unit.format(goal.targetWeightKg) }
            return "未设置"
        case .milestoneStep:
            return unit.format(goal?.milestoneStepKg ?? 2.0)
        case .targetBodyFat:
            if let fat = goal?.targetBodyFatPercent {
                return String(format: "%.1f%%", fat)
            }
            return "未设置"
        case .heightCm:
            if let height = goal?.heightCm {
                return String(format: "%.0f cm", height)
            }
            return "未设置"
        }
    }

    private func initialEditorText(for field: GoalField) -> String {
        let fallbackWeightKg = entries.last?.weightKg ?? 68.0
        switch field {
        case .startWeight:
            return unit.format(goal?.startWeightKg ?? fallbackWeightKg, includeUnit: false)
        case .targetWeight:
            return unit.format(goal?.targetWeightKg ?? max(40.0, fallbackWeightKg - 4.0), includeUnit: false)
        case .milestoneStep:
            return unit.format(goal?.milestoneStepKg ?? 2.0, includeUnit: false)
        case .targetBodyFat:
            return goal?.targetBodyFatPercent.map { String(format: "%.1f", $0) } ?? ""
        case .heightCm:
            return goal?.heightCm.map { String(format: "%.0f", $0) } ?? ""
        }
    }

    private func ensureGoalPlan() -> StoredGoalPlan {
        if let goal {
            return goal
        }
        let defaultStart = entries.last?.weightKg ?? 68.0
        let created = StoredGoalPlan(
            startWeightKg: defaultStart,
            targetWeightKg: max(40.0, defaultStart - 4.0),
            milestoneStepKg: 2.0
        )
        modelContext.insert(created)
        return created
    }

    private func applyGoalInput(for field: GoalField) {
        let normalized = editingInputText
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: ".")

        if normalized.isEmpty && field.isOptional {
            clearOptionalGoalField(field)
            return
        }

        guard let numeric = Double(normalized), numeric > 0 else { return }
        let targetGoal = ensureGoalPlan()

        switch field {
        case .startWeight:
            targetGoal.startWeightKg = unit.toKilograms(numeric)
        case .targetWeight:
            targetGoal.targetWeightKg = unit.toKilograms(numeric)
        case .milestoneStep:
            targetGoal.milestoneStepKg = max(0.5, unit.toKilograms(numeric))
        case .targetBodyFat:
            targetGoal.targetBodyFatPercent = min(max(numeric, 3.0), 70.0)
        case .heightCm:
            targetGoal.heightCm = min(max(numeric, 80.0), 250.0)
        }
        try? modelContext.save()
    }

    private func clearOptionalGoalField(_ field: GoalField) {
        guard let goal else { return }
        switch field {
        case .targetBodyFat:
            goal.targetBodyFatPercent = nil
        case .heightCm:
            goal.heightCm = nil
        case .startWeight, .targetWeight, .milestoneStep:
            return
        }
        try? modelContext.save()
    }

    private func deleteCustomTags(at offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(customTags[index])
        }
        try? modelContext.save()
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
