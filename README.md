# 更 · The Night Watch

望秦社的九夜守望游戏。你在明初海防卫所听海，用一面鼓决定是否叫醒街坊；清晨留下的，是他们的名字与日常。

当前版本为 Godot 4.7 Standard 二维版 **导演全剧本 v7**：开场、全部九夜、晨间事件与七种结局。执行源是用户上传的[v7全剧本](docs/DIRECTOR_V7_TASK.md)（正文仍标v6），实现与冲突处理见[执行说明](docs/DIRECTOR_V7_IMPLEMENTATION.md)。保留 `feat/black-screen-preface` 的三张原插画和 `WatchPresentation + living_art.gdshader`；全程2D。经 A–D 修订后的五街二十人、透明动作、声学遮挡与实时居民服务见 [居民体验说明](docs/RESIDENT_EXPERIENCE.md)。

## 开始

Windows / Linux 运行包解压后启动 `Geng-Watch.exe` / `Geng-Watch.x86_64`。Web 包通过 `start-web.bat` / `start-web.sh` 启动本地服务器。源码须用 **Godot 4.7 stable Standard** 打开 `project.godot` 运行；安装同版本导出模板。构建、验证和打包步骤见 [Godot 4.7 构建说明](docs/BUILD_GODOT47.md)。

有进度时「继续」排首位；「另起九夜」先确认再开始。标题「入夜」进入序幕。「继续」回到存档的夜晚入口。Space跳过32秒纯黑字幕时到光晕，点击光晕后鼓楼背景2秒浮现；交接前3步可跳到必须点击的试鼓；第一夜不能跳过。听海、听橹和前三条教学线索有「再听一遍／我听清了」，最后一条远橹只有「我听到了」，不能重听。第一夜等待听清及对白结束再推进线索钟；后续夜晚独自判断。

已读对白、晨间和结局可按Space或「继续」逐段推进；试鼓、第一夜聆听和剧情选择仍保留。接更与拒绝都是完整路径。第一夜平安，敲鼓信任70→67，守到天亮70→72，20人均存活。石头在第一、五、八夜早晨出现，三次传承决定是否能走向「传灯」。第六夜海面的真相每局A/B随机，井边救人选择无限等待；第九夜前可以放下鼓槌。所有结局都有独立叙事及「九夜是一辈子」尾声。

第二夜起点击方向只聚焦实时声音；1/A西埠、2/W海面、3/D东礁、4/S城里，重复选当前方向或0返回环听。R或「回听」重放该方向最近线索，并显示回听标记；Q或「借光」使用月光，第三夜首次免费，余量始终可见。轻触鼓面或Space敲鼓，Esc暂停，M静音。默认静置不会漏听；可在统一设置中开启「困倦挑战」，每夜最多漏听一条线索；第三夜月光教学免费，其后每局还可借光三次。v7独立存档只在每夜开头和第九夜门槛保存，中途退出会重来本夜；原版本存档保留。

## 素材与验证

三张原图不改字节，由原shader呈现水面、船和灯光，图片与对应声景采用同步1.2秒交叉淡化。鼓UI复用已生成的透明512×512素材。v7新增39项音效／对白与3首Suno配乐，全部85项资源可在`data/director_v7_media.json`核对许可、时长与SHA256。清晨使用原`village_dawn.jpg`，没有新视频生成。晨间居民默认使用离线预设，也支持用户自有服务，接入格式见执行说明。

素材路径、许可、台词与哈希见`data/director_v7_media.json`、`data/media/drum_ui.json`和[声音署名](AUDIO_CREDITS.md)。游戏运行时不生成素材，发行包不含服务密钥。

v7规则检查在`tests/godot/director_rules.gd`，交互、配额与存档检查在`director_integration.gd`。`director_record.gd`在指定8核16GB服务器记录七条完整路线；逐秒提图、音频测量、声音源对齐与辅助检视脚本见`scripts/*director*.py`。旧测试与文档描述各自旧规格。当前仅维护 Godot 4.7 工程，入口为`project.godot`及同一工程的 Linux、Windows、Web 导出包。旧网页实现、依赖和构建入口已移除；历史发行物及视频另行留存。

## 许可

代码：[AGPL-3.0-only](LICENSE)。团队原创及有权再授权的素材：[CC BY 4.0](ASSET_LICENSE.md)。第三方素材、字体及引擎保留原许可和署名，见 [逐文件素材许可](data/asset_licenses.json)、[声明](NOTICE.md) 和 `LICENSES/`。

已确认体验问题的修复范围与验证见 [V7可玩性修复记录](docs/V7_PLAYABILITY_FIXES.md)。本分支实现了五街居民体验；默认连接[十人试玩双模型服务](docs/PLAY_API.md)，自动登记，无需玩家填写密钥。服务失败时明确降级为校对过的离线片段。
