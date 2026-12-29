# NewsRadar（iOS MVP）

原生 SwiftUI 通知与事件线 App（SwiftUI / iOS 17+ / Swift 5.9），不使用 WKWebView、不套网页。四页 Tab：事件线 / 推送 / 盯守 / 设置。

## MVP 范围

- **事件线**：Storyline 列表（`/api/v2/storylines`）与详情（`/api/v2/storyline/{id}`）时间线；阶段映射（threat/deployment/response/mediation/strike/counter/deescalation/statement/other）、等级 A（`level_a` 0-3）、权重 R（`weight_r` 0-100）、可信度、界面将 `new_old` 标签映射为【新】（新事件）或【旧】（旧事件新进展），未知值不显示徽标，接口枚举不变，未知字段为 nil 时不造假数据。
- **推送**：后端推送记录 `/api/v2/pushes` 历史列表（含 `level` String/Int 容错），无数据显空状态。
- **盯守**：`/api/v2/watchlist` 账号与 endpoint 健康计数 + `/api/v2/health` 的 `overall`/`live` 简单页（MVP 占位级）。
- **设置**：服务器 BaseURL、API Token（非空时 `Authorization: Bearer`）、通知开关（仅本地通知示例 `scheduleLocal(title:body:)`）。
- **Live Activities（本地完整实现）**：`NewsRadarWidgets` 锁屏大号 emoji 卡片（`NSSupportsLiveActivities=true`）。在 `StorylineDetailView` 的「锁屏卡片」区启动/更新/结束 Activity；App 回到前台（`scenePhase == .active`）与系统 `BGAppRefreshTask`（`fun.purefeed.newsradar.refresh`）时遍历现有 Activity 拉取 `storylineDetail` 同步最新进展；`ContentState` 由 `storyline + latest TimelineEvent` 组装，无 APNs 远程更新。
- **Live Activities emoji 映射**：先按文本关键词（空袭/轰炸→✈️、导弹→🚀、军舰/舰队/航母→🚢、地震→🌍、海啸→🌊、制裁→🚫、关税→💰、股市/暴跌/市场大跌→📉、战争/开战→⚔️），无关键词按阶段（strike→⚔️、counter→🚀、deployment→🚢、threat→⚠️、response→🗣️、mediation→🤝、deescalation→🕊️、statement→📢、other→🌍）；阶段中文标签：打击/反击/调兵/威胁/回应/斡旋/降温/表态/其他。
- 错误信封 `{ok,data,error,meta}` 与分页 `?limit=&cursor=`（`items`/`next_cursor`）由网络层契约统一处理。

## 详情事实节点

- 详情时间轴每步默认只展示事实节点：北京时间、谁对谁做了什么、来源、宣称或证实状态、【新】【旧】、等级，并沿用阶段与权重徽标。
- “谁对谁做了什么”优先使用后端 `actor`/`target`/`action` 结构化字段；后端字段未到时以标题作为事实行，均缺失时写明未提供，不编造主体、对象或动作。来源等字段缺失时明确显示未标注、未知或未提供。
- `summary` 的背景与影响分析放在默认折叠的“背景与影响（默认折叠）”中；`original_text` 继续放在折叠的“原文附录”中，与摘要相同则不重复展示。
- 全 App 时间统一强制按 `Asia/Shanghai` 显示并标注北京时间；详情时间解析失败时保留原文并标注“原文”，不把原文冒充北京时间。

## 无APNs时的真实边界

- **App 被杀或长时间后台时卡片不会远程更新**：本实现没有 APNs 远程更新（`pushType=nil`），Activity 只在 App 内或系统唤醒时被更新。
- **实时提醒靠 Bark**：本机不接收远程推送；实时响铃由 Bark 通道负责，点开 App 后详情页加载并自动同步卡片。
- **BGAppRefresh 由系统调度，不保证时效**：`BGTaskScheduler` 的 `earliestBeginDate` 只是最早时间，系统可能延后或跳过；`UIBackgroundModes=fetch` 不提供保活。
- **Activity 最长约 8 小时**：`ActivityContent` 的 `staleDate` 设为 8 小时后，iOS 实时活动有系统时限（约 8 小时），过期后需重新启动。
- 系统未开启实时活动时，详情页会提示「系统未开启实时活动，请在设置中允许」。

## 深链

- App 在 `Info.plist` 注册 `newsradar` scheme，支持 `newsradar://storyline/{id}` 和 `newsradar://storyline?id={id}`。仅接受正整数 `id`；scheme、host 或 id 非法时不改动当前路由状态。
- 锁屏卡片和灵动岛点击沿用实时活动已有的 `.widgetURL(newsradar://storyline/{id})` 交付方式，经 `onOpenURL` 进入 `DeepLinkRouter`。
- 本地通知调用 `scheduleLocal(title:body:storylineId:)` 时，若提供事件线 id，会写入 `userInfo` 的 `storyline_id` 与 `deep_link`。App 启动时设置的 `UNUserNotificationCenterDelegate` 在点击后读取这些字段并调用共享路由；本地通知点击深链已接。
- 冷启动：URL 场景下 `onOpenURL` 在视图出现后触发；通知点击则由 delegate 回调写入待处理 id。列表页会在首次 `.task` 的加载前消费 `pendingStorylineId`，未在该阶段消费的由 `onChange` 消费，因此加载先后与点击时序不影响跳转。
- 热启动：`onOpenURL` 或通知 delegate 写入共享路由后，已显示或重新选中的事件线列表通过 `onChange` 消费。两种启动方式都会先把选中 Tab 设为事件线页（0），再将导航 `path` 设为 `[id]` 直达详情。
- 深链详情在列表数据尚未返回时使用只带 `id`、其余字段为 nil 的占位 `Storyline`，不伪造标题或进展；详情页按 id 自加载。APNs 远程通知本身仍未接入，本地通知深链能力不代表远程推送链路已开通。

