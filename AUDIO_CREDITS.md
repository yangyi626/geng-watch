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
