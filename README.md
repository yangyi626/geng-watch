# 更 · The Night Watch

望秦社的九夜守望游戏。你在明初海防卫所听海，用一面鼓决定是否叫醒街坊；清晨留下的，是他们的名字与日常。

当前为原生 Godot 4.5.1 版 2.5。陈伯在鼓楼灯下交更，陪你守完第一夜，天亮后与石头的相遇决定了往后的传承。开场和此后八夜共用明初海防插画，沿用 2.5 的交接对白、试敲教学、接更与拒绝结局。旧存档仍按原规则读取。

## 开始

Windows / Linux 运行包解压后启动 `Geng-Watch.exe` / `Geng-Watch.x86_64`。Web 包通过附带的 `start-web.bat` / `start-web.sh` 启动本地服务器，再打开提示地址。源码用 Godot 4.5.1 或更新版本打开 `project.godot`，按 F6/F5 运行。

开场跟随陈伯听海、辨橹。点击画中红鼓的鼓面或按 Enter 试敲，随后选择是否接更。Space 可跳过交接对白，试敲和第一夜听声仍需亲自完成。第一夜点击「海面」或按 W / 2 聚焦，Esc 暂停。

进夜后点选方向，或用 1/A 西埠、2/W 海面、3/D 东礁、4/S 城里；0 恢复环听，Space 敲鼓，F 加速候声间隙，Esc 暂停，J 更簿，L 街坊，M 静音。前三夜逐步开放方向，第四夜首次同时分听。

每夜只有一次敲鼓决断。长夜黑屏，清晨自动演出；石头的三次传承回应保留实际选择。九夜共有五种结局。

## 声音与画面

黑底题名和琥珀光晕引出灯下鼓楼。交接镜头取自 2.3 的月夜城垛和暮色西埠，第一夜可看见陈伯在城垛旁陪守。五秒晨景用同套清晨村港插画配原有古琴竹笛。详见[逐段实现](docs/OPENING_V1_IMPLEMENTATION.md)。

- 第一夜之后的章节继续保留原九夜系统、场景插画与已有声音，等待后续逐夜执行文档；旧存档保留旧版本行为。
- 新开篇的接更／拒绝、教学与第一夜晨间分别呈现；五种九夜结局之外增加独立的拒绝接更结尾「那人不是我」。
- MiniMax 提供陈伯对白，ElevenLabs 提供环境声和音效，Suno 提供古琴竹笛清晨曲。运行时仅播放本地文件。
- 提供字幕、纯粹听觉、较大文字、音量分项、轻量画面和减少动态设置。新制作来源与文件哈希见 `data/opening_media.json`。

## 设计与验证

[当前游戏设计](docs/GAME_DESIGN.md)、[九夜曲线](docs/NIGHT_CURVE.md)、[Godot 迁移与验证](docs/GODOT_MIGRATION.md)、[媒体制作与复用](docs/MEDIA_PIPELINE.md)、[独立复核记录](docs/REVIEW_REPORT.md)。原始设计保存在 [ORIGINAL_DESIGN.md](docs/ORIGINAL_DESIGN.md)，Three.js 参考代码仍在 `src/`，原版离线入口为 `Play.html`。

导出：`GENG_GODOT=/path/to/godot scripts/export_godot.sh`；打包：`python3 scripts/package_godot.py`。制作工具及模型调用在独立脚本中，运行游戏不需要 API 密钥。

原创程序以 MIT 发布；实录、字体与生成素材分别保留其来源和适用条款。见 [音效来源](AUDIO_CREDITS.md)、[生成素材](MEDIA_CREDITS.md)、[AI 使用说明](docs/AI_USAGE.md) 和 `LICENSES/`。

汤和信俗为真实文化背景；人物、九夜经历及鼓声传承均为艺术创作，非史实重演。
