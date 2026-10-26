# iOS I3：共享阅读与状态同步

2026-10-20；基线 `512d14221d4f6975cc1128478c59551bdeeec9bb` 加当前工作树，未提交、推送或发布。版本仍为 0.2.0（13），Bundle ID `com.alkinum.melted`。

## 本轮实现

- 新增 `MeltedFeatures`，将桌面的 ReadingDocumentView/Header/Metadata/Evidence 提为两端共用内容；macOS shell、菜单和桌面排版数值保留。手机阅读补齐证据警告、字段、来源展开、收藏与更多操作。手机代码、来源、媒体操作使用 44 pt 点击区域；辅助字号下元信息纵向排布，正文支持 Dynamic Type 叠加 100–200% 阅读缩放。
- 日期分组使用同一个 `BriefingTimeSection`。手机提供每行更多/长按菜单、已读/收藏、打开、浏览器确认与复制标题；搜索条件摘要位于导航栏，区分未读空、收藏空和搜索空态。列表使用稳定 ID 保留阅读返回位置。
- `WorkspaceModel` 消费 state/upsert/delete，重建已加载分页窗口和受影响详情后才推进同步水位；旧分页 cursor 不与新查询快照混用。state 不触发新内容高亮。404 移除详情，409 读取最新状态并提示重试，410 重建查询。后台停止轮询，前台补变化；手机媒体进入后台释放请求/播放器。
- 标记已读后可继续阅读；旧请求不能恢复被删除详情，退出后的迟到 mutation 不能回填；已读导致未读数量变化后，翻旧快照下一页不会把总数加回去。

## 自动化与真实服务

共享状态回归覆盖：加载尾页的远端收藏、打开详情刷新、未读成员/计数、冲突后重试、失败不假成功、退出/后台/查询切换的迟到响应、查询与同步 cursor 过期、删除后返回旧详情、正文修订和到达高亮区别。测试使用相同源码在 macOS 与 iOS 上执行。

专用 Node 24/PostgreSQL 服务运行在 Apple Container `melted-i2-auth`，只发布主机回环 8423，使用独立 `melted_ios_acceptance` schema。认证/HTTP/仓储均为生产实现。样例由 [专用脚本](../../../../server/tests/manual/ios-reading-preview.ts)写入；没有新增生产测试路由，也未访问其他开发账户或模型服务。

[真实 API 结果](real-api.json)：

- 两个会话用相同 expected_version 并发写入，得到 200 和 409；读取新版本后合并选择、重试成功，同 mutation_id 重放返回同一结果。
- 65 条分页内容完整读取且 ID 无重复；超过服务器快照保留数量后，旧 cursor 返回 410/cursor_expired。
- 正文更新返回新 revision/title；删除后详情返回 404，changes 顺序为 upsert → delete → upsert（恢复验收样例）。

上述 HTTP 对端不等于第二台原生设备。下列补验收另用真实 macOS 窗口与 iPhone 模拟器 App 操作。

## 原生与构建证据

Xcode 27.0（27A266a）、iOS 27.0 模拟器、macOS 27.0.1。iPhone 17 专用模拟器 ID 为 `EC1FB82C-DA7B-4D58-8C29-82F4C1B421E3`；最低 deployment target 仍为 iOS 17/macOS 14，最低系统运行不由当前 SDK 构建证明。

当前构建/测试统计及产物身份见本目录 `checks.txt`。完整 XCTest 日志和 xcresult 留在忽略的 build/ 或 /tmp；其中可能包含临时登录输入，不提交日志全文。这里只保存无秘密的图片和汇总。

| 场景 | 原生截图 |
| --- | --- |
| 正常阅读与操作 | [浅色正文/代码](iphone/reader-light-code.png)、[行菜单](iphone/row-actions-light.png) |
| 媒体与来源 | [加载前](iphone/reader-media-consent.png)、[图片已显示](iphone/reader-image-loaded.png)、[来源确认](iphone/reader-source-confirmation.png) |
| 分页与返回 | [第 65 条](iphone/pagination-tail-dark.png)、[返回原位置](iphone/pagination-return-dark.png) |
| 最大辅助字号 + 200% | [标题](iphone/reader-accessibility-double-title.png)、[代码操作](iphone/reader-accessibility-double-code.png)、[纵排字段与来源](iphone/reader-accessibility-double-evidence.png) |

