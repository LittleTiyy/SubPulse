<p align="center">
  <img src="docs/app-icon.png" width="112" height="112" alt="SubPulse App Icon" />
</p>

<h1 align="center">SubPulse</h1>

<p align="center">
  一款原生 macOS 菜单栏个人订阅账单手账，采用 <strong>Takram 日式温润美学</strong>，支持自由管理任意订阅、多币种实时汇率换算、月/年现金流分析与原生系统续费提醒。
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-13.0%2B-4E7A65?style=flat-square" alt="macOS 13+" />
  <img src="https://img.shields.io/badge/Swift-6.0-C86D51?style=flat-square" alt="Swift 6" />
  <img src="https://img.shields.io/badge/License-MIT-6E685F?style=flat-square" alt="MIT License" />
</p>

---

## 核心特性

- **极简菜单栏交互**
  - **左键单击**：弹出「订阅快览」Popover，一眼掌握月均折算、年化总计与近期即将扣费项。
  - **左键双击**：直接打开完整独立看板窗口。
  - **右键点击**：弹出原生快捷菜单（完整看板 / 快速添加 / 更新汇率 / 隐私模式 / 设置 / 退出）。
  - 可选在菜单栏图标旁直接显示「本月折算金额」。

- **自由完备的订阅管理**
  - **极简必填 + 丰富选填**：仅服务名称、金额、币种、计费周期、日期为必填；其余渠道、登录账号、备注、拼车分摊、管理页链接、试用期开关全部折叠选填。
  - **灵活计费周期**：支持 `月付`、`年付`、`季付`、`半年付`、`周付`、`双周付`、`日付`、`自定义每 N 天`、`一次性买断`。
  - **双日期录入模式**：支持按 **「订阅开始日」**（自动按周期推算下次扣费日）或 **「下次扣费日」** 录入。
  - **多维度信息记录**：记录订阅渠道（App Store / 官网订阅 / Google Play / 支付宝微信 / 拼车代充）、登录方式（Google / GitHub / Apple / 邮箱 / 手机）与登录账号、支付方式、拼车分摊（支持 `不拆分` / `按人数均分` / `自定义实付`，且实付币种可与原订阅币种不同）及直出备注。

- **真实品牌图标引擎**
  - 内置 50+ 常见服务（ChatGPT、Claude、Gemini、Cursor、OpenCode、Grok、Netflix、Spotify、iCloud、1Password、Notion、Figma 等）品牌域名映射，自动拉取高清 Logo 并永久缓存在本地。
  - 自定义服务填写「退订 / 管理链接」即可自动抓取对应域名图标；无网时优雅降级为内置离线图标或精选矢量图标。

- **多币种与实时汇率换算**
  - 支持任意原币种录入（内置 `CNY / USD / HKD / JPY / EUR / GBP / TWD / SGD / KRW / TRY / NGN / ARS` 等，亦支持手填任意 ISO 币种代码）。
  - 随时切换全局 **Display 展示货币**，所有卡片与统计图实时重算。
  - 接入免 Key 的 **ExchangeRate-API** 与 **Frankfurter (ECB)** 双源参考汇率，每日自动更新并缓存 24 小时，离线可用。

- **月账单 / 年账单分析**
  - 一键切换「月账单分析」与「年账单分析」，对比**当月实扣现金流**与**月均摊平成本**。
  - **未来 12 个月扣费现金流预测柱状图**（陶土橙自动高亮年付高峰月）。
  - 按 **分类 / 订阅渠道 / 计费周期 / 原币种 / 单项** 五维拆解支出构成，并支持筛选部分订阅进行专项分析。

- **原生系统续费提醒 & 一键隐私模式**
  - 基于 macOS `UNUserNotificationCenter` 排期本地日历通知，支持全局与单条订阅自定义提前天数（0~7 天）与提醒时间，点击通知直达看板。
  - 顶部一键开启「隐私模式」，同时隐藏所有订阅金额与登录账号，方便截屏或投屏分享。

---

## 下载安装（推荐）

前往 [GitHub Releases 最新版本](https://github.com/LittleTiyy/SubPulse/releases/latest) 下载 **`SubPulse-2.0.0-universal.dmg`**（Universal 通用包，原生支持 Apple Silicon M 系列与 Intel Mac，需 **macOS 13.0+**）：

1. 双击打开 `.dmg`，将 `SubPulse.app` 拖入 `Applications` 文件夹。
2. 如部分网络或聊天工具限制 `.dmg`，也可下载对应的 `SubPulse-2.0.0-universal.zip`，解压后将 `SubPulse.app` 移入 `Applications`。

> **首次打开提示**：当前分发包采用本地 ad-hoc 自签名（未经 Apple 开发者公证）。若首次打开提示“无法验证开发者”或“已损坏，无法打开”，在终端执行一次：
> ```bash
> xattr -cr /Applications/SubPulse.app
> ```
> 然后重新双击打开即可（或在「系统设置 → 隐私与安全性」底部点击「仍要打开」）。

---

## 本地构建与安装

环境要求：**macOS 13.0+**，已安装 Swift 6 / Xcode Command Line Tools。

```bash
git clone https://github.com/LittleTiyy/SubPulse.git
cd SubPulse
./scripts/build-app.sh
```

构建完成后，应用位于 `dist/SubPulse.app`，直接复制到 `/Applications` 即可使用：

```bash
cp -R dist/SubPulse.app /Applications/SubPulse.app
open /Applications/SubPulse.app
```

---

## 数据与隐私

- **100% 本地优先，零遥测、零云端账号绑定、零钥匙串弹窗。**
- 所有本地文件均存放在 `~/Library/Application Support/SubPulse/`：
  - `subscriptions.json`：订阅账单主数据（支持在设置页一键导出 / 导入 JSON 备份）
  - `fx-cache.json`：24 小时汇率缓存
  - `icon-cache/`：本地缓存的品牌图标

---

## 项目结构

```text
SubPulse/
├── Package.swift
├── test.sh                        # 一键离线测试与构建入口（统一验证命令）
├── Resources/
│   ├── AppIcon.icns               # Takram 风格专属图标
│   ├── Info.plist
│   └── Brands/                    # 离线兜底品牌图标
├── Sources/
│   ├── SubPulseCore/              # 数据模型、月/年账单分析、双源汇率、JSON 持久化
│   └── SubPulseApp/               # 菜单栏应用、Takram 主题、Popover、看板、提醒调度、品牌图标引擎
├── Tests/
│   └── SubPulseCoreTests/         # 核心路径与旧版 JSON 兼容特征测试
└── scripts/
    ├── build-app.sh               # 本地一键编译签名打包脚本
    └── package-release.sh         # Universal（arm64 + x86_64）DMG/ZIP 发布打包脚本
```

## License

[MIT](LICENSE)
