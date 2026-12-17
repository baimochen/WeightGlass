# WeightGlass（轻玻璃体重）

面向 **iOS 26.0+** 的原生体重、体脂率与身体围度记录应用，遵循 Apple **Liquid Glass（液态玻璃）** 设计规范，核心以「平滑移动平均趋势」过滤日常水分与饮食波动。

## 核心特性

- **iOS 26 原生液态玻璃交互**：
  - `TabView` 搭配 `.tabBarMinimizeBehavior(.onScrollDown)` 与 `.tabViewBottomAccessory` 常驻悬浮记重胶囊。
  - `GlassEffectContainer` + `.glassEffectID` 实现时间范围切换与单位切换的流体融合形变。
  - 内容层（趋势图、数据卡片、历史列表）保持纯净可读，严守不「玻璃叠玻璃」原则。
- **中文常用单位一键切换**：内部统一以标准 `kg` / `cm` 存储，界面支持 **`kg` / `市斤（500g）` / `lb`** 无损一键切换。
- **完整体征维度**：支持体重、体脂率（`%`）、身体围度（腰围/臀围/胸围/臂围/大腿围）、情境标签与备注。
- **Apple Health & Siri 集成**：支持 HealthKit 体重/体脂/腰围同步、AppIntents 语音记重、WidgetKit 透明/色调模式小组件。
- **独立可测的核心包**：`Packages/WeightCore` 零 UIKit 依赖，可直接在本机通过 `swift test` 验证核心算法。

## 目录结构

```text
WeightGlass/
├── Packages/WeightCore/        # 独立 Swift Package（领域模型、单位换算、EMA/SMA、里程碑、CSV）
├── WeightGlassApp/             # iOS 26 主应用（SwiftUI + SwiftData + HealthKit + AppIntents）
├── WeightGlassWidget/          # WidgetKit 桌面小组件（支持 Clear / Tinted 液态玻璃模式）
├── project.yml                 # XcodeGen 工程配置文件
└── .github/workflows/ci.yml    # GitHub Actions CI（WeightCore 单测 + iOS 26 构建）
```

## 本地验证与工程生成

1. 运行核心算法单元测试（仅需 Swift 工具链）：
   ```bash
   swift test --package-path Packages/WeightCore
   ```
2. 在安装有 Xcode 26+ 的 macOS 上生成并打开 Xcode 工程：
   ```bash
   brew install xcodegen
   xcodegen generate
   open WeightGlass.xcodeproj
   ```
