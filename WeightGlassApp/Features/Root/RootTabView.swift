import SwiftData
import SwiftUI
import WeightCore

public enum AppTab: Hashable {
    case overview
    case history
    case settings
}

/// iOS 26 原生液态玻璃导航骨架（TabView + 滚动自动最小化 + 底部悬浮记重胶囊）
struct RootTabView: View {
    @Environment(AppPreferences.self) private var preferences
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \StoredBodyEntry.recordedAt, order: .forward) private var storedEntries: [StoredBodyEntry]
    @Query private var storedGoals: [StoredGoalPlan]

    @State private var selectedTab: AppTab = .overview
    @State private var showingQuickLog = false
    @State private var editingEntry: StoredBodyEntry?

    private var domainEntries: [BodyEntry] {
        storedEntries.map { $0.toDomain() }
    }

    private var currentGoal: GoalPlan? {
        storedGoals.first?.toDomain()
    }

    private var trendPoints: [TrendPoint] {
        TrendCalculator.calculate(
            entries: domainEntries,
            algorithm: preferences.algorithmSelection.algorithm
        )
    }

    private var latestInsight: TrendInsight? {
        InsightCalculator.buildInsight(points: trendPoints, goal: currentGoal)
    }

    var body: some View {
        TabView(selection: $selectedTab) {
            Tab("概览", systemImage: "chart.xyaxis.line", value: .overview) {
                OverviewView(
                    entries: domainEntries,
                    trendPoints: trendPoints,
                    insight: latestInsight,
                    goal: currentGoal,
                    onQuickLog: { showingQuickLog = true }
                )
            }

            Tab("记录", systemImage: "list.bullet.clipboard", value: .history) {
                HistoryView(
                    storedEntries: storedEntries.sorted { $0.recordedAt > $1.recordedAt },
                    onSelectEntry: { entry in
                        editingEntry = entry
                    },
                    onQuickLog: { showingQuickLog = true }
                )
            }

            Tab("目标", systemImage: "target", value: .settings) {
                SettingsView(
                    entries: domainEntries,
                    goal: storedGoals.first
                )
            }
        }
        // iOS 26 HIG：下滑内容时自动收起底部悬浮液态玻璃 TabBar
        .tabBarMinimizeBehavior(.onScrollDown)
        // 底部液态玻璃附属胶囊：常驻一键记重 + kg/斤 快速切换
        .tabViewBottomAccessory {
            QuickLogAccessoryBar(
                latestWeightKg: domainEntries.last?.weightKg,
                unit: preferences.weightUnit,
                onToggleUnit: {
                    withAnimation(.snappy) {
                        preferences.togglePrimaryWeightUnit()
                    }
                },
                onTapLog: {
                    showingQuickLog = true
                }
            )
        }
        .sheet(isPresented: $showingQuickLog) {
            LogEntrySheet(
                existingEntry: nil,
                suggestedWeightKg: domainEntries.last?.weightKg ?? 65.0
            )
        }
        .sheet(item: $editingEntry) { entry in
            LogEntrySheet(
                existingEntry: entry,
                suggestedWeightKg: entry.weightKg
            )
        }
        .onChange(of: storedEntries.count) { _, _ in
            syncWidgetSnapshot()
        }
        .onChange(of: preferences.weightUnit) { _, _ in
            syncWidgetSnapshot()
        }
        .task {
            syncWidgetSnapshot()
            await syncFromHealthKitIfNeeded()
        }
    }

    private func syncWidgetSnapshot() {
        let latestFat = domainEntries.last(where: { $0.bodyFatPercent != nil })?.bodyFatPercent
        preferences.publishWidgetSnapshot(insight: latestInsight, latestBodyFat: latestFat)
    }

    private func syncFromHealthKitIfNeeded() async {
        guard preferences.healthKitEnabled else { return }
        guard let samples = try? await HealthSyncService.shared.fetchRecentWeightSamples(days: 30) else {
            return
        }
        for sample in samples {
            let alreadyExists = storedEntries.contains { existing in
                existing.healthKitUUID == sample.uuid ||
                abs(existing.recordedAt.timeIntervalSince(sample.date)) < 300
            }
            if !alreadyExists {
                let model = StoredBodyEntry(
                    recordedAt: sample.date,
                    weightKg: sample.weightKg,
                    healthKitUUID: sample.uuid
                )
                modelContext.insert(model)
            }
        }
        try? modelContext.save()
    }
}

/// 底部悬浮液态玻璃操作条（使用 GlassEffectContainer 统一渲染与物理形变）
private struct QuickLogAccessoryBar: View {
    let latestWeightKg: Double?
    let unit: WeightUnit
    let onToggleUnit: () -> Void
    let onTapLog: () -> Void

    var body: some View {
        GlassEffectContainer(spacing: 10) {
            HStack(spacing: 10) {
                Button(action: onTapLog) {
                    HStack(spacing: 8) {
                        Image(systemName: "plus.circle.fill")
                            .font(.headline)
                        if let latestWeightKg {
                            Text("记一笔 · 最近 \(unit.format(latestWeightKg))")
                                .font(.subheadline.weight(.semibold))
                        } else {
                            Text("记下第一笔体重")
                                .font(.subheadline.weight(.semibold))
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                }
                .buttonStyle(.glassProminent)
                .tint(.teal)

                Button(action: onToggleUnit) {
                    Text(unit.symbol)
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.glass)
                .accessibilityLabel("切换体重单位")
            }
        }
    }
}
