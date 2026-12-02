# 《更》Godot 版：声音与素材来源

实录文件经裁切、单声道重采样（44.1 kHz）、70–8500 Hz 滤波、淡入淡出和音量调整后用于游戏。海浪底声另作循环接缝处理，脚步由单步实录排列成六步。没有采用 MiniMax、Suno 或其他媒体生成服务的成品。

| 游戏文件 | 原作与作者 | 原作页面 | 许可 |
| --- | --- | --- | --- |
| `assets/audio/sea_bed.ogg`、`surf.ogg` | Small sea waves at rocky beach — mnalis | [Wikimedia Commons](https://commons.wikimedia.org/wiki/File:Small_sea_waves_at_rocky_beach.opus) | [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) |
| `assets/audio/dog.ogg` | Barking of a dog — Amada44 | [Wikimedia Commons](https://commons.wikimedia.org/wiki/File:Barking_of_a_dog.ogg) | [CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/) |
| `assets/audio/steps.ogg` | Footstep on Gravel — Gravity Sound | [Wikimedia Commons](https://commons.wikimedia.org/wiki/File:Footstep_on_Gravel_(Gravity_Sound).mp3) | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |

上述文件均为改编；`dog.ogg` 的改编版本继续依 CC BY-SA 3.0 发布。这项许可适用于该音频文件，不改变其他代码或素材的独立许可。发布、复制或继续改编时，请保留本署名与适用的许可条款。作者没有为本游戏背书。

其余 OGG（风底声、木橹、铁器、低语、人声、鸟叫、钟、更鼓与晨间短乐）由 `scripts/generate_native_assets.py` 以波形、噪声与衰减包络合成，按仓库 MIT 许可证发布。低语与人声为无语义声音，不是真人配音；剧情语义以字幕为准。音频方向由 Godot 三维声源、立体声声像与总线滤波实现，未使用经过验证的 HRTF 系统。

`data/field_sources.json` 保存原始来源与原文件 SHA-256；`data/audio_manifest.json` 保存处理方式与改编文件哈希。运行 `scripts/prepare_field_recordings.py` 可在本地缓存原件并重建改编，需 Python 3、NumPy、ffmpeg 和 curl。不同 ffmpeg 版本的压缩结果可能不同。

其他素材：

- Noto Serif SC 字体：Noto 项目，SIL Open Font License 1.1；完整声明见 `assets/fonts/OFL.txt` 与 `LICENSES/NOTO-OFL.txt`。
- Godot Engine 4.5.1：Godot contributors，MIT；引擎及其第三方组件声明见 `LICENSES/GODOT.txt`、`LICENSES/GODOT-COPYRIGHT.txt`。
- 海岸、城楼、居民、材质、图标与着色器是仓库内程序生成/代码绘制内容，采用仓库 MIT 许可证。
- 保留的 Three.js 参考版：Three.js authors，MIT；见 `vendor/THREE-LICENSE.txt`。

CC 许可全文随包保存在 `LICENSES/`。发行包同时保留可独立提取的四个改编实录文件与来源记录，便于履行署名及共享要求。
