import Foundation

/// 主屏小组件共享快照数据（由 App 与 WidgetKit 共同引用）
public struct WidgetSnapshot: Codable, Equatable, Sendable {
    public var trendWeightKg: Double?
    public var latestRawWeightKg: Double?
    public var sevenDayDeltaKg: Double?
    public var bodyFatPercent: Double?
    public var unitRawValue: String
    public var updatedAt: Date

    public init(
        trendWeightKg: Double? = nil,
        latestRawWeightKg: Double? = nil,
        sevenDayDeltaKg: Double? = nil,
        bodyFatPercent: Double? = nil,
        unitRawValue: String = WeightUnit.kilograms.rawValue,
        updatedAt: Date = Date()
    ) {
        self.trendWeightKg = trendWeightKg
        self.latestRawWeightKg = latestRawWeightKg
        self.sevenDayDeltaKg = sevenDayDeltaKg
        self.bodyFatPercent = bodyFatPercent
        self.unitRawValue = unitRawValue
        self.updatedAt = updatedAt
    }
}

public enum SharedStorageConstants {
    public static let appGroupID = "group.com.baimochen.weightglass"
    public static let snapshotKey = "widget_snapshot_v1"
}
