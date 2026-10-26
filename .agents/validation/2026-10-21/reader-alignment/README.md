# 窄窗阅读返回区对齐

2026-10-21，当前工作树基于 `512d14221d4f6975cc1128478c59551bdeeec9bb`，保留已有并行改动，未提交或发布。

修复 `ReaderView` 返回按钮的 12 pt 内部横向留白，改用无底色的返回操作，保持 32 pt 最小高度。返回区与正文使用相同的 720 pt 最大宽度、24 pt 横向内边距。移除返回区的 12 pt 下边距，并将 macOS compact 正文顶部内边距从 24 pt 收至 12 pt；两处原先叠加的 36 pt 现为 12 pt。宽窗及 iOS 的正文内边距保持原值。

## 实际窗口

新构建的 `/Volumes/BRData/projects/melted/build/Melted.app`，0.2.0（13），macOS 27.0.1（26A434）。通过完整 App 路径启动和绑定 CUA，窄窗截图为 1360×1116 像素、2× 比例。截图使用原始 JPEG，未修改像素。

- [修复前深色](before-dark.jpg)：返回箭头比正文左边线向右偏移，标题上方留白叠加。
- [修复后深色](after-dark.jpg)、[浅色](after-light.jpg)：返回箭头与标题、正文沿同一左边线，标题上移。
- [200% 阅读字号](after-light-200.jpg)：标题正常换行，不裁切；返回操作仍可见。
- 点击返回可回到列表，再点击同一内容可重新打开；[最终 AX](reader-final.txt) 确认返回、标题及正文均存在。检查结束恢复深色、100% 字号，停留在阅读页。

## 构建与边界

- `rtk proxy sh scripts/build-macos.sh` 成功。
- `rtk proxy codesign --verify --deep --strict build/Melted.app` 通过。本地开发签名，未做公证。
- 二进制 SHA-256：`e099b555db9d16d613144fe35b3101b808dedee8a737c93541e4f669a2ee1c2f`。
- `rtk proxy sh scripts/build-ios.sh simulator` 成功；共享视图的 iOS 分支编译通过，没有执行 iOS 运行验收。
- `git diff --check` 通过。纯布局修复未新增镜像实现的单元测试，验证依据为编译和上述真实窗口操作。

使用现有本地验收样例。未执行宽窗运行、VoiceOver、增强对比或 macOS 14 运行验收。
