# RSSHub 采集

独立模块 `src/plugins/rsshub/` 通过通用 [插件 host 与设置 DSL](plugins.md) 注册；内置 `rsshub` collector 将公开 RSSHub 路由的 JSON Feed 1/1.1 内容保存为账户隔离的原始条目。支持 Node/PostgreSQL 与 Workers/SQLite DO；不依赖旧 RSS3 DSL，不执行第三方插件代码，不生成 AI 简报。

## 配置实例

实例地址与路由授权由运营者配置，用户只能选择相对路由。默认没有实例，不会自动连接公共服务。配置启用后，discovery 声明 collectors，processing 展示实例 origin、公开路由请求用途及版本 hash；不包含密钥。统一使用 `PLUGIN_CONFIG` 的 `rsshub` 配置项；Node YAML 对应 `plugins.rsshub`。显式环境变量覆盖 YAML。

```json
{"base_url":"https://feeds.example.com","allowed_routes":["/bbc","/douban/book/latest","/hackernews"],"allow_private":false}
```

不必自行部署 RSSHub 容器：可直接配置官方或其他允许运营者使用的公共 HTTPS 实例。例如在 `.env` 设置：

```sh
PLUGIN_CONFIG={"rsshub":{"base_url":"https://rsshub.rssforever.com","allowed_routes":["/bbc","/douban/book/latest"],"allow_private":false}}
```

