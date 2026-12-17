import Foundation

/// 内置体重情境标签（预设）
public enum ContextTag: String, Codable, CaseIterable, Sendable, Identifiable, Hashable {
    case morningFasting
    case beforeBed
    case afterMeal
    case workout
    case waterRetention
    case period
    case soreness
    case travel

    public var id: String { rawValue }

    public var localizedTitle: String {
        switch self {
        case .morningFasting: "晨起空腹"
        case .beforeBed: "睡前"
        case .afterMeal: "餐后/聚餐"
        case .workout: "运动后"
        case .waterRetention: "水肿/高盐"
        case .period: "生理期"
        case .soreness: "肌肉酸痛"
        case .travel: "出差/作息变"
        }
    }

    public var systemImage: String {
        switch self {
        case .morningFasting: "sun.horizon"
        case .beforeBed: "moon.stars"
        case .afterMeal: "fork.knife"
        case .workout: "figure.run"
        case .waterRetention: "drop.fill"
        case .period: "calendar.circle"
        case .soreness: "bolt.heart"
        case .travel: "airplane"
        }
    }
}

/// 统一标签定义（兼容内置预设标签与用户自定义标签）
public struct TagDefinition: Codable, Equatable, Hashable, Sendable, Identifiable {
    public let id: String
    public var title: String
    public var systemImage: String
    public var isCustom: Bool

    public init(id: String? = nil, title: String, systemImage: String = "tag.fill", isCustom: Bool = true) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        self.id = id ?? trimmed
        self.title = trimmed
        self.systemImage = systemImage
        self.isCustom = isCustom
    }

    public static let builtInPresets: [TagDefinition] = ContextTag.allCases.map {
        TagDefinition(id: $0.rawValue, title: $0.localizedTitle, systemImage: $0.systemImage, isCustom: false)
    }

    /// 供用户创建自定义标签时可选的图标列表
    public static let customSymbolOptions: [String] = [
        "tag.fill",
        "flame.fill",
        "leaf.fill",
        "cup.and.saucer.fill",
        "drop.fill",
        "figure.strengthtraining.traditional",
        "bed.double.fill",
        "sparkles",
        "heart.fill",
        "pills.fill"
    ]
}

/// 身体围度记录（统一以厘米 cm 存储）
public struct BodyMeasurements: Codable, Equatable, Hashable, Sendable {
    public var waistCm: Double?
    public var hipCm: Double?
    public var chestCm: Double?
    public var armCm: Double?
    public var thighCm: Double?

    public init(
        waistCm: Double? = nil,
        hipCm: Double? = nil,
        chestCm: Double? = nil,
        armCm: Double? = nil,
        thighCm: Double? = nil
    ) {
        self.waistCm = waistCm
        self.hipCm = hipCm
        self.chestCm = chestCm
        self.armCm = armCm
        self.thighCm = thighCm
    }

    public var isEmpty: Bool {
        waistCm == nil && hipCm == nil && chestCm == nil && armCm == nil && thighCm == nil
    }

    /// 按顺序列出已填写的围度摘要，便于列表和详情展示
    public func nonEmptyItems(unit: LengthUnit = .centimeters) -> [(label: String, formattedValue: String)] {
        let pairs: [(String, Double?)] = [
            ("腰围", waistCm),
            ("臀围", hipCm),
            ("胸围", chestCm),
            ("臂围", armCm),
            ("大腿围", thighCm)
        ]
        return pairs.compactMap { label, value in
            guard let value else { return nil }
            return (label, unit.format(value))
        }
    }
}

/// 单条体重与体征记录领域模型
public struct BodyEntry: Codable, Equatable, Hashable, Sendable, Identifiable {
    public let id: UUID
    public var recordedAt: Date
    public var weightKg: Double
    public var bodyFatPercent: Double?
    public var measurements: BodyMeasurements?
    /// 标签名称列表（支持内置标签标题与用户自定义标签）
    public var tagNames: [String]
    public var note: String
    public var healthKitUUID: UUID?

    public init(
        id: UUID = UUID(),
        recordedAt: Date = Date(),
        weightKg: Double,
        bodyFatPercent: Double? = nil,
        measurements: BodyMeasurements? = nil,
        tags: [ContextTag] = [],
        tagNames: [String] = [],
        note: String = "",
        healthKitUUID: UUID? = nil
    ) {
        self.id = id
        self.recordedAt = recordedAt
        self.weightKg = weightKg
        self.bodyFatPercent = bodyFatPercent
        self.measurements = measurements

        var merged: [String] = []
        for candidate in tags.map(\.localizedTitle) + tagNames {
            let trimmed = candidate.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty, !merged.contains(trimmed) {
                merged.append(trimmed)
            }
        }
        self.tagNames = merged
        self.note = note
        self.healthKitUUID = healthKitUUID
    }

    /// 根据当前身高计算 BMI（身高为空或无效时返回 nil）
    public func bmi(heightCm: Double?) -> Double? {
        guard let heightCm, heightCm > 50 else { return nil }
        let heightMeters = heightCm / 100.0
        return weightKg / (heightMeters * heightMeters)
    }
}

/// 目标与阶段里程碑配置
public struct GoalPlan: Codable, Equatable, Sendable {
    public var startWeightKg: Double
    public var targetWeightKg: Double
    public var startDate: Date
    /// 每个微里程碑的间隔（千克，默认 2 kg 即 4 斤）
    public var milestoneStepKg: Double
    public var targetBodyFatPercent: Double?
    public var heightCm: Double?

    public init(
        startWeightKg: Double,
        targetWeightKg: Double,
        startDate: Date = Date(),
        milestoneStepKg: Double = 2.0,
        targetBodyFatPercent: Double? = nil,
        heightCm: Double? = nil
    ) {
        self.startWeightKg = startWeightKg
        self.targetWeightKg = targetWeightKg
        self.startDate = startDate
        self.milestoneStepKg = max(0.5, milestoneStepKg)
        self.targetBodyFatPercent = targetBodyFatPercent
        self.heightCm = heightCm
    }

    /// 目标方向：减重为 -1，增重为 +1，维持为 0
    public var direction: Int {
        let diff = targetWeightKg - startWeightKg
        if abs(diff) < 0.05 { return 0 }
        return diff < 0 ? -1 : 1
    }
}
