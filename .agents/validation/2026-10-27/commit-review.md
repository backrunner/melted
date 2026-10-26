# 未提交改动分批提交与复核

2026-10-27，基线 `512d142`。按共享模块、iOS 工程、macOS 交互修复、文档与既有验收资产四批提交。前三批为 `e65a7e9`、`3113104`、`713daca`；版本保持 0.2.0 (13)，Bundle ID `com.alkinum.melted`。本轮只提交本地 Git，不推送或部署。

## 当前代码检查

环境：macOS 27.0.1（26A434）、Xcode 27.0（27A266a），原生 arm64。

| 检查 | 结果 |
| --- | --- |
| MeltedKit `swift test` | Core 34、DesignSystem 4、ClientState 50，共 88 项通过 |
| macOS `swift test` | 2 项通过 |
| `scripts/build-macos.sh` | 构建成功；`codesign --verify --deep --strict` 通过 |
| iOS simulator 单元/状态测试 | 51 项通过，其中 50 项直接复用共享 ClientState 测试源码，不作为不同测试覆盖重复加总 |
| iOS simulator UI 测试 | 9 个不同场景最终通过；第一轮 8 项通过，1 项因验收服务尚未就绪失败，服务就绪后单独复跑通过 |
| TypeScript 类型、Prettier | `npm run check`、`npm run format:check` 通过 |
| Node/PG、workerd/SQLite DO 测试 | `npm test` 通过，unit 67、integration 77，共 144 项；0 failure、0 skipped |
| Worker 预检与打包 | `npm run worker:check` 通过，仅 dry-run，没有部署 |
| 生成器与脚本 | token、品牌、图标一致性通过，Python 脚本 6 项测试通过 |
| 文档与补丁 | 设计本地链接、JSON 示例、颜色对及 reference token 检查通过；`git diff --check` 通过 |

macOS 当前可执行 SHA-256：`49501ff8b7c669ef3b293561da92622217b57f4dbd147800fdf8a56e2683a53f`。这是本轮构建/签名证据，没有将历史 macOS 截图标为当前构建运行证据。

## 环境恢复与原始证据

最初 `scripts/check.sh` 在服务端阶段发现 `melted-tools` 已停止；`dev.py setup` 启动该容器时遇到 Virtualization.framework 的目录共享权限错误。保留原容器、卷和工作树，改用无主机挂载的临时 Apple Container，复制当前 `server`、`contracts` 及已有 Linux 依赖，在专用测试数据库执行后端检查。认证验收使用另一个仅发布到 `127.0.0.1:8423` 的临时容器、原生产 API/认证实现及隔离的 `melted_ios_acceptance` schema。

iOS 第一轮唯一失败为 `ReadingUITests.testLargestTextAndDoubleReadingScale`：在 API 启动前等待服务器确认超时。其余阅读、分页、远端状态与会话场景通过。服务就绪后用相同 simulator、相同已构建 App 执行该场景的 `test-without-building`，结果 `TEST EXECUTE SUCCEEDED`。没有修改断言、屏蔽测试或将重复运行加总为新场景。

当前 simulator：`1F855ADE-7988-474F-A81F-85DD6EBCD60A`。两轮原始结果位于忽略目录：

- `build/ios/Logs/Test/Test-Melted-2026.10.27_01-46-56-+0800.xcresult`
- `build/ios/Logs/Test/Test-Melted-2026.10.27_01-53-12-+0800.xcresult`

日志保留在 `/tmp/melted-*-20261027.log`；XCTest 原始输入日志可能含临时验收凭据，不入库。历史截图、AX 和阶段记录仍保留其原有日期与限制。此轮没有重新执行最低系统、真机、iCloud Keychain、外部 OIDC、VoiceOver 或完整 macOS 窗口矩阵；I3 未完成出口与 I4–I6 不因提交而完成。

## RSSHub 公共实例

源码已支持任意获运营者授权的固定公共 HTTPS 实例；Compose 的 RSSHub profile 和 Apple Container 的 RSSHub 开发命令均为可选。本轮新增[配置说明](../../../server/docs/rsshub.md)，当时没有切换本机运行配置或自动改写来源处理目的地。后续按用户要求将具名公共服务示例移除：代码保持无默认实例、仓库模板地址留空，本机开发者的临时选择不作为产品推荐。

本机 HTTP 探测中，`rsshub.rssforever.com` 目录返回 200，BBC 与豆瓣新书路由返回有效 JSON Feed 1.1（17、10 条）；该实例 Hacker News 路由返回 503。`hub.slarker.me` 目录和 BBC 路由返回 200，豆瓣与 Hacker News 请求超时。`rsshub.app` 的目录及 Hacker News 路由返回 403，`rsshub.pseudoyu.com` 连接失败。探测不保证持续可用，也不等于公共实例的双后端采集入库验收。
