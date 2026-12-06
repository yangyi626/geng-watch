# 《更》文档A：节奏与叙事修复 · Codex任务单（修订版）

> **基线**：main `c92f378`，工作区干净。
> **限制**：严禁改动游戏规则逻辑（`director_rules.gd`）、存档格式（V7字段列表）、音频总线结构。只改叙事呈现层和 `watch_director.gd`，`data/story.json`（追加MORNING_POOLS条目，不删改已有内容）。
> **测试**：每个修复独立提交；改完后运行 `tests/godot/director_rules.gd` 与 `tests/godot/director_integration.gd`，所有断言通过。
> **已确认在main里修复、不要重复修的**：放手结局正文覆盖（narrative不再被单行覆盖）、城里方向总线路由（`clue_bus()`已正确返回 `DirectorTown`）。

---

## 修复一：结局删除说教文字，按结局类型分流

**问题定位**：`watch_director.gd` `_end()` 函数

**现状**：
1. `view.choice_second.text` 写死为「这是你的结局。\n所有结局，只要你能接受，它就是你的。」
2. 所有结局末尾追加同一组六页说教文字（含「我们把它浓缩成九夜，给你看」第四面墙台词）

**修复步骤**：

**步骤1**：将 `view.choice_second.text = "这是你的结局。..."` 一行替换为：

```gdscript
const ENDING_EPIGRAPH := {
    "refused":    "鼓楼上的灯，今夜是别人点的。",
    "abandoned":  "八夜长风，止于黎明之前。",
    "mute":       "鼓槌落下时，巷子里已经没有信你的人。",
    "empty":      "鼓还在，听鼓的人不在了。",
    "unfinished": "有人走散在夜里，有人等到了天光。",
    "hearth":     "窗后的灯，替你记住了这一夜。",
    "legacy":     "鼓点之间的空白，也是在守。",
}
view.choice_second.text = ENDING_EPIGRAPH.get(id, "")
```

注意：`hearth` 题记不写死人数（`alive` 在 hearth 结局可以是16–20人，写"二十盏灯"会穿帮）。

**步骤2**：找到 `ending_pages = narrative+["九，是极数。",...]` 这行，替换为：

```gdscript
# refused / abandoned：直接收尾，不播非遗字幕
var legacy_tail := [
    "守望不是九夜。\n是每一个不想守却还是守了的夜，\n连成的一辈子。",
    "四百年后，农历七月十五，温州龙湾。\n出巡的队伍走过二十五公里。\n领头的鼓点，和那一夜一样。",
    "他们守的人叫汤和。\n他们自己，就是守望。"
]
if id in ["refused", "abandoned"]:
    ending_pages = narrative
else:
    ending_pages = narrative + legacy_tail
```

删除的四页：「九，是极数。」「你以为你守了九夜。」「其实是有人守了一辈子……」「我们把它浓缩成九夜，给你看。」全部去掉，legacy_tail 只保留最后三页。

---

## 修复二：早晨文学结算（晨间去数字化）

**问题定位**：`watch_director.gd` `_report_tick()` 函数

**现状**：`view.text(prefix+outcome.body+"\n\n信任  %d → %d（%+d）\n存活  %d / 20"...)`

**改法**：新增辅助函数，放在 `_report_tick()` 下方：

