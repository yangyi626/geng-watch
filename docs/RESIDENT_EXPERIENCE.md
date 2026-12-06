# 五街与街坊

这是 A–D 任务单经复核后的实现。原稿在 `docs/tasks/abcd-20261206/`，统一冲突口径在其中的 `EXECUTION.md`。工程使用 Godot 4.7 Standard，全程二维。九夜与七结局仍由 `DirectorRules` 结算。

每夜清晨读完结算、街坊文字与石头事件后，进入全镇灯火卷。点击街区或按`1–5`进入对应街巷，街景「全镇」或`L`返回；Enter或「歇息 · 备更」继续守夜。总览的人物标记可切换个人手札，记录只展示各自已知消息及其“亲闻／亲见／同街确认／听某人说”来源，未知消息留白，死亡居民只留旧页。街景驻留可看见同处一地的双人短话，不需要玩家提问。浏览与交谈不改变鼓楼已经发生的决定。陈伯只在第三、五、七、八夜清晨到场。人物、窗户补丁、信物均独立于街景，死者隐去，仍在的人继续出现。

20 位居民各有 AI 绘制的 16 格动作母图，白底切格后输出 RGBA 图集。处理只做背景抠除、整体缩放与脚底对齐；没有把一张人物图拉扯成转身。`data/residents/profiles.json` 是人物、25 条关系、真实街景脚位与劳作声的统一来源。窗户变体来自同机位原位编辑，再用 8 px 羽化区域遮罩裁出补丁，避免改变窗外建筑。20 张日记封面与 8 个信物有独立透明素材。

等待回答时，已知温和/平静的居民停工侧身，周围声景轻降，镜头慢推；防备者继续手上的活。首次没有神态记忆时只换姿态。回应、旁观者短话串行出现。减少动态设置关闭镜头推进；字号、静音与暂停同样作用于街景。秋娘与药铺关窗后，相应劳作声降低 6 dB，并经过 1.5 kHz 低通。

## 实时服务

默认游戏使用[十人试玩 API](PLAY_API.md)：自动连接固定域名，文本由 MiniMax 生成，神态和动作由 `intern-decision-4b` 判断，玩家无需填写密钥。以下配置适用于自行部署的原居民服务，可覆盖默认地址；原服务的模型与超时设置不代表试玩转发服务。

服务使用 Python 3 标准库，入口：

```sh
python3 -m server.residents.http_server --host 127.0.0.1 --port 8769 --storage /var/lib/geng-residents
```

配置变量见 `server/residents/config.env.example`。`OPENAI_NEXT_API_KEY` 只设在服务端。快通道默认 `jev-1.13.0`，慢通道默认 `MiniMax-M3.1-Flash`；服务无自动模型重试。对外部署时用 HTTPS 反向代理并设置 `GENG_RESIDENT_TOKEN`。

Godot 用户数据目录的 `watch-residents-endpoint.json`：

```json
{"base_url":"https://your-server.example/residents","token":"your-service-token"}
```

此处 token 是自有服务的访问令牌，不能填写模型供应商 Key。没有自有配置时，游戏使用默认试玩服务；显式关闭联网或服务失败时，使用经校对的 20 人离线语句及无日期旧日记，不伪称实时 Agent。联网后，服务独立持有各人的局部证据、对话、神态与后台记忆；每晚异步写日记，结局后可翻个人传记，石头三个传承场景有独立慢通道。

`/sync`、`/interact`、`/visit`、`/state`、`/biography`、`/stone` 形成完整调用路径。快通道超时 2.5 秒后返回校对过的离线内容；连续失败会进入本局降级。慢通道失败保留旧页，不伪造新的带日期日记。`/health` 只显示模型名、版本及是否已配置。

快通道必须返回结构化 JSON，验证文本长度、神态与受控动作白名单。身份、局号、事件号与版本由服务封装。旁观者单独推理，只使用自己的局部证据。聚焦秒数、举槌次数、月光目标不会传入模型。传闻每晨冻结输入、最多跨一条关系边，并记录传话者与得知日期。

信物具有唯一 ID，起点显示后，离街提交出发，到达目的街才放置；同一包药只出现一次。承运人死亡会停止转运并留下独立字条。日记只使用生前知识；缺少生前旧页时允许用保存的生前快照补一页，输入不包含死亡或“最后一篇”。死后不继续生成每日条目。

居民状态写入版本化 sidecar，并作为可选扩展跟随 V7 备份。老 V7 存档仍可读取。导入较早或同长度不同分支时重建正确历史；导入中的居民扩展可恢复门窗、信物、日记。服务重新建立局部证据并换 epoch，旧局和旧版本的异步结果无法覆盖当前状态。

## 素材与验证

`produce_resident_media.py` 按任务名保留单次请求与结果，存在记录时不重发。`adopt_resident_art.py`、`adopt_resident_scenes.py`、`adopt_resident_audio.py` 分别处理动作图、场景补丁与音频；私有源图、请求及供应商返回值在 `.local/`，不随仓库发布。新增素材逐文件登记 CC BY 4.0 与 SHA256，第三方资产原许可保留。

回归入口：

```sh
python3 -m unittest discover -s tests -p 'test_*.py'
python3 scripts/verify_release.py
# 使用隔离的 XDG_DATA_HOME，路径包含 geng-godot-test
Godot --headless --path . --script tests/godot/resident_experience.gd
Godot --headless --path . --script tests/godot/night_entry.gd
Godot --headless --path . --script tests/godot/v7_regressions.gd
```

`resident_http_client.gd` 需要本机 8879 的隔离 HTTP 测试服务；`resident_capture.gd` 在源工程录制街景、窗户、信物和对白，不是新生成的 AI 视频，也不导出游戏包。完整验证结果、实机审阅记录与已知外部限制见 `docs/ABCD_VALIDATION.md`。
