# 搜索输入回车与完成

2026-10-21，当前工作树，本轮未提交或发布。此记录更新 [10 月 20 日搜索结果验收](../../2026-10-20/search-results/README.md) 中的默认 Return 行为。

输入框直接按 Return 与“完成”执行同一个关闭操作，保留当前筛选及阅读位置，不自动打开首条内容，也不自动选中唯一词表建议。只有方向键明确选中候选后，Return 才执行该项。鼠标悬停使用独立状态，只负责视觉反馈；查询改变或选中项消失后清除键盘选择。

## 实际验证

macOS 27.0.1（26A434），深色，窄窗，100% 阅读字号。重新构建并通过完整路径启动 `/Volumes/BRData/projects/melted/build/Melted.app`（0.2.0 / 13），使用现有本地验收服务器样例。

| 操作 | 结果 |
| --- | --- |
| 列表中 ⌘F，输入“工作”，直接 Return | 关闭面板，保留筛选和 67 条列表，不打开第一篇；[截图](return-keeps-list.jpg)、[AX](return-keeps-list.txt) |
| 重开相同搜索，点击完成 | 与直接 Return 相同，仍是筛选列表；[AX](done-keeps-list.txt) |
| 重开，Down 两次，Return | 打开明确选中的第二项“下周讨论前，需要准备的三件事”；[AX](arrows-open-second.txt) |
| 阅读第二项时重开搜索，直接 Return | 保持第二篇正文，没有跳到首篇；[AX](return-keeps-reader.txt) |
| 输入不存在的关键词，零匹配后 Return | 正常关闭，保留正在阅读的正文；[AX](empty-return-closes.txt) |
| 方向键选中后改写为“分页阅读”，Return | 旧键盘选择清除，没有打开新查询首项；[AX](edit-clears-selection.txt) |

结束时恢复“工作”关键词并返回列表。截图为原始 JPEG，未修改像素。悬停与键盘状态分离已做源码核对；未额外执行独立鼠标悬停自动化、中文输入法候选确认或 VoiceOver 验收。

## 检查

- `rtk proxy sh scripts/build-macos.sh` 成功。
- `rtk proxy swift test --package-path apps/macos`：现有 2 项测试通过；回车行为依据上面的原生操作验证。
- `rtk proxy codesign --verify --deep --strict build/Melted.app` 通过，本地开发签名。
- App 二进制 SHA-256：`2fae1835bb613342bca0551efc4d821f34433934fa6a6c4955882c6b3eb55f5f`。
- `git diff --check` 通过。本轮仅调整 macOS 搜索交互，未重跑 iOS。
