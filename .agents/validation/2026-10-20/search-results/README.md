# macOS 搜索结果、打开操作与计数

2026-10-20，基线 `512d14221d4f6975cc1128478c59551bdeeec9bb` 加当前工作树。沿用[上一轮布局修复](../search-layout/README.md)，补齐面板内结果列表并修正计数的适用范围。保留工作树内已有的 iOS、共享状态和其他改动；未提交、推送或发布。

## 实现

- 关键词或已选分类、标签、关注直接展示匹配内容，包含标题、摘要、分类和日期。点击结果打开正文；输入框内用 ↑/↓ 选择，Return 打开。Escape 和“完成”关闭面板。
- “完成”不再占用 Return，避免抢走结果的键盘打开操作。键盘选中项滚动至列表中间，避开边缘渐隐；鼠标悬停不触发滚动。
- 支持分页及分页失败重试。总匹配数与已加载条数分开显示，例如“65 条结果，已显示 30 条”；加载完毕显示“65 条结果”。
- `WorkspaceResultStatus` 将结果归属绑定到查询条件。切换查询、加载及失败时不展示上一查询的数量或内容；空结果显示 0，错误明确提示并提供重试。
- `分类:` 等前缀只统计当前分类建议；无输入、无筛选时显示输入引导，不将全库数量标成搜索结果。

## 构建与自动检查

- `rtk proxy sh scripts/build-macos.sh` 成功；`build/Melted.app`，Bundle ID `com.alkinum.melted`，0.2.0（13）。
- 最终二进制 SHA-256：`fd914c9471263501d37088e773d7a5d9d461322024a17071acad4c6bf3fb6dfb`。
- `rtk proxy codesign --verify --deep --strict build/Melted.app` 通过。本地开发签名，未做发行公证。
- `rtk proxy swift test --package-path apps/macos`：2 项测试通过，包含混合内容、分类建议、分页操作的键盘遍历及 ID 隔离。
- `rtk proxy swift test --package-path apps/apple/Packages/MeltedKit` 成功；共享客户端状态 50 项通过，设计系统 4 项通过。Core 中已有的公网 WebP 测试跳过，不计为远程媒体验证。
- 新增 3 项共享状态回归测试：旧查询计数不能冒充新查询结果；分页失败、重试、总数与加载数及旧 cursor；迟到响应不能恢复旧结果。失败场景使用 stub，未将其表述为原生断网验收。
- `rtk proxy sh scripts/build-ios.sh simulator` 成功。本轮只验证共享状态能编译进 iOS，未执行 iOS 运行验收。
- 设计文档检查通过（86 个 Markdown、728 个本地链接、34 对颜色），token 生成一致性与 `git diff --check` 通过；这些静态检查不替代下面的原生操作。

## 原生操作与截图

macOS 27.0.1（26A434），CUA 绑定本次新构建的完整路径 `/Volumes/BRData/projects/melted/build/Melted.app`。当前主窗口为窄窗布局，搜索面板宽 560 pt、普通结果状态高 396 pt；截图为 2× 原始 JPEG，未修改像素。阅读字号 100%，深浅色分别检查，结束恢复原来的深色。

| 场景 | 实测结果与证据 |
| --- | --- |
| 关键词结果与计数 | 输入“分页阅读”，首批显示 30 条，总数 65；[最终深色截图](dark-results-final.jpg)、[完整 AX](results-final.txt)、[浅色截图](light-results.jpg) |
| 键盘选择与打开 | Down 两次选中 02，Return 关闭面板并打开对应正文；[选中行](dark-keyboard-selection.jpg)、[正文](keyboard-opened.jpg)、[AX](keyboard-opened.txt) |
| 键盘翻页 | 初始 Up 选中“载入更多”，Return 加载到 60 条并选中新页首条 31；最终构建中选中行居中完整可见；[截图](keyboard-next-page.jpg)，再次 Return 后[正文 AX](keyboard-opened-final.txt) 为 31 |
| 载入所有结果 | 再次点击载入更多，到 65 条后移除按钮；[末页](last-page.jpg)、[完整 AX](all-results.txt) 确认 65 个不同结果，没有重复 |
| 分类与鼠标打开 | `分类:资料` + Return 选择分类，显示 2 条匹配内容；[分类结果](category-results.jpg)。点击“把零散笔记整理成能再次找到的资料”后[打开对应正文](mouse-opened.jpg)、[AX](mouse-opened.txt) |
| 空内容 | 输入“完全不存在的搜索内容”，显示“没有匹配的内容”和“0 条结果”；[截图](dark-empty.jpg)、[AX](empty-state.txt) |
| 空分类建议 | 输入“分类:不存在”，显示“没有匹配的分类”和“0 个分类建议”；[截图](taxonomy-empty.jpg) |
| 无输入与筛选 | 清除后展示分类建议与“输入关键词或选择筛选”，不显示全库 73 条 |
| 布局与按钮 | 深浅色输入区、列表和 footer 均完整，“完成”保持完整控件高度；最后重新输入关键词并停留在深色结果面板 |

最终构建重新验证了结果列表、键盘分页后打开、深浅色与计数；较早同轮截图保存了分类、空结果、鼠标打开及全部分页操作。最后一次代码调整只将键盘滚动定位改到行居中，未修改查询、点击或计数逻辑。

## 数据与证据边界

当前 `http://127.0.0.1:8423` 是本地隔离验收服务器，包含 65 条“分页阅读”样例和其他验收内容。查询与分页走实际客户端和服务端链路，65 来自服务端匹配数量，没有写死在面板；内容本身是验收 fixture，不是用户生产资料或真实采集结果。

未验证 macOS 14 实际运行、VoiceOver、增强对比/减少透明度、全屏、200% 阅读字号或生产服务器。失败、竞态和旧 cursor 的保障来自自动测试，不冒充真实断网操作。
