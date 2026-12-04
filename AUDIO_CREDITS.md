# 声音来源与许可

当前音效、语音及音乐均随游戏本地交付。生成素材条款与视频见 [MEDIA_CREDITS.md](MEDIA_CREDITS.md)。

| 声音 | 来源 | 许可与处理 |
| --- | --- | --- |
| sea_bed | [mnalis](https://commons.wikimedia.org/wiki/File:Small_sea_waves_at_rocky_beach.opus) | CC BY 3.0；mono, resampled 44.1 kHz, 70–8500 Hz band limit, trimmed, faded/loop crossfade, peak normalized |
| wind_bed | elevenlabs / eleven_text_to_sound_v3 | 生成输出条款；44.1 kHz Vorbis, channel conversion, 40 Hz highpass, loudness/peak normalization and short entrance fade |
| surf | [mnalis](https://commons.wikimedia.org/wiki/File:Small_sea_waves_at_rocky_beach.opus) | CC BY 3.0；mono, resampled 44.1 kHz, 70–8500 Hz band limit, trimmed, faded/loop crossfade, peak normalized |
| drum | elevenlabs / eleven_text_to_sound_v3 | 生成输出条款；44.1 kHz Vorbis, channel conversion, 40 Hz highpass, loudness/peak normalization and short entrance fade |
| oar | elevenlabs / eleven_text_to_sound_v3 | 生成输出条款；44.1 kHz Vorbis, channel conversion, 40 Hz highpass, loudness/peak normalization and short entrance fade |
| metal | elevenlabs / eleven_text_to_sound_v3 | 生成输出条款；44.1 kHz Vorbis, channel conversion, 40 Hz highpass, loudness/peak normalization and short entrance fade |
| steps | [Gravity Sound](https://commons.wikimedia.org/wiki/File:Footstep_on_Gravel_(Gravity_Sound).mp3) | CC BY 4.0；mono, resampled 44.1 kHz, 70–8500 Hz band limit, trimmed, faded/loop crossfade, peak normalized |
| whisper | minimax-tts / speech-2.6-hd | 生成输出条款；44.1 kHz Vorbis, channel conversion, 40 Hz highpass, loudness/peak normalization and short entrance fade |
| voice | minimax-tts / speech-2.8-hd | 生成输出条款；44.1 kHz Vorbis, channel conversion, 40 Hz highpass, loudness/peak normalization and short entrance fade |
| dog | [Amada44](https://commons.wikimedia.org/wiki/File:Barking_of_a_dog.ogg) | CC BY-SA 3.0；mono, resampled 44.1 kHz, 70–8500 Hz band limit, trimmed, faded/loop crossfade, peak normalized |
| bird | elevenlabs / eleven_text_to_sound_v3 | 生成输出条款；44.1 kHz Vorbis, channel conversion, 40 Hz highpass, loudness/peak normalization and short entrance fade |
| bell | 原创物理/模态合成 | MIT |
| dawn_music | suno / suno-v6 | 生成输出条款；excerpt, 44.1 kHz stereo Vorbis, -22 LUFS/-3 dBTP normalization, entrance and ending fades |
| oar_group | elevenlabs / eleven_text_to_sound_v3 | 生成输出条款；44.1 kHz Vorbis, channel conversion, 40 Hz highpass, loudness/peak normalization and short entrance fade |
| wind | elevenlabs / eleven_text_to_sound_v3 | 生成输出条款；44.1 kHz Vorbis, channel conversion, 40 Hz highpass, loudness/peak normalization and short entrance fade |
| first_watch_voice | minimax-tts / speech-2.8-hd | 生成输出条款；44.1 kHz Vorbis, channel conversion, 40 Hz highpass, loudness/peak normalization and short entrance fade |
| dawn_quiet_voice | minimax-tts / speech-2.8-hd | 生成输出条款；44.1 kHz Vorbis, channel conversion, 40 Hz highpass, loudness/peak normalization and short entrance fade |
| dawn_false_alarm_voice | minimax-tts / speech-2.8-hd | 生成输出条款；44.1 kHz Vorbis, channel conversion, 40 Hz highpass, loudness/peak normalization and short entrance fade |
| dawn_defended_voice | minimax-tts / speech-2.8-hd | 生成输出条款；44.1 kHz Vorbis, channel conversion, 40 Hz highpass, loudness/peak normalization and short entrance fade |
| dawn_breach_voice | minimax-tts / speech-2.8-hd | 生成输出条款；44.1 kHz Vorbis, channel conversion, 40 Hz highpass, loudness/peak normalization and short entrance fade |
| ending_music | suno / suno-v6 | 生成输出条款；excerpt, 44.1 kHz stereo Vorbis, -22 LUFS/-3 dBTP normalization, entrance and ending fades |

声源参数、哈希及来源完整见 `data/audio_manifest.json`。犬吠改编仍按 CC BY-SA 3.0 发布；其他实录各依其许可。许可文本和适配 OGG 随运行包独立附带。

另提供可复现的实录 Foley 方案 `scripts/prepare_key_effects.py` 与 `data/key_effect_sources.json`，作为可选替代；当前六项主要音效实际采用已完成的 ElevenLabs 任务。

## 2.5 新开篇声音

新的执行文档要求开篇重做，本轮另行生成并使用13段陈伯对白、11项环境声与音效、1条古琴竹笛清晨配乐。声音文件独立保存在 `assets/audio/opening/`，不借用旧开场配音或旧环境床；后续旧章节兼容素材继续保留。陈伯使用 MiniMax speech-2.8-hd 的年长男声系统音色，统一低音高与平静慢读；未克隆真实人物。效果由 ElevenLabs eleven_text_to_sound_v3 生成。短鼓、轻叮与短风声保留瞬态；环境、语音和音乐分别调整响度。运行只播放本地素材。完整文件哈希、来源哈希与作业引用见 `data/opening_media.json`。

## 2.6 二维脚本声音修订

全新陈伯回头对白与犬吠解释使用同一MiniMax年长系统音色，精确文本与停顿随制作计划保留。三声后停顿再两声的犬吠，由本项目已有生成录音的两个独立犬吠片段编排；心跳由原创音频代码合成，20秒从65加速到110BPM。原始请求的两项连接失败未被重复提交。重听始终重放本方向最近线索并先结束其上一播放，避免重复点击叠音；人声讲解只发生一次。

## v3开篇（2026-12-04）

运行清单为`data/opening_v3_media.json`（36项），替代开篇旧清单。17项新场景／线索／鼓音／界面音由ElevenLabs生成；6项精确台词由MiniMax生成（其中5项替换过长旧版，另增「记住它。」）。其他匹配陈伯语音、钟、晨乐、脚步沿用原来源与授权。生成音频不是CC0录音。

任务单所列CC0海浪／轻风原先不存在于该路径；旧`sea_bed`是CC BY3.0，未冒充CC0。v3实际采用：

- **Ocean-waves-binaural.WAV**，L.Finck，Freesound636552：[原页](https://freesound.org/people/L.Finck/sounds/636552/)，[CC0-1.0](https://creativecommons.org/publicdomain/zero/1.0/)。采用公开HQ预听MP3，取前24秒并作2秒首尾交叉淡化，生成22秒立体声循环`assets/audio/environment/ocean_waves_bed.ogg`。
- **Looping Gentle Wind Ambience on an Open Desert Plain.wav**，dhallcomposer，Freesound697217：[原页](https://freesound.org/people/dhallcomposer/sounds/697217/)，[CC0-1.0](https://creativecommons.org/publicdomain/zero/1.0/)。同样采用公开HQ预听MP3，处理为22秒轻风循环`assets/audio/environment/wind_soft.ogg`。

来源页当次已核实CC0链接。哈希、来源作者、裁切／归一化和时长随运行清单保存；短瞬态由生成源的最大能量窗口截取，避免剪掉主声。生成素材仍受各供应商条款约束。旧版历史素材的署名条目继续适用。

## v5序幕（2026-12-05）

`data/opening_v5_media.json`为新序幕运行清单。`guqin_open`、`guqin_tension`分别来自本轮独立Suno生成，裁为3秒单音／6秒双音片段；远中近全鼓分别来自4个ElevenLabs任务，3秒含余韵。原始候选哈希、任务ID、采用编号、裁切／归一化记录随清单提供。没有重复生成已有陈伯语音、鼓图和匹配场景音；没有新增视频生成。供应商生成音频不标作CC0，遵循各自输出条款。

## 导演全剧本 v7（2026-12-05）

沿用已核对的2D插画版音频；新增30项ElevenLabs声效、9项MiniMax精确对白与3首Suno配乐。对应源任务、提示词和台词在`data/media/audio_production.json`、`data/media/production.json`；采用的输出、加工、时长与内容哈希在`data/director_v7_media.json`。语音、环境、线索和配乐分总线混合，按时间轴定位。原始生成响应与私人凭据不随发行包发布。视频均为实际Godot游戏录制，不是生成的视频。
