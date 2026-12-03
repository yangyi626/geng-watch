# 更 · The Night Watch

一款关于聆听、信任与传承的九夜守望游戏。设计署名：望秦社。

本仓库主版本已迁移到 **Godot 4.5.1 / GDScript**。游戏逻辑、界面、三维场景、声音和存档均在 Godot 内运行。原 Three.js 工程保留作设计与规则对照，见 [原版说明](docs/THREEJS_REFERENCE.md) 和 [原始设计](docs/ORIGINAL_DESIGN.md)。

## 运行

- 有 Godot：使用 **Godot 4.5.1 Standard** 导入根目录 `project.godot`，等待首次资源导入，按 F5 运行项目。无需 Node.js、C# 或外部服务。
- Linux 发布包：解压后运行 `./Geng-Watch.x86_64`；若执行权限丢失，先 `chmod +x Geng-Watch.x86_64`。
- Windows 发布包：解压后双击 `Geng-Watch.exe`。这是未签名的 x86_64 程序。
- Web 发布包：解压后运行 `start-web.bat` 或 `./start-web.sh`（需要 Python 3），用桌面浏览器打开 `http://127.0.0.1:8060`。不要直接双击 `index.html`。

建议使用耳机、1280×720 或更大窗口。最小桌面窗口为 960×600。Web 版需要 WebGL 2 / WebAssembly；音频在第一次点击后开启，首次加载比桌面版慢。当前没有针对手机触屏制作专用布局。

## 开始守夜

第一次开始会进入声音练习。可以先试听潮声、木橹、铁器、人声、更鼓和犬吠；练习不会透露某夜的答案。真实海浪、犬吠与砂砾脚步实录增强了环境质感，其余声音及晨间短乐由代码合成。没有真人对白，语义由同步字幕呈现。

每夜在四个方向之间凝神，结合声音、节奏与字幕决定是否敲鼓。凝神约 0.85 秒后可辨清当前线索。每夜只能敲一次鼓；信任影响居民响应，失误可能造成具名居民死亡。九夜保留原作规则与五个结局。

普通晨间反馈会以村落镜头、结果字幕和人物文字自动呈现，随后进入下一夜。石头的三次传承选择需要主动决定。可跳过演出，直接看当前结果或作出选择。

| 操作 | 鼠标 / 键盘 |
| --- | --- |
| 西埠、海面、东礁、城里 | 点击方向 / `A W D S` / `1 2 3 4` |
| 收回凝神 | 再点当前方向 / `0` |
| 敲更鼓 | 点击更鼓 / `Space` |
| 切换安静间隔加速 | `F`（线索播放时恢复正常速度） |
| 守夜札记、居民册 | `J`、`L` |
| 静音 | `M` |
| 暂停、关闭面板 | `Esc` |
| 跳过晨间镜头 | 屏幕按钮 / `Enter` |

设置提供分项音量、字幕字号、声音方向波纹、减少运动和轻量画面。Web 首次运行默认开启轻量画面：降低三维分辨率并关闭阴影等效果，界面文字保持清晰；桌面版默认完整画质。聆听阶段不播放背景音乐；声音线索出现时环境声会降低。字幕始终保留。

## 存档

存档自动写入 Godot `user://`，与原 Three.js 浏览器存档独立。夜间定期保存，阶段转换也保存；主文件损坏时尝试上次备份。导入会重放已完成的规则历史并验证结构。

- Linux：通常为 `~/.local/share/godot/app_userdata/更 · The Night Watch/`。
- Windows：通常为 `%APPDATA%/Godot/app_userdata/更 · The Night Watch/`。
- Web：保存在当前网址来源的浏览器站点数据中。隐私模式、清除站点数据或更换端口可能影响恢复。重要进度请用暂停菜单的「导出存档备份」下载 JSON。

Godot 版导入面板支持粘贴 Godot JSON 备份；不接受旧版 Three.js 存档。发布包不带任何玩家进度。

## 工程与验证

```text
project.godot / scenes/     Godot 主入口
scripts/godot/             规则、控制器、场景、声音、存档
shaders/                   海面、天空、烟尘
assets/                    音频、字体、程序生成材质
data/                      原作故事、素材来源与哈希
tests/godot/               原生集成与规则对照
src/ / tests/*.test.mjs     保留的 Three.js 原版
```

使用 `scripts/export_godot.sh` 导出 Linux、Windows 和 Web，需要安装 Godot 4.5.1 对应导出模板；可用 `GENG_GODOT=/path/to/godot` 指定可执行文件。测试命令和验证范围见 [迁移说明](docs/GODOT_MIGRATION.md)。

视频接口与可选媒体服务见 [媒体接入说明](docs/MEDIA_PIPELINE.md)。已提供独立 MiniMax / Suno 制作脚本与晨间任务清单，可先运行 `python3 scripts/produce_media.py check` 检查环境。当前版本使用 Godot 原生晨间演出，没有附带 MiniMax 视频或 Suno 音乐，也不依赖这些服务即可完整游玩。

原创代码以 MIT 发布；第三方音频、字体和引擎分别保留原许可证。见 [声音来源](AUDIO_CREDITS.md)、[LICENSE](LICENSE) 与 [LICENSES](LICENSES/)。游戏「制作」面板也提供署名。