```gdscript
func _morning_shift_text(o: Dictionary) -> String:
    var delta   := int(o.get("delta", 0))
    var alarm_b := bool(o.get("alarm", false))
    var lost_a  := o.get("lost", []) as Array

    # 信任变化描述 —— 分敲鼓/未敲两套措辞，避免未敲夜描述"鼓响"
    var trust_line := ""
    if delta >= 10 and alarm_b:
        trust_line = "今早挑水的人经过楼下，特意放轻了扁担声。"
    elif delta >= 10 and not alarm_b:
        trust_line = "街面上看你的眼神，比昨日稳了一些。"
    elif delta > 0:
        trust_line = "街面上看你的眼神，比昨日稳了一些。"
    elif delta == 0 and int(o.get("trust_after", 50)) >= 60:
        trust_line = "镇子照常生火做饭，没人提起昨晚的夜色。这是最好的事。"
    elif delta == 0:
        trust_line = "巷子里各走各的路，没人抬头看鼓楼。"
    elif delta <= -20 and not alarm_b:
        trust_line = "几户人家天没亮就上了门闩。那声沉默，他们都记着。"
    elif delta <= -20:
        trust_line = "几户人家天没亮就上了门闩。听见鼓楼的脚步声，巷口的人散开了。"
    else:
        if alarm_b:
            trust_line = "早市有人低声议论昨晚的鼓响，见你下来便住了口。"
        else:
            trust_line = "巷子里各走各的路。什么都没发生的夜晚，也不多说。"

    # 存活状态描述 —— alive 是居民人数，不是户数，不写"户"
    var CN := ["零","一","二","三","四","五","六","七","八","九","十",
               "十一","十二","十三","十四","十五","十六","十七","十八","十九","二十"]
    var alive_line := ""
    if lost_a.is_empty() and int(o.get("alive", 20)) == 20:
        alive_line = "满镇的烟火都在。"
    elif lost_a.is_empty():
        alive_line = "昨夜没有再添新熄的灯。"
    else:
        alive_line = "巷子里少了%s盏灯。" % CN[mini(lost_a.size(), 20)]
    return trust_line + "\n" + alive_line
```

把 `_report_tick()` 里的裸数字那行替换成：
```gdscript
view.text(prefix + outcome.body + "\n\n" + _morning_shift_text(outcome))
```

`outcome.body` 保留不变（已有的文学结算文字）；数字段替换为描述段。

---

## 修复三：`_resident_reactions()` 条数 Bug + 晨间文字库扩充

**问题定位**：`watch_director.gd` `_resident_reactions()` 函数

**Bug A（条数）**：现在从 pool 里只用 `break` 拿到一条。正确写法是：硬编码场景行放到 `reactions` 后，继续从 pool 补满 `target_total`，不 `break`。

**Bug B（N2 台词归因）**：`"林嫂：豆腐摊今早没开。林成昨夜那声鼓，把她惊着了。"` — 鼓是更夫敲的，不是林成。改为：
```
"林嫂：豆腐摊今早没开。昨夜鼓楼那一声，她三更才睡着。"
```
N8 石头场景需存活检查：只在 `"stone" in alive_ids` 时追加。

**修改后完整函数**：

```gdscript
func _resident_reactions() -> Array:
    if not generated_reactions.is_empty(): return generated_reactions.duplicate()
    var reactions: Array = []
    var alive_ids: Array = DirectorRules.alive(run).map(func(p): return p.id)
    var n := outcome.night

    # 硬编码特殊场景（优先级最高）
    if n == 2 and "lin" in alive_ids:
        if alarm:
            reactions.append("林嫂：豆腐摊今早没开。昨夜鼓楼那一声，她三更才睡着。")
        else:
            reactions.append("林嫂多盛了一勺，没说话，只是笑了。")
    if n == 6 and rescue and "granny" in alive_ids:
        reactions.append("井边婆婆：碗还是昨晚那只。温的。")
    elif n == 6 and "granny" not in alive_ids:
        reactions.append("井台上摆着一只没有收走的碗。你等了一会儿。水凉了，也没有人来。")
    if n == 8 and alarm and "stone" in alive_ids:
        reactions.append("孩子学着鼓声，笑着跑散在巷口。")

    # 从 MORNING_POOLS 补足总条数
    var target_total := 2  # 有硬编码行时补到2条；无时补到3条
    if reactions.is_empty(): target_total = 3
    var category: String
    if not outcome.get("lost", []).is_empty():    category = "breach"
    elif outcome.threat > 0 and alarm:             category = "defended"
    elif alarm:                                    category = "false-alarm"
    else:                                          category = "quiet"
    var pool: Array = WatchRules.story().MORNING_POOLS.get(category, [])
    var seen: Array = run.get("morning_seen", [])
    if not seen is Array: seen = []
    for offset in range(pool.size()):
        if reactions.size() >= target_total: break
        var item = pool[(n - 1 + offset) % pool.size()]
        if item.id in seen: continue
        var actor: String = item.get("actor", "")
        if actor != "" and actor not in alive_ids: continue
        if item.id == "chen-warning" and run.get("false_streak", 0) < 2: continue
        if item.id == "unclaimed-bowl" and "granny" in alive_ids: continue
        reactions.append(item.text)
        seen.append(item.id)
    run["morning_seen"] = seen
    # pool 耗尽时允许留白（不硬凑/不复读）
    return reactions
```

