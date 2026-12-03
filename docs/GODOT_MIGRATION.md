# Godot 2.3 迁移与验证

当前原生版本加入用户补充的九夜曲线、实际中文人声/音效/器乐和两段晨间影片；规则版本 1 的历史存档仍按原规则复盘。当前验证结果以 `VALIDATION.md` 为准。


本次将 Three.js 完整工程迁移为 Godot 4.5.1 Standard / GDScript 项目。Godot 负责游戏规则、界面、三维渲染、声音、输入和存档。桌面版无需 JavaScript、Node.js、网络或媒体服务；Web 版使用 Godot 导出的 WebAssembly 与加载脚本。原工程保留用于核对设计与规则；原始 Markdown 见 [ORIGINAL_DESIGN.md](ORIGINAL_DESIGN.md)。

## 保留的游戏与体验调整

保留九夜、20 位具名街坊、信任与伤亡、四向聆听、每夜一次敲鼓、三处石头传承选择、五种结局。随机种子、线索扰动、夜晚结算、人物伤亡和传承规则与原 JS 实现对照验证。

- 新游戏进入「上更之前」：陈伯留灯、海声与对白自然展开，玩家转头望海、循声看西埠并轻试鼓沿。开场结束接上第一夜；菜单和暂停界面可重访这段回忆。详见 PROLOGUE.md。
- 海浪、犬吠与砂砾脚步采用附许可的实录；橹、同拍多橹、铁器、更鼓、海鸟和风声采用 ElevenLabs 音效，人声采用 MiniMax 中文语音。四向声源使用距离无衰减的空间声像与总线低通滤波，凝神时其他方向退后；声音线索出现时环境底声降低。聆听阶段不铺音乐。声音语义仍配有字幕。
- 原生海岸、城楼、更鼓、村落和居民采用程序生成材质、法线与粗糙度贴图，配合动态海面、月光、灯火、雾感、景深色调与晨间运镜。属于风格化场景，人物仍为简化模型。
- 黑夜结算继续保持约八秒黑屏；晨间以约 27 秒镜头、结果与人物文字自动播放。普通清晨自动进入下一夜，三处传承选择等候玩家决定。Enter 可跳过镜头。
- 提供字幕、手记、居民名册、音量分组、较大文字、减少动态和低画质设置。Esc 暂停场景与声音。存档原子写入并保留前一份备份，导入时重放规则以验证状态。
- Web 首次运行默认使用轻量画面，桌面版默认完整画质。轻量模式关闭阴影、烟尘、抗锯齿和天空反射，将三维分辨率降至 70%，界面文字仍以窗口分辨率绘制；玩家保存的画质设置优先。

## 结构

| 文件 | 职责 |
| --- | --- |
| `project.godot`、`scenes/main.tscn` | 引擎入口与主场景 |
| `scripts/godot/main.gd` | 原生 Control 界面、输入、流程、晨间演出 |
| `scripts/godot/game_rules.gd` | 确定性规则、结算、传承、结局与存档重放 |
| `scripts/godot/watch_world.gd` | 城楼、海岸、村落、居民、镜头与画质控制 |
| `scripts/godot/watch_audio.gd` | 环境循环、线索、试听、混音与退出释放 |
| `scripts/godot/watch_store.gd` | 设置、存档、备份、大小与字段校验 |
| `data/story.json` | 从原作内容保留的中文剧情与居民数据 |
| `shaders/`、`assets/` | 原生着色器、音频、字体、程序材质 |

Godot 存档格式为 `geng-godot` v1，保存于 `user://watch-save.json`；设置和结局集独立保存。桌面位置由 Godot 的用户数据目录决定；Web 使用浏览器 IndexedDB，同源持久化。旧 Three.js 的 localStorage 存档未做自动导入。不同浏览器、端口或清理站点数据会使用不同存档，建议定期在游戏内导出备份。

## 运行、验证与导出

使用 Godot 4.5.1 Standard 导入根目录 `project.godot`，首次导入资源后按 F5。Linux 图形版需要 OpenGL 3.3，Web 版需要 WebGL 2 / WebAssembly。Web 采用单线程导出，无需跨源隔离；必须通过 HTTP 打开，音频需要首次点击才能开启。

```bash
# 选择本机 Godot；需安装相同版本的导出模板
export GENG_GODOT=/path/to/Godot_v4.5.1-stable_linux.x86_64
"$GENG_GODOT" --headless --editor --import --path .

# 原生控制器、声音生命周期、存档和完整九夜集成
# 使用一次性的测试目录，不要指向自己的实际存档
XDG_DATA_HOME=/tmp/geng-godot-test-local "$GENG_GODOT" \
  --headless --path . --script tests/godot/integration.gd

# 可选：有 Linux 图形环境或 Xvfb 时保存八张实际渲染截图
XDG_DATA_HOME=/tmp/geng-godot-test-render xvfb-run -a "$GENG_GODOT" \
  --path . --audio-driver Dummy --script tests/godot/integration.gd \
  -- --capture-dir /tmp/geng-native-captures

# 与原 JS 对照：Node >=20，只依赖本地源码
# 此步骤生成约 273 MB 临时夹具，不要提交进 Git
node tests/godot/make_parity_fixtures.mjs /tmp/geng-parity.jsonl
"$GENG_GODOT" --headless --path . --script tests/godot/rules_parity.gd \
  -- /tmp/geng-parity.jsonl

# 导出到 builds/{linux,windows,web}，再打包到 deliverables/
scripts/export_godot.sh
python3 scripts/package_godot.py
```

