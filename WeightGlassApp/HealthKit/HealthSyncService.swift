import Foundation
import WeightCore

#if canImport(HealthKit)
import HealthKit
#endif

/// 从 Apple Health 拉取的外部体征记录
public struct ImportedHealthSample: Sendable {
    public let uuid: UUID
    public let date: Date
    public let weightKg: Double
    public let bodyFatPercent: Double?
    public let waistCm: Double?
}

/// Apple Health (HealthKit) 异步读写与去重服务
public actor HealthSyncService {
    public static let shared = HealthSyncService()

    #if canImport(HealthKit)
    private let store = HKHealthStore()
    #endif

    public init() {}

    public var isAvailable: Bool {
        #if canImport(HealthKit)
        HKHealthStore.isHealthDataAvailable()
        #else
        false
        #endif
    }

    /// 请求体重、体脂率与腰围读写权限
    public func requestAuthorization() async throws {
        #if canImport(HealthKit)
        guard HKHealthStore.isHealthDataAvailable() else { return }

        let types: Set<HKSampleType> = [
            HKQuantityType(.bodyMass),
            HKQuantityType(.bodyFatPercentage),
            HKQuantityType(.waistCircumference)
        ]

        try await store.requestAuthorization(toShare: types, read: types)
        #endif
    }

    /// 将本地记录写入 Apple Health（通过 SyncIdentifier 防重复）
    public func saveEntry(_ entry: BodyEntry) async throws {
        #if canImport(HealthKit)
        guard HKHealthStore.isHealthDataAvailable() else { return }

        var samples: [HKQuantitySample] = []
        let syncBase = entry.id.uuidString

        let weightSample = HKQuantitySample(
            type: HKQuantityType(.bodyMass),
            quantity: HKQuantity(unit: .gramUnit(with: .kilo), doubleValue: entry.weightKg),
            start: entry.recordedAt,
            end: entry.recordedAt,
            metadata: [
                HKMetadataKeySyncIdentifier: "\(syncBase)-weight",
                HKMetadataKeySyncVersion: 1
            ]
        )
        samples.append(weightSample)

        if let bodyFat = entry.bodyFatPercent {
            let fatSample = HKQuantitySample(
                type: HKQuantityType(.bodyFatPercentage),
                quantity: HKQuantity(unit: .percent(), doubleValue: bodyFat / 100.0),
                start: entry.recordedAt,
                end: entry.recordedAt,
                metadata: [
                    HKMetadataKeySyncIdentifier: "\(syncBase)-bodyfat",
                    HKMetadataKeySyncVersion: 1
                ]
            )
            samples.append(fatSample)
        }

        if let waistCm = entry.measurements?.waistCm {
            let waistSample = HKQuantitySample(
                type: HKQuantityType(.waistCircumference),
                quantity: HKQuantity(unit: .meterUnit(with: .centi), doubleValue: waistCm),
                start: entry.recordedAt,
                end: entry.recordedAt,
                metadata: [
                    HKMetadataKeySyncIdentifier: "\(syncBase)-waist",
                    HKMetadataKeySyncVersion: 1
                ]
            )
            samples.append(waistSample)
        }

        try await store.save(samples)
        #endif
    }

    /// 读取最近 90 天内由其他体脂秤/应用写入的体重数据
    public func fetchRecentWeightSamples(days: Int = 90) async throws -> [ImportedHealthSample] {
        #if canImport(HealthKit)
        guard HKHealthStore.isHealthDataAvailable() else { return [] }

        let startDate = Calendar.current.date(byAdding: .day, value: -days, to: Date()) ?? Date.distantPast
        let predicate = HKQuery.predicateForSamples(withStart: startDate, end: Date(), options: .strictStartDate)
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.quantitySample(type: HKQuantityType(.bodyMass), predicate: predicate)],
            sortDescriptors: [SortDescriptor(\.startDate, order: .forward)]
        )
        let results = try await descriptor.result(for: store)

        return results.compactMap { sample in
            // 忽略本应用自己写入的样本
            if sample.sourceRevision.source.bundleIdentifier == Bundle.main.bundleIdentifier {
                return nil
            }
            let kg = sample.quantity.doubleValue(for: .gramUnit(with: .kilo))
            return ImportedHealthSample(
                uuid: sample.uuid,
                date: sample.startDate,
                weightKg: kg,
                bodyFatPercent: nil,
                waistCm: nil
            )
        }
        #else
        return []
        #endif
    }
}