**同时追加 `data/story.json` 的 `MORNING_POOLS`**（追加到每个分类数组末尾，不删改已有条目）：

现有 quiet 6条、false-alarm 5条、defended 4条、breach 4条。9夜轮转每夜需2–3条，quiet 类最缺。追加以下内容：

```json
"MORNING_POOLS": {
  "quiet": [
    // --- 已有6条不动，以下追加 ---
    {"id":"q-fishgate","text":"渔门那边今早开得早。浪拍木桩的声音，比昨夜远了一些。","actor":""},
    {"id":"q-soy2","text":"豆腐香飘到巷口，昨夜没有什么让它停下来。","actor":"lin"},
    {"id":"q-charcoal","text":"炭摊今早来得晚。邓伯说，昨夜烧完了最后一筐，睡得沉。","actor":"deng"},
    {"id":"q-net2","text":"婆婆在井台旁补了半宿的网，问你夜里冷不冷。","actor":"granny"},
    {"id":"q-drum2","text":"石头在鼓楼根下坐了一会儿，没说话，走了。","actor":"stone"},
    {"id":"q-mill","text":"石磨声响了半个时辰，林嫂换了新豆，今早的豆腐多做了一板。","actor":"lin"},
    {"id":"q-shutter","text":"秋娘早上开窗，没往外看，只是把窗纸理了一下。","actor":"qiu"},
    {"id":"q-oil","text":"药铺掌柜开铺前在门槛上站了一阵，抬头看了两眼鼓楼。","actor":"yue"},
    {"id":"q-boat","text":"林成昨夜到港，今早绳子还在，船没有走。","actor":"lin-cheng"},
    {"id":"q-knife","text":"磨刀声从东关街传来，比往日慢了半拍，周阿爹今早不急。","actor":"zhou"}
  ],
  "false-alarm": [
    // --- 已有5条不动，以下追加 ---
    {"id":"fa-kids","text":"孩子说昨夜的鼓响吓了他，今早赖了半天床。","actor":""},
    {"id":"fa-fisher","text":"渔船昨晚提前收了网，今早何三说是鼓声太急。","actor":"he"},
    {"id":"fa-window","text":"秋娘说昨夜听见动静，把窗关上了，后来才知道是更鼓。","actor":"qiu"},
    {"id":"fa-bread","text":"包师傅昨夜没生火，今早的烧饼少了半炉——说要先看看。","actor":"bao"}
  ],
  "defended": [
    // --- 已有4条不动，以下追加 ---
    {"id":"def-wedge","text":"许木匠一早来紧鼓架的楔子，说昨夜鼓声很好，只是楔松了两枚。","actor":"xu"},
    {"id":"def-water","text":"阿福今早多挑了一担水，说是给鼓楼备着，以防今夜也要用。","actor":"fu"},
    {"id":"def-rice","text":"田婶今早多量了一升米，说活着才要吃饭。","actor":"tian"},
    {"id":"def-fence","text":"袁七在城门那边修了两块木板，说昨夜听着，心里有底了。","actor":"yuan"}
  ],
  "breach": [
    // --- 已有4条不动，以下追加 ---
    {"id":"br-stall","text":"豆腐摊今早盖着布，锅冷着。林嫂一直没有开。","actor":"lin"},
    {"id":"br-lamp","text":"有人在巷口挂了一盏灯，不知道是谁，也没有人来认。","actor":""},
    {"id":"br-door","text":"有几户门缝里透着灯，天亮了也没有开。","actor":""},
    {"id":"br-child","text":"孩子今早没有出来，宋婶说昨夜没让他出门。","actor":"song"}
  ]
}
```

**修改方式**：在 `story.json` 对应数组里 append，保持 JSON 有效；不删改 `id` 已有的条目。

