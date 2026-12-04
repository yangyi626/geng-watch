# 更 · The Night Watch

望秦社的九夜守望游戏。你在明初海防卫所听海，用一面鼓决定是否叫醒街坊；清晨留下的，是他们的名字与日常。

当前为 Godot 4.5.1 原生版 **v3 开篇**，执行范围为启动至第二夜入口。按 [v3任务单](docs/OPENING_V3_TASK.md) 恢复 `feat/black-screen-preface` 的三张原插画和 `WatchPresentation + living_art.gdshader`；全程2D，陈伯只有声音，不绘制人物、不重画场景。v3取代2.5/2.6的几何场景和开篇视频。

## 开始

Windows / Linux 运行包解压后启动 `Geng-Watch.exe` / `Geng-Watch.x86_64`。Web 包通过 `start-web.bat` / `start-web.sh` 启动本地服务器。源码用 Godot 4.5.1 打开 `project.godot` 运行。

标题「入夜」进入序幕。「继续」回到存档的夜晚入口。Space 可跳过背景字幕和交接的前3步，直接到必须点击的试鼓；第一夜不能跳过。听海、听橹和前三条线索均有「再听一遍／我听清了」，最后一条远橹只有「我听到了」，不能重听。远橹出现前鼓面不可敲；之后点击鼓面，或等待天亮。

接更与拒绝都是完整路径。第一夜平安，敲鼓信任70→67，守到天亮70→72，20人均存活。石头的两项选择同等呈现，分别开启或关闭本局传承线。进度仅在石头选择完成、第二夜入口写入；中途离开本夜从头再听。拒绝记录和首次提示记录独立保存在设置中。

第二夜起沿用已有九夜系统：方向点击或1/A、2/W、3/D、4/S；0环听、Space敲鼓、Esc暂停、J更簿、L街坊、M静音。没有教学提示。后续夜晚在入夜时存档，中途退出会重来该夜。

## 素材与验证

三张原图不改字节，仍由原shader呈现水面、船和灯光。仅新增一张MiniMax鼓面图，完成真实透明背景与512×512裁切。开篇有36项运行音频：匹配旧台词保留，5项台词按v3精确缩短，另增「记住它」；17项ElevenLabs场景音效；两项核实CC0的海浪／轻风录音。清晨使用原`village_dawn.jpg`，没有新增视频生成。

素材路径、原始来源、台词、处理步骤、哈希见 `data/opening_v3_media.json`、`data/media/drum_ui.json` 和 [声音署名](AUDIO_CREDITS.md)。游戏运行时不请求生成服务。

实现说明、检查与重现命令见 [v3交付说明](docs/OPENING_V3_IMPLEMENTATION.md)。旧版`opening_v1/opening_2d`测试与文档描述旧规格；v3开篇以`tests/godot/opening_v3.gd`为准，九夜业务继续由`night_curve.gd`验证。原Three.js参考源码保留在`src/`，不作为当前开篇。
