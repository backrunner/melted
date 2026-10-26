# 实施记录与当前设计状态

更新：2026-10-20。当前开发版本 0.2.0（13），Bundle ID **com.alkinum.melted**；已交付基础鉴权/阅读链路，不代表完整 P0、M1 或可公证分发的 alpha 已完成。视觉规范以 [UI v1.1](11-ui-design-system.md)为准。

## 已有代码与能力

| 范围 | 当前实现 | 边界 |
| --- | --- | --- |
| 服务端 | TypeScript/Hono；Node 24/PostgreSQL、Workers/SQLite DO；发现、协商认证、会话轮换与账户隔离 | 文本偏好管线已接入；真实模型质量及上传未验收 |
| 身份 | 服务器 methods/preferred；预置密码/API Key、P-256、配置后 OIDC；客户端原生表单与 Keychain | 密钥不证明 Apple 身份；账户恢复、设备/多服务器管理 UI 后续 |
| 内容 API | 词表、q/view/category/tag/subject 查询、中文子串、固定快照分页、详情、幂等状态与提交有序 changes | 不是 FTS/语义搜索；完整 v1 未冻结，无 facets/time UI |
| RSSHub 采集 | 来源 CRUD、异步 receipt、去重/修订原始入库；Node/PG worker 与 DO Alarms/outbox/Queues；固定镜像可选实例 | 公开源、当前窗口；无全文补抓/附件下载；可显式启用文本整理；客户端管理通过插件 DSL 提供 |
| Feed 采集 | 独立 feed 插件，RSS 2.0 / Atom 1.0 / JSON Feed 解析、条件请求及统一入库；URL/格式/条数 DSL | 运营者精确允许 origin；无任意域名、自动重定向、全文补抓或历史回填 |
| 社交采集 | 独立 Bluesky、Fediverse、Nostr 插件及服务端实例/relay 选项；账号/话题/Feed 订阅、Nostr 签名校验 | 公开内容与当前窗口；Fediverse 限 Mastodon 兼容 API；无登录/发布/私信/全网回填 |
| Agent 采集 | 独立 DeepSeek Harness 插件、ACP 网关、受限工具与真实证据选择；双部署任务与入库 | 固定 Harness + 合成模型闭环已验证；文本后处理已接入；真实模型质量/费用仍待验收 |
| 插件机制 | 独立采集模块、受信任注册、有限设置 DSL/host 动作；表单建议、list/table 集合与多选创建，来源通用 configuration；SDK 基类与可生成 boilerplate | 每行独立来源与任务，按 DSL 固定布局、无用户切换；不动态下载代码；仅 collect/validate 动作，iOS 设置 UI 后续 |
| 契约与工程 | OpenAPI 3.1/JSON Schema/共享 fixture、增量迁移、CLI、Docker/Compose、Worker 与内置插件预检 | 第三方任意插件执行尚未开放；预检不证明沙箱 |
| 原生工作台 | 无侧栏与可见文字标题、亮暗 token、双栏/窄窗阅读、列表分页/空态、收藏与已读状态 | 全页面/最低系统/辅助功能矩阵未全覆盖 |
| 搜索 | SearchPalette 原生 sheet、NativeSearchField、菜单/⌘F、词表条件、组合查询、Esc 关闭及条件 chip 重开 | 时间/排序/facet 等扩展尚未实现 |
| 阅读 | 原生 Markdown、行内等宽代码、离线语法高亮/复制/长行横滚、必要证据警告、文末元信息与来源；100–200% 阅读缩放 | 按需图片及 YouTube/B 站播放器引用；任意 raw HTML 不执行；无语义反馈 UI |
| 连接设计 | 品牌放在表单标题上方；共享背景；220 ms 透明度切换，方法切换无布局插值 | 工作台品牌限于列表底栏左侧；不把局部空态动效扩到连接按钮 |
| 设置 | 外观、内容/来源与插件、服务器偏好 DSL、账户、关于；完整 GPL 和第三方声明 sheet；来源设置/动作/receipt；自然语言分类/内容/个人/输出要求的版本化保存 | 已增加编译草案、确认应用和处理状态；学习、关注/通知/反馈/导出删除页面后续；保存原文不等于启用 |
| 同步 | 12 秒 changes 轮询，upsert/state/delete 刷新已载窗口及详情，冲突取新版本、过期 cursor 重建，前后台启停 | 无正文磁盘缓存、SSE、持久离线 mutation 或完整 snapshot 重放；失败保留水位和当前内容 |
| App 图标 | 正式品牌矢量生成 SVG/1024 PNG/多尺寸 ICNS，构建绑定 CFBundleIconFile | macOS 标准外观；iOS 同源方形图标已生成，动态深色图标未做 |
| 开源材料 | [公开仓库](https://github.com/backrunner/melted)、GPL-3.0-or-later、贡献/安全/第三方声明、原生截图 README | 无 App Store 例外、无已发布公证二进制或生产服务 |

本机开发样例由服务端管理 CLI import-demo 导入，带 is_demo=true；App 无加载样例入口或种子端点。样例不是模型输出，不证明 AI 质量。全部本机 Node/PG/workerd 与服务端测试通过 Apple Container，Swift 原生构建。

## 里程碑状态

| 里程碑 | 当前状态 | 仍需完成 |
| --- | --- | --- |
| M0 | 部分完成；GPL/贡献已确定，公开仓库已建立 | 完整协议冻结、来源授权/质量语料、完整威胁模型 |
| M1 | 基础身份/读取/状态/迁移，以及来源 receipt/持久队列/租约/fencing/outbox 已运行 | 邀请/恢复、通用摄取/上传、预算/同意、完整备份恢复/导出 |
| M2 | RSSHub 与 Feed 真实公开来源采集入库已运行，两后端验证新闻/文化/社区及 RSS/Atom/JSON Feed | URL/push、第三方插件、真实模型与多模态、核验/聚类、渠道 |
| M3 | 原生阅读链路、搜索呈现与到达反馈已运行 | 完整双端实测、持久缓存/重放、业务设置页、反馈、附件/静态 HTML、完整原生验收 |
| M4 | 未开始 | QueryPlan、主动获取/调度、学习、memory、回滚 |
| M5 | 开源材料与本地构建已有 | conformance、真实质量/安全/负载/持续使用、签名公证与 alpha 发布 |
| I0–I6 iPhone | 已实施[计划](16-ios-implementation-plan.md) I0/I1 与 I2 连接、会话和导航；实测边界见本页增量记录 | 完整 F01–F13、双端同步、真实设备与持续 macOS 回归 |
| P1 APNs/iOS 发行 | 独立后续目标 | 中继/实机推送、发行许可与审核评估；不作为手机开发前提 |

## 当前设计差异与下一步

2026-10-19 手机计划盘点（迁移前历史）：共享包已声明 iOS 17，但尚无 iOS App target，token 生成器仍输出桌面字号。当前 `WorkspaceModel.pollSync` 已处理 upsert/delete，未处理 state；表中历史“状态/删除同步”缺口应理解为完整同步与恢复尚待验收，不能再称删除完全未实现。手机推进时在共享层补齐跨端已读/收藏及恢复行为，详见 [计划](16-ios-implementation-plan.md)。

优先处理 [设计复核中的实现缺口](13-design-review.md)：列表去冗余、分散 token、双端状态实测与辅助设置矩阵。搜索面板挂载和同步失败提示已修复。每项修复按当前构建做对应原生检查，不能把旧浏览器参考当通过。

RSSHub 来源已完成 receipt、任务恢复、取消/删除代际及 outbox；自然语言偏好、预算预留、处理目的地同意和文本整理现已接入。通用有权限摄取/上传、关注、反馈与离线仍待实现。下一步使用授权 provider 与语料验收真实模型质量，不能以合成协议闭环替代。

## 验证与运行入口

DeepSeek Harness ACP 网关、Agent 证据采集与两后端闭环见 [2026-10-17 ACP 验收](validation/2026-10-17/acp-collection/README.md)。真实 Harness 使用合成模型验证，真实模型质量与费用尚待凭据验收。

Bluesky、Fediverse、Nostr 的独立插件、原生 DSL 配置和双后端真实采集见 [2026-10-17 社交来源验收](validation/2026-10-17/social-collectors/README.md)。Fediverse 限 Mastodon 兼容公开 API，Nostr relay 可用性与历史回填边界单独记录。

RSSHub 完整实例目录、参数化预设、普通 Feed 直接输入与通用滚动容器见 [2026-10-17 完整目录验收](validation/2026-10-17/plugin-preset-catalog/README.md)。目录数量与真实采集可用性分开报告。

插件集合按 DSL 固定布局、移除终端用户表格/列表切换，见 [固定布局澄清与验收](validation/2026-10-17/fixed-plugin-layout/README.md)。此前含切换器的截图保留为历史证据。

独立 Feed 插件与通用 URL DSL 见 [2026-10-17 Feed 验收](validation/2026-10-17/feed-collector/README.md)，包含双后端真实 RSS/Atom/JSON Feed 入库、重复采集及本地 CA 配置差异。

当前契约清理、共享采集 SDK 与可生成 boilerplate 见 [2026-10-17 SDK 验收](validation/2026-10-17/plugin-sdk/README.md)，包含双后端测试、模板生成与真实 RSSHub 回归。

插件模块化、设置 DSL 与原生管理见 [2026-10-17 插件验收](validation/2026-10-17/plugin-settings/README.md)。

多来源订阅、路由建议与原生列表/表格见 [2026-10-17 订阅集合验收](validation/2026-10-17/route-settings/README.md)。该记录包含当前构建的深浅色画面、批量添加三类来源的实际入库及独立行操作。

订阅入口合并、原生表单、圆角独立折叠卡片与表格对齐见 [2026-10-17 面板验收](validation/2026-10-17/plugin-table-alignment/README.md)。共用折叠组件覆盖来源、服务器插件、采集设置、连接技术详情和阅读来源；tooltip 与辅助/动效验证边界在记录中单列。

RSSHub 实施及双后端真实来源/恢复测试见 [2026-10-17 采集验收](validation/2026-10-17/rsshub/README.md)与 [提交前复审](validation/2026-10-17/rsshub/review.md)。

运行见 [项目 README](../README.md)、[macOS](../apps/macos/README.md)及 [部署](15-typescript-transition.md)。完整本地检查命令为 sh scripts/check.sh，实际执行结果按日期记录。

- [TypeScript 双部署，2026-10-15](validation/2026-10-15/typescript-migration.md)：迁移与两后端阅读/身份测试。
- [认证，2026-10-16](validation/2026-10-16/authentication.md)：服务器协商方式与特定原生登录操作。
- [品牌与切页，2026-10-16](validation/2026-10-16/brand-position.md)：位置/无主界面品牌/短淡化及当时构建。
- [仓库准备，2026-10-17](validation/2026-10-17/publication.md)：本地测试/最终构建、原生亮暗截图与长许可操作；该记录不覆盖全页面矩阵。
- [App 图标与代码，2026-10-17](validation/2026-10-17/code-and-icon.md)：资产/高亮/构建测试、原生亮暗预验收；解锁后补验最终启动、200% 与窄窗横滚，剩余范围单列。
- [设计文档同步，2026-10-17](validation/2026-10-17/design-documentation.md)：文档/资产一致性与源码核对，不是新的运行验收。
- [账户设置精简，2026-10-17](validation/2026-10-17/account-settings.md)：退出按钮统一次要样式及危险操作色，删除常驻说明，已核对新构建的亮暗设置窗口。
- [关于设置精简，2026-10-17](validation/2026-10-17/about-settings.md)：两个许可按钮单行靠右、版权精简，亮暗布局与两个正文入口已实测。
- [页面文案复核，2026-10-17](validation/2026-10-17/copy-review.md)：精简连接/登录/空态及错误提示，保留必要边界；原生检查与源码复核分开记录。
- [系统应用图标，2026-10-17](validation/2026-10-17/app-icon-system.md)：正式资产与打包一致，Finder 和原生关于面板已显示正确图标。
- [融化标识修订，2026-10-17](validation/2026-10-17/melting-mark.md)：m 改为微弯左笔画、普通短中段与右侧长滴坠，统一生成品牌与应用图标；当前尺寸及原生证据见记录。
- [背景轮廓清晰度，2026-10-17](validation/2026-10-17/backdrop-clarity.md)：移除液体轮廓生成后的额外模糊；新构建的亮暗连接页及登录恢复已检查。
- [线条重绘，2026-10-17](validation/2026-10-17/mark-refinement.md)：统一双拱和圆润线条，中间笔画收细并增加轻微弧度，同源更新品牌及图标。

- [底栏品牌，2026-10-17](validation/2026-10-17/library-brand.md)：恢复列表底栏左侧的紧凑 m + Melted，条数靠右；构建 13 的深浅色、紧凑窗口和未读空态已在原生窗口检查。

- [动画复核与补齐，2026-10-17](validation/2026-10-17/animation-audit/README.md)：搜索入口、液滴实际接触、连接步骤及内容到达高亮；附当前构建、原生连续画面与回归测试。
- [水渍渐隐，2026-10-17](validation/2026-10-17/splash-fade/README.md)：触底痕迹用 1.33 s 渐隐，完全透明后清理；深浅原生画面、15 项共享测试与新构建验证。

所有历史记录保留当时事实；最新源码状态与旧截图不同处以差异清单说明。没有 GitHub Actions 工作流，不把本地检查称为远端 CI；未验证 iCloud Keychain 实体设备同步、最低系统和完整 VoiceOver，不把 Apple Development 签名称为 Developer ID 公证发行。

2026-10-19 新增服务端偏好处理、两部署执行和工作流 DSL，详见 [自动整理边界](../server/docs/processing.md)。

2026-10-19 凭据权限与 UI 澄清：运营者选择 operator/byok/shared；客户端配置可关闭。BYOK 按账户隔离，共用凭据只有部署 allowlist 管理员获得 DSL 且每次 API 重新鉴权，不接受客户端提权。密钥经 AES-GCM 密封存储且不回显，处理绑定 scope/version；共享 DO 与账户 DO 的跨对象撤销由阶段检查与读取前撤下共同完成，不称原子事务。偏好编辑页只保留四类输入，生成的整理规则在独立页面检查确认；不把内部“草案”和任务统计堆进表单。详情及验证边界见 [处理文档](../server/docs/processing.md)。

## 2026-10-20 iOS I0/I1

已建立 apps/ios 的 iOS 17 工程、scheme、App/测试入口、回调、图标与构建脚本；将七个状态/客户端类型组提入 MeltedClientState，macOS 改为消费共享包。认证呈现通过平台接口注入；iOS 有前后台内容轮询入口、空服务器地址和手机文案。生成器输出两平台字号和 semantic Dynamic Type 接口，桌面数值/布局保持不变。

共享包 68 项测试（其中 State 30 项）、桌面 shell 1 项测试通过；iOS 模拟器 31 项单元/状态和 3 项 UI 测试通过，Simulator 与 unsigned device Debug/Release 构建通过。新旧桌面实际窗口回归及截图见 [记录](validation/2026-10-20/ios-parity/README.md)。完整手机功能未交付，下一阶段 I2；iOS 17 运行、真机签名安装、浏览器/同步钥匙串和后台完整行为仍待对应阶段验证。

## 2026-10-20 iOS I2

连接页接入服务器确认、能力协商、密码/API Key/P-256 和系统浏览器认证适配；建立根列表、详情、搜索及基础外观/账户设置导航。输入凭据提交、离开和后台时清除；取消、切服务器、退出的迟到结果受到共享状态代际约束。处理声明或服务器身份变化不自动恢复旧会话。

真实 Node/PostgreSQL 验收服务验证密码、API Key、P-256、Keychain 重启恢复和退出后重登。模拟器已配置 SDK 专用签名身份，解决 I1 unsigned simulator 无法存储 Keychain 的问题；设备签名配置不混用该身份。源码、构建、自动测试、桌面/手机原生截图及外部未验证项见 [I2 记录](validation/2026-10-20/ios-session/README.md)。这一步尚不代表 F03–F13 的完整手机对齐。

## 2026-10-20 iOS I3

两端共用 MeltedFeatures 阅读内容；手机增加日期分组、分页返回位置、筛选摘要、行菜单、证据/来源、代码与按需媒体。共享 WorkspaceModel 消费 state/upsert/delete，处理版本冲突、游标失效、已读成员与计数和迟到响应。手机最大辅助字号采用重排，桌面保留现有尺寸。

构建、共享/iOS 测试和真实服务证据见 [I3 记录](validation/2026-10-20/ios-reading/README.md)。解锁后已补桌面亮暗阅读、macOS 与 iPhone 模拟器同账户双向已读/收藏、真实冲突重试及正文修订/删除联调；桌面窄窗返回位置问题已修复，最终原生复测待窗口操作稳定。I3 全部出口及 I4–I6 仍未完成。
