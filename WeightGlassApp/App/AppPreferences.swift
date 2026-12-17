import Foundation
import Observation
import WeightCore
import WidgetKit

/// 全局偏好设置与状态（驱动 kg / 斤 一键切换及算法配置）
@Observable
@MainActor
public final class AppPreferences {
    public enum AlgorithmSelection: String, CaseIterable, Identifiable {
        case exponential
        case simpleMovingAverage

        public var id: String { rawValue }

        public var title: String {
            switch self {
            case .exponential: "指数平滑 (EMA)"
            case .simpleMovingAverage: "7日简单均线 (SMA)"
            }
        }

        public var algorithm: TrendAlgorithm {
            switch self {
            case .exponential: .exponential(alpha: 0.2)
            case .simpleMovingAverage: .simpleMovingAverage(windowDays: 7)
            }
        }
    }

    private let defaults: UserDefaults

    public var weightUnit: WeightUnit {
        didSet { defaults.set(weightUnit.rawValue, forKey: "weight_unit") }
    }

    public var lengthUnit: LengthUnit {
        didSet { defaults.set(lengthUnit.rawValue, forKey: "length_unit") }
    }

    public var algorithmSelection: AlgorithmSelection {
        didSet { defaults.set(algorithmSelection.rawValue, forKey: "trend_algorithm") }
    }

    public var healthKitEnabled: Bool {
        didSet { defaults.set(healthKitEnabled, forKey: "healthkit_enabled") }
    }

    public var reminderEnabled: Bool {
        didSet { defaults.set(reminderEnabled, forKey: "reminder_enabled") }
    }

    public var reminderHour: Int {
        didSet { defaults.set(reminderHour, forKey: "reminder_hour") }
    }

    public var reminderMinute: Int {
        didSet { defaults.set(reminderMinute, forKey: "reminder_minute") }
    }

    public init(defaults: UserDefaults = UserDefaults(suiteName: SharedStorageConstants.appGroupID) ?? .standard) {
        self.defaults = defaults
        self.weightUnit = WeightUnit(rawValue: defaults.string(forKey: "weight_unit") ?? "") ?? .kilograms
        self.lengthUnit = LengthUnit(rawValue: defaults.string(forKey: "length_unit") ?? "") ?? .centimeters
        self.algorithmSelection = AlgorithmSelection(rawValue: defaults.string(forKey: "trend_algorithm") ?? "") ?? .exponential
        self.healthKitEnabled = defaults.bool(forKey: "healthkit_enabled")
        self.reminderEnabled = defaults.bool(forKey: "reminder_enabled")
        let savedHour = defaults.object(forKey: "reminder_hour") as? Int
        let savedMinute = defaults.object(forKey: "reminder_minute") as? Int
        self.reminderHour = savedHour ?? 7
        self.reminderMinute = savedMinute ?? 30
    }

    /// 在 kg 与 市斤（500g）之间一键切换
    public func togglePrimaryWeightUnit() {
        weightUnit = weightUnit.nextPrimaryUnit
    }

    /// 更新小组件快照并通知 WidgetKit 刷新
    public func publishWidgetSnapshot(insight: TrendInsight?, latestBodyFat: Double?) {
        let snapshot = WidgetSnapshot(
            trendWeightKg: insight?.latestTrendKg,
            latestRawWeightKg: insight?.latestRawKg,
            sevenDayDeltaKg: insight?.sevenDayTrendDeltaKg,
            bodyFatPercent: latestBodyFat,
            unitRawValue: weightUnit.rawValue,
            updatedAt: Date()
        )
        if let encoded = try? JSONEncoder().encode(snapshot) {
            defaults.set(encoded, forKey: SharedStorageConstants.snapshotKey)
        }
        WidgetCenter.shared.reloadAllTimelines()
    }
}
