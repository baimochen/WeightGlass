# WeightGlass（轻玻璃体重）

> 面向 **iOS 26.0+** 的原生体重、体脂率与身体围度记录应用——严格遵循 Apple **Liquid Glass（液态玻璃）** 设计规范，以「平滑移动平均趋势」过滤每日水分、钠摄入与饮食波动，帮助你客观追踪长期身体变化。

---

## 核心特性

### 1. 原生 iOS 26 液态玻璃设计（Liquid Glass HIG）
- **控制层与内容层分离**：主界面图表（Swift Charts）、趋势 Hero 卡片与历史记录列表保持纯净高对比度阅读体验，严守不「玻璃叠玻璃」原则。
- **动态悬浮导航**：原生 `TabView` 搭配 `.tabBarMinimizeBehavior(.onScrollDown)`，下滑浏览时自动收起底部悬浮标签栏，右上角提供干净的液态玻璃 `+` 入口。
- **流体融合形变**：时间范围切换（`7天` / `30天` / `90天` / `全部`）使用 `GlassEffectContainer` 与 `.glassEffectID(_:in:)` 实现丝滑过渡。
- **桌面小组件与液态玻璃图标**：内置 1024×1024 液态玻璃质感应用图标；`WeightGlassWidget` 原生支持 iOS 26 主屏幕「透明（Clear）」与「色调（Tinted）」渲染模式（`.containerBackground(for: .widget)`、`.widgetAccentable()`、`.widgetAccentedRenderingMode(.accentedDesaturated)`）。

### 2. 中文用户友好与全维度体征记录
- **单位设置在「目标与设置」中集中管理**：内部全部以国际标准 `kg` 与 `cm` 存储，可在设置页无损切换 **`kg`（千克）**、**`斤`（市斤 500g）** 与 **`lb`（磅）**。
- **自定义标签与按标签对比曲线**：除 8 种内置情境标签外，支持在记重或设置页自定义标签名称与图标；首页趋势图支持**单选查看某标签独立变化曲线**，或**多选叠加对比不同标签的走势**。
- **体征全维度覆盖**：支持体重、**体脂率（`%`）**、**身体围度（腰围 / 臀围 / 胸围 / 臂围 / 大腿围）**、BMI 自动计算与自由备注。
- **温和波动解读**：结合 7 日趋势与单日变化自动生成非评判性中文反馈（例如“今日秤重 +0.4 kg，但 7 日平滑趋势仍下降 0.3 kg，多为短期水分或饮食波动”）。

### 3. 平滑趋势算法与生态集成
- **双平滑引擎**：默认采用带**漏记天数时间衰减修正**的指数移动平均（EMA），也支持切换为 7 日简单移动平均（SMA）。
- **微里程碑与动态达成日预测**：将长远目标拆分为阶段性小里程碑，并基于近 21 日趋势斜率（最小二乘法）推算预计达成日期。
- **Apple Health 双向同步**：通过 `HealthSyncService` 读写体重（`bodyMass`）、体脂率（`bodyFatPercentage`）与腰围（`waistCircumference`），使用 `HKMetadataKeySyncIdentifier` 防止重复导入。
- **Siri 与快捷指令**：内置 `AppIntents`（`LogWeightIntent`），支持语音呼出记录体重与体脂。
- **CSV 一键导出**：支持在「目标与设置」中随时导出完整历史记录备份。

---

## 工程架构

```text
WeightGlass/
├── Packages/
│   └── WeightCore/                    # 独立纯 Swift Package（零 UIKit 依赖，支持 swift test）
│       ├── Sources/WeightCore/
│       │   ├── Models/                # WeightUnit / LengthUnit / BodyEntry / BodyMeasurements / GoalPlan
│       │   ├── Algorithms/            # TrendCalculator (EMA/SMA) / InsightCalculator (里程碑与ETA)
│       │   └── Formatting/            # CSVExporter
│       └── Tests/WeightCoreTests/     # 单元测试（单位换算、水肿平滑、漏记衰减、导出等）
├── WeightGlassApp/                    # iOS 26 主应用 Target（SwiftUI + SwiftData + HealthKit + AppIntents）
│   ├── App/                           # WeightGlassApp、AppPreferences、ReminderService
│   ├── Persistence/                   # SwiftData @Model（StoredBodyEntry、StoredGoalPlan）
│   ├── HealthKit/                     # HealthSyncService（actor 并发读写）
│   ├── Intents/                       # Siri / 快捷指令
│   └── Features/                      # Overview / LogEntry / History / Settings / RootTabView
├── WeightGlassWidget/                 # WidgetKit 桌面小组件扩展
├── project.yml                        # XcodeGen 工程配置文件
└── .github/workflows/ci.yml           # GitHub Actions CI（单测 + 模拟器构建 + 未签名 IPA 发布）
```

---

## 安装与构建

### 方式一：直接下载 CI 构建的未签名 IPA
- 前往本仓库 [Releases (`latest`)](https://github.com/baimochen/WeightGlass/releases/tag/latest) 获取最新构建的 `WeightGlass-iOS26-unsigned.ipa`。
- **说明**：由于未包含付费 Apple Developer 签名证书，该 `.ipa` 为**未签名构建包**，请在 **iOS 26.0+** 设备上使用 **SideStore / AltStore / TrollStore / Xcode** 等工具自签安装（注：部分自签工具在非付费证书下可能需要关闭或重新配置 App Group / HealthKit Entitlement）。

### 方式二：本地 Xcode 构建（推荐用于真机调试与完整 HealthKit 权限）
1. 环境要求：**macOS + Xcode 26.0+（含 iOS 26 SDK）**、**XcodeGen**。
2. 生成工程并打开：
   ```bash
   brew install xcodegen
   xcodegen generate
   open WeightGlass.xcodeproj
   ```
3. 在 Xcode 中将 `WeightGlassApp` 与 `WeightGlassWidget` 的 **Signing & Capabilities** 切换为你的个人 Apple 开发者团队，选择真机或 iOS 26 模拟器运行即可。

### 方式三：仅运行核心算法单元测试（无需 Xcode）
```bash
swift test --package-path Packages/WeightCore
```
