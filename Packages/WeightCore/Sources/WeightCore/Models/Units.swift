import Foundation

/// 体重显示与输入单位（内部统一以千克 kg 存储，避免换算精度损失）
public enum WeightUnit: String, Codable, CaseIterable, Sendable, Identifiable {
    case kilograms
    case jin
    case pounds

    public var id: String { rawValue }

    /// 单位简写符号
    public var symbol: String {
        switch self {
        case .kilograms: "kg"
        case .jin: "斤"
        case .pounds: "lb"
        }
    }

    /// 中文展示名称
    public var localizedName: String {
        switch self {
        case .kilograms: "千克 (kg)"
        case .jin: "市斤 (500g)"
        case .pounds: "磅 (lb)"
        }
    }

    /// 常用快速切换循环（默认聚焦 kg 与 斤）
    public var nextPrimaryUnit: WeightUnit {
        switch self {
        case .kilograms: .jin
        case .jin: .kilograms
        case .pounds: .kilograms
        }
    }

    /// 滚轮/步进微调步长（显示单位下）
    public var stepIncrement: Double {
        switch self {
        case .kilograms: 0.1
        case .jin: 0.1
        case .pounds: 0.2
        }
    }

    /// 将千克转换为当前单位数值
    public func fromKilograms(_ kg: Double) -> Double {
        switch self {
        case .kilograms: kg
        case .jin: kg * 2.0
        case .pounds: kg / 0.45359237
        }
    }

    /// 将当前单位数值转换为标准千克
    public func toKilograms(_ value: Double) -> Double {
        switch self {
        case .kilograms: value
        case .jin: value / 2.0
        case .pounds: value * 0.45359237
        }
    }

    /// 格式化显示数值（保留 1 位小数）
    public func format(_ kg: Double, includeUnit: Bool = true, signed: Bool = false) -> String {
        let converted = fromKilograms(kg)
        let rounded = (converted * 10).rounded() / 10
        let absFormatted = String(format: "%.1f", abs(rounded))
        let prefix: String
        if rounded < 0 {
            prefix = "-"
        } else if signed && rounded > 0 {
            prefix = "+"
        } else {
            prefix = ""
        }
        if includeUnit {
            return "\(prefix)\(absFormatted) \(symbol)"
        }
        return "\(prefix)\(absFormatted)"
    }
}

/// 围度长度单位（内部统一以厘米 cm 存储）
public enum LengthUnit: String, Codable, CaseIterable, Sendable, Identifiable {
    case centimeters
    case inches

    public var id: String { rawValue }

    public var symbol: String {
        switch self {
        case .centimeters: "cm"
        case .inches: "in"
        }
    }

    public func fromCentimeters(_ cm: Double) -> Double {
        switch self {
        case .centimeters: cm
        case .inches: cm / 2.54
        }
    }

    public func toCentimeters(_ value: Double) -> Double {
        switch self {
        case .centimeters: value
        case .inches: value * 2.54
        }
    }

    public func format(_ cm: Double, includeUnit: Bool = true) -> String {
        let converted = fromCentimeters(cm)
        let valueText = String(format: "%.1f", converted)
        return includeUnit ? "\(valueText) \(symbol)" : valueText
    }
}
