# I0/I1 工程、共享状态与桌面回归

工作日期：2026-10-20（客户端任务日期；测试机日志时钟见 xcresult）。基线 commit `512d142`；实施为未提交工作树增量，版本保持 0.2.0 (13)。仅 I0/I1，完整手机业务功能不在本次通过范围。场景与依赖见 [F01–F13](scenarios.md)。

## 构建身份

- Xcode 27.0 (27A266a)，macOS 27.0.1 (26A434)，原生 arm64。
- 原版先从同一 checkout 重建，再保存 `build/i01-baseline/Melted.app`；SHA-256（Contents/MacOS/Melted）：`c16bdc83317eeb446aac10b3e8eb8fbb497153874e2074128762dba7f4558c3b`。
- 新版 `build/Melted.app`，同一固定 Apple Development 身份；可执行 SHA-256：`ce04f6c2afeed4257a062e3f9a5fa28f6644fab8da4e794802064e52266eaa07`。从绝对路径分别启动并选定原版/新版窗口；验收后关闭遗留原版进程，只保留新版。
- iOS Bundle ID `com.alkinum.melted`，最低部署17.0；测试 simulator `Melted-I01`，iPhone 17 / iOS 27。团队证书已有本机配置；已检查两处本机 provisioning 目录，未找到 com.alkinum.melted 专用 iOS profile；线上 App ID 注册状态、签名安装和同步 Keychain 未验证，不把 macOS 开发签名等同于手机签名。

## 已执行检查

| 检查 | 结果 |
| --- | --- |
| 原版 macOS build + 原28项状态测试 | 通过，迁移前保留基线 |
| 共享 Swift 包 warnings-as-errors | Core 34、DesignSystem 4、ClientState 30 项通过；可选外网媒体测试默认禁用 |
| 新版 macOS shell warnings-as-errors | 1项通过，构造原窗口/设置与注入认证器，保留桌面字级 |
| macOS 原生签名构建 | 通过，原生窗口实际操作见下 |
| iOS generic simulator Debug 构建 | 通过，四个本地产品及三方包实际编译 |
| iOS generic device Debug / Release，无签名 | 均通过；不代表可安装产物 |
| iOS simulator 单元/状态测试 | 31项通过（同一30项共享状态源码+1项手机基础） |
| iOS simulator UI测试 | 3项通过：非法地址恢复、亮色样例启动、深色与最大辅助字号可滚动 |

命令入口：`rtk proxy sh scripts/build-macos.sh`、`rtk proxy swift test --package-path apps/apple/Packages/MeltedKit -Xswiftc -warnings-as-errors`、`rtk proxy swift test --package-path apps/macos -Xswiftc -warnings-as-errors`、`rtk proxy sh scripts/build-ios.sh simulator`、`device`、`test`。Release 另以 xcodebuild `-configuration Release -destination generic/platform=iOS CODE_SIGNING_ALLOWED=NO build` 执行。完整日志暂存 `/tmp/melted-i01-*.log`；摘要在 [checks.txt](checks.txt)。

原始结果为忽略目录 `build/ios-i01-verified.xcresult`（31项与当时2项UI）及 `build/ios-i01-final-ui-matrix.xcresult`（最终3项UI），后者截图导出到 [ios](ios)。不将两轮重复测试加总为不同测试。

## 桌面实际回归与视觉

原始/新构建使用同一窗口尺寸、数据、阅读100%、底栏开启。列表/阅读680×558 pt，搜索560×392 pt，设置520×488 pt；独立规则/凭据620×520 pt。窗口焦点和鼠标状态可有差别，不声明像素完全相同。

- 8421真实开发API：连接与信任确认、本机key登录、退出再登录、恢复、7条内容列表、阅读、⌘F搜索、文化筛选7→2→清除7、设置/来源/偏好入口；原有菜单和字段可达。
- 来源页面保留 RSSHub、Feed、Bluesky、Fediverse、Nostr、DeepSeek Harness ACP 的声明/禁用状态和各自添加入口；没有新增或删除用户来源。
- 8422合成处理预览：原/新版均查看同一已启用规则和BYOK字段，未填写/替换真实秘密；该服务仅证明界面/契约，不证明真实模型结果。任务自建预览容器已停止，桌面恢复8421、深色、100%和7条列表。
- 新版实际打开GPL全文，滚动到底（[底部](after/legal-bottom.png)）；关于/版本状态见设置截图。

| 场景 | 原版 | 共享迁移后 |
| --- | --- | --- |
| 连接（深色） | [基线](baseline/connection-dark.png) | [新版](after/connection-dark.png) |
| 列表（浅色/深色） | [浅](baseline/list-light.png)、[深](baseline/list.png) | [浅](after/list-light.png)、[深](after/list-dark.png) |
| 阅读（浅色/深色） | [浅](baseline/reading-light.png)、[深](baseline/reading-dark.png) | [浅](after/reading-light.png)、[深](after/reading-dark.png) |
| 搜索（浅色/深色） | [浅](baseline/search-light.png)、[深](baseline/search-dark.png) | [浅](after/search-light.png)、[深](after/search-dark.png) |
| 设置与关于 | [浅](baseline/settings-light.png)、[深](baseline/settings-dark.png) | [浅](after/settings-light.png)、[深](after/settings-dark.png) |
| 来源 | [浅](baseline/sources-light.png)、[深](baseline/sources-dark.png) | [浅](after/sources-light.png)、[深](after/sources-dark.png) |
| 偏好 | [浅](baseline/preferences-light.png)、[深](baseline/preferences-dark.png) | [浅](after/preferences-light.png)、[深](after/preferences-dark.png) |
| 规则（合成服务） | [浅](baseline/rules-light.png)、[深](baseline/rules-dark.png) | [浅](after/rules-light.png)、[深](after/rules-dark.png) |
| 凭据（合成服务） | [浅](baseline/credentials-light.png)、[深](baseline/credentials-dark.png) | [浅](after/credentials-light.png)、[深](after/credentials-dark.png) |

源码差异复核：业务状态迁移主要为访问级别/import和平台注入；macOS View 改动为导入共享模块、注入既有认证器、平台身份文案。桌面token值和现有布局未改。对照未发现阅读/设置结构变化；未重新遍历全部服务器写操作，不将视觉回归称为全业务端到端测试。

## 手机实际画面与边界

[连接错误](ios/connection-invalid.png)、[浅色组件](ios/shared-components.png)、[深色组件](ios/gallery-dark-top.png)、[最大辅助字号](ios/gallery-accessibility-top.png)、[辅助字号滚动](ios/gallery-accessibility-bottom.png)。截图来自实际 simulator App，不是网页原型。辅助字号下正文重排、代码局部横滚，末尾空态可滚动到达。新字体接口已提供，但旧共享组件的全部按钮/notice辅助字号和44pt适配仍随业务页面逐项迁移，不能据样例声称全部组件已适配。

当前没有完整手机登录/工作台、MeltedFeatures业务内容包、完整state同步/离线恢复、真机安装或发布；iOS17运行时未安装，仅完成deployment17编译和iOS27运行。OIDC真实回调、iCloud Keychain、真机局域网/权限、实际媒体播放、VoiceOver、最低系统、全尺寸性能矩阵待后续阶段。未改TypeScript/API/数据库，本轮未重跑整个双部署后端矩阵。
