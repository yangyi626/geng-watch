# 十人试玩 API

默认游戏直接连接 `https://2026gamejamapi.ycoroy.com/residents`。玩家无需填写密钥；客户端自动登记匿名席位并在本机保存会话，再同步居民存档。重新连接沿用同一席位、当日额度和存档归属。模型供应商密钥只存在服务器。

- 文本：`MiniMax-M3.1-Flash`，负责对白、日记和记忆。
- 决策：`intern-decision-4b`，通过 SystemOne 判断神态和受控动作，不生成对白。
- Cloudflare 固定域名通过现有 Tunnel 连接 `http://127.0.0.1:8787`，源站服务只监听本机。

## 额度

| 项目 | 每位玩家 | 全站 |
| --- | --- | --- |
| 同时在线 | 1 个自动登记席位 | 10 席 |
| 文本请求/分钟 | 12 | 120 |
| 决策请求/分钟 | 18 | 180 |
| 文本请求/北京时间自然日 | 1,000 | 10,000 |
| 决策请求/北京时间自然日 | 2,000 | 20,000 |
| 文本输入 token/日 | 600,000 | 6,000,000 |
| 文本输出 token/日 | 250,000 | 2,500,000 |
| 决策输入 token/日 | 1,000,000 | 10,000,000 |
| 每种模型的前台并发 | 2 | 10 |
| 每种模型的后台并发 | 1 | 4 |
| 每种模型的后台请求/分钟 | 4 | 使用该模型分钟额度的前半部分 |

请求数和 token 限额同时生效，先触及的额度优先。连续 30 分钟无请求释放席位；再次连接保留用量。另有全站每日最多 60 次新登记、每会话每日最多 3 个新游戏的限制。同一网络支持 10 个独立会话，各自的居民存档互相隔离。

后台日记、记忆和旁观者使用独立并发位，达到分钟或并发限制时最多等待 120 秒。日记在每个玩家自己的单工作线程中排队，给前台对白保留请求额度。供应商调用一旦发出就不自动重试；失败或超时保留预算预留，避免重复计费。已完成的互动事件可凭原事件号读取已有回执。

后台日记、交谈备忘和小传按所属局、目标晨及人物生死校验写回。普通走街或其他交谈不会让已生成的文字失效；回档、跨晨、死亡和重复页仍受保护。前台互动继续严格检查状态版本。

额度保存在 `/var/lib/geng-play-api/quotas.sqlite3`，重启服务不清零。匿名席位是试玩资源管理机制；全站用量上限也适用于更换会话的请求。

## 接口

`POST /session` 登记或恢复席位，返回 `session_id`，后续请求发送 `X-Geng-Play-Session`。浏览器同源请求也可使用服务设置的 cookie。`POST /session/end` 主动释放席位，用量与存档不删除。`GET /health` 查询模型配置和公开限额；`GET /v1/models` 列出允许的两个模型。

`POST /v1/chat/completions` 转发非流式纯文本请求；`POST /v1/systemone` 转发 SystemOne 的 noul、choice 和 score 题。只允许指定模型、字段与上下文大小，不接受任意上游 URL、图像或流式调用。

游戏继续使用 `/residents/sync`、`interact`、`visit`、`state`、`biography` 和 `stone`。决策失败时动作采用保守值；文本失败时明确降级为已校对的离线台词。新日记生成失败时保留旧页。

登记、同步、换街和轮询的默认超时为 15 秒，对话为 20 秒，包含客户端与 Cloudflare 的连接时间；服务端上游决策与对白分别最多等待 2 秒和 8 秒。公网连接失败仍会降级，不会自动重发可能已扣费的互动。

## 服务器运行

入口为 `python3 -m server.play_api.http_server --host 127.0.0.1 --port 8787`，仅依赖 Python 标准库和 curl。服务源码安装在 `/opt/geng-play-api`，包含 `server/play_api`、`server/residents` 与 `data/residents`。目录需可供服务用户读取。

环境变量模板为 `server/play_api/config.env.example`。真实值存入 `/etc/geng-play-api/providers.env`，由 systemd 读取，不提交 Git，也不复制到游戏。创建独立系统用户 `geng-play-api`，将 `/var/lib/geng-play-api` 的所有权交给它，再安装同目录的 `geng-play-api.service`。现有 Tunnel 的公共应用须指向上述本机地址。

```sh
systemctl enable --now geng-play-api
curl https://2026gamejamapi.ycoroy.com/health
```

游戏默认配置在 `data/residents/play_api.json`。自有服务仍可通过 `user://watch-residents-endpoint.json` 覆盖；`GENG_RESIDENT_OFFLINE=1` 供离线开发与回归使用。试玩地址和会话都不是供应商密钥。

## 验证

`python3 -m unittest discover -s tests -p 'test_*.py'` 覆盖十人同网并发、席位限制、跨玩家存档归属、重启后的用量保留、独立模型限额、后台与前台并发隔离、供应商失败不重试。

`tests/play_api_fixture.py` 配合 `tests/godot/play_api_client.gd` 检查实际 Godot 客户端的自动登记、会话复用和请求链路，使用本地替身供应商。实际供应商调用与公网验收记录另存交接证据，不把替身结果算作真实模型成功。
