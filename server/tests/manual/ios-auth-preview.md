# iOS 连接与会话验收服务

`ios-auth-preview.ts` 使用生产 `createApp`、PostgreSQLRepository、迁移和认证实现，登录后为验收账户导入通用阅读 fixture。它不模拟登录成功响应，不访问模型提供方。仅在 Apple Container 内运行，端口只发布到主机回环；不能用生产数据库。

需要已启动的开发 PostgreSQL，以及仅用于测试的 `MELTED_TEST_DATABASE_URL`。脚本使用独立 `melted_ios_acceptance` schema，不删除已有 schema。准备本机 `.local/ios-acceptance.env`（权限 600），包含：

- `MELTED_IOS_ACCEPTANCE=1`
- `MELTED_TEST_DATABASE_URL`：容器可达的测试库连接串。
- `MELTED_ACCEPTANCE_PASSWORD` / `MELTED_ACCEPTANCE_API_KEY`：本次临时随机值，建议 `secrets.token_urlsafe(24)`，不要使用真实用户凭据。

在同一忽略目录生成权限 600 的 `ios-acceptance.json`，字段为 `url`（固定 `http://127.0.0.1:8423`）、`username`（`reader`）、`password`、`apiKey`，后两者与 env 文件对应。不要把真实值写入命令参数、仓库文档或截图。测试使用 Swift 源码路径找到该本机配置；缺少文件时 SessionUITests 明确 skip。

从仓库根运行，容器镜像/挂载沿用项目开发环境：

```sh
rtk proxy container run --detach --name melted-i2-auth \
  --publish 127.0.0.1:8423:8423 \
  --volume "$PWD:/workspace" --workdir /workspace/server \
  --env-file .local/ios-acceptance.env \
  node:24-bookworm-slim node --import tsx tests/manual/ios-auth-preview.ts
rtk proxy sh scripts/build-ios.sh test
rtk proxy container stop melted-i2-auth
```

工作区 `server/node_modules` 应已按项目开发说明在 Linux 容器中安装。容器已有同名实例时先检查并按需要启动，不覆盖无关实例。UI 测试将经过服务器信任确认、错误密码、正常密码、API Key、P-256（同步不可用时显式选择本机）、重启恢复、后台恢复、搜索、阅读、设置、退出重登和最大辅助字号表单。测试会改变专用模拟器的 App 偏好和测试会话；请指定专用 `MELTED_IOS_SIMULATOR_ID`。

XCTest 日志包含输入事件，因此日志和 xcresult 仅放在忽略的 `build/` 或临时目录；即使是临时凭据也不提交。仅挑选不含秘密的 screenshot attachments 和测试统计进入验收记录。真实外部 OIDC、iCloud 跨设备同步、真机锁屏和最低 iOS 17 运行不由这个服务证明。

## I3 阅读样例

服务启动后，在同一容器执行：

```sh
rtk proxy container exec melted-i2-auth node --import tsx tests/manual/ios-reading-preview.ts seed
```

该脚本只操作上述专用 schema 和 `reader` 验收账户，加入 65 条“城市与日常”分页样例、一篇含代码/宽表/长链接/图片/证据的长文，以及共享媒体 fixture。生产 HTTP 路由没有新增测试接口。`ReadingUITests` 使用真实登录、分页、搜索、收藏、来源和图片加载；独立 HTTP 会话验证远端状态与前台补同步。

需要实测正文更新或删除时，保持两端打开 `ios_reading`，分别执行同一脚本的 `update` 或 `delete` 参数。事务使用生产账户锁和 changes 写入函数；操作只影响这条验收样例。删除后执行 `seed` 可重新加入样例。不能将这些合成内容当作真实模型输出，或把 HTTP 对端当作第二台原生设备。
