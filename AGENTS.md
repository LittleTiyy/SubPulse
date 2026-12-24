# SubPulse 工程协作约束

## 安全改动约束（safe-change）
- 档位：M
- 测试命令：`./test.sh`（改前改后都要跑，必须全部通过；禁止直接跑裸 `swift test`）
- 核心路径：
  - 计费周期与跨天续费推算（`SubscriptionModels`）
  - 拼车拆分（none/equal/custom，含跨币种实付与旧 JSON 兼容）与汇率折算（`ExchangeRateService`）
  - 账单多维分析与 12 个月现金流预测（`SubscriptionAnalyticsReport`）
  - 配置 JSON 读写与导入导出兼容（`SubscriptionStorage`）
  - 菜单栏跨天/唤醒刷新与通知调度（`SubPulseApp`、`ReminderScheduler`）
- 已知脆弱区：
  - `SubPulseApp.swift`：系统通知回调必须安全切回 `@MainActor`（曾因跨天通知在后台线程触发崩溃）
  - `SubscriptionModels.swift` / `SubPulseStore.swift`：拼车字段与旧版 JSON 兼容、筛选排除状态
  - `SubscriptionStorage.swift`：修改模型字段必须保证旧 JSON 可正常解码，防止静默回退空文档覆盖用户数据
- 规则：修 Bug 先写复现测试；不改测试迁就代码；挂了先回退；交付附 `./test.sh` 验证证据
