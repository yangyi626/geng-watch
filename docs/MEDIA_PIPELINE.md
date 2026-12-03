# 媒体制作与复用

当前所有素材均已下载、解码并采用。运行游戏仅加载本地文件，不调用模型服务。源包不含密钥、签名下载地址、授权收据或私有任务记录。

## 生成工具

`python3 scripts/produce_media.py` 制作 MiniMax-H3 视频和 Suno 音乐；`python3 scripts/produce_audio.py` 制作 MiniMax 中文语音及 ElevenLabs 音效。环境变量或被 Git 忽略的 `.env` 提供 `MINIMAX_API_KEY` / `OPENAI_NEXT_API_KEY`。`check` 只报告配置是否存在。

MiniMax 视频按官方 `POST /v2/video_generation` 创建，`GET /v2/query/video_generation/{id}` 查询，完成后下载 `task.content.url`。H3 文生视频必须使用 `ratio`；视频与图片的字段不同。每次视频生成都必须有用户明确授权。当前两段续授权视频均已完成，授权额度已消耗，不可新增或自动重试。

MiniMax 语音使用 `POST /v1/t2a_v2`，非流式 hex 音频输出。低语采用支持 whisper 的 speech-2.6-hd；其他中文人声采用 speech-2.8-hd。

ElevenLabs 使用用户提供并已实测的异步网关：

```json
{
  "model": "eleven_text_to_sound_v3/sound-generation",
  "input": {
    "model_id": "eleven_text_to_sound_v3",
    "text": "Natural close Foley of a wooden oar entering water",
    "duration_seconds": 6,
    "prompt_influence": 0.65,
    "loop": false
  }
}
```

将该对象 POST 至 `https://api.openai-next.com/elevenlabs/v1/tasks`；ID 在 `data.task_id`。GET `/elevenlabs/v1/tasks/{id}` 至 `data.status=completed`，然后下载结果音频。制作计划在 `data/media/audio_production.json`。

```sh
python3 scripts/produce_audio.py submit JOB_NAME
python3 scripts/produce_audio.py fetch JOB_NAME --wait
```

`submit` 在 POST 前独占保留身份；同名任务，包括未知或失败任务，不会重复提交。`fetch` 只查询既有 ID。错误请求和未确定结果保持记录；完成但下载失败时重用该任务。此前错误原生/Chat 路径与被拒绝的包装格式保留，最终实际入口为上述 Tasks + input 对象。

Suno 使用原有成功的独立 `/suno-music/submit/music` 与 `/fetch/{id}` 方式。本轮复用既有 Instrumental 任务的两份候选，采用候选 1，无额外音乐生成。

## 采用与导出

```sh
python3 scripts/adopt_media.py --effects-source elevenlabs --music-candidate 1
GENG_GODOT=/path/to/godot scripts/export_godot.sh
python3 scripts/package_godot.py
```

采用脚本不发出网络请求；只处理成功且 SHA256 匹配的本地来源，逐文件检查完整解码。声音统一为 44.1 kHz Vorbis，旁白、环境与器乐分轨；两段无声影片裁为十二秒并转为 1280×720/24fps Theora。所有采用结果、来源与修改见数据清单。

影片自然结束后释放播放器并返回原生场景；恢复既有晨间进度时使用原生镜头恢复准确文本位置，旁白和音乐按进度恢复。夜间没有背景音乐，人声线索结束后不会循环重说。

另保留授权实录 Foley 制作方案 `scripts/prepare_key_effects.py` / `data/key_effect_sources.json`；使用其缓存原文件准备后，可用 `--effects-source field` 采用。当前发行使用已成功的六项 ElevenLabs 音效。
