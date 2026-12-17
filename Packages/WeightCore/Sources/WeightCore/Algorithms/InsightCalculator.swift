import Foundation

/// 阶段微里程碑进度
public struct MilestoneProgress: Equatable, Sendable {
    public let currentStage: Int
    public let totalStages: Int
    public let nextTargetKg: Double
    public let stageProgressFraction: Double
    public let overallProgressFraction: Double
    public let isGoalReached: Bool

    public init(
        currentStage: Int,
        totalStages: Int,
        nextTargetKg: Double,
        stageProgressFraction: Double,
        overallProgressFraction: Double,
        isGoalReached: Bool
    ) {
        self.currentStage = currentStage
        self.totalStages = totalStages
        self.nextTargetKg = nextTargetKg
        self.stageProgressFraction = stageProgressFraction
        self.overallProgressFraction = overallProgressFraction
        self.isGoalReached = isGoalReached
    }
}

/// 首页展示的核心洞察汇总
public struct TrendInsight: Equatable, Sendable {
    public let latestTrendKg: Double
    public let latestRawKg: Double
    public let rawDailyDeltaKg: Double?
    public let sevenDayTrendDeltaKg: Double?
    public let weeklyRateKg: Double?
    public let estimatedGoalDate: Date?
    public let milestoneProgress: MilestoneProgress?

    public init(
        latestTrendKg: Double,
        latestRawKg: Double,
        rawDailyDeltaKg: Double?,
        sevenDayTrendDeltaKg: Double?,
        weeklyRateKg: Double?,
        estimatedGoalDate: Date?,
        milestoneProgress: MilestoneProgress?
    ) {
        self.latestTrendKg = latestTrendKg
        self.latestRawKg = latestRawKg
        self.rawDailyDeltaKg = rawDailyDeltaKg
        self.sevenDayTrendDeltaKg = sevenDayTrendDeltaKg
        self.weeklyRateKg = weeklyRateKg
        self.estimatedGoalDate = estimatedGoalDate
        self.milestoneProgress = milestoneProgress
    }
}

/// 目标预测、微里程碑计算与温和中文洞察文案生成
public enum InsightCalculator {
    public static func buildInsight(
        points: [TrendPoint],
        goal: GoalPlan?,
        referenceDate: Date = Date(),
        calendar: Calendar = .current
    ) -> TrendInsight? {
        guard let latest = points.last else { return nil }

        let sevenDaysAgo = calendar.date(byAdding: .day, value: -7, to: latest.date) ?? latest.date
        let baselinePoint = points.last(where: { $0.date <= sevenDaysAgo }) ?? points.first
        let sevenDayDelta: Double? = if let baselinePoint, baselinePoint.id != latest.id {
            latest.trendWeightKg - baselinePoint.trendWeightKg
        } else {
            nil
        }

        let weeklyRate = calculateWeeklyRateKg(points: points, calendar: calendar)
        let eta = estimateGoalDate(
            currentTrendKg: latest.trendWeightKg,
            latestDate: latest.date,
            weeklyRateKg: weeklyRate,
            goal: goal,
            referenceDate: referenceDate
        )
        let milestone = goal.map {
            computeMilestoneProgress(currentWeightKg: latest.trendWeightKg, goal: $0)
        }

        return TrendInsight(
            latestTrendKg: latest.trendWeightKg,
            latestRawKg: latest.rawWeightKg,
            rawDailyDeltaKg: latest.dailyDeltaKg,
            sevenDayTrendDeltaKg: sevenDayDelta,
            weeklyRateKg: weeklyRate,
            estimatedGoalDate: eta,
            milestoneProgress: milestone
        )
    }

    /// 计算最近 21 天趋势斜率（单位：kg/周），使用最小二乘法降低单日异常干扰
    public static func calculateWeeklyRateKg(
        points: [TrendPoint],
        calendar: Calendar = .current
    ) -> Double? {
        guard let latest = points.last else { return nil }
        let cutoff = calendar.date(byAdding: .day, value: -21, to: latest.date) ?? latest.date
        let recent = points.filter { $0.date >= cutoff }
        guard recent.count >= 3, let firstDate = recent.first?.date else { return nil }

        let spanDays = latest.date.timeIntervalSince(firstDate) / 86_400.0
        guard spanDays >= 2.0 else { return nil }

        let xs = recent.map { $0.date.timeIntervalSince(firstDate) / 86_400.0 }
        let ys = recent.map(\.trendWeightKg)

        let meanX = xs.reduce(0, +) / Double(xs.count)
        let meanY = ys.reduce(0, +) / Double(ys.count)

        var numerator = 0.0
        var denominator = 0.0
        for (x, y) in zip(xs, ys) {
            let dx = x - meanX
            numerator += dx * (y - meanY)
            denominator += dx * dx
        }
        guard denominator > 0 else { return nil }
        let slopePerDay = numerator / denominator
        return slopePerDay * 7.0
    }

