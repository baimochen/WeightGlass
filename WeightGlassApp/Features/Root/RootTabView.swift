import SwiftData
import SwiftUI
import WeightCore

public enum AppTab: Hashable {
    case overview
    case history
    case settings
}

/// iOS 26 原生液态玻璃导航骨架（干净 TabView + 滚动自动最小化）
struct RootTabView: View {
    @Environment(AppPreferences.self) private var preferences
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \StoredBodyEntry.recordedAt, order: .forward) private var storedEntries: [StoredBodyEntry]
    @Query private var storedGoals: [StoredGoalPlan]
    @Query(sort: \StoredCustomTag.createdAt, order: .forward) private var customTags: [StoredCustomTag]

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
                    customTags: customTags,
                    onQuickLog: { showingQuickLog = true }
                )
            }

            Tab("记录", systemImage: "list.bullet.clipboard", value: .history) {
                HistoryView(
                    storedEntries: storedEntries.sorted { $0.recordedAt > $1.recordedAt },
                    customTags: customTags,
                    onSelectEntry: { entry in
                        editingEntry = entry
                    },
                    onQuickLog: { showingQuickLog = true }
                )
            }

            Tab("目标", systemImage: "target", value: .settings) {
                SettingsView(
                    entries: domainEntries,
                    goal: storedGoals.first,
                    customTags: customTags
                )
            }
        }
        // iOS 26 HIG：下滑内容时自动收起底部悬浮液态玻璃 TabBar
        .tabBarMinimizeBehavior(.onScrollDown)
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