手机 ReadingUITests 三项完整回归均通过（175.328 s / 66.348 s / 85.100 s），覆盖：密码真实登录；独立 HTTP 会话改变收藏、手机前台补同步；手机收藏与已读写回服务；代码复制反馈、图片按需实际解码显示、来源确认、详情/行更多菜单；跨 30 条分页边界读取 65 条、返回位置、搜索无结果后清除；最大辅助字号叠加 200% 阅读。

首次阅读测试的分页脚本只翻一次，未加载第 65 条；来源确认脚本假定有取消按钮，但 iOS 27 使用点击外部取消的原生浮层。两项已按真实分页契约/系统交互修正。视觉复核发现代码工具栏不应叠加正文 200% 缩放，已改为仅跟随系统语义字号，并在辅助字号下上下排列以保留完整语言名称；正文缩放保留。完整 iOS 57 项通过后，这一工具栏收尾改动再次通过共享/桌面测试、双平台构建和大字号阅读专项 UI 测试，三张辅助字号截图已替换为最后一次运行结果。

## 解锁后双原生客户端补验收

用户解锁后，通过 CUA 在本机桌面 App 与 Melted-I01（iPhone 17 模拟器）运行同一 reader 密码账户，连接回环 8423。桌面进程来自仓库 build/Melted.app，二进制身份见 checks.txt。此次并非物理 iPhone 联调。

- 桌面收藏 → 手机阅读页自动显示已收藏；手机取消收藏 → 桌面阅读页恢复收藏。见 [手机收到收藏](cross-platform/mac-save-phone-observed.png)、[桌面收到取消](cross-platform/phone-unsave-mac-observed.png)。
- 桌面行菜单标未读 → 手机行菜单提供标为已读；手机标已读 → 桌面列表恢复已读。见 [手机未读](cross-platform/mac-unread-phone-observed.png)、[桌面已读](cross-platform/phone-read-mac-observed.png)。
- 手机先打开旧版本行菜单，桌面收藏后立即在手机标未读：手机提示“这条内容已在其他设备更新，已载入最新状态，请重试”。重新执行标未读后，桌面同时保留收藏并显示未读。见 [原生冲突](cross-platform/native-conflict-phone.png)、[重试合并结果](cross-platform/conflict-retry-mac-observed.png)。
- 两端同时打开 ios_reading，专用脚本更新后，两端标题自动刷新；删除后均退出旧详情、列表从 73 降到 72。恢复样例后两端回到 73 条。见 [修订 Mac](cross-platform/content-update-mac.png)、[修订手机](cross-platform/content-update-phone.png)、[删除 Mac](cross-platform/content-delete-mac.png)、[删除手机](cross-platform/content-delete-phone.png)。
- 桌面 ⌘F 输入“分页阅读”得到 65 条，条件摘要可见；手机选择文化分类得到 68 条。手机阅读中部内容返回仍留在该区域；中文搜索与第 65 条返回由前述 ReadingUITests 补充覆盖。CUA 的 Device Hub 未返回 App 内 AX 节点，本次手机操作以实际截图和坐标核对；CUA 中文输入未写入，未冒充输入法验收。
- 桌面阅读浅色、深色、代码与来源展开实际窗口已检查。见 [浅色](desktop/reader-light.png)、[深色](desktop/reader-dark.png)、[来源](desktop/reader-evidence-dark.png)。复核发现桌面窄窗返回会重建列表而跳顶；已改为阅读期间保留原生列表，隐藏其显示、点击与辅助访问，保持原来的滚动位置。

## 仍未验收
- 行菜单浏览器地址沿用桌面的服务器 `/briefings/{id}` 约定；当前仓库仅实现 `/v1/briefings/{id}` JSON API，没有配套网页阅读路由。本轮验证原生链接确认，不宣称浏览器落地页可阅读；这也是桌面既有缺口，未扩展为新 Web 客户端。
- 当前只验证模拟器和本机真实 Node/PostgreSQL 服务；物理 iPhone、iOS 17 运行、锁屏网络恢复、VoiceOver、真机长列表性能未验证。
- 图片显示与视频实际播放分开：本轮图片已实际加载；官方播放器的真实视频/音频播放仍待设备/网络验收。
- 离线时仅保留内存内容和失败提示；没有磁盘离线缓存、持久 mutation 队列、SSE/APNs 或完整复制协议。本轮未修改服务端生产 API/数据库结构，未重跑 Workers/DO 全矩阵。
- I2 的真实 OIDC/iCloud 跨设备身份等外部项、I4/I5 的完整来源/插件/偏好/凭据设置与 I6 签名安装继续开放。