## 服务器与鉴权（不硬编码）

- 后端只读接口**无需鉴权**，默认部署地址为 **https://your-server.example**（`/api/v2` 前缀）。
- 遵守铁律：App 代码内 **BaseURL 默认空字符串占位，不硬编码任何服务器地址或 token/key**。首次使用请在「设置」里填写 BaseURL（例如上面默认部署地址），Token 留空即可；仅当你自建需要鉴权的后端时再填 Token。

## XcodeGen 生成与本地构建

```bash
brew install xcodegen
xcodegen generate
open NewsRadar.xcodeproj
```

- 使用 Xcode 15+ 打开，iOS 17.0 部署目标，Swift 5.9。
- Bundle ID 均为占位（待定）：App `fun.purefeed.newsradar`，Widget Extension `fun.purefeed.newsradar.widgets`；正式签名前请替换为你自己的域名反向标识。
- 命令行未签名验证：

```bash
xcodebuild -project NewsRadar.xcodeproj -scheme NewsRadar \
  -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build
```

## CI 与 unsigned IPA

- `.github/workflows/ios-build.yml` 在 `macos-14` runner 安装 XcodeGen、生成工程、`xcodebuild CODE_SIGNING_ALLOWED=NO` 未签名构建，并将 `Payload` 打包为 `NewsRadar-unsigned.ipa` 上传 artifact（同时确保 `PlugIns` 内含 widget 扩展）。
- **该 IPA 未签名，不能直接安装**：需自签后安装（AltStore / Sideloadly / Xcode 个人签名导出重签等）。自签时需对 App 与 `PlugIns/*.appex` 分别签名，且 `aps-environment=development` 与个人免费证书不完全兼容，必要时先移除 aps entitlement 再签（那样远程推送不可用，符合 MVP 预期）。

## 签名与 APNs 缺口（明确未实现）

1. **开发者账号与签名**：`NewsRadar.entitlements` 中 `aps-environment` 为 `development` 占位并注释需签名；当前仓库不配置 `DEVELOPMENT_TEAM`，CI 不做任何签名。
2. **Push capability / 远程通知**：`NotificationManager` 只管理通知授权状态与本地通知示例；`registerForRemoteNotificationsIfPossible()` 仅为占位接入点，**当前不注册远程推送**。要收 APNs 需：付费开发者账号、开启 Push Notifications capability（如用静默推送再开 Background Modes → remote-notification）、后端保存 device token 并按 APNs topic 下发。
3. **Live Activities 远程更新**：本地启动/更新/结束与前台/BGAppRefresh 同步已实现；仍未上报 `pushToken`，服务端也未按 `<bundleId>.push-type.liveactivity` 下发更新；需要二期补 ActivityKit push token 收集与上报接口。
4. 以上证书/capability 均**不购买、不预置**，需要使用者自行在 Apple Developer 账号配置。

## Bark 现有通道

- 现有后端的推送/告警投递继续走 **Bark 通道**（消息到达用户现有 Bark App），本 App 不改该链路，也不硬编码任何 Bark 服务器地址或 key。
- 在 APNs 未接通前，本 App **本机不会直接收到远程推送**；「推送」页展示的是后端 `/api/v2/pushes` 记录（可用于核对 Bark 发送状态、`last_error`、`attempts`、延迟与 `latency_breach` 等），本地通知只是 `scheduleLocal` 示例，可用于验证授权与横幅样式。
- 因此短期使用方式：Bark App 负责实时响铃提醒，NewsRadar 负责事件线、时间线与推送历史/健康查看。

## 二期清单

- APNs 正式接入：开发者账号签名、Push capability、device token 注册与上报后端接口约定，以及 APNs 远程通知链路的端到端深链验证（本地通知点击深链到 `StorylineDetailView` 已完成）。
- 后端实时推送源对接（替代/并行 Bark）：富媒体通知、静默推送触发刷新、未读角标同步。
- Live Activities 二期仅剩 APNs 远程更新：Activity push token 收集与上报接口、服务端按 `<bundleId>.push-type.liveactivity` 下发 `ContentState` 更新（本地启动/更新/结束、前台与 BGAppRefresh 同步已完成）。
- Watchlist/Health 完整页：endpoint 明细、`last_error`/`consecutive_failures` 展示、service_board/latency 详情与刷新。
- 列表 cursor 分页「加载更多」、下拉刷新与离线缓存、时间线阶段筛选与关键词搜索。
- 推送历史按 `status`/`kind`/`level` 筛选，以及 Bark 通道与 APNs 通道的并存/切换配置页（仍需用户自行填写，不内置 key）。
