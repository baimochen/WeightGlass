import Foundation
import Testing
@testable import WeightCore

@Suite("WeightCore 核心算法与单位换算测试")
struct WeightCoreTests {
    private func makeDate(daysFromStart offset: Int, base: Date = Date(timeIntervalSince1970: 1_760_000_000)) -> Date {
        base.addingTimeInterval(Double(offset) * 86_400.0)
    }

    @Test("kg 与市斤（500g）及磅的精确双向换算")
    func unitConversions() {
        #expect(WeightUnit.jin.fromKilograms(65.4) == 130.8)
        #expect(abs(WeightUnit.jin.toKilograms(130.8) - 65.4) < 0.0001)

        #expect(WeightUnit.kilograms.format(65.44) == "65.4 kg")
        #expect(WeightUnit.jin.format(65.4) == "130.8 斤")
        #expect(WeightUnit.kilograms.format(-0.32, signed: true) == "-0.3 kg")
        #expect(WeightUnit.kilograms.format(0.42, signed: true) == "+0.4 kg")

        #expect(abs(LengthUnit.inches.toCentimeters(30.0) - 76.2) < 0.001)
    }

    @Test("EMA 趋势线应过滤单日高钠水肿突增，不随原始秤重剧烈跳变")
    func emaSmoothsWaterSpike() {
        let weights = [70.0, 69.8, 69.6, 69.5, 70.9, 69.4]
        let entries = weights.enumerated().map { idx, w in
            BodyEntry(recordedAt: makeDate(daysFromStart: idx), weightKg: w)
        }

        let points = TrendCalculator.calculate(entries: entries, algorithm: .exponential(alpha: 0.2))
        #expect(points.count == 6)

        // 第 5 天突发 +1.4 kg 水肿，趋势线涨幅应远小于原始突增
        let spikePoint = points[4]
        #expect(spikePoint.rawWeightKg == 70.9)
        #expect(spikePoint.trendWeightKg < 70.1)
        #expect((spikePoint.dailyDeltaKg ?? 0) > 1.3)
    }

    @Test("漏记天数时间衰减修正使趋势线保持响应")
    func emaHandlesMissedDays() {
        let entries = [
            BodyEntry(recordedAt: makeDate(daysFromStart: 0), weightKg: 72.0),
            BodyEntry(recordedAt: makeDate(daysFromStart: 5), weightKg: 70.0)
        ]

        let points = TrendCalculator.calculate(entries: entries, algorithm: .exponential(alpha: 0.2))
        #expect(points.count == 2)
        // 间隔 5 天后，effectiveAlpha = 1 - 0.8^5 ≈ 0.672，趋势值应明显靠近 70.0
        #expect(points[1].trendWeightKg < 70.8)
        #expect(points[1].trendWeightKg > 70.4)
    }

    @Test("简单移动平均（SMA）按自然日窗口正确计算")
    func smaWindowCalculation() {
        let weights = [70.0, 69.0, 68.0]
        let entries = weights.enumerated().map { idx, w in
            BodyEntry(recordedAt: makeDate(daysFromStart: idx), weightKg: w)
        }

        let points = TrendCalculator.calculate(entries: entries, algorithm: .simpleMovingAverage(windowDays: 7))
        #expect(abs(points[2].trendWeightKg - 69.0) < 0.001)
    }

    @Test("阶段微里程碑、预计达成日与非评判性中文解读")
    func milestoneAndInsights() {
        let weights = [70.0, 69.7, 69.4, 69.1, 68.8, 68.5, 68.2, 68.7]
        let entries = weights.enumerated().map { idx, w in
            BodyEntry(recordedAt: makeDate(daysFromStart: idx), weightKg: w)
        }
        let goal = GoalPlan(startWeightKg: 70.0, targetWeightKg: 62.0, startDate: makeDate(daysFromStart: 0), milestoneStepKg: 2.0)

        let points = TrendCalculator.calculate(entries: entries)
        let insight = InsightCalculator.buildInsight(points: points, goal: goal, referenceDate: makeDate(daysFromStart: 7))

        #expect(insight != nil)
        if let insight {
            #expect((insight.weeklyRateKg ?? 0) < -0.5)
            #expect(insight.estimatedGoalDate != nil)
            #expect(insight.milestoneProgress?.totalStages == 4)
            #expect(insight.milestoneProgress?.currentStage == 1)

            let copy = InsightCalculator.feedbackCopy(insight: insight, goal: goal, unit: .jin)
            #expect(copy.contains("7 日平滑趋势"))
            #expect(copy.contains("斤"))
        }
    }

    @Test("按自定义与内置标签拆分计算独立变化曲线")
    func taggedTrendSeriesCalculation() {
        let entries = [
            BodyEntry(recordedAt: makeDate(daysFromStart: 0), weightKg: 66.0, tags: [.morningFasting], tagNames: ["生酮日"]),
            BodyEntry(recordedAt: makeDate(daysFromStart: 0).addingTimeInterval(36000), weightKg: 67.2, tags: [.beforeBed]),
            BodyEntry(recordedAt: makeDate(daysFromStart: 1), weightKg: 65.6, tags: [.morningFasting], tagNames: ["生酮日"]),
            BodyEntry(recordedAt: makeDate(daysFromStart: 1).addingTimeInterval(36000), weightKg: 66.8, tags: [.beforeBed]),
            BodyEntry(recordedAt: makeDate(daysFromStart: 2), weightKg: 65.3, tags: [.morningFasting])
        ]

        let series = TrendCalculator.calculateByTags(
            entries: entries,
            tagNames: ["晨起空腹", "睡前", "生酮日"],
            algorithm: .exponential(alpha: 0.2),
            range: .allTime
        )

        #expect(series.count == 3)
        #expect(series[0].tagName == "晨起空腹")
        #expect(series[0].points.count == 3)
        #expect(series[1].tagName == "睡前")
        #expect(series[1].points.count == 2)
        #expect(series[2].tagName == "生酮日")
        #expect(series[2].points.count == 2)
        // 晨起曲线不受睡前高体重污染
        #expect(series[0].points.last!.trendWeightKg < series[1].points.last!.trendWeightKg)
    }

    @Test("围度与体脂率数据导出 CSV 包含完整字段")
    func csvExportIncludesBodyFatAndMeasurements() {
        let entry = BodyEntry(
            recordedAt: makeDate(daysFromStart: 0),
            weightKg: 64.5,
            bodyFatPercent: 18.4,
            measurements: BodyMeasurements(waistCm: 74.0, hipCm: 92.5),
            tags: [.morningFasting, .workout],
            tagNames: ["生酮日"],
            note: "状态不错, 保持"
        )

        let csv = CSVExporter.export(entries: [entry], unit: .jin)
        #expect(csv.contains("weight_jin"))
        #expect(csv.contains("129.00"))
        #expect(csv.contains("18.4"))
        #expect(csv.contains("74.0"))
        #expect(csv.contains("生酮日"))
        #expect(csv.contains("\"状态不错, 保持\""))
    }
}
