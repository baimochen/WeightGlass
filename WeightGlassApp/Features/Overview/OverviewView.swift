import Charts
import SwiftUI
import WeightCore

struct OverviewView: View {
    @Environment(AppPreferences.self) private var preferences

    let entries: [BodyEntry]
    let trendPoints: [TrendPoint]
    let insight: TrendInsight?
    let goal: GoalPlan?
    let customTags: [StoredCustomTag]
    let onQuickLog: () -> Void

    @State private var selectedRange: TimeRangeFilter = .thirtyDays
    @State private var selectedDate: Date?
    @State private var selectedChartTags: [String] = []
    @State private var showingNewTagSheet = false
    @Namespace private var filterNamespace

    private var availableTags: [TagDefinition] {
        TagCatalog.allTags(customTags: customTags)
    }

    private var visibleOverallPoints: [TrendPoint] {
        TrendCalculator.filter(points: trendPoints, range: selectedRange)
    }

    private var taggedSeries: [TaggedTrendSeries] {
        guard !selectedChartTags.isEmpty else { return [] }
        return TrendCalculator.calculateByTags(
            entries: entries,
            tagNames: selectedChartTags,
            algorithm: preferences.algorithmSelection.algorithm,
            range: selectedRange
        )
    }

    private var selectedOverallPoint: TrendPoint? {
        guard selectedChartTags.isEmpty, let selectedDate else { return nil }
        return visibleOverallPoints.min {
            abs($0.date.timeIntervalSince(selectedDate)) < abs($1.date.timeIntervalSince(selectedDate))
        }
    }

    private var latestBodyFat: Double? {
        entries.last(where: { $0.bodyFatPercent != nil })?.bodyFatPercent
    }

