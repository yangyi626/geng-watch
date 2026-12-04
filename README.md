# 更 · The Night Watch

望秦社的九夜守望游戏。你在明初海防卫所听海，用一面鼓决定是否叫醒街坊；清晨留下的，是他们的名字与日常。

当前为原生 Godot 4.5.1 版 2.4。新游戏先经过纯黑字幕与海声的时代序幕，第 55 秒出现琥珀光晕，轻触后由左下暖光过渡到陈伯灯下近景。之后留灯、听海、望向西埠、轻试鼓沿，陈伯下石阶后接上第一夜。九夜继续经历归船陷阱、方向取舍与多方压力，最终按前八夜的信任和伤亡选择终局威胁。旧版 Godot 守夜存档继续按原规则恢复。序幕节奏与操作见 [序幕说明](docs/PREFACE.md)。

## 开始

Windows / Linux 运行包解压后启动 `Geng-Watch.exe` / `Geng-Watch.x86_64`。Web 包通过附带的 `start-web.bat` / `start-web.sh` 启动本地服务器，再打开提示地址。源码用 Godot 4.5.1 或更新版本打开 `project.godot`，按 F6/F5 运行。

开场的声音自然发生在场景里，陈伯的对白跟着声音展开。点击海面、循声望向西埠，或按 W/2、A/1 转向；点击更鼓或按 Space 轻试鼓沿。Enter 可直接上更，Esc 暂停。菜单的「上更之前」和暂停时的「回想陈伯的叮嘱」可重访这段故事，返回后保留原有守夜进度。

进夜后点选方向，或用 1/A 西埠、2/W 海面、3/D 东礁、4/S 城里；0 恢复环听，Space 敲鼓，F 加速候声间隙，Esc 暂停，J 更簿，L 街坊，M 静音。前三夜逐步开放方向，第四夜首次同时分听。

每夜只有一次敲鼓决断。长夜黑屏，清晨自动演出；石头的三次传承回应保留实际选择。九夜共有五种结局。

## 声音与画面

视觉参照用户提供的《更》界面：月夜鼓楼、淡金宋体、朱印、纸色账本与克制的画面入口。开场的听海、循橹和落槌分为对应镜头；水面、船、灯和鼓槌在 Godot 中运动，对白与声音沿用原素材。见 [视觉与分镜](docs/VISUAL_DIRECTION.md)。

- 海潮、犬吠和砂砾脚步采用许可明确的实录；橹、同拍多橹、铁器、更鼓、海鸟与风声采用 ElevenLabs 生成音效。
- MiniMax 提供中文呼喊、低语、教学及晨间旁白；Suno 器乐只在晨间与结局播放。旁白出现时，环境声和音乐退后。
- 两段 MiniMax 晨间影片作为开头；影片结束后返回原生镜头，姓名、信任和传承仍由真实游戏状态呈现。
- 提供字幕、较大文字、音量分项、轻量画面和减少动态设置。游戏全程使用本地素材。

## 设计与验证

[当前游戏设计](docs/GAME_DESIGN.md)、[九夜曲线](docs/NIGHT_CURVE.md)、[Godot 迁移与验证](docs/GODOT_MIGRATION.md)、[媒体制作与复用](docs/MEDIA_PIPELINE.md)、[独立复核记录](docs/REVIEW_REPORT.md)。原始设计保存在 [ORIGINAL_DESIGN.md](docs/ORIGINAL_DESIGN.md)，Three.js 参考代码仍在 `src/`，原版离线入口为 `Play.html`。

导出：`GENG_GODOT=/path/to/godot scripts/export_godot.sh`；打包：`python3 scripts/package_godot.py`。制作工具及模型调用在独立脚本中，运行游戏不需要 API 密钥。

原创程序以 MIT 发布；实录、字体与生成素材分别保留其来源和适用条款。见 [音效来源](AUDIO_CREDITS.md)、[生成素材](MEDIA_CREDITS.md)、[AI 使用说明](docs/AI_USAGE.md) 和 `LICENSES/`。

汤和信俗为真实文化背景；人物、九夜经历及鼓声传承均为艺术创作，非史实重演。