---

## 修复四：idle 白描 —— 触发与 doze 解耦，每夜固定一句

**问题定位**：`watch_director.gd` `_night_tick()` 第449行附近

**两个问题**：
1. idle 文字在 `game.settings.doze` 分支里，困倦挑战默认关闭时永远不触发。
2. `(run.night-1) % 5` 轮换会让第2/7夜、第4/9夜重复。

**改法**：

**步骤1**：把 idle-text 触发移出 doze 分支。改后的 `_night_tick()` 开头：

```gdscript
func _night_tick(delta: float):
    idle += delta
    hover_age = hover_age+delta if not hover_direction.is_empty() else 0
    # idle 白描：与困倦挑战无关，默认触发，不惩罚静置
    if run.night > 1 and not rescue and idle >= 12 and not night_flags.has("idle-text"):
        night_flags["idle-text"] = true
        think(IDLE_THOUGHTS[mini(run.night - 1, IDLE_THOUGHTS.size() - 1)], "idle")
    if run.night > 1 and not rescue and game.settings.doze:
        drowsy = clampf((idle-15)/8,0,1)
        dv.drowsiness = drowsy
        ds.drowsy_filter.cutoff_hz = lerpf(20000,650,drowsy)
    else:
        drowsy = 0
        dv.drowsiness = 0
        ds.drowsy_filter.cutoff_hz = 20000
    # …… 原有 explanation/cue 逻辑不动
```

**步骤2**：类顶部加常量，9夜一一对应，不重复、不轮换：

```gdscript
const IDLE_THOUGHTS := [
    ["陈伯的鼓槌还带着他掌心的温度。"],                                   # N1（实际N1不触发，占位）
    ["潮声退了半寸。"],                                                   # N2
    ["灯芯结了一粒花。"],                                                 # N3
    ["四下无声。手心有些凉。"],                                           # N4
    ["更香烧过去一寸。"],                                                 # N5
    ["风停了一阵，又起来。"],                                             # N6
    ["今夜的浪，比昨夜的轻。"],                                           # N7
    ["什么都没有发生。","这也是守望的一种。"],                            # N8
    ["天快亮了。这一夜，也守到了头。"],                                   # N9
]
```

`night_flags` 每夜在 `_enter_night()` 里被 `night_flags.clear()` 清空（已确认），所以逐夜各触发一次，无需存档字段。

---

## 修复五：第九夜固定分镜，废除随机

**问题定位**：`watch_director.gd` `_final_night_data()` 函数

**现状**：随机抽安全/危险音效、随机分配方向，`well_cry` 出现在海面/东礁方向。

**threat() 对齐（关键）**：`DirectorRules.threat()` 对 N9 返回：
- `trust == 0` → 0（9d：哑鼓夜，0条critical）
- `trust >= 70` → 2（9a：4条critical）
- `trust >= 40` → 3（9b：5条critical，最险）
- `0 < trust < 40` → 1（9c：2条critical，诱饵多）

**步骤1**：删除 `_final_night_data()` 的随机逻辑，改为：

```gdscript
func _final_night_data():
    var trust := int(run.trust)
    var alive_count := DirectorRules.alive(run).size()
    var night_key: String
    if trust >= 70 and alive_count == 20:
        night_key = "9a"
    elif trust >= 70:
        night_key = "9a"   # 信任高但有伤亡仍走9a（threat由rules决定，不由画面分档改）
    elif trust >= 40:
        night_key = "9b"
    elif trust > 0:
        night_key = "9c"
    else:
        night_key = "9d"

    if nights.has(night_key):
        var n9: Dictionary = nights[night_key]
        night_data.cues = n9.cues.duplicate(true)
        night_data.sea = n9.get("sea", -12)
        night_data.wind = n9.get("wind", -18)
        night_data.duration = n9.get("duration", 110)
    else:
        # 开发期直接报错（数据未同步）；正式包里也不能恢复随机
        push_error("director_nights.json 缺少 %s 分镜" % night_key)
        night_data.cues = N9_FALLBACK_CUES.duplicate(true)
        night_data.duration = 90
```

