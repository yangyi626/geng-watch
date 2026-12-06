# 《更》文档D：音频补全 · 素材生成任务单（修订版）

> **目标**：补充灰色中间态音效、加入人物配音让居民"有声音"、接入已有未用的三段视频。
> **工具**：ElevenLabs Sound Effects（音效）+ MiniMax Speech（人声）+ Suno（配乐）
> **已确认在 main 里修复、不要重复修的**：`clue_bus()` 已正确路由城里方向到 `DirectorTown`；陈伯语音与街坊文字已串行。这两个 Bug 本文档只补回归验证，不改代码。

---

## 一、回归验证：城里方向路由（不改代码，加测试）

当前 `director_audio.gd` `clue_bus()` 已正确实现。**只需在 `tests/godot/` 下补一个断言**：

```gdscript
# tests/godot/director_audio_bus_test.gd
func test_town_routing():
    assert(DirectorAudio.clue_bus("town") == "DirectorTown")
    assert(DirectorAudio.clue_bus("west") == "DirectorLeft")
    assert(DirectorAudio.clue_bus("east") == "DirectorRight")
    assert(DirectorAudio.clue_bus("sea") == "DirectorCenter")
```

## 二、回归验证：语音/文字时间轴（补0.8s间隔测试）

当前 `_residents_tick()` 已有 `if not sound.speaking.is_empty(): return`，已串行。**验收要求**：陈伯语音结束（speaking 变空）后至少 0.8s，街坊文字才出现。补一个计时断言或手动验收清单项。

---

## 三、新增音效（4个，ElevenLabs Sound Effects）

**格式**：44.1kHz 单声道 WAV。
**响度**（修订）：目标整体响度 **I = -21 LUFS**，真峰值上限 **TP ≤ -1.5 dBTP**，两个指标分开定义；最终以 `ffmpeg -af loudnorm=I=-21:TP=-1.5 -ar 44100 -ac 1` 处理并测量报告验收。**不要**叠加额外 -18dB 静音化。

**时长**（以表格为准，不是"4–6秒"）：

| 文件名 | Prompt | 时长 | 用途 |
|---|---|---|---|
| `hull_scrape_wood.wav` | Wooden boat hull slowly scraping against a stone pier, single dull grinding wood sound, dry, no ambient water, no reverb | 4s | N4第18s西面 |
| `cough_stifled.wav` | Person stifling a cough with their hand, single quiet suppressed cough, intimate, almost inaudible | 1.5s | N4第30s东面 |
| `pebble_slip.wav` | Two or three small pebbles sliding and dropping into water, brief light splash, distant | 2s | N6 B版第20s东面 |
| `shutter_latch.wav` | Wooden window shutter quietly pulled shut and latched from inside, single soft wooden knock, dry | 1.5s | N7入夜城里方向 |

`hull_scrape_wood` 单独干声生成，不带环境水声（水声由场景底噪提供，避免堆浪）。

### 接入（director_nights.json + director_v7_media.json）

**N4 是单套分镜（无第二变体）**。在现有 `"4"` 的 cues 数组中插入：

```json
{"at": 18, "sound": "hull_scrape_wood", "gain": -16, "direction": "west", "critical": false},
{"at": 30, "sound": "cough_stifled",    "gain": -18, "direction": "east", "critical": false}
```

（与原有 10s `oar_distant`、25s `oar_group`、35s `weapons_distant` 保持时序不冲突。）

**N6 B版**（`"6"` 的 `variant: "B"` cues）：
```json
{"at": 20, "sound": "pebble_slip", "gain": -18, "direction": "east", "critical": false}
```

**N7入夜**：入夜钟声后，`shutter_latch` 在 `"town"` 方向 -20dB 响一次。

### 媒体注册（必做）

四个新音效文件放入 `assets/audio/environment/` 后，**必须登记到 `director_v7_media.json`**（游戏实际加载的注册表），并更新许可/哈希清单。只放文件不注册，游戏不会播放。

---

## 四、人物配音（6句，MiniMax Speech）

**参数**：speech-2.8-hd，语速 0.80–0.85，句尾气口 `<#0.6#>`。
**格式**：32kHz OGG。
**触发夜次**（统一使用 `report.night` 语义，即"第N夜结算后的早晨"）：

| 文件 | 台词 | 触发（report.night） |
|---|---|---|
| granny_water.ogg | 「水放在井台上了。<#0.7#>碗口盖着荷叶，温的。」 | 2（N2结算后早晨，婆婆首次出现时自动播放，**不依赖玩家点击**） |
| granny_net.ogg | 「网补了四十年了。<#0.5#>换了一副，就不是这张网了。」 | 4（婆婆存活时偶发） |
| lin_lin_cheng.ogg | 「昨夜西埠那条船……<#0.5#>是他回来了。」 | 3（仅N2未敲鼓且林成存活） |
| lin_soy.ogg | 「多添了一勺。<#0.4#>没什么。」 | 4+（林嫂信任≥7偶发） |
| stone_q1.ogg | 「你怕吗？」 | 1（N1结算后石头首次出现） |
| stone_q3.ogg | 「等你老了，谁来守？」 | 8（传承线第三步） |

**N2结算后早晨必须自动播放 granny_water**（在 residents 步骤，若 `"granny" in alive_ids`）——保证玩家在 N6 电车抉择前听过她的声音，不靠碰巧点击。

### 字幕规则（修订：跟随语音时长）

