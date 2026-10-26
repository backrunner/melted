# F01–F13 可执行对齐场景

本表冻结 I0 的验收输入和步骤，不表示手机业务已实现。I1 只完成共享层、工程和样例；I2–I6 逐项执行手机 UI / 双端场景后填写结果。固定同一服务器、同一账户、同一权限；本机 P-256 身份不能自动当作跨设备同一账户。

## 数据与运行依赖

- **S**：真实 TypeScript API，在 Apple Container 运行；默认开发服务 8421，包含文化、生活、工作和资料类 seed。
- **P**：已有 `server/tests/manual/processing-preview.ts` 合成模型验收服务，独立数据库 schema 和 8422，provider 使用 fixture；不能作为真实模型质量证据。私密配置只在 `.local`，不在本文保存。
- **T**：共享状态 actor stub / 共享 Core 契约测试，不连接真实 Keychain 或外部 provider。
- **D**：iPhone + macOS、可达 HTTPS 服务、同账户和有效签名；OIDC / 同步 Keychain / 媒体各自需要真实服务能力。

共享输入均位于 [contracts/fixtures](../../../../contracts/fixtures)，状态测试位于 [MeltedClientStateTests](../../../../apps/apple/Packages/MeltedKit/Tests/MeltedClientStateTests)。fixture 不直接导入生产账户；写入/冲突场景使用单独验收账户。服务端行为本轮未改，Node/PG、Workers/DO 的完整链路回归留给业务阶段。

| ID | 执行步骤和预期 | 数据 / 依赖 | I1 已有证据；后续阶段 |
| --- | --- | --- | --- |
| F01 | 填地址→发现→查看运营者/处理声明→信任→继续；再输入非法地址/不可达地址/不支持版本，保留输入并可恢复 | S；Core discovery 解析；T 错误 stub | 桌面连接/确认实际操作；iOS 非法地址 UI 测试；完整手机流 I2 |
| F02 | 按服务器声明逐一以 password/api_key/key/browser 登录；重复点击不重复提交；取消浏览器；关闭重开恢复；撤销会话后回登录 | S+D；T WorkspaceTests / Core auth tests | 桌面 key 重新登录/恢复；共享认证与去重测试、注入 browser PKCE 测试；真实手机四种认证 I2 |
| F03 | 切全部/未读/收藏→刷新→翻页→同 ID 更新；空结果与断网分别显示；旧请求迟到不能覆盖新查询 | development-library.json、briefing.json；S+T | 桌面列表计数/刷新链路、共享分页与到达测试；手机 I3 |
| F04 | ⌘F/手机搜索→分类“文化”→组合 tag/subject/q→清输入→清全部条件；切视图保留正确条件 | filter.json、development-library.json；S+T | 桌面分类筛选 7→2→清除7；共享 FilterSelection；手机 I3 |
| F05 | 打开含不确定性的步行路线/图书馆文章→查看风险→展开来源→选择正文；长 URL/表格局部横滚，整页不溢出 | briefing.json、development-library.json；S+D | 桌面阅读亮暗截图和字段；手机 I3，窄屏/200%另测 |
| F06 | 打开代码文档→横滚长行→复制比较原文；图片加载/取消/失败重试；视频加载后实际播放并离开 | code-reading.json、embedded-media.json；S+D+公开媒体网络 | iOS 样例实际渲染 Markdown/高亮；共享安全解析测试；真实手机媒体与复制 I3 |
| F07 | 对未选中的行执行已读/收藏→核对目标 ID；第二端刷新核对状态；并发 expected_version 冲突→保留正确服务器状态 | briefing.json；T WorkspaceTests；S+D 同账户 | 共享目标行/冲突处理测试；跨设备 state 事件仍待 I3 补齐 |
| F08 | 自动/浅色/深色→阅读100/200%→底栏开关→重启；系统最大辅助字号与阅读200%叠加 | 本设备偏好；D | 桌面亮暗；iOS 组件默认/深色/最大辅助字号；完整手机外观设置 I4 |
| F09 | 打开各获准插件→独立添加→预设/建议搜索→多选创建→编辑/暂停→删除验收来源；制造一项失败，仅重试失败项 | plugin-settings.json、plugin-source.json、plugin-presets.json、feed-source.json、social-operator.json、agent-operator.json；T+S | 桌面六类插件入口和来源表视觉；共享 DSL/预设/批量失败测试；手机 I4 |
| F10 | collect/validate→显示 receipt→排队/运行/完成/失败；关闭页面停止查询；响应丢失后复用请求标识 | plugin-source.json；T SourceSettingsTests；S | 共享动作/receipt 测试；真实手机后台/关闭/重试 I4 |
| F11 | 四类自然语言输入→保存→生成规则→独立检查→确认启用→状态；制造409/过期草案/局部失败，保留输入并比较服务器值 | server-settings.json、server-settings-state.json、server-settings-processing.json、server-processing-status.json；T+P，真实质量另需 provider | 桌面偏好/已启用规则亮暗；共享版本/确认/状态测试；完整手机与真实服务写入 I5 |
| F12 | 分别使用 operator/byok/shared 能力和普通/管理员账户；未授权字段不可见；秘密保持/替换/清除→保存→关闭，秘密不回显且输入清空 | server-settings-credentials-byok.json、server-settings-credentials-shared.json；T+P | 桌面 BYOK 只读视图；共享权限/秘密生命周期测试；手机 I5，真实 provider 验证分开 |
| F13 | 核对账户/服务器/版本→法律全文滚动到底→退出→确认内容清空、轮询停止，再登录 | 本机 GPL/第三方资源；S+T+D | 桌面设置、退出重登、GPL 底部；共享退出测试；手机法律/账户入口 I4 |

## 状态覆盖索引

正常/长中文/通用主题使用 development-library；完整阅读字段用 briefing；长代码/语言回退用 code-reading；不信任媒体/失败用 embedded-media 与 Core tests。空列表、会话失效、迟到请求、分页去重、版本冲突使用 WorkspaceTests actor stub；部分批量失败/不可用插件使用 SourceSettingsTests；规则冲突/陈旧草案用 ServerSettingsTests；权限受限和秘密输入清理用 ServerCredentialsTests。未有独立 JSON 的负例沿用既有 stub，避免另建与真实契约脱节的假 API。

每次手机阶段记录：设备/OS/构建、fixture 或真实服务、步骤、返回状态、预期/实际、截图；失败不得以共享测试通过代替 UI 完成。新增桌面功能同步增补本表。
