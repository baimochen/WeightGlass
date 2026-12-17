import Foundation

/// 趋势平滑算法选项
public enum TrendAlgorithm: Codable, Equatable, Hashable, Sendable {
    /// 指数移动平均（带漏记天数时间衰减修正），默认平滑系数等效约 10 日趋势
    case exponential(alpha: Double = 0.2)
    /// 简单移动平均（过去 N 个自然日内的样本均值）
    case simpleMovingAverage(windowDays: Int = 7)

    public static let `default`: TrendAlgorithm = .exponential(alpha: 0.2)
}

/// 趋势计算生成的单点序列
public struct TrendPoint: Equatable, Hashable, Sendable, Identifiable {
    public let id: UUID
    public let date: Date
    public let rawWeightKg: Double
    public let trendWeightKg: Double
    public let dailyDeltaKg: Double?
    public let trendDeltaKg: Double?

    public init(
        id: UUID,
        date: Date,
        rawWeightKg: Double,
        trendWeightKg: Double,
        dailyDeltaKg: Double?,
        trendDeltaKg: Double?
    ) {
        self.id = id
        self.date = date
        self.rawWeightKg = rawWeightKg
        self.trendWeightKg = trendWeightKg
        self.dailyDeltaKg = dailyDeltaKg
        self.trendDeltaKg = trendDeltaKg
    }
}

/// 图表展示时间跨度
public enum TimeRangeFilter: String, Codable, CaseIterable, Sendable, Identifiable {
    case sevenDays
    case thirtyDays
    case ninetyDays
    case allTime

    public var id: String { rawValue }

    public var localizedTitle: String {
        switch self {
        case .sevenDays: "7天"
        case .thirtyDays: "30天"
        case .ninetyDays: "90天"
        case .allTime: "全部"
        }
    }

    public func startDate(relativeTo referenceDate: Date, calendar: Calendar = .current) -> Date? {
        switch self {
        case .sevenDays:
            calendar.date(byAdding: .day, value: -7, to: referenceDate)
        case .thirtyDays:
            calendar.date(byAdding: .day, value: -30, to: referenceDate)
        case .ninetyDays:
            calendar.date(byAdding: .day, value: -90, to: referenceDate)
        case .allTime:
            nil
        }
    }
}

/// 按标签拆分的平滑趋势序列（用于多标签对比曲线）
public struct TaggedTrendSeries: Equatable, Hashable, Sendable, Identifiable {
    public var id: String { tagName }
    public let tagName: String
    public let points: [TrendPoint]

    public init(tagName: String, points: [TrendPoint]) {
        self.tagName = tagName
        self.points = points
    }
}

/// 移动平均趋势计算器（纯值类型、无副作用）
public enum TrendCalculator {
    /// 基于历史记录按时间升序计算趋势序列
    public static func calculate(
        entries: [BodyEntry],
        algorithm: TrendAlgorithm = .default,
        calendar: Calendar = .current
    ) -> [TrendPoint] {
        let sorted = entries.sorted { $0.recordedAt < $1.recordedAt }
        guard !sorted.isEmpty else { return [] }

        switch algorithm {
        case .exponential(let rawAlpha):
            let alpha = min(max(rawAlpha, 0.05), 0.95)
            return computeEMA(sorted: sorted, alpha: alpha)
        case .simpleMovingAverage(let windowDays):
            let window = max(2, windowDays)
            return computeSMA(sorted: sorted, windowDays: window, calendar: calendar)
        }
    }

    /// 过滤指定时间范围（保留完整历史计算后的真实平滑值，仅切片显示窗口）
    public static func filter(
        points: [TrendPoint],
        range: TimeRangeFilter,
        relativeTo now: Date = Date(),
        calendar: Calendar = .current
    ) -> [TrendPoint] {
        guard let cutoff = range.startDate(relativeTo: now, calendar: calendar) else {
            return points
        }
        return points.filter { $0.date >= cutoff }
    }

    /// 按选定标签列表分别计算独立平滑趋势曲线，支持多标签变化对比
    public static func calculateByTags(
        entries: [BodyEntry],
        tagNames: [String],
        algorithm: TrendAlgorithm = .default,
        range: TimeRangeFilter = .allTime,
        relativeTo now: Date = Date(),
        calendar: Calendar = .current
    ) -> [TaggedTrendSeries] {
        tagNames.map { tagName in
            let matchingEntries = entries.filter { $0.tagNames.contains(tagName) }
            let fullSeries = calculate(entries: matchingEntries, algorithm: algorithm, calendar: calendar)
            let filtered = filter(points: fullSeries, range: range, relativeTo: now, calendar: calendar)
            return TaggedTrendSeries(tagName: tagName, points: filtered)
        }
    }

    private static func computeEMA(sorted: [BodyEntry], alpha: Double) -> [TrendPoint] {
        var result: [TrendPoint] = []
        result.reserveCapacity(sorted.count)

        var previousTrend = sorted[0].weightKg
        var previousRaw: Double?
        var previousDate = sorted[0].recordedAt

        for (index, entry) in sorted.enumerated() {
            let trend: Double
            if index == 0 {
                trend = entry.weightKg
            } else {
                // 对间隔天数做时间衰减，漏记数天后再记录不会过度滞后
                let elapsedSeconds = max(0, entry.recordedAt.timeIntervalSince(previousDate))
                let elapsedDays = max(0.25, elapsedSeconds / 86_400.0)
                let effectiveAlpha = 1.0 - pow(1.0 - alpha, elapsedDays)
                trend = effectiveAlpha * entry.weightKg + (1.0 - effectiveAlpha) * previousTrend
            }

            let dailyDelta = previousRaw.map { entry.weightKg - $0 }
            let trendDelta = index == 0 ? nil : trend - previousTrend

            result.append(
                TrendPoint(
                    id: entry.id,
                    date: entry.recordedAt,
                    rawWeightKg: entry.weightKg,
                    trendWeightKg: trend,
                    dailyDeltaKg: dailyDelta,
                    trendDeltaKg: trendDelta
                )
            )

            previousTrend = trend
            previousRaw = entry.weightKg
            previousDate = entry.recordedAt
        }

        return result
    }

    private static func computeSMA(
        sorted: [BodyEntry],
        windowDays: Int,
        calendar: Calendar
    ) -> [TrendPoint] {
        var result: [TrendPoint] = []
        result.reserveCapacity(sorted.count)

        var previousTrend: Double?
        var previousRaw: Double?

        for (index, entry) in sorted.enumerated() {
            let windowStart = calendar.date(byAdding: .day, value: -(windowDays - 1), to: entry.recordedAt) ?? entry.recordedAt
            let windowSlice = sorted[0...index].filter { $0.recordedAt >= windowStart }
            let average = windowSlice.reduce(0.0) { $0 + $1.weightKg } / Double(windowSlice.count)

            let dailyDelta = previousRaw.map { entry.weightKg - $0 }
            let trendDelta = previousTrend.map { average - $0 }

            result.append(
                TrendPoint(
                    id: entry.id,
                    date: entry.recordedAt,
                    rawWeightKg: entry.weightKg,
                    trendWeightKg: average,
                    dailyDeltaKg: dailyDelta,
                    trendDeltaKg: trendDelta
                )
            )

            previousTrend = average
            previousRaw = entry.weightKg
        }

        return result
    }
}
