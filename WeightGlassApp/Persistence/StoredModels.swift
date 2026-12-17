import Foundation
import SwiftData
import WeightCore

@Model
public final class StoredBodyEntry {
    @Attribute(.unique) public var entryID: UUID
    public var recordedAt: Date
    public var weightKg: Double
    public var bodyFatPercent: Double?
    public var waistCm: Double?
    public var hipCm: Double?
    public var chestCm: Double?
    public var armCm: Double?
    public var thighCm: Double?
    public var tagRawValues: [String]
    public var note: String
    public var healthKitUUID: UUID?

    public init(
        entryID: UUID = UUID(),
        recordedAt: Date = Date(),
        weightKg: Double,
        bodyFatPercent: Double? = nil,
        waistCm: Double? = nil,
        hipCm: Double? = nil,
        chestCm: Double? = nil,
        armCm: Double? = nil,
        thighCm: Double? = nil,
        tagRawValues: [String] = [],
        note: String = "",
        healthKitUUID: UUID? = nil
    ) {
        self.entryID = entryID
        self.recordedAt = recordedAt
        self.weightKg = weightKg
        self.bodyFatPercent = bodyFatPercent
        self.waistCm = waistCm
        self.hipCm = hipCm
        self.chestCm = chestCm
        self.armCm = armCm
        self.thighCm = thighCm
        self.tagRawValues = tagRawValues
        self.note = note
        self.healthKitUUID = healthKitUUID
    }

    public convenience init(from domain: BodyEntry) {
        self.init(
            entryID: domain.id,
            recordedAt: domain.recordedAt,
            weightKg: domain.weightKg,
            bodyFatPercent: domain.bodyFatPercent,
            waistCm: domain.measurements?.waistCm,
            hipCm: domain.measurements?.hipCm,
            chestCm: domain.measurements?.chestCm,
            armCm: domain.measurements?.armCm,
            thighCm: domain.measurements?.thighCm,
            tagRawValues: domain.tags.map(\.rawValue),
            note: domain.note,
            healthKitUUID: domain.healthKitUUID
        )
    }

    public func apply(from domain: BodyEntry) {
        recordedAt = domain.recordedAt
        weightKg = domain.weightKg
        bodyFatPercent = domain.bodyFatPercent
        waistCm = domain.measurements?.waistCm
        hipCm = domain.measurements?.hipCm
        chestCm = domain.measurements?.chestCm
        armCm = domain.measurements?.armCm
        thighCm = domain.measurements?.thighCm
        tagRawValues = domain.tags.map(\.rawValue)
        note = domain.note
        healthKitUUID = domain.healthKitUUID
    }

    public func toDomain() -> BodyEntry {
        let measurements = BodyMeasurements(
            waistCm: waistCm,
            hipCm: hipCm,
            chestCm: chestCm,
            armCm: armCm,
            thighCm: thighCm
        )
        return BodyEntry(
            id: entryID,
            recordedAt: recordedAt,
            weightKg: weightKg,
            bodyFatPercent: bodyFatPercent,
            measurements: measurements.isEmpty ? nil : measurements,
            tags: tagRawValues.compactMap(ContextTag.init(rawValue:)),
            note: note,
            healthKitUUID: healthKitUUID
        )
    }
}

@Model
public final class StoredGoalPlan {
    public var startWeightKg: Double
    public var targetWeightKg: Double
    public var startDate: Date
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
        self.milestoneStepKg = milestoneStepKg
        self.targetBodyFatPercent = targetBodyFatPercent
        self.heightCm = heightCm
    }

    public convenience init(from domain: GoalPlan) {
        self.init(
            startWeightKg: domain.startWeightKg,
            targetWeightKg: domain.targetWeightKg,
            startDate: domain.startDate,
            milestoneStepKg: domain.milestoneStepKg,
            targetBodyFatPercent: domain.targetBodyFatPercent,
            heightCm: domain.heightCm
        )
    }

    public func toDomain() -> GoalPlan {
        GoalPlan(
            startWeightKg: startWeightKg,
            targetWeightKg: targetWeightKg,
            startDate: startDate,
            milestoneStepKg: milestoneStepKg,
            targetBodyFatPercent: targetBodyFatPercent,
            heightCm: heightCm
        )
    }
}