- 婆婆/林嫂台词：字幕与语音同步出现，语音播完 0.8s 后淡出（不写死 2s）
- 石头台词：默认无字幕；`game.settings.subtitles` 开启时显示（跟随语音时长），保留可读路径

### 播放处理

- 语音前 0.2s：环境底噪压 -2dB，0.3s 过渡
- 语音结束后 0.8s：底噪恢复
- 语音期间 `view.card.hide()`（沿用现有串行机制）

---

## 五、Suno 过渡曲（1段）

**文件**：`assets/audio/music/bridge_sorrow.ogg`
**Prompt**：
> Single low bamboo xiao breath tone and one sparse guqin string scrape, dark coastal mist, ancient Chinese, no melody no rhythm, atmospheric texture only, 20 seconds, fade in and fade out, no drums no percussion

**触发点（修订）**：

N6 救人音乐入口在 `choose_well(true)` 里，不在 `_well_choice()`（后者是等待选择的步骤，没有 `_enter("well_choice")` 调用）：

```gdscript
func choose_well(go: bool):
    # …… 原有逻辑
    if go:
        rescue = true
        rescue_age = 0
        # 黑屏开始时淡入
        ds.music_track("bridge_sorrow", -18, 2.0)
    # ……
```

淡出时机：`_rescue_tick()` 序列完成（`rescue_age >= 9.5` 且 elder_cough 播完后 1s），2s 淡出。若玩家选择「守在鼓前」（`go == false`），不播配乐。

N9 门槛段：门槛选择页面期间 `bridge_sorrow` 以 -20dB 淡入；离开门槛进入第九夜聆听前淡出完成（第一个 cue 出现之前必须淡出，不泄露情绪）。

---

## 六、已有视频接入（3段，无需生成）

### 6.1 选择逻辑（修正运算符优先级 Bug）

原示例 `not outcome.get("lost",[]).is_empty() == false` 在 `lost=[]` 时为 `true`，导致 N9 守住夜优先选中 `morning_peace`，`quiet` 分支永远到不了。修正后的选择函数：

```gdscript
func _morning_video_path() -> String:
    var lost: Array = outcome.lost
    if outcome.night == 1:
        return "res://assets/video/opening/morning_peace.ogv"
    # 首次失守清晨（从 run.history 推导，不新增存档字段）
    if not lost.is_empty() and not _had_breach_morning_before():
        return "res://assets/video/breach.ogv"
    # N9 守住夜（无损失）且预测结局为 hearth/legacy
    if outcome.night == 9 and lost.is_empty() and _all_nights_no_loss():
        return "res://assets/video/quiet.ogv"
    return ""

func _had_breach_morning_before() -> bool:
    # 遍历 run.history 前夜，有 lost 非空的夜即有失守清晨
    for r in run.history:
        if r.night < outcome.night and not r.get("lost", []).is_empty():
            return true
    return false

func _all_nights_no_loss() -> bool:
    for r in run.history:
        if not r.get("lost", []).is_empty():
            return false
    return true
```

**不用 `run.ending` 判断**（`_morning()` 时未设置），用 `run.history` 全夜无损失 + N9 当夜无损失作为"守住"判据。

### 6.2 播放生命周期

- 播放前 `view.movie.stream = load(path)`，`view.movie.show()`，`view.movie.play()`
- **原声必须关闭**：`view.movie.volume_db = -80` 或 stream 无音轨，避免与现有声景重复
- 视频期间 `_report()` 推进条件附加 `and not view.movie.is_playing()`（现有 morning 段约 5s，5s/12s 视频需要延长 morning 停留）
- 15s 硬超时上限：`if age > 15: view.movie.stop()`（防卡死）
- 玩家可按 Space 跳过视频（淡出 0.5s）
- 场景退出（`_report()` 进入时）`view.movie.stop()` + `view.movie.hide()`
- 暂停（`game.is_paused`）时 `view.movie.stream_paused = true`
- 画面层级：视频叠在 morning 场景插画之上，账本之下

### 6.3 视频规格

| 文件 | 时长 | 用途 |
|---|---|---|
| opening/morning_peace.ogv | ~5s | N1 早晨 |
| breach.ogv | ~12s | 首次失守清晨 |
| quiet.ogv | ~12s | N9 全守住的终局清晨 |

---

## 七、验收标准

1. 城里方向聚焦时城里声音清晰（回归测试 PASS）
2. 陈伯语音结束 0.8s 后街坊文字出现
3. 四个新音效在 `director_v7_media.json` 注册，N4 夜 18s 出现 hull_scrape、30s 出现 cough_stifled
4. N2 结算后的早晨**自动**播放 granny_water（无需点击），N6 前玩家一定听过婆婆声音
5. N6 选择「下鼓楼救人」后黑屏段有洞箫底音，序列完成后淡出；守在鼓前无配乐
6. N1 早晨 morning_peace.ogv 播放；首次失守晨 breach.ogv；N9 全守住 quiet.ogv（选择逻辑用 history 推导，不用 run.ending）
7. 视频原声关闭，Space 可跳过，15s 硬超时，场景退出时 stop
8. 字幕跟随语音时长淡出，石头台词在 subtitles 开启时可读
9. 响度报告：所有新音效 I=-21 LUFS、TP≤-1.5 dBTP（loudnorm 测量输出）

---

*文档D · 修订版 2026-12-06 · 对照核查意见 D01–D06、X06*