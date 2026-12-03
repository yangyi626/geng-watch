# 声音、晨间演出与可选视频

当前版本完整离线运行。按用户指示查阅 QIN.EXE 的 memory 和代码后，已恢复 MiniMax / Suno 的成功调用格式，并移植为本项目的独立制作工具。当前终端没有 `MINIMAX_API_KEY` 或 `OPENAI_NEXT_API_KEY`；此前通过隐藏终端输入的凭据未存盘，无法从代码恢复。本项目尚未提交生成任务，也没有附带这两个服务的音视频成品。

## 已落地的体验

- 开始前可反复试听重要声音并阅读判断提示。试听与实际夜晚使用同一批音频文件，不泄漏隐藏威胁。
- 海浪、犬吠和砂砾脚步使用附署名的实录。更鼓等声音由代码合成；未来可逐项替换，保留素材许可与哈希。
- 声音线索沿四个方向布置。凝神方向保持清晰，其他方向减小音量并低通滤波；线索出现时环境声退后。网页与桌面均使用流式混音，避免网页采样播放绕过总线滤波。
- 自动晨间演出分为约 0–6 秒结果、6–14 秒村落、14–27 秒人物文字。村落灯火与居民可见度按本次状态变化；普通清晨自动继续。三处传承选择在镜头结束后等待玩家。

## 可选视频资源接口

控制器按 `assets/video/<outcome>.ogv` 查找可选 Ogg Theora 视频；找不到即使用原生镜头。四个结果文件名是 `quiet.ogv`、`false-alarm.ogv`、`defended.ogv`、`breach.ogv`。结果字幕与人物文本仍由游戏叠加，不应烘焙入视频，避免和实际伤亡、姓名、信任值不一致。

视频应覆盖 27 秒晨间时长，建议 1280×720、24 或 30 fps、不含对白与字幕。避免将敌情、伤亡人数或具体居民生死固定在通用片段中。黑夜阶段继续保持黑屏，不插入战斗画面。恢复存档或主动跳过时使用原生镜头，避免 Theora 随机跳转造成卡顿。

先将审核过的素材剪辑为完整 27 秒成片，再转换编码；以下命令不会把短片延长为 27 秒：

```bash
ffmpeg -i edited-27s.mp4 -vf "scale=1280:720:force_original_aspect_ratio=decrease,pad=1280:720:(ow-iw)/2:(oh-ih)/2,fps=24" -an -c:v libtheora -q:v 7 assets/video/quiet.ogv
```

当前任务清单里的视频是 **12 秒源镜头**，需要审片和补充剪辑，不能直接作为完整晨间成片覆盖上述资源。没有服务视频的游戏内兼容性验收结果；现有发布包使用已验证的原生演出。

## 离线制作工具

`scripts/produce_media.py` 只在开发终端运行，Godot 游戏和网页不调用服务。需要 Python 3.11+、curl、ffprobe 和 ffmpeg；不依赖另一份工程。它参考 QIN.EXE 的 Suno 客户端，以及迁到 `tanghe-watch/variants/yongchang-cinematic` 后实际成功的 MiniMax 新版客户端。旧版视频查询地址未沿用。

| 服务 | 调用格式 | 运行时变量 |
| --- | --- | --- |
| MiniMax | `https://api.minimax.cn`；POST `/v2/video_generation`，GET `/v2/query/video_generation/<task_id>`；MiniMax-H3、12 秒、768P、16:9、无声 | `MINIMAX_API_KEY` |
| Suno | `https://api.openai-next.com/suno-music`；POST `/submit/music`，GET `/fetch/<task_id>`；suno-v6、input_type 10、chirp-v6 | `OPENAI_NEXT_API_KEY` |

凭据通过私有终端环境注入，或在交互终端的隐藏提示中输入；脚本不自动读取 `.env`，也不保存密钥。`check` 仅显示是否可用。不要把密钥填进任务清单、Godot 资源、聊天或 Git。

```bash
# 以下三条只检查本地配置或展示请求，不访问服务。
python3 scripts/produce_media.py check
python3 scripts/produce_media.py plan
python3 scripts/produce_media.py submit dawn-quiet-v1 --dry-run

# 以下命令会分别提交一个收费任务、查询同一个任务并下载素材。
python3 scripts/produce_media.py submit dawn-quiet-v1
python3 scripts/produce_media.py fetch dawn-quiet-v1 --wait
```

任务定义在 `data/media/production.json`：`dawn-theme-v1` 是仅用于晨间与结局的器乐；另外四项 `dawn-quiet-v1`、`dawn-false-alarm-v1`、`dawn-defended-v1`、`dawn-breach-v1` 对应四类清晨。音乐提示排除了脚步、犬吠、海浪和警鼓等玩法线索；清晨镜头不固定具名居民、生死或人数。新提示是否有效仍需生成后试听、审片，不能由提示本身证明。

每项任务在 POST 前独占建立 `.local/media/jobs/<name>.json` 并保存稳定标识；同名提交会被拒绝。超时或缺少任务 ID 时保留 `unknown`，需要核对服务端原请求，不能删除记录或改名重发。查询只执行 GET，每 10 秒一次；成功后下载全部音乐候选或视频。部分下载失败时再次 `fetch` 会复用已校验文件，全部完成后可在无凭据时验证本地结果。没有自动重试 POST 或批量提交入口，也不继承其他项目的额度、审批或任务记录。

源文件、提示、任务 ID、时长和 SHA256 留在 Git 忽略的 `.local/media/sources/<name>/`，不保存签名媒体 URL。下载会检查媒体流、正时长和完整解码，但不代表画面、听感或账单已经验收。在登记了本项目 memory 的工作区，还会追加到 `geng-watch` 自己的任务 ledger；ledger 记录服务端状态，私有 job 文件另记下载进度，因此 CDN 失败不会抹掉生成已成功的事实。独立检出的仓库无需 memory 工具即可运行。

音乐候选需试听、选段、调整响度与淡入淡出，审核后才替换 `assets/audio/dawn_music.ogg`；视频成片经 Godot 桌面与网页实测后才放入 `assets/video/`。制作工具不会自动替换这些游戏资源。

离线回归：`python3 -m unittest discover -s tests -p 'test_media_production.py' -v`。覆盖未知提交后的防重发、项目隔离、查询路径、全部候选及断点下载、凭据不入命令参数；用本地测试媒体验证解析和完整解码，无收费请求。

## 后续视听打磨

优先替换木橹、水边低语、更鼓等仍为合成的核心线索；素材必须能够在试听和实际夜晚中稳定辨认。音乐用于晨间与结局，聆听阶段保持无背景音乐。真实听感、不同耳机的平衡、人物动画及真人难度仍需玩家试听和游玩反馈；自动化测试不能代替这些判断。
