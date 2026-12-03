# 生成素材与处理记录

本版在用户授权的 API 中生成素材并下载到本地；生成记录、原始响应与密钥留在忽略目录，发布的来源清单保留模型、任务标识、来源哈希和处理方式。

- MiniMax-H3：平安、失守两段晨间影片。每段请求为 12 秒、768P、16:9、无声；游戏素材统一裁至 12 秒并转为 1280×720/24fps Ogg Theora。四种晨间结算采用两段通用镜头，具体名单和事件以状态文本呈现。
- MiniMax speech-2.8-hd：呼喊、第一夜教学、平安/空敲/守住/失守旁白；speech-2.6-hd：低语。使用系统音色，未复刻真实人物。中文语句、停顿与语速见 `data/media/audio_production.json`。
- ElevenLabs eleven_text_to_sound_v3：单橹、同拍多橹、铁器轻碰、单次更鼓、海鸟与风声。经真实任务 API 完成、下载、整段解码，再统一转为本地 Vorbis。
- Suno suno-v6 / chirp-v6：器乐《Ming Coastal Dawn》。已确认服务结果为 Instrumental；采用候选 1，晨间取 8–35 秒，结局取前 90 秒，归一化并淡入淡出。夜晚辨声阶段不播放这条音乐。

生成素材依据各提供方与用户账户的输出使用条款使用，未统一声明为 CC0。原创代码的 MIT、实录和字体的许可范围分别列明。模型结果不代表史实影像。

每项实际文件、模型、来源 SHA256、处理说明和当前 SHA256 均在 `data/media_manifest.json` 与 `data/audio_manifest.json`。
