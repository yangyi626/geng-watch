# 声音与音乐许可

团队原创及获准再授权的声音、对白和音乐采用 **CC BY 4.0**。署名：**望秦社 / Geng contributors —《更 · The Night Watch》**。

下列第三方录音保留原许可：

| 文件 | 作者与原作品 | 原许可 | 修改 |
| --- | --- | --- | --- |
| `assets/audio/sea_bed.ogg`、`assets/audio/surf.ogg` | mnalis，[Small sea waves at rocky beach](https://commons.wikimedia.org/wiki/File:Small_sea_waves_at_rocky_beach.opus) | CC BY 3.0 | 声道与采样率转换、频段处理、裁切、淡化和归一化 |
| `assets/audio/steps.ogg` | Gravity Sound，[Footstep on Gravel](https://commons.wikimedia.org/wiki/File:Footstep_on_Gravel_(Gravity_Sound).mp3) | CC BY 4.0 | 声道与采样率转换、频段处理、裁切、淡化和归一化 |
| `assets/audio/dog.ogg` | Amada44，[Barking of a dog](https://commons.wikimedia.org/wiki/File:Barking_of_a_dog.ogg) | CC BY-SA 3.0 | 声道与采样率转换、频段处理、裁切、淡化和归一化；改编录音继续按相同许可共享 |
| `assets/audio/environment/ocean_waves_bed.ogg` | L.Finck，[Gentle Ocean Waves, 2023-05-04](https://freesound.org/people/L.Finck/sounds/685973/) | CC0-1.0 | 采样率转换、裁切、循环交叉淡化和归一化 |
| `assets/audio/environment/wind_soft.ogg` | dhallcomposer，[Looping Gentle Wind Ambience on an Open Desert Plain](https://freesound.org/people/dhallcomposer/sounds/697217/) | CC0-1.0 | 采样率转换、裁切、循环交叉淡化和归一化 |

准确文件范围和校验值见 [data/asset_licenses.json](data/asset_licenses.json)。对应许可全文保存在 `LICENSES/CC-BY-3.0.txt`、`LICENSES/CC-BY-4.0.txt`、`LICENSES/CC-BY-SA-3.0.txt` 和 `LICENSES/CC0-1.0.txt`。

## Gemini49 音频补全

六项灰色环境线索与交谈衣料声由ElevenLabs `eleven_text_to_sound_v3`按用户Spec C/D生成，最终为44.1kHz OGG。六句指定对白由MiniMax `speech-01-hd`生成：现有陈伯声线、语速0.85、32kHz、低音调、沉静或悲伤语气，句尾追加0.8秒纯净静音。完整解码后校验峰值并保留至少3dB样本余量。文件、台词、时长、来源引用、SHA256见 `data/media/gemini49_assets.json`；提示词与原始参数见 `data/media/gemini49_production.json`。署名：望秦社 / Geng contributors；成品按CC BY 4.0提供。
