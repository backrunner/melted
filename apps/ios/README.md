# iOS 工程（I1–I3 增量）

原生 SwiftUI iPhone 工程，最低部署目标 iOS 17，Swift 6，scheme `Melted`。已接入服务器发现/信任确认、协商认证、Keychain 会话恢复/退出，以及根列表、阅读、搜索和基础设置导航。I3 已加入共享完整阅读、日期分组、分页、行操作、条件摘要及 state/upsert/delete 同步恢复。来源管理、偏好规则与设备验收按 [I4–I6](../../.agents/16-ios-implementation-plan.md)继续实现。

## 构建与测试

需要完整 Xcode、iOS SDK / iPhone simulator、XcodeGen 2.44 或更新版本。本次验证使用 Xcode 27.0 / iOS 27 simulator；声明 iOS 17 不代表该系统运行通过。

```sh
rtk proxy sh scripts/build-ios.sh simulator
rtk proxy sh scripts/build-ios.sh device
rtk proxy sh scripts/build-ios.sh test
```

从仓库根执行。脚本从 `project.yml` 重新生成已入库的 Xcode 工程；修改 target、依赖或构建设置时先修改该文件。产物在 `build/ios/Build/Products`。测试默认选择可用 iPhone simulator（优先已启动），可用 `MELTED_IOS_SIMULATOR_ID` 指定；`MELTED_IOS_RESULT_BUNDLE` 指定新的 xcresult 路径。测试串行执行，避免复制大量 simulator。

Simulator 使用 ad-hoc 签名与仅限 iphonesimulator SDK 的 Simulator.entitlements，让本机模拟器真正验证 Keychain。这个专用身份不用于设备，不证明 iCloud 跨设备同步。未提供团队的 device 构建关闭签名，只证明设备架构可编译，不能直接安装。已配置开发证书和匹配 provisioning profile 时，通过环境变量 `MELTED_IOS_TEAM` 指定团队进行 device 签名构建；脚本不自动申请新权限或注册资源。团队、证书、profile 留在本机，不写进 `project.yml`。Bundle ID 沿用 `com.alkinum.melted`；iOS App ID/profile、iCloud Keychain 和真机安装另行验收。

在 Xcode 打开 `Melted.xcodeproj`，选择 iPhone simulator 后 Run。正常入口是空服务器地址的连接页；手机应填写实际可达的 HTTPS 地址。Info.plist 保留 `melted` 认证回调和本地网络说明，没有全局 ATS 放行。浏览器认证接入 ASWebAuthenticationSession；PKCE/回调校验仍在共享 API 层。外部 OIDC 提供方端到端联调尚未完成。

Debug scheme 添加 `--component-gallery` 启动参数可查看品牌、字级、Markdown、代码和错误样例；Release 不包含此入口。UI tests 覆盖连接错误恢复、样例启动、深色和最大辅助字号滚动，并保存 screenshot attachments。真实 HTTP/Keychain 测试是可选本机验收：只有提供 `.local/ios-acceptance.json` 才运行，启动方式见 [认证验收服务](../../server/tests/manual/ios-auth-preview.md)。XCTest 会记录输入事件，测试日志/xcresult 仅保存在忽略的 build 或临时目录，不上传或提交；只使用临时验收凭据。

## 共享与平台边界

- `MeltedClientState` 提供工作台、来源/预设、服务器偏好和凭据状态；UI 不重新实现请求/冲突逻辑。
- iOS shell 提供 UIKit browser presentation anchor、scenePhase 和安全区/键盘容器；连接表单上下独立裁切滚动，液面按实际 safe top 延伸到屏幕边缘，动画不侵入表单边线；后台停止内容轮询，前台补同步。规则/receipt 页面生命周期在对应业务阶段接入。
- `MeltedDesignSystem` 使用同一 tokens.json，iOS 字号与 semantic Dynamic Type 接口独立于桌面点数；未迁移的共享旧组件仍需在业务阶段逐项适配。
- AppIcon 从同一正式 m 路径生成，使用无透明边距的方形底板。版本仍为 0.2.0 (13)，本次没有发行。

共享状态的同一组测试源码通过 Xcode 在 simulator 执行；FoundationTests 验证手机平台入口，UITests 验证真实 App。验收结果及边界见 [I0/I1 记录](../../.agents/validation/2026-10-20/ios-parity/README.md)和 [I2 记录](../../.agents/validation/2026-10-20/ios-session/README.md)。