**步骤2**：类常量 `N9_FALLBACK_CUES`（保守固定表，全安全声，无随机）：

```gdscript
const N9_FALLBACK_CUES := [
    {"at": 10, "sound": "seabird_flock", "gain": -14, "direction": "sea",  "critical": false},
    {"at": 24, "sound": "baby_cry",      "gain": -16, "direction": "town", "critical": false},
    {"at": 38, "sound": "oar_single",     "gain": -14, "direction": "west", "critical": false},
    {"at": 52, "sound": "night_heron",    "gain": -14, "direction": "east", "critical": false},
    {"at": 65, "sound": "dog_calm",       "gain": -14, "direction": "town", "critical": false},
]

**步骤3**：在 `data/director_nights.json` 末尾追加四套分镜。`well_cry` 不出现在任何一套；所有方向在 `["sea","west","east","town"]` 范围内；cues 按 `at` 升序排列；critical 数量与 `threat()` 对应：

```json
"9a": {
  "duration": 110, "sea": -12, "wind": -18,
  "cues": [
    {"at":  8, "sound": "oar_single",     "gain": -14, "direction": "west",  "critical": false},
    {"at": 18, "sound": "baby_cry",       "gain": -16, "direction": "town",  "critical": false},
    {"at": 30, "sound": "night_heron",    "gain": -14, "direction": "east",  "critical": false},
    {"at": 42, "sound": "oar_group",      "gain": -10, "direction": "sea",   "critical": true},
    {"at": 55, "sound": "weapons_distant","gain": -10, "direction": "east",  "critical": true},
    {"at": 68, "sound": "whisper_group",  "gain": -10, "direction": "west",  "critical": true},
    {"at": 82, "sound": "footsteps_shore","gain": -10, "direction": "east",  "critical": true}
  ]
},
"9b": {
  "duration": 110, "sea": -12, "wind": -16,
  "cues": [
    {"at":  8, "sound": "seabird_flock",  "gain": -14, "direction": "sea",   "critical": false},
    {"at": 18, "sound": "oar_single",     "gain": -12, "direction": "west",  "critical": false},
    {"at": 28, "sound": "dog_calm",       "gain": -14, "direction": "town",  "critical": false},
    {"at": 38, "sound": "oar_group",      "gain": -10, "direction": "sea",   "critical": true},
    {"at": 50, "sound": "whisper_group",  "gain": -10, "direction": "west",  "critical": true},
    {"at": 63, "sound": "weapons_distant","gain": -10, "direction": "east",  "critical": true},
    {"at": 78, "sound": "dog_frantic",    "gain": -10, "direction": "town",  "critical": true},
    {"at": 90, "sound": "footsteps_shore","gain": -10, "direction": "east",  "critical": true}
  ]
},
"9c": {
  "duration": 110, "sea": -14, "wind": -16,
  "cues": [
    {"at":  8, "sound": "baby_cry",       "gain": -16, "direction": "town",  "critical": false},
    {"at": 20, "sound": "oar_single",     "gain": -13, "direction": "west",  "critical": false},
    {"at": 32, "sound": "night_heron",    "gain": -14, "direction": "east",  "critical": false},
    {"at": 44, "sound": "dog_calm",       "gain": -14, "direction": "town",  "critical": false},
    {"at": 56, "sound": "seabird_flock",  "gain": -14, "direction": "sea",   "critical": false},
    {"at": 70, "sound": "oar_group",      "gain": -11, "direction": "sea",   "critical": true},
    {"at": 88, "sound": "whisper_group",  "gain": -11, "direction": "west",  "critical": true}
  ]
},
"9d": {
  "duration": 90, "sea": -16, "wind": -20,
  "cues": [
    {"at": 10, "sound": "seabird_flock",  "gain": -14, "direction": "sea",   "critical": false},
    {"at": 24, "sound": "baby_cry",       "gain": -16, "direction": "town",  "critical": false},
    {"at": 38, "sound": "oar_single",     "gain": -14, "direction": "west",  "critical": false},
    {"at": 52, "sound": "night_heron",    "gain": -14, "direction": "east",  "critical": false},
    {"at": 65, "sound": "dog_calm",       "gain": -14, "direction": "town",  "critical": false}
  ]
}
```

9c 只有 2 条 critical（对应 threat=1），大量诱饵声先行；9b 5 条 critical 最险（threat=3）；9d 0 条（threat=0，哑鼓夜）。**所有套表不含 `well_cry`。**

---

## 修复六：入夜引言独立段 + 延长 night_entry

**问题定位**：`watch_director.gd` `_enter_night()` 与 night_entry 状态处理

**现状**：night_entry 在 `age >= 5` 跳 `_night()`，5.5 秒 Tween 会被截断；`view.lower` 在其他台词里复用。

**改法**：

**步骤1**：在 `_enter_night()` 末尾，设置完 `view.top_label.text` 之后，追加：

```gdscript
# 入夜引言（view.lower，1秒淡入 → 停留3.5秒 → 1秒淡出；共5.5秒，night_entry延至7秒）
var night_openings: Array = WatchRules.story().get("NIGHT_OPENINGS", [])
var night_idx := run.night - 1
var opening_text := ""
if night_idx >= 0 and night_idx < night_openings.size():
    opening_text = _resolve_opening(night_openings[night_idx])
