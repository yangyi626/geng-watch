# 更 · The Night Watch

望秦社的九夜守望游戏。你在明初海防卫所听海，用一面鼓决定是否叫醒街坊；清晨留下的，是他们的名字与日常。

当前为原生 Godot 4.5.1 版 2.6，按最新二维分镜重做启动至第二夜：全项目使用2D节点，灯光是径向ColorRect，推进是画布缩放，陈伯是Sprite2D路径剪影，粒子用GPUParticles2D，鼓面波纹用canvas_item。保留接更／拒绝、强制试敲、陈伯陪守、清晨账本、石头选择、第二夜入口；补齐无限重听、最后20秒心跳与拒绝后再接更对白。

## 开始

Windows / Linux 运行包解压后启动 `Geng-Watch.exe` / `Geng-Watch.x86_64`。Web 包通过附带的 `start-web.bat` / `start-web.sh` 启动本地服务器，再打开提示地址。源码用 Godot 4.5.1 或更新版本打开 `project.godot`，按 F6/F5 运行。

开场的声音自然发生在场景里，陈伯的对白跟着声音展开。点击海面、循声望向西埠，或按 W/2、A/1 转向；点击更鼓或按 Space 轻试鼓沿。Enter 可直接上更，Esc 暂停。菜单的「上更之前」和暂停时的「回想陈伯的叮嘱」可重访这段故事，返回后保留原有守夜进度。

进夜后点选方向，或用 1/A 西埠、2/W 海面、3/D 东礁、4/S 城里；0 恢复环听，Space 敲鼓，F 加速候声间隙，Esc 暂停，J 更簿，L 街坊，M 静音。前三夜逐步开放方向，第四夜首次同时分听。

每夜只有一次敲鼓决断。长夜黑屏，清晨自动演出；石头的三次传承回应保留实际选择。九夜共有五种结局。

## 声音与画面

开篇2.6以最新二维分镜为准：黑底宋体、琥珀光晕，灯下塔楼由程序几何与灯光绘制，陈伯第一夜陪守。开篇13段配音、11项音效环境声、清晨音乐和5秒影片全部重新制作，详见[二维分镜](docs/OPENING_2D_STORYBOARD.md)与[二维验证](docs/OPENING_2D_VERIFICATION.md)。

- 第一夜之后的章节继续保留原九夜系统、场景插画与已有声音，等待后续逐夜执行文档；旧存档保留旧版本行为。
- 新开篇的接更／拒绝、教学与第一夜晨间分别呈现；五种九夜结局之外增加独立的拒绝接更结尾「那人不是我」。
- MiniMax提供全新陈伯对白与5秒晨光，ElevenLabs提供新环境声和音效，Suno提供古琴竹笛清晨曲。运行时仅播放本地文件。
- 提供字幕、纯粹听觉、较大文字、音量分项、轻量画面和减少动态设置。新制作来源与文件哈希见 `data/opening_media.json`。

## 设计与验证

[当前游戏设计](docs/GAME_DESIGN.md)、[九夜曲线](docs/NIGHT_CURVE.md)、[Godot 迁移与验证](docs/GODOT_MIGRATION.md)、[媒体制作与复用](docs/MEDIA_PIPELINE.md)、[独立复核记录](docs/REVIEW_REPORT.md)。原始设计保存在 [ORIGINAL_DESIGN.md](docs/ORIGINAL_DESIGN.md)，Three.js 参考代码仍在 `src/`，原版离线入口为 `Play.html`。

导出：`GENG_GODOT=/path/to/godot scripts/export_godot.sh`；打包：`python3 scripts/package_godot.py`。制作工具及模型调用在独立脚本中，运行游戏不需要 API 密钥。

原创程序以 MIT 发布；实录、字体与生成素材分别保留其来源和适用条款。见 [音效来源](AUDIO_CREDITS.md)、[生成素材](MEDIA_CREDITS.md)、[AI 使用说明](docs/AI_USAGE.md) 和 `LICENSES/`。

汤和信俗为真实文化背景；人物、九夜经历及鼓声传承均为艺术创作，非史实重演。
