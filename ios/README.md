# 汇率换算器 iOS 版

桌面版同一套换算逻辑的 SwiftUI 实现，用 **iOS 27 SDK** 构建，最低可运行到 iOS 17（iOS 27 设备上按系统最新样式渲染）。

## 构建环境

iOS 应用只能在 macOS 上用 Xcode 编译，Windows 上无法生成 ipa。

| 项目 | 要求 |
| --- | --- |
| 系统 | macOS Tahoe 26.6 或更新版本 |
| Xcode | Xcode 27（含 iOS 27 SDK、Swift 6.4） |
| 部署目标 | iOS 17.0（用 iOS 27 SDK 构建，向前兼容） |

## 运行

1. 用 Xcode 打开 `ios/RateConverter.xcodeproj`
2. 选一个模拟器（如 iPhone 17），⌘R 直接运行
3. 跑真机时先在 **Signing & Capabilities** 里选自己的 Team，并把 `PRODUCT_BUNDLE_IDENTIFIER`（默认 `com.rateconverter.ios`）改成你自己的唯一值

命令行构建（模拟器，不签名）：

```bash
cd ios
xcodebuild -project RateConverter.xcodeproj -scheme RateConverter \
  -configuration Debug -sdk iphonesimulator \
  -derivedDataPath build CODE_SIGNING_ALLOWED=NO build
```

## 上架 / 装到手机

- **App Store**：App Store Connect 建应用 → Xcode 里 Product → Archive → Distribute App
- **免费 Apple ID**：直接选真机运行即可自签，证书 7 天过期，到期重新运行一次
- **没有 Mac**：`ci/ios-build.yml` 是一份 GitHub Actions 配置，复制到仓库的 `.github/workflows/` 就能用 macOS runner 编译，产出模拟器包和未签名的 ipa（可再用 AltStore / Sideloadly 用自己的 Apple ID 重签）

## 与桌面版的功能对应

| 功能 | 桌面版 | iOS 版 |
| --- | --- | --- |
| 默认货币 | CNY / HKD / JPY / USD | 相同 |
| 任一货币输入即时换算其余 | ✓ | ✓ |
| 千分位、全角数字、四则运算输入 | ✓ | ✓（表达式在结束编辑时求值） |
| 切换货币 | ↑ ↓ Tab | 键盘工具条上的 ⌃ ⌄ |
| 清空当前输入 | Esc | 键盘工具条「清空」 |
| 添加 / 移除货币 | 卡片悬停 ✕ / 搜索对话框 | 长按卡片，或「编辑」后点 ✕ / 搜索弹窗 |
| 记住货币列表与金额 | ✓ | ✓（UserDefaults） |
| 启动即刷新、每 30 分钟检查 | ✓ | ✓，另支持下拉刷新 |
| 断网用缓存汇率 | ✓ | ✓ |
| 窗口置顶、窗口位置记忆 | ✓ | 无（iOS 没有桌面窗口的概念） |
| 深色模式 | 仅浅色 | 跟随系统 |

## 目录

| 路径 | 说明 |
| --- | --- |
| `RateConverter/RateConverterApp.swift` | App 入口 |
| `RateConverter/Views/ConverterView.swift` | 主界面：卡片列表、刷新、状态栏、键盘工具条 |
| `RateConverter/Views/CurrencyCard.swift` | 单张货币卡片 |
| `RateConverter/Views/AddCurrencyView.swift` | 添加货币弹窗 |
| `RateConverter/Views/Theme.swift` | 配色、圆形徽标 |
| `RateConverter/Models/ConverterModel.swift` | 界面状态与换算逻辑 |
| `RateConverter/Models/AppSettings.swift` | 设置与汇率缓存的数据结构 |
| `RateConverter/Services/RateService.swift` | 汇率获取（主源 + 备用源） |
| `RateConverter/Services/SettingsStore.swift` | 持久化 |
| `RateConverter/Logic/Calc.swift` | 输入解析、四则运算求值、数字格式化 |
| `RateConverter/Logic/CurrencyCatalog.swift` | 159 种货币的中文名、符号、小数位、配色 |

汇率数据源与桌面版相同（ExchangeRate-API 主源 + fawazahmed0/currency-api 备用），免费、无需 API Key，每日更新，仅供参考。

## 图标

`tools/make-ios-icon.ps1` 用与桌面版同一套设计生成 1024×1024 图标（蓝色渐变 + 白色 ¥）。

```powershell
powershell -ExecutionPolicy Bypass -File tools\make-ios-icon.ps1
```

## 这个工程验证到什么程度

这些是在 Windows 上能做的检查，已经跑过并通过：

- 11 个 Swift 文件全部通过 tree-sitter 语法解析，无语法错误
- `project.pbxproj` 能按 OpenStep plist 解析；43 个对象、42 处引用全部对得上；Sources 编译清单与磁盘上的文件一一对应
- 货币表与 C# 原版**逐行一致**（159 行代码、中文名、符号，以及小数位集合、固定配色、调色板）
- 图标是 1024×1024、无透明通道的 PNG

**没有验证**：真实编译。这台机器是 Windows，没有 Xcode，所以 `swiftc` 的类型检查一次都没跑过。第一次在 Mac 上构建如果报错，最可能是签名配置或 Xcode 版本差异；语法层面已经用解析器确认过。