此时不启用 `rsshub` Compose profile。官方[公共实例说明](https://docs.rsshub.app/guide/instances)允许直接使用实例；[FAQ](https://docs.rsshub.app/guide/faqs)说明 `rsshub.app` 免费、缓存 120 分钟，严格反爬路由可能不稳定（2026-10-27 查阅）。示例不代表当前网络或所选路由已实测成功；目录和采集接口都需实际可达。订阅路径会发往所选实例；更换实例会改变处理目的地声明，因此不自动切换到另一个公共服务。自托管是控制上游配置与可用性的选项，不是 Melted 的强制依赖。

2026-10-27 本机 HTTP 探测：官方社区列表中的 `rsshub.rssforever.com/api/namespace` 返回 200，`/bbc/world-asia?format=json`、`/douban/book/latest?format=json` 分别返回有效 JSON Feed 1.1 的 17、10 条条目；上述配置采用该实例。其 `/hackernews/best?format=json` 返回 503。`rsshub.app/api/namespace` 和 `/hackernews/best?format=json` 均返回 403；这只描述本次网络出口与路由结果，不保证持续可用。选择公共实例后仍应从实际 Melted 服务端网络验证目录及所需来源；HTTP 探测不等于双后端采集入库验收。

`allowed_routes` 按完整路径段匹配：`/bbc` 允许 `/bbc/world-asia`，不允许 `/bbcevil`。禁止 query、fragment、控制字符、路径穿越、双重编码和改变 origin。来源名称、ID 和游标拒绝无法在两个后端一致存储的文本。运营者应只授权公开路由；不要授权私人关注、登录通知、任意 URL 抓取或上游 AI 转换路由。固定实例是运营者信任的网络目标，不是任意 URL 抓取代理。实例 DNS、上游采集权限及 egress 隔离仍由运营者负责，路径检查不构成第三方 RSSHub 的沙箱。

实例配置的 `RSSHUB_ACCESS_KEY` 作为服务端秘密单独注入。RSSHub 当前使用 `key` query 验证访问密钥，采集器仅在出站请求时注入，不保存完整请求 URL、不记录上游异常原文，不将密钥传给账户。公开部署需 HTTPS，并在反向代理日志中屏蔽 query。不要把平台 Cookie 放入 Melted 来源配置。首版参考实例不包含登录源、浏览器、Redis 或额外模型服务。

### 路由目录与多订阅

RSSHub 的预设来自运营者实例的 `/api/namespace`，服务端读取 feed 路由元数据（不含 `apiRoutes`），按运营者的 `allowed_routes` 过滤后提供给用户，客户端不内置平台名单。目录只表示路由在开放范围内，不表示其上游已实测成功。

`collection.preset_catalog` 声明目录入口和批量上限。`GET /v1/plugins/rsshub/presets` 支持 query、limit（1–50）和绑定快照/搜索/授权的 cursor；返回名称、平台、路由格式、原生参数表单、实例配置条件和 allowed。只提供和展示运营者开放的路由，搜索、总数和分页均在过滤后的目录上计算；未开放的路由不返回。用户可以从目录选择并填写参数，也可以手动指定开放范围内的相对路由。

客户端按服务端表单填写用户名、频道或其他参数，调用 `POST /v1/plugins/rsshub/presets/{id}/resolve`，服务端校验并返回相对路由。普通参数按单路径段编码；含路径的参数保留分段；可选位置参数不能跳填。上游正则表达式不执行，无法描述的模板保留完整路由输入。解析结果再次通过插件配置与路由授权检查，不创建来源，不修改账户数据。随后按标准 source API 独立、幂等创建最多 20 个所选订阅；失败项单独重试。手动填写仍在同一添加面板中。

目录请求只访问固定实例，不跟随重定向，限 8 MiB / 15 秒；缓存 5 分钟，每个运行实例至多两份目录，冷请求合并。目录接口与解析接口需账户鉴权，共用每账户每分钟 120 次限额。上游失败保留为明确错误和重试入口。平台说明与路由说明合并后最多 16,000 字符，按需展开并使用原生 Markdown 展示；客户端不执行说明中的脚本，不加载远程图片，也不自动访问链接。普通采集响应仍限制 4 MiB。

例如开放 Twitter 用户公开时间线需要运营者在 `allowed_routes` 加入 `/twitter/user`，并在 RSSHub 部署中配置其要求。上游 [Twitter 用户路由](https://github.com/DIYgod/RSSHub/blob/master/lib/routes/twitter/user.ts) 声明的配置条件由目录展示；界面不收集 Cookie，不推断密钥是否已配置。上游的可选/必需标记原样反映，具体组合取决于 RSSHub 实例的获取方式。不要开放账号私人时间线或任意抓取代理路由。

最新目录和原生验收见 [完整目录验收](../../.agents/validation/2026-10-17/plugin-preset-catalog/README.md)。此前三类真实采集记录见 [路由与多订阅验收](../../.agents/validation/2026-10-17/route-settings/README.md)；本次没有把全部目录标为真实采集通过。

### Node 自托管

可选 `rsshub` Compose profile 使用固定的官方镜像 digest、非 root、只读根文件系统、内存缓存，不公开 RSSHub 端口。Melted 的 `collector` 服务独立于 API 运行，并与 API 共享数据库和 RSSHub 配置。

```sh
# 在 .env 中设置（这是明确授权的容器内地址）
PLUGIN_CONFIG={"rsshub":{"base_url":"http://rsshub:1200","allowed_routes":["/bbc","/douban/book/latest","/hackernews"],"allow_private":true}}

docker compose --profile rsshub up --build -d
```

不需要内置实例时，设置自托管或公共实例的 HTTPS 地址并使用普通 `docker compose up --build -d`。`allow_private` 只授权此固定实例，不允许用户提交其他内网地址；不跟随 HTTP 重定向。所有用户共享实例只适用于本版公开来源范围。

### Cloudflare

配置 `PLUGIN_CONFIG` Worker var（使用上述 rsshub map） 和可选 `RSSHUB_ACCESS_KEY` secret；正式配置使用 HTTPS 实例及 `allow_private:false`。RSSHub 是外部业务来源，Melted 的存储和任务仍只使用 Cloudflare 基础设施。

首次部署先建立 `melted-collections` 和 `melted-collections-dlq` 两个 Queue，再执行现有 `worker:deploy`。`wrangler.jsonc` 包含生产及本地 Queue binding/consumer。每个账户的持久 alarm 负责到期调度、outbox 投递和租约恢复；消费者只接收 owner/run ID，不在队列消息中携带正文或密钥。死信不等于任务成功，账户 outbox/租约 watchdog 可以恢复未完成任务。

插件预检仅允许已注册且版本匹配的内置实现，并检查 Queue binding；运行时与预检共用严格 schema，空能力、重复注册或未知启用插件均不会获得采集执行权限；其他插件仍返回 `plugin_execution_not_implemented`。

## 来源与入库接口

所有接口使用现有 `Authorization: Bearer …` 账户会话，owner 从认证上下文取得。详见 [OpenAPI](../../contracts/openapi.json)。

| 操作 | 接口 |
| --- | --- |
| 创建/列出来源 | `POST/GET /v1/sources` |
| 读取/修改/删除来源 | `GET/PATCH/DELETE /v1/sources/{id}` |
| 插件设置描述 | `GET /v1/plugins` |
| 目录搜索 / 参数解析 | `GET /v1/plugins/{id}/presets` / `POST /v1/plugins/{id}/presets/{preset}/resolve` |
| 插件动作 | `POST /v1/sources/{id}/actions/{action}` |
| 手动采集 | `POST /v1/sources/{id}/sync` |
| 查询采集状态 | `GET /v1/receipts/{id}` |
| 原始条目元信息列表 | `GET /v1/sources/{id}/items?limit=30&cursor=…` |
| 原始正文或历史修订 | `GET /v1/raw-items/{id}?revision=1` |

创建示例；提供唯一 `Idempotency-Key` header：

```json
{"plugin":"rsshub","config_version":1,"name":"周末阅读","configuration":{"route":"/douban/book/latest/fiction"},"interval_seconds":900,"enabled":true}
```

创建启用来源后自动安排首次采集。创建和手动采集的幂等键保留七天，同操作同键异 payload 返回 409。手动采集返回 202、`receipt_id` 和 `status_url`；已有活动任务时合并到同一任务，每账户每分钟至多 60 次手动请求。

PATCH 必须包含 `expected_version`，DELETE 使用 GET 返回的 `ETag` 作为 `If-Match`。任何配置修改取消旧任务；更换 route 还会清除条件请求 checkpoint。停用保留原始内容，删除清理所属原始条目及全部 revision；删除与任务提交使用同一事务栅栏。来源配置版本与内部任务 fencing 独立，采集状态更新不会制造配置编辑冲突。

返回状态为 `queued/running/complete/partial/failed/cancelled`；计数区分收到、新增、更新、重复、无效。空 feed、304 和全部重复仍属于成功；401/403、路由配置或重定向错误阻止自动轮询，修正配置或手动重试恢复。临时错误最多四次尝试，30 秒起指数退避并遵守 `Retry-After`；后续定时槽仍可恢复失败源。

原始条目使用 `(owner, source_id, external_id)` 去重，数据库用 external ID 的 SHA-256 定长索引；正文变化保留历史 revision，hash 不包含采集时间。同一 feed 内同 ID 的冲突版本全部记为 partial，不按顺序选择正文或反复创建修订；相同副本仍计入重复。无法表示的 Unicode、无效日历日期和超出安全整数范围的数字 ID 按无效项处理，不阻塞其他有效条目。原始 HTML 只作为 JSON 数据保存；消费者必须按不可信内容处理。媒体仅记录引用，没有下载、执行或转录。缺少发布日期保留 null；语言和作者都是上游声明。列表在数据库查询及 DO RPC 层就只返回元信息，正文需单独鉴权读取。列表按稳定 ID 升序游标翻页，是实时列表而非冻结快照。

默认 15 分钟一次，允许 5 分钟至 24 小时；每账户最多 100 个未删除来源、并发 2 个采集任务，Node worker 总并发 4。每次读取最多 4 MiB、100 条，每条原始输入与规范化内容最多 256 KiB；规范化内容总量也限 4 MiB，防止继承作者等信息造成体积放大。deadline 30 秒，租约 90 秒。超限/无效条目报告 partial；仅完整成功提交新的 ETag/Last-Modified；校验器绑定实例、路由、请求格式和凭据的哈希，配置切换不会复用其他目标的 checkpoint。任务执行期间不持有数据库事务。

采集当前 feed 窗口，不按发布时间简单丢弃旧项，因此能发现窗口中的补发和修改；不承诺全历史、源站删除同步或停机期间不漏项。原始记录与修订保留至来源删除，运行历史保留用于排查；部署者应监测数据库容量。

## 本机验证

从仓库根执行；本机 Node、PostgreSQL、workerd 和 RSSHub 均通过 Apple Container：

```sh
rtk proxy python3 scripts/dev.py setup
rtk proxy python3 scripts/dev.py rsshub
rtk proxy python3 scripts/dev.py collector
# 另一终端运行 API 或 Worker；up 会重建并替换本项目 API 容器
rtk proxy python3 scripts/dev.py up
rtk proxy python3 scripts/dev.py worker
```

`rsshub` 命令保存本地容器地址到 `.local/plugins.env`，仅更新 rsshub 配置项，保留其他插件设置且不覆盖账户凭据。`worker` 将该公开实例配置传给本地 Wrangler，正式 Worker 仍须单独配置。普通测试使用合成 JSON Feed 和独立测试库，不访问上游网站。

```sh
rtk proxy python3 scripts/dev.py check
rtk proxy python3 scripts/dev.py exec npm run build
rtk proxy python3 scripts/dev.py exec npm run worker:check -- --outdir .wrangler/test-build
rtk proxy python3 scripts/dev.py exec npm run test:live:rsshub -- ../.agents/validation/2026-10-17/rsshub/live.json
```

最后一条是显式真实来源验证：使用编译后的 Node worker，以及 workerd 的 Alarms/Queues，访问 BBC、豆瓣新书和 Hacker News，记录状态、数量、日期与重复采集结果；临时账户与测试正文结束后清理。数据源受网络、实例版本、反爬与上游变化影响，应按报告判断，不将“存在路由”写成“永远可用”。

本次固定镜像与两后端真实数量见 [2026-10-17 验收记录](../../.agents/validation/2026-10-17/rsshub/README.md)。

RSS3 转向 RSSHub 的背景与首版路线见 [官方公告](https://rss3.io/blog/the-next-stage-of-rss3.html)。RSSHub 保持独立服务及其 AGPL-3.0 许可，Melted 不嵌入其源码。