原 Three.js 的验证方式见 [THREEJS_REFERENCE.md](THREEJS_REFERENCE.md)。原始代码与离线 HTML 的内容未改动。

## 验证记录与边界

2026-12-03，本地 Godot 4.5.1 / Linux / Mesa 软件图形环境：

| 范围 | 结果 |
| --- | --- |
| 原版基线 | 41 项测试、语法与本地素材检查通过；离线 HTML 可逐字节重建 |
| 规则对照 | 608 条路径、5,472 个夜晚、12,701,581 个字段比较通过；覆盖五种结局 |
| 版本 2 九夜曲线 | 317 项检查通过；教学方向、第四夜同时声源、第八夜死寂、第九夜信任与伤亡分档、存档重放 |
| 当前原生无图形集成 | 76 项检查通过；九夜、三次传承、20 人存活传灯路线、存档往返与损坏恢复、画质切换，以及环听/凝神/恢复的相对清晰度与增益 |
| 当前实际媒体播放 | 21 项检查通过；真实语音播放与暂停恢复、两段影片及解码释放、既往伤亡文本、终局晨间存档 |
| 媒体制作工具 | 25 项离线回归通过；请求契约、输出解码和哈希、素材采用、保留任务身份及禁止自动重提 |
| 首次迁移渲染基线 | 80 项检查、八张截图；该记录对应 2.0 初次迁移，当前媒体另行验证 |
| Web 浏览器 | Chromium 实际加载与试听，WebAudio 非零输出、IndexedDB 保存与刷新恢复、鸣鼓后进入自动晨间演出 |
| Linux 发布程序 | 从独立导出包加载主场景、进入标题菜单并正常退出，日志无错误 |
| 导出 | Linux x86_64、Windows x86_64、单线程 Web |

规则对照使用同一原作作为依据，证明迁移一致性，不证明真人难度或线索公平性。原生集成通过程序选择路线，不能代替玩家试听。Windows 已导出，未在 Windows 设备实机运行；手机触屏布局、不同耳机的听感、真人操作难度仍需体验反馈。

当前已接入七段 MiniMax 中文语音、六项 ElevenLabs 音效任务的本地输出、Suno 配乐和两段已获授权的 MiniMax 晨间影片，共十八项生成素材。影片播放结束后返回原生镜头，人物姓名和结算仍依据实际状态。人物模型为风格化简模，空间声像未做 HRTF 声学校验。细节见 [MEDIA_PIPELINE.md](MEDIA_PIPELINE.md)。

## 发行与素材来源

四个 ZIP 分别提供 Linux、Windows、Web 和完整源码。Web 包自带 `start-web.sh` / `start-web.bat`，需要 Python 3，在 `http://127.0.0.1:8060` 打开。校验文件 `SHA256SUMS.txt` 与包清单同步生成。

发行包保留 `AUDIO_CREDITS.md`、`LICENSES/`、来源与哈希记录，并独立附上四个改编实录 OGG。源码包额外包含素材重建脚本、原作设计和 Three.js 参考版。代码 MIT；音频、字体、Godot 与原 Three.js 各自保留适用许可，见 [声音署名](../AUDIO_CREDITS.md)。

## 当前关卡与媒体

新局规则版本 2 的曲线见 `NIGHT_CURVE.md`，完整执行设计见 `GAME_DESIGN.md`。第九夜按实际八夜状态生成，晨间存档也重建这个状态，不用初始信任代替。此前规则版本 1 的 608 条路径/5,472 夜/12,701,581 项对照已重新验证；该数字描述原版兼容性，新版另有曲线、整机和真实媒体播放检查。

```sh
XDG_DATA_HOME=/tmp/geng-godot-test-curve /path/to/godot --headless --path . --script tests/godot/night_curve.gd
XDG_DATA_HOME=/tmp/geng-godot-test-media xvfb-run -a /path/to/godot --path . --audio-driver Dummy --script tests/godot/media_playback.gd -- --capture-dir artifacts/current-media
```

当前媒体的实测 API、采用、来源与条款见 `MEDIA_PIPELINE.md`、`../AUDIO_CREDITS.md` 和 `../MEDIA_CREDITS.md`。

## 2.3 视觉

场景画面改为用户提供的美术与 Godot 动态表现，原三维相机继续支持空间音频。标题、方位、对白和纸色更簿沿参考重排；规则、配音、音效、音乐、存档与原有影片保留。分镜见 VISUAL_DIRECTION.md。
