# macOS 搜索面板裁切与完成按钮

2026-10-20，基线 `512d14221d4f6975cc1128478c59551bdeeec9bb` 加当前工作树。此次仅调整搜索面板尺寸、条件行和完成按钮，保留已有 iOS/共享状态及其他并行改动；未提交、推送或发布。

## 问题与修复

原生 sheet 保留首次呈现时的高度，后续添加筛选条件或从关键词搜索切回建议列表时，内容增高但窗口没有同步，顶部输入和底部操作被裁切。只给内容加 `fixedSize` 或系统 fitted sizing 未解决当前系统上的复现；最终先以理想高度测量内容，再将实测值传给 sheet 外层的显式高度约束。

横向条件区明确使用 24 pt 高度。“完成”改为在标签内部设置共享 `MeltedPanelMetrics.controlHeight`（32 pt），背景及点击区域包含完整高度；去掉原来的样式外部 28 pt frame。

## 构建与检查

- `rtk proxy sh scripts/build-macos.sh` 成功；`build/Melted.app`，Bundle ID `com.alkinum.melted`，0.2.0（13）。
- 二进制 SHA-256：`0200ca14936774c29f11e81362cf4152f28a548905d42ad1ddee561eadc509cb`。
- `rtk proxy codesign --verify --deep --strict build/Melted.app` 通过；这是本地开发签名，未做发行公证。
- `rtk proxy swift test --package-path apps/macos`：1 项 Swift Testing 测试通过。该测试只覆盖桌面 shell 接线，布局依据下面的真实窗口操作。
- `rtk proxy git diff --check` 通过。

## 原生操作

macOS 27.0.1（26A434），当前重新构建的 `build/Melted.app`；CUA 绑定完整路径。主窗口为窄窗布局，搜索宽 560 pt；阅读字号 100%，分别手动浅色/深色，完成后恢复深色。截图为 CUA 原始 JPEG，没有修改像素。关键词状态为 560×115 pt，有条件与建议时为 560×432 pt（截图 2×）。

| 场景 | 结果与证据 |
| --- | --- |
| 原始问题 | [建议展开时整体被裁切](before-expanded-clipped.jpg)、[选择资料后上下被裁切](before-selected-clipped.jpg) |
| 选择分类 | 输入框、条件行和 footer 均完整；[深色](dark-selected.jpg)、[浅色](light-selected.jpg) |
| 关键词搜索 | 面板收缩，完成按钮仍有完整高度；[深色](dark-query.jpg)、[浅色](light-query.jpg) |
| 清除后展开 | 从关键词紧凑面板清除，恢复完整建议；方向键四次 + Return 选中“资料”，结果为 2 条 |
| 条件移除与空建议 | 点击条件移除后查询“分类:不存在”；[提示与 footer 完整](light-empty.jpg) |
| 列表滚动 | 滚动条到 1，末项“周末安排”可见，输入和完成区域固定；[列表末尾](light-scroll-end.jpg) |
| 关闭与重开 | 点击完成关闭，⌘F 重开；Return 在关键词查询时关闭；Escape 关闭，已应用条件保持 |

未验证 macOS 14 实际运行、VoiceOver、增强对比/减少透明度、全屏和整个应用的页面矩阵。本轮没有改共享按钮样式或 iOS 页面，以上不是 iOS 验收。
