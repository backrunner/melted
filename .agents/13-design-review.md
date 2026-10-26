# 当前设计复核与证据索引

更新：2026-10-27。范围为现有原生设计与文档的一致性，不构成新的全页面运行验收。早期设计报告移至 [2026-10-14 历史记录](design/history/2026-10-14-design-review.md)，其 Go、许可待定、六组设置和浏览器测量只描述当时。

## 本次修订

| 范围 | 统一后的规则 |
| --- | --- |
| 视觉与品牌 | 暖纸白/暖炭灰成对 palette；品牌在连接表单标题上方，列表底栏左侧使用紧凑字标 |
| 窗口与导航 | 隐藏可见资讯标题，无侧栏；宽窗双栏、窄窗返回；toolbar 快捷视图、有效条件摘要、最右设置 |
| 搜索与筛选 | 统一面板设计和实际组件分开记；清 q 与三类词表条件保留 view；挂载缺口已在本次动画复核中修复 |
| 阅读与依据 | 时间/收藏工具行，风险提示前置，文末 label/value 信息与可展开编号来源；无反馈/已读占位动作 |
| 设置与法律 | 当前外观、内容/来源与插件、账户、关于；完整 GPL 和第三方声明各有真实 sheet |
| 动效 | 连接仅 220 ms opacity；方法切换无布局弹簧；局部融化不扩展到阅读背景 |
| 规划与交付 | 偏好/私人来源/主题/反馈、离线缓存、HTML、通知及 iOS 明确列为后续 |
| 文档治理 | 重写 06/11/14，更新 01–10/12/15、索引、guard 和视觉参考；历史验收文件保留 |

## 源码核对发现的差异

1. **搜索挂载缺口已修复。** [WorkspaceView](../apps/macos/Sources/Melted/App/WorkspaceView.swift)已通过原生 sheet 呈现 SearchPalette。当前构建验证了 ⌘F、字段自动聚焦、关键词结果、上下键/回车选择条件、Esc 关闭与 chip 重开；详见[动画复核](validation/2026-10-17/animation-audit/README.md)。
2. **列表状态图标与早期去冗余要求不同。** ContentRowView 仍含未读点和收藏符号；本文记录差异，不用旧原型“已移除”描述当前实现。
3. **token 尚未覆盖全部组件数值。** 通用 row/surface 圆角、实际组件圆角、部分字号/间距存在分散值；旧 page 动效 helper 不代表现有界面应使用。
4. **同步不是完整离线复制。** 当前以 12 秒 changes 轮询更新内存内容，已应用 upsert/state/delete、冲突协调与过期 cursor 重建；轮询失败提示并保留水位。双原生操作及限制见 [I3 记录](validation/2026-10-20/ios-reading/README.md)，持久缓存、离线 mutation 和完整 snapshot 重放仍未实现。
5. **辅助与平台矩阵未全覆盖。** 最低系统、VoiceOver、增强对比/减少透明度、全屏及完整页面状态不能由当前截图推断通过。

## v1.1 图标与代码渲染增补

正式 App 图标、系统等宽代码和离线语法高亮已接入，样式和 token 见 [UI v1.1](11-ui-design-system.md)，构建/测试与原生操作见 [图标与代码记录](validation/2026-10-17/code-and-icon.md)。该记录明确区分预验收截图与最终构建；解锁后已追加最终启动、亮暗 200% 与局部横滚验证，并恢复标准窗口。它不覆盖本页此前列出的搜索/同步缺口。

## 原生与历史证据

| 记录 | 可以证明 | 不能据此推断 |
| --- | --- | --- |
| [阅读精修，2026-10-15](validation/2026-10-15/reader-refinement.md) | 对应构建的 Markdown、内容间距与局部阅读操作 | 最新构建全页面、所有 Markdown 语法 |
| [模块化，2026-10-15](validation/2026-10-15/ui-modules.md) | 当时模块布局与特定窄窗/阅读字号截图 | 当前品牌位置、最新登录和法律页 |
| [认证，2026-10-16](validation/2026-10-16/authentication.md) | 记录中的协商登录/原生操作与服务器测试 | 任意 OIDC 提供方、Apple 身份、真实设备 Keychain 同步 |
| [底栏品牌，2026-10-17](validation/2026-10-17/library-brand.md) | 构建 13，列表底栏字标，深浅色、窄窗与未读空态 | 独立加载截图、完整辅助设置矩阵 |
| [品牌位置，2026-10-16](validation/2026-10-16/brand-position.md) | 表单品牌、无主界面品牌、连接往返与源码动效修正 | 逐帧测量、完整辅助设置矩阵 |
| [仓库准备，2026-10-17](validation/2026-10-17/publication.md) | 对应本地测试/构建、亮暗阅读截图、长许可和第三方声明操作 | 远端 CI、公证发行、全页面矩阵 |
| [动画复核，2026-10-17](validation/2026-10-17/animation-audit/README.md) | 当前搜索入口、液滴接触连续性、连接步骤、按服务器序号触发到达高亮 | 完整复制协议、真实服务端推送、性能基准和完整辅助设置矩阵 |
| [水渍渐隐，2026-10-17](validation/2026-10-17/splash-fade/README.md) | 后续构建的触底水渍保留形状并渐隐；深浅色连续画面 | iOS、最低系统、Reduce Motion 与 VoiceOver 实测 |
| [搜索结果，2026-10-20](validation/2026-10-20/search-results/README.md)、[回车行为，2026-10-21](validation/2026-10-21/search-submit/README.md) | 匹配内容、分页、计数及显式键盘选择；默认回车关闭并保留筛选 | 中文输入法候选确认、VoiceOver 与完整辅助矩阵 |
| [返回区对齐，2026-10-21](validation/2026-10-21/reader-alignment/README.md) | 对应构建窄窗返回与正文边线、浅暗和 200% 阅读字号 | 所有窗口尺寸及列表返回位置的最终复测 |
| [提交复核，2026-10-27](validation/2026-10-27/commit-review.md) | 当前 Swift/TypeScript 测试、iOS simulator UI 场景、macOS 构建与签名、公共 RSSHub HTTP 探测 | 新一轮完整 macOS 窗口矩阵、真机、外部 OIDC 和公共实例采集入库验收 |
| [历史浏览器原型](design/history/2026-10-14-design-review.md) | 当时网页自身的布局与交互测量 | SwiftUI、iOS、后端和当前搜索入口可用性 |

[当前视觉参考](design/reference.html)直接引用已有原生图片，不重新绘制假 App；其中的静态截图不会随浏览器切换外观而改变。设计资源的来源、状态和复核命令见 [资源索引](design/README.md)。

## 静态复核边界

[check_design.py](skills/melted-guard/scripts/check_design.py)检查相对文件链接、JSON 示例、指定 token 色彩对和参考页内嵌 token。两个生成器 --check 检查 Swift token 和品牌资产没有漂移，git diff --check 检查补丁空白。链接锚点、HTML 本地资源和 ADR 唯一性另行核对。

早前纯文档复核结果写入 [2026-10-17 文档同步记录](validation/2026-10-17/design-documentation.md)，当时未修改原生代码或运行时 token、未重新构建 App。后续动画改良和当前源码验证分别见上表动画复核与水渍渐隐记录；历史运行记录不改写为最新构建验收。