    private var latestMeasurements: BodyMeasurements? {
        entries.last(where: { $0.measurements?.isEmpty == false })?.measurements
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    if let insight {
                        heroTrendCard(insight: insight)
                    } else {
                        emptyStateCard
                    }

                    // 液态玻璃时间维度切换栏
                    glassTimeRangeRibbon

                    if !entries.isEmpty {
                        trendChartCard
                    }

                    if latestBodyFat != nil || latestMeasurements != nil {
                        bodyCompositionCard
                    }

                    if let milestone = insight?.milestoneProgress {
                        milestoneCard(milestone: milestone, eta: insight?.estimatedGoalDate)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("身体趋势")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button(action: onQuickLog) {
                        Image(systemName: "plus")
                    }
                    .buttonStyle(.glassProminent)
                    .tint(.teal)
                }
            }
            .sheet(isPresented: $showingNewTagSheet) {
                CustomTagEditorSheet(
                    existingTagTitles: Set(availableTags.map(\.title)),
                    onCreated: { newTitle in
                        if !selectedChartTags.contains(newTitle) {
                            selectedChartTags.append(newTitle)
                        }
                    }
                )
            }
        }
    }

    private var glassTimeRangeRibbon: some View {
        GlassEffectContainer(spacing: 8) {
            HStack(spacing: 6) {
                ForEach(TimeRangeFilter.allCases) { range in
                    let isSelected = selectedRange == range
                    Button {
                        withAnimation(.snappy) {
                            selectedRange = range
                            selectedDate = nil
                        }
                    } label: {
                        Text(range.localizedTitle)
                            .font(.subheadline.weight(isSelected ? .semibold : .regular))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                    }
                    .glassEffect(
                        isSelected
                            ? .regular.tint(.teal.opacity(0.28)).interactive()
                            : .regular.interactive(),
                        in: .capsule
                    )
                    .glassEffectID(isSelected ? "active-range" : range.rawValue, in: filterNamespace)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var tagFilterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                let isAllSelected = selectedChartTags.isEmpty
                Button {
                    withAnimation(.snappy) {
                        selectedChartTags.removeAll()
                        selectedDate = nil
                    }
                } label: {
                    Text("全部曲线")
                        .font(.caption.weight(isAllSelected ? .semibold : .regular))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(
                            isAllSelected ? Color.teal.opacity(0.2) : Color(.tertiarySystemGroupedBackground),
                            in: .capsule
                        )
                        .foregroundStyle(isAllSelected ? .teal : .primary)
                }
                .buttonStyle(.plain)

                ForEach(availableTags) { tag in
                    let isSelected = selectedChartTags.contains(tag.title)
                    Button {
                        withAnimation(.snappy) {
                            toggleChartTag(tag.title)
                        }
                    } label: {
                        Label(tag.title, systemImage: tag.systemImage)
                            .font(.caption.weight(isSelected ? .semibold : .regular))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(
                                isSelected ? Color.teal.opacity(0.2) : Color(.tertiarySystemGroupedBackground),
                                in: .capsule
                            )
                            .foregroundStyle(isSelected ? .teal : .primary)
                    }
                    .buttonStyle(.plain)
                }

                Button {
                    showingNewTagSheet = true
                } label: {
                    Label("自定义", systemImage: "plus")
                        .font(.caption.weight(.medium))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color(.tertiarySystemGroupedBackground), in: .capsule)
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func toggleChartTag(_ title: String) {
        selectedDate = nil
        if let idx = selectedChartTags.firstIndex(of: title) {
            selectedChartTags.remove(at: idx)
        } else {
            selectedChartTags.append(title)
        }
    }

    private func heroTrendCard(insight: TrendInsight) -> some View {
        let unit = preferences.weightUnit
        let latestEntry = entries.last
        let bmi = latestEntry?.bmi(heightCm: goal?.heightCm)

        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("平滑趋势体重")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(unit.format(insight.latestTrendKg, includeUnit: false))
                            .font(.system(size: 46, weight: .bold, design: .rounded))
                            .contentTransition(.numericText())
                        Text(unit.symbol)
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 6) {
                    Label("今日秤重 \(unit.format(insight.latestRawKg))", systemImage: "scalemass")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)

                    if let weeklyRate = insight.weeklyRateKg {
                        let rateText = unit.format(weeklyRate, signed: true)
                        Text("\(rateText) / 周")
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(.teal.opacity(0.14), in: .capsule)
                            .foregroundStyle(.teal)
                    }
                }
            }

            HStack(spacing: 12) {
                if let fat = latestBodyFat {
                    Label("体脂 \(String(format: "%.1f%%", fat))", systemImage: "figure.stand")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if let bmi {
                    Label("BMI \(String(format: "%.1f", bmi))", systemImage: "heart.text.square")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Text(InsightCalculator.feedbackCopy(insight: insight, goal: goal, unit: unit))
                .font(.footnote)
                .foregroundStyle(.primary.opacity(0.85))
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .padding(18)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private var emptyStateCard: some View {
        VStack(spacing: 12) {
            Image(systemName: "scalemass.fill")
                .font(.system(size: 36))
                .foregroundStyle(.teal)
            Text("记录第一笔体重，开启趋势分析")
                .font(.headline)
            Text("系统会自动平滑每天的水分与饮食波动，支持体脂率、围度记录、自定义标签曲线与 Apple Health 同步。")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button("立即记一笔", action: onQuickLog)
                .buttonStyle(.glassProminent)
                .tint(.teal)
        }
        .padding(24)
        .frame(maxWidth: .infinity)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private var trendChartCard: some View {
        let unit = preferences.weightUnit
        let targetDisplay = goal.map { unit.fromKilograms($0.targetWeightKg) }

        let activeDisplayValues: [Double] = if selectedChartTags.isEmpty {
            visibleOverallPoints.flatMap { [unit.fromKilograms($0.rawWeightKg), unit.fromKilograms($0.trendWeightKg)] }
        } else {
            taggedSeries.flatMap { series in
                series.points.flatMap { [unit.fromKilograms($0.rawWeightKg), unit.fromKilograms($0.trendWeightKg)] }
            }
        }
        let allValues = activeDisplayValues + (targetDisplay.map { [$0] } ?? [])
        let minVal = (allValues.min() ?? 50) - 1.0
        let maxVal = (allValues.max() ?? 80) + 1.0

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(selectedChartTags.isEmpty ? "体重与平滑曲线" : "标签趋势对比曲线")
                    .font(.headline)
                Spacer()
                if let point = selectedOverallPoint {
                    Text("\(point.date.formatted(.dateTime.month().day())) · 趋势 \(unit.format(point.trendWeightKg)) / 秤重 \(unit.format(point.rawWeightKg))")
                        .font(.caption)
                        .foregroundStyle(.teal)
                } else if selectedChartTags.count == 1, let single = taggedSeries.first, let latest = single.points.last {
                    Text("\(single.tagName) · 最新趋势 \(unit.format(latest.trendWeightKg))")
                        .font(.caption)
                        .foregroundStyle(.teal)
                } else if selectedChartTags.count > 1 {
                    Text("已叠加 \(selectedChartTags.count) 条标签曲线")
                        .font(.caption)
                        .foregroundStyle(.teal)
                } else {
                    Text("虚线为目标 · 圆点为原始秤重")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            // 支持单选查看某标签曲线，或多选叠加多标签对比曲线
            tagFilterBar

            if !selectedChartTags.isEmpty && taggedSeries.allSatisfy(\.points.isEmpty) {
                Text("当前时间范围内所选标签暂无记录，可切换时间范围或先记一笔对应标签。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 160, alignment: .center)
            } else {
                Chart {
                    if selectedChartTags.isEmpty {
                        ForEach(visibleOverallPoints) { point in
                            let trendDisplay = unit.fromKilograms(point.trendWeightKg)
                            let rawDisplay = unit.fromKilograms(point.rawWeightKg)

                            AreaMark(
                                x: .value("日期", point.date),
                                yStart: .value("基线", minVal),
                                yEnd: .value("趋势", trendDisplay)
                            )
                            .interpolationMethod(.catmullRom)
                            .foregroundStyle(
                                LinearGradient(
                                    colors: [.teal.opacity(0.24), .teal.opacity(0.0)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )

                            LineMark(
                                x: .value("日期", point.date),
                                y: .value("趋势", trendDisplay)
                            )
                            .interpolationMethod(.catmullRom)
                            .lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round))
                            .foregroundStyle(.teal)

                            PointMark(
                                x: .value("日期", point.date),
                                y: .value("原始", rawDisplay)
                            )
                            .symbolSize(26)
                            .foregroundStyle(.secondary.opacity(0.45))
                        }
                    } else {
                        ForEach(taggedSeries) { series in
                            ForEach(series.points) { point in
                                let trendDisplay = unit.fromKilograms(point.trendWeightKg)
                                let rawDisplay = unit.fromKilograms(point.rawWeightKg)

                                LineMark(
                                    x: .value("日期", point.date),
                                    y: .value("趋势", trendDisplay),
                                    series: .value("标签", series.tagName)
                                )
                                .interpolationMethod(.catmullRom)
                                .lineStyle(StrokeStyle(lineWidth: 2.8, lineCap: .round))
                                .foregroundStyle(by: .value("标签", series.tagName))

                                PointMark(
                                    x: .value("日期", point.date),
                                    y: .value("原始", rawDisplay)
                                )
                                .symbolSize(22)
                                .foregroundStyle(by: .value("标签", series.tagName))
                                .opacity(0.45)
                            }
                        }
                    }

                    if let targetDisplay {
                        RuleMark(y: .value("目标", targetDisplay))
                            .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [5, 5]))
                            .foregroundStyle(.orange.opacity(0.8))
                            .annotation(position: .top, alignment: .trailing) {
                                Text("目标 \(String(format: "%.1f", targetDisplay)) \(unit.symbol)")
                                    .font(.caption2.weight(.medium))
                                    .foregroundStyle(.orange)
                            }
                    }
                }
                .chartYScale(domain: minVal...maxVal)
                .chartLegend(selectedChartTags.count > 1 ? .visible : .hidden)
                .chartXSelection(value: $selectedDate)
                .frame(height: 220)
            }
        }
        .padding(18)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private var bodyCompositionCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("体脂与身体围度")
                .font(.headline)

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                if let fat = latestBodyFat {
                    MetricPill(title: "体脂率", value: String(format: "%.1f%%", fat))
                }
                if let measurements = latestMeasurements {
                    ForEach(measurements.nonEmptyItems(unit: preferences.lengthUnit), id: \.label) { item in
                        MetricPill(title: item.label, value: item.formattedValue)
                    }
                }
            }
        }
        .padding(18)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private func milestoneCard(milestone: MilestoneProgress, eta: Date?) -> some View {
        let unit = preferences.weightUnit
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(milestone.isGoalReached ? "已达成目标体重" : "第 \(milestone.currentStage)/\(milestone.totalStages) 阶段微里程碑")
                    .font(.headline)
                Spacer()
                Text("下一站 \(unit.format(milestone.nextTargetKg))")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.teal)
            }

            ProgressView(value: milestone.stageProgressFraction)
                .tint(.teal)

            HStack {
                Text("总目标进度 \(Int((milestone.overallProgressFraction * 100).rounded()))%")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                if let eta, !milestone.isGoalReached {
                    Text("预计 \(eta.formatted(.dateTime.year().month().day())) 达成")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(18)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}

private struct MetricPill: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.subheadline.weight(.semibold))
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}