if opening_text != "":
    view.lower.text = opening_text
    view.lower.modulate.a = 0.0
    var tw := create_tween()
    tw.tween_property(view.lower, "modulate:a", 0.75, 1.0)
    tw.tween_interval(3.5)
    tw.tween_property(view.lower, "modulate:a", 0.0, 1.0)
```

**步骤2**：night_entry 推进条件从 `age >= 5` 改为 `age >= 7`，给引言留足时间（N1 有陈伯语音，自然也够）。

```gdscript
"night_entry":
    view.blackness = .3*(1-clampf(age/1.2,0,1))
    if once("first-night-line",1.0) and run.night == 1: sound.say("chen_night1_01")
    if age >= 7 and sound.speaking.is_empty(): _night()   # 由 5 改为 7
```

**步骤3**：在 `_night()` 函数开头清掉 lower label：

```gdscript
func _night():
    view.lower.text = ""
    view.lower.modulate.a = 1.0  # 重置透明度，防止残留
    _enter("night")
    # …… 原有逻辑不动
```

**步骤4**：新增 `_resolve_opening()` 辅助函数处理 N3 条件文案（N3 引言含「你摇头」，需按第2夜实际归船结果选择）：

```gdscript
func _resolve_opening(text: String) -> String:
    if run.night == 3 and run.history.size() >= 2:
        var n2 := run.history[1]  # 第2夜结算报告
        if n2.get("alarm", false):
            # 第2夜敲了鼓：林成船一事已有声响，改用中性引言
            return "白天，街上有人问昨夜那声鼓。镇子还在，问一问也是本分。"
        # else 保留原文（林成平安归船，你没敲鼓）
    return text
```

---

## 验收标准

1. 任意结局进入 `_end()`：`view.choice_second` 显示对应题记，不出现「这是你的结局，只要你能接受……」
2. `refused` / `abandoned` 结局共3–4页正文后直接黑屏，不追加六页汤和尾声；其余五个结局追加最后三页
3. 晨间账本不显示「信任 70→55（-15）」或「存活 18/20」；负信任段不在未敲夜出现「议论昨晚的鼓响」；`hearth` 结局题记不写死"二十盏"
4. `_resident_reactions()` 在全quiet夜返回 2–3 条，死者不出现，N2 台词不写「林成昨夜那声鼓」
5. MORNING_POOLS 各类追加后条目数：quiet≥16、false-alarm≥9、defended≥8、breach≥8
6. 静止超过12秒，白描独白在默认设置下触发（不依赖 doze 开关），9夜内容不重复
7. 第九夜不再随机排列方向，`well_cry` 不出现，critical 数量符合 threat() 分档
8. 入夜前 view.lower 显示 NIGHT_OPENINGS 引言约5秒，N3 引言按第2夜实际结果选版本；进入 `_night()` 后 view.lower 清空

---

*文档A · 修订版 2026-12-06 · 对照核查意见 A01–A07、X05、X06*
```