    /// 推算目标达成日期（仅当趋势方向朝目标移动且速度合理时返回）
    public static func estimateGoalDate(
        currentTrendKg: Double,
        latestDate: Date,
        weeklyRateKg: Double?,
        goal: GoalPlan?,
        referenceDate: Date = Date()
    ) -> Date? {
        guard let goal, let weeklyRateKg else { return nil }
        let remainingKg = goal.targetWeightKg - currentTrendKg
        if abs(remainingKg) < 0.15 {
            return latestDate
        }
        // 确保速率方向与剩余距离一致，且每周变化至少 0.05 kg
        guard remainingKg * weeklyRateKg > 0, abs(weeklyRateKg) >= 0.05 else {
            return nil
        }
        let weeksNeeded = remainingKg / weeklyRateKg
        // 限制预测在 3 年以内，避免极缓趋势产生无意义日期
        guard weeksNeeded > 0, weeksNeeded <= 156 else { return nil }
        let anchor = max(latestDate, referenceDate)
        return anchor.addingTimeInterval(weeksNeeded * 7.0 * 86_400.0)
    }

    /// 计算阶段性微里程碑进度
    public static func computeMilestoneProgress(
        currentWeightKg: Double,
        goal: GoalPlan
    ) -> MilestoneProgress {
        let totalSpan = abs(goal.targetWeightKg - goal.startWeightKg)
        guard totalSpan >= 0.1, goal.direction != 0 else {
            return MilestoneProgress(
                currentStage: 1,
                totalStages: 1,
                nextTargetKg: goal.targetWeightKg,
                stageProgressFraction: 1.0,
                overallProgressFraction: 1.0,
                isGoalReached: true
            )
        }

        let step = goal.milestoneStepKg
        let totalStages = max(1, Int(ceil(totalSpan / step)))
        let signedTravel = (currentWeightKg - goal.startWeightKg) * Double(goal.direction)
        let clampedTravel = min(max(0.0, signedTravel), totalSpan)
        let isReached = signedTravel >= totalSpan - 0.05

        let overallFraction = min(max(clampedTravel / totalSpan, 0.0), 1.0)
        if isReached {
            return MilestoneProgress(
                currentStage: totalStages,
                totalStages: totalStages,
                nextTargetKg: goal.targetWeightKg,
                stageProgressFraction: 1.0,
                overallProgressFraction: 1.0,
                isGoalReached: true
            )
        }

        let completedStages = min(totalStages - 1, Int(floor(clampedTravel / step)))
        let currentStage = completedStages + 1
        let stageStartTravel = Double(completedStages) * step
        let stageEndTravel = min(totalSpan, Double(currentStage) * step)
        let stageSpan = max(0.1, stageEndTravel - stageStartTravel)
        let stageFraction = min(max((clampedTravel - stageStartTravel) / stageSpan, 0.0), 1.0)
        let nextTargetKg = goal.startWeightKg + Double(goal.direction) * stageEndTravel

        return MilestoneProgress(
            currentStage: currentStage,
            totalStages: totalStages,
            nextTargetKg: nextTargetKg,
            stageProgressFraction: stageFraction,
            overallProgressFraction: overallFraction,
            isGoalReached: false
        )
    }

    /// 生成非评判性、温和的中文波动解读文案
    public static func feedbackCopy(
        insight: TrendInsight,
        goal: GoalPlan?,
        unit: WeightUnit
    ) -> String {
        let direction = goal?.direction ?? -1

        if let daily = insight.rawDailyDeltaKg, let sevenDay = insight.sevenDayTrendDeltaKg {
            if direction <= 0 && daily > 0.15 && sevenDay < -0.05 {
                let dailyStr = unit.format(daily, signed: true)
                let trendStr = unit.format(abs(sevenDay))
                return "今日秤重 \(dailyStr)，但 7 日平滑趋势仍下降 \(trendStr)，多为短期水分或饮食波动。"
            }
            if direction <= 0 && sevenDay <= -0.1 {
                let trendStr = unit.format(abs(sevenDay))
                return "过去 7 日平滑趋势稳步下降 \(trendStr)，节奏很健康。"
            }
            if direction > 0 && daily < -0.15 && sevenDay > 0.05 {
                let dailyStr = unit.format(daily, signed: true)
                let trendStr = unit.format(sevenDay)
                return "今日秤重 \(dailyStr)，但 7 日平滑趋势仍上升 \(trendStr)，保持规律摄入即可。"
            }
        }

        if let daily = insight.rawDailyDeltaKg {
            if abs(daily) < 0.15 {
                return "今日体重与前一次几乎持平，平滑趋势线持续帮你过滤日常噪音。"
            }
            let dailyStr = unit.format(daily, signed: true)
            return "较上一次记录 \(dailyStr)，结合连续几天的趋势线更能看清真实变化。"
        }

        return "第一条记录已就位，连续记录 3 天以上即可生成平滑趋势曲线。"
    }
}
