# iOS I2：连接、会话与导航

2026-10-20，基于 `512d142` 的工作树增量，包含前一阶段 I0/I1；未提交、推送、部署或发行。版本仍为 0.2.0 (13)。[产物与检查记录](checks.txt)列出 Xcode、系统、模拟器、可执行文件 SHA256 和桌面实际进程路径。

## 本次实现

- 原生连接/服务器确认/协商登录页面；保持共享品牌、暖纸白/暖炭灰 palette、SF Symbols 和手机语义字号。按本轮追加反馈，iOS 顶部液面使用实际 safe top + 32 pt 延伸量，覆盖 safe top area，短视口限制为高度的 22%；表单是上下独立留白的裁切滚动容器，滴落在其两侧 16 pt 通道延伸，桌面仍为 3.5%。没有手机回环默认地址、任意 ATS 放行或 TLS 绕过。
- 密码/API Key/P-256 使用共享 API/Keychain；浏览器使用 iOS ASWebAuthenticationSession，取消映射为正常取消，回调沿用 state/PKCE 校验。
- 根列表、阅读 push、搜索 sheet、外观/账户设置和退出。列表/阅读先接真实数据与共享渲染；日期分组、全部行操作、完整元信息/来源、来源/规则/凭据设置仍属 I3–I5。
- 共享状态补取消代际、迟到结果防护、退出分页/内容清理和准确的凭据错误。服务器 ID/处理声明版本变化必须重新确认，不能自动恢复旧信任。
- 修复 I1 未签名模拟器能启动但不能写 Keychain 的问题：仅 simulator SDK 使用 ad-hoc 签名与专用 application-identifier/keychain group。真机仍通过真实开发团队/profile 生成权限，不使用模拟器身份。

## 验证环境与方法

Xcode 27.0 (27A266a)，macOS 27.0.1；专用 Melted-I01 / iPhone 17 与 Melted-I2-Compact / iPhone SE (3rd generation)，均为 iOS 27.0 simulator；最低部署目标 17.0。桌面使用绝对路径 `build/Melted.app` 启动，最后一次重建后再次重启确认保存会话与列表恢复。

真实 HTTP/认证测试通过 Apple Container 中的 Node + PostgreSQL API，独立 `melted_ios_acceptance` schema、临时密码/API Key、项目通用阅读 fixture；使用生产 createApp/认证/存储实现，未替换客户端 API 或 Keychain。服务只发布到主机 127.0.0.1:8423。手机模拟器访问这个测试回环地址不改变手机首次空地址策略。配置和原始日志含测试秘密，保留在忽略目录；[复现说明](../../../../server/tests/manual/ios-auth-preview.md)。

| 验证 | 结果与边界 |
| --- | --- |
| 共享 Swift 包 | 72 项通过：Core 34、DesignSystem 4、ClientState 34；含新加取消、认证错误重试、声明变化信任回归 |
| macOS shell | 1 项通过；当前 App 重建通过 |
| iOS 构建 | Simulator Debug ad-hoc 构建、device Release arm64 unsigned 构建通过；后者不能安装 |
| iOS UI | 6 项最终均通过：Foundation 4 见 `build/ios-i2-foundation-final`；真实服务/辅助字号 2 见 `build/ios-i2-final-safe-area`。后者整轮有 1 个地址错误 UI 用例失败，改为键盘提交后在 Foundation 专项整组重跑通过；不把失败整轮写成通过 |
| iOS 单元/状态 | 35 项通过：同一份 ClientState 34 + 手机基础 1，见 `build/ios-i2-final-safe-area` |
| 真实服务 | 错误密码准确提示 → 正确密码 → 列表/阅读/中文查询 → 终止重开 Keychain 恢复 → 后台/前台 → 退出；随后 API Key、P-256 登录和退出重登通过 |
| safe area / 横竖屏 | iPhone 17 与 SE 3 的亮暗、横竖屏视口通过；17 横屏软件键盘上方可滚动到连接按钮。验证范围为这两个模拟器，非所有手机或真机 |
| 辅助字号/秘密 | 最大辅助字号的表单可滚动、输入字段/提交可达；后台后秘密输入清空、登录按钮禁用，非秘密账号保留 |
| 桌面原生回归 | 真实已登录列表、阅读、返回、⌘F 搜索、⌘, 设置；亮暗切换及重启恢复通过；结束恢复深色 |
| 服务端 | 新增手动验收 harness；TypeScript check 与该文件 Prettier 通过。未修改生产服务器路由/契约，本轮未重复 Workers/DO 全矩阵 |
| 静态资源 | tokens、品牌、图标生成一致；脚本 6 项测试；diff whitespace 检查 |

浏览器路径只有共享状态注入测试、取消恢复测试及 iOS 适配器编译，缺外部 OIDC HTTPS 提供方；不能称真实 OIDC 通过。P-256 在模拟器 Keychain 成功不证明 iCloud 跨设备同步或 Apple 身份。原生正文和界面截图证明当前运行状态，不代表完整阅读功能已验收。

## 截图索引

手机截图取最终通过的 XCTest attachments；仅挑选不含明文秘密的图片。桌面截图来自真实 App 原生窗口。手机与桌面使用同一 development-library 内容，但各自独立测试账户；这轮没有跨端状态一致性的运行证明。

- 手机：连接、服务器确认、输入焦点、列表、阅读、搜索、设置、重启恢复、最大辅助字号，见 `iphone/`；SE 3 的 safe area、亮暗与横竖屏见 `iphone-se/`。
- 横屏证据：iPhone 17 来自 `build/ios-i2-foundation-final` 的通过运行；SE 来自 `build/ios-i2-bounded-viewport` 中 SE 的通过运行（该轮 17 失败，不计为整轮通过）。后续 17 修复为独立通过结果；旋转中的过渡帧不作为最终截图。
- 桌面：[深色列表](desktop/list-dark.png)、[浅色列表](desktop/list-light.png)、[深色阅读](desktop/reading-dark.png)、[浅色阅读](desktop/reading-light.png)、[搜索](desktop/search-dark.png)、[浅色设置](desktop/settings-light.png)、[深色设置](desktop/settings-dark.png)、[最终构建恢复](desktop/final-restored-list-dark.png)。

## 尚未验收

真机签名安装、锁屏/Data Protection 恢复、真实 OIDC、iCloud 身份同步、iOS 17 运行、中文输入法组合输入、系统 Reduce Motion/VoiceOver、更多设备尺寸和真机性能仍未完成。已有中文文本输入/搜索不是输入法组合行为证明。Reduce Motion 分支已接入但不以源码代替系统操作验收。

I2 代码与本地闭环已落地，上述外部/设备项保持开放；I3 开始完整阅读、行操作与双端 state 同步，不把当前基础导航当作手机全功能对齐。
