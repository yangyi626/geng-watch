# 《更》Codex 任务单 · 序幕到第一夜结束 v3

> 执行范围：游戏启动 → 标题页 → 背景字幕 → 开场交接 → 接更选择 → 第一夜 → 第一夜早晨 → 第二夜入夜前
>
> **执行原则**
> - 全项目 2D，禁止 3D 场景与 3D 节点
> - 场景画面 = 插画图片（TextureRect + living_art.gdshader），不用代码重新绘制场景
> - 陈伯只有声音，画面里没有任何人物元素
> - 声音设计以"这个场景里真实存在什么声音"为标准，不是叠加音轨

---

## 一、素材清单（执行前先准备齐）

### 已有插画（直接使用，不替换）
| 文件 | 用途 |
|---|---|
| `assets/art/tower_night.jpg` | 标题页、背景字幕、开场交接、第一夜主画面 |
| `assets/art/harbor_dusk.jpg` | 开场交接第3步·听橹 |
| `assets/art/village_dawn.jpg` | 第一夜早晨 |

### 需要额外生成的素材（任务开始前生成）

**更鼓正面图**（`assets/art/drum_ui.png`）
- 用 MiniMax 图片生成
- Prompt：明代更鼓正面，鼓面皮革纹理，鼓身暗红木质，铆钉排列，水墨暗调风格，背景完全透明，正视角，适合叠在夜景背景上作为可点击 UI 元素
- 尺寸：512×512，PNG，背景透明

### 已有音频（直接使用）
| 文件 | 用途 |
|---|---|
| `assets/audio/opening/chen_01_lamp.ogg` | 「这盏灯，留给你。」 |
| `assets/audio/opening/chen_02_sea.ogg` | 「听。这是海浪。潮起潮落，这是平安的声音。」 |
| `assets/audio/opening/chen_03_oar.ogg` | 「西埠有船靠岸。慢而匀，是归家的人。」 |
| `assets/audio/opening/chen_04_stick.ogg` | 「鼓槌，接着。轻敲鼓沿，试试手感。」 |
| `assets/audio/opening/chen_05_duty.ogg` | 「今夜起，这鼓楼交给你了。我今夜陪你守一更。」 |
| `assets/audio/opening/chen_night1_01.ogg` | 「开更了。先听着。」 |
| `assets/audio/opening/chen_night1_02.ogg` | 「海鸟。浪高的时候它们才叫。不是人，不用管。」 |
| `assets/audio/opening/chen_night1_03.ogg` | 「橹声。——慢而匀。你听过了。」 |
| `assets/audio/opening/chen_night1_04.ogg` | 「是威胁吗？（停顿）镇上的狗。不是。——岸边的狗被脚步惊了，叫得急，停不下来。那才要注意。」 |
| `assets/audio/opening/chen_night1_05.ogg` | 「现在，只有你能决定。——敲，还是不敲。」 |
| `assets/audio/opening/chen_morning1_a.ogg` | 「敲了。今夜是平安的。——第一夜，可以。记住这次的感觉。」 |
| `assets/audio/opening/chen_morning1_b.ogg` | 「没敲。今夜确实平安。——忍住了。好。」 |
| `assets/audio/opening/chen_morning1_leave.ogg` | 「第二夜起，我不在了。你自己听。」 |
| `assets/audio/opening/bell.ogg` | 入夜钟声 |

### 需要生成的音效（ElevenLabs，执行前生成）
| 文件 | Prompt | 时长 |
|---|---|---|
| `assets/audio/environment/tower_beam.ogg` | Old wooden beam settling at night, single soft creak, 0.4 seconds, very quiet | 0.4s |
| `assets/audio/environment/tower_flame.ogg` | Oil lamp flame, small flicker and tiny crackle, 0.3 seconds, intimate | 0.3s |
| `assets/audio/environment/harbor_water.ogg` | Water lapping against wooden boat hull, rhythmic, 6 seconds loop | 6s |
| `assets/audio/environment/harbor_rope.ogg` | Mooring rope under tension, single low creak, 0.5 seconds | 0.5s |
| `assets/audio/environment/harbor_plank.ogg` | Wet wooden plank groaning under weight, single sound, 0.4 seconds | 0.4s |
| `assets/audio/environment/dawn_broom.ogg` | Bamboo broom sweeping stone ground, 3 strokes, 2 seconds, distant | 2s |
| `assets/audio/environment/dawn_bucket.ogg` | Wooden bucket set down on stone, single knock, 0.3 seconds | 0.3s |
| `assets/audio/environment/dawn_rooster.ogg` | Single rooster crow, distant, 2 seconds | 2s |
| `assets/audio/clues/seabird_flock.ogg` | Seabirds calling over water, 2-3 birds, 3 seconds, distant | 3s |
| `assets/audio/clues/oar_single.ogg` | Single wooden oar in calm water, slow steady rhythm, 4 seconds | 4s |
| `assets/audio/clues/dog_bark.ogg` | Dog barking 3 times, alert, distant, 2 seconds | 2s |
| `assets/audio/clues/oar_distant.ogg` | Single oar sound, very far away, almost inaudible, 3 seconds | 3s |
| `assets/audio/ui/ui_alert.ogg` | Single soft chime, 0.2 seconds, gentle, like distant wind chime | 0.2s |
| `assets/audio/ui/drum_trial.ogg` | Light wooden drum tap, quiet test strike, 0.5 seconds with short decay | 0.5s |
| `assets/audio/ui/drum_hit.ogg` | Large wooden drum full strike, deep resonant boom, 1 second | 1s |
| `assets/audio/ui/drum_reverb.ogg` | Wooden drum reverb tail, 2 seconds decay, warm resonance | 2s |
| `assets/audio/ui/heartbeat.ogg` | Accelerating heartbeat 60 to 100 BPM, low bass thump, 10 seconds | 10s |

### 已有环境音（Freesound CC0，确认存在）
| 文件 | 用途 |
|---|---|
| `assets/audio/environment/ocean_waves_bed.ogg` | 海浪底层循环 |
| `assets/audio/environment/wind_soft.ogg` | 风声底层循环 |

---

## 二、视觉实现规则

### 插画显示
- 用 `WatchPresentation`（已有）加载三张插画
- 裁切和缩放通过 `shot_anchor`、`shot_scale` 参数控制
- 画面切换用 `_change(name)` 淡入淡出（已有）
- `living_art.gdshader`（已有）负责水面微动、灯光呼吸、鼓面冲击波

### 裁切参数（新增到 WatchPresentation._shot()，phase = "opening" 时）
| 镜头 ID | shot_scale | shot_anchor | 对应插画 |
|---|---|---|---|
| `title` | 1.06 | (0.50, 0.50) | tower_night |
| `lamp` | 1.22 | (0.27, 0.65) | tower_night |
| `sea` | 1.35 | (0.52, 0.38) | tower_night |
| `oar` | 1.45 | (0.28, 0.72) | harbor_dusk |
| `stick` | 1.18 | (0.88, 0.72) | tower_night |
| `watch` | 1.09 | (0.50, 0.42) | tower_night |
| `morning` | 1.07 | (0.51, 0.49) | village_dawn |

### 鼓 UI 元素
- `drum_ui.png` 用 `TextureRect` 加载，叠在 UI 层（`CanvasLayer` 之上）
- 位置：画面底部中央，占屏幕高度约 22%
- 呼吸光效：`Tween` 控制 `modulate.a`，在 0.85 和 1.0 之间，周期 2 秒
- 点击区域：CircleShape2D，半径覆盖鼓面可见区域
- 点击后：`living_art.gdshader` 的 `impact` 参数设为 `clock`，触发波纹扩散

### 画面调暗（接更选择时）
- `ColorRect` 全屏黑色叠层，`modulate.a` 用 Tween 从 0 升至 0.5，0.8 秒内完成
- 不隐藏插画，只叠一层半透明黑

---

## 三、声音实现规则

### 场景声景（每个场景有自己的声音，不叠加无关声音）

**鼓楼内部声景**（tower_night 画面时使用）
- 底层循环：`ocean_waves_bed.ogg`，经过低通滤波（模拟隔墙的闷声），-14dB
- 底层循环：`wind_soft.ogg`，-18dB
- 随机偶发（使用 Timer，随机间隔）：
  - `tower_beam.ogg`：每 40–80 秒随机触发一次，-20dB
  - `tower_flame.ogg`：每 25–50 秒随机触发一次，-22dB
- 聚焦海面时：`ocean_waves_bed.ogg` 音量升至 -8dB，低通滤波解除（声音变清晰）

**港口声景**（harbor_dusk 画面时使用）
- 切换到此场景时，鼓楼声景在 1 秒内淡出
- 底层循环：`harbor_water.ogg`，-10dB
- 随机偶发：
  - `harbor_rope.ogg`：每 15–30 秒，-16dB
  - `harbor_plank.ogg`：每 20–40 秒，-18dB
- `oar_single.ogg` 作为主角声音，-6dB，慢节奏循环（播完停3秒再播）
- 切回 tower_night 时，港口声景在 0.5 秒内淡出，鼓楼声景淡入

**清晨声景**（village_dawn 画面时使用）
- 底层：`ocean_waves_bed.ogg`，-16dB（远处海）
- 随机偶发：
  - `dawn_broom.ogg`：每 20–40 秒，-14dB
  - `dawn_bucket.ogg`：每 30–60 秒，-16dB
  - `dawn_rooster.ogg`：进入早晨场景约 5 秒后触发一次，-12dB

### 第三屏字幕·更鼓声序列
字幕出现后按以下时序播放 `drum_hit.ogg`（不是 `drum_trial.ogg`）：
- +3s：音量 -18dB
- +7s：音量 -14dB
- +11s：音量 -10dB
- +15s：音量 -6dB
- +18s：音量 0dB，同时 `living_art.gdshader` 的 `impact` 触发一次（画面轻微震动感）

每次间隔不是精确均匀，+3/+7/+11/+15/+18 有 ±0.3 秒随机偏移，模拟真人敲鼓节奏。

### 敲鼓瞬间（正式）
1. 点击鼓面
2. 所有音轨瞬间静音（-80dB，0.05秒内）
3. `drum_hit.ogg` 以 0dB 播放
4. `drum_reverb.ogg` 接续播放
5. 0.5 秒后环境音在 2 秒内缓慢恢复至 -14dB

---

## 四、逐步流程

### 步骤 1：启动加载

- 画面：纯黑屏，中央更鼓剪影（用 `draw_arc`/`draw_line` 代码绘制线条轮廓，不用图片），进度条从左向右
- 声音：`ocean_waves_bed.ogg` 从 -80dB 在 3 秒内淡入至 -16dB（鼓楼内部的闷海浪）
- 加载完成后淡入标题页

---

### 步骤 2：标题页

- 画面：`tower_night.jpg`，镜头 ID `title`，shader 活跃
- 声音：鼓楼内部声景（闷海浪 + 风 + 偶发木梁/灯芯）
- UI：
  - 中央：「更」（大字，暖白色宋体）
  - 下方四个文字按钮：入 夜 / 继 续（有存档时）/ 设 置 / 退 出
  - 「入夜」周围：暖琥珀色呼吸光晕，Tween 控制，周期 2 秒
  - 右下角（仅首次启动）：「Space 可跳过对话与过场」，透明度 40%，5 秒后 Tween 淡出

---

### 步骤 3：背景字幕段

右下角全程显示「跳过 ⌴」（触屏：「跳过 ▸」）。按下后 0.3 秒淡出，直接跳到「步骤 5·递鼓槌」（跳过必须完成试鼓才能继续）。

画面：`tower_night.jpg`，镜头 ID `title`（不移动），shader 持续活跃。
声音：鼓楼内部声景持续。

**第一屏**（12 秒）
- 字幕：「明 · 洪武二十年」，2s 淡入，停 7s，2s 淡出
- 声音无变化

**第二屏**（12 秒）
- 字幕：「东南沿海，倭患方烈。\n一座卫所，兵力不足。」，同上节奏
- 声音：风声轻微上升 2dB

**第三屏**（20 秒）
- 字幕：「守夜的，只剩一个人。」2s 淡入，停 2s，然后「他唯一的凭据，是耳朵。」2s 淡入，两行一起停 12s，2s 淡出
- 声音：更鼓声序列（见第三节·更鼓声序列），第18秒最后一声 0dB，shader impact 触发

**第四屏**（等待玩家点击）
- 字幕三行依次出现，间隔 1.5 秒：
  - 「九夜。」
  - 「一面鼓。」
  - 「一座镇子。」
- 最后一行出现后 1 秒，暖琥珀色呼吸光晕出现，光晕下方：「轻触，开始」（透明度随光晕同步呼吸）
- 超过 8 秒未点击：每隔约 10 秒播放 `ui_alert.ogg`，-20dB
- 玩家点击：光晕涟漪扩散消失（0.3s），`drum_trial.ogg` -10dB，进入步骤 4

---

### 步骤 4：开场交接

右下角全程「跳过 ⌴」。跳过时直接到步骤 5·递鼓槌。

**第 1 步：灯下**（0:00–0:18）

- 画面：镜头切换到 ID `lamp`，8 秒内通过 Tween 完成 shot_scale 和 shot_anchor 变化
- 声音：`ocean_waves_bed.ogg` 保持 -14dB（闷），`wind_soft.ogg` -18dB，偶发 `tower_flame.ogg`
- 播放 `chen_01_lamp.ogg`（「这盏灯，留给你。」）
- 语音结束后静默约 2 秒，自动进入下一步

---

**第 2 步：听海**（0:18–结束由玩家控制）

- 画面：镜头切换到 ID `sea`，1 秒内完成
- 声音：`ocean_waves_bed.ogg` 在 2 秒内升至 -8dB，低通滤波解除（声音变清晰），加入轻微水鸟一声（`seabird_flock.ogg` 仅一次，-14dB）
- 播放 `chen_02_sea.ogg`（「听。这是海浪。潮起潮落，这是平安的声音。」）
- 语音结束后，海浪保持清晰循环
- **交互按钮出现**（画面底部，半透明暖白色）：
  - 「再听一遍」→ `ocean_waves_bed.ogg` 重置到高音量循环一遍（约 8 秒）
  - 「我听清了」→ 播放 `chen_02_sea.ogg` 最后一句附件 `chen_02_sea_end.ogg`（「记住它。」），然后 1 秒后进入下一步

> `chen_02_sea_end.ogg` 需新增生成：台词「记住它。」，陈伯音色，约 1.5 秒

---

**第 3 步：听橹**（由第 2 步完成触发）

- 画面：淡出 0.5 秒，切换到 `harbor_dusk.jpg`，镜头 ID `oar`
- 声音：鼓楼声景淡出，港口声景淡入（harbor_water / harbor_rope / harbor_plank），`oar_single.ogg` 以 -6dB 开始慢节奏循环
- UI：方向标签「◀ 西埠」出现，透明度 50%
- 播放 `chen_03_oar.ogg`（「西埠有船靠岸。慢而匀，是归家的人。」）
- **交互按钮**：
  - 「再听一遍」→ `oar_single.ogg` 从头播放
  - 「我听清了」→ 进入下一步（不另外播台词）

---

**第 4 步：递鼓槌**（由第 3 步完成触发 / 跳过时直接到此）

- 画面：切回 `tower_night.jpg`，镜头 ID `stick`
- 声音：港口声景淡出，鼓楼声景淡入
- UI：`drum_ui.png` 出现在画面底部中央，呼吸光效；下方浮字「轻触鼓沿，试试手感」（3 秒后淡出）
- 播放 `chen_04_stick.ogg`（「鼓槌，接着。轻敲鼓沿，试试手感。」）
- **等待玩家点击鼓**（无法跳过此步）：
  - 鼓面 shader impact 触发，波纹扩散
  - `drum_trial.ogg` -8dB 播放
  - 1 秒后自动进入下一步
- 若 8 秒未点击：鼓 UI 轻微左右晃动一次（Tween position offset ±4px，0.4s），继续等待

---

**第 5 步：交接**（由第 4 步完成触发）

- 画面：镜头切换到 ID `watch`，1 秒内完成
- 声音：鼓楼声景，海浪恢复至 -12dB
- 播放 `chen_05_duty.ogg`（「今夜起，这鼓楼交给你了。我今夜陪你守一更。」）
- 语音结束后 1 秒，进入接更选择

---

### 步骤 5：接更选择

- 画面：`tower_night.jpg` 镜头 ID `watch`，`ColorRect` 半透明黑叠层在 0.8 秒内升至 alpha 0.5
- 声音：海浪降至 -18dB
- 字幕依次出现（每句淡入 1.5 秒，停 2 秒）：
  - 「更夫。九夜之后换防。」
  - 「这九夜，这一镇子里的人，就交给你了。」
  - 「你，接不接？」
- 最后一句出现 1 秒后，选项出现：「我 接 。」 　「我 不 接 。」

**选「我接」**：
- 叠层 alpha 在 0.8 秒内降至 0（画面恢复亮度）
- 字幕淡出，出现「守望，从今夜开始。」停 2 秒淡出
- 进入步骤 6·第一夜

**选「我不接」**：
- 叠层保持，字幕逐句出现（每句停 3 秒）：
  - 「你没有接更。」
  - 「海会照常涨落。镇子会照常过日子。」
  - 「只是今夜起，鼓楼上的灯，是陈伯自己点的。」
  - 「*那人不会是你。*」（斜体）
- 最后一句停 4 秒后，右下角出现「回到标题 ⌴」
- 存档记录 `refused_first = true`
- 返回标题页

---

### 步骤 6：第一夜

**入夜（约 15 秒）**

- 画面：叠层 alpha 降至 0，镜头保持 `watch`，shader 活跃
- 声音：`bell.ogg` -10dB 单击（3 秒余韵），鼓楼声景恢复（闷海浪 + 风 + 偶发木梁/灯芯）
- UI 出现：
  - 左上：「一更　第一夜 · 初更」，暖金色，透明度 80%
  - 右上：倒计时环，白色，90 秒
  - 画面中央：方向标签「▲ 海面」，暗淡，透明度 50%
  - 底部中央：`drum_ui.png`，呼吸光效，**初始状态 disabled**（透明度降低，不可点击）
- 播放 `chen_night1_01.ogg`（「开更了。先听着。」）

**本夜不可跳过。**

---

**线索 1：海鸟（约入夜后 15 秒）**

- 触发：`seabird_flock.ogg` -10dB 播放
- 方向标签「▲ 海面」金色脉动一次（0.4 秒）
- 玩家可点击标签聚焦：海浪声升至 -8dB（变清晰），海鸟声重播
- 交互按钮出现：「再听一遍」／「我听清了」
  - 「再听一遍」→ `seabird_flock.ogg` 重播
  - 「我听清了」→ 播放 `chen_night1_02.ogg`（「海鸟。浪高的时候它们才叫。不是人，不用管。」），播完后按钮消失，等待线索 2

---

**线索 2：单橹声（约入夜后 35 秒）**

- 触发：`oar_single.ogg` -8dB 播放
- 方向标签金色呼吸式亮起（停在亮态）
- 交互按钮：「再听一遍」／「我听清了」
  - 「再听一遍」→ `oar_single.ogg` 重播
  - 「我听清了」→ 播放 `chen_night1_03.ogg`（「橹声。——慢而匀。你听过了。」），按钮消失

---

**线索 3：犬吠（约入夜后 55 秒）**

- 触发：`dog_bark.ogg` -8dB 播放（3 声停顿 2 声节奏）
- 方向标签金色闪一次后恢复暗态
- 交互按钮：「再听一遍」／「我听清了」
  - 「再听一遍」→ `dog_bark.ogg` 重播
  - 「我听清了」→ 陈伯沉默 5 秒，然后播放 `chen_night1_04.ogg`（「是威胁吗？（停顿）镇上的狗。不是。——岸边的狗被脚步惊了，叫得急，停不下来。那才要注意。」），按钮消失

---

**线索 4：远处橹声（倒计时剩约 35 秒）**

- 触发：`oar_distant.ogg` -14dB 播放，只播一次，不重复
- 方向标签轻闪一次后恢复暗态
- 鼓楼内部所有声音压至 -22dB，持续 4 秒（给玩家在安静中判断）
- 交互按钮：**只有「我听到了」**（没有再听一遍，这条只响一次）
  - 点击后：陈伯沉默 3 秒，播放 `chen_night1_05.ogg`（「现在，只有你能决定。——敲，还是不敲。」），按钮消失
- 鼓 UI 变为 enabled（透明度恢复正常，可以点击）

---

**决断阶段（倒计时最后 20 秒）**

- 倒计时环颜色从白色渐变为橙黄色
- `heartbeat.ogg` 从 -20dB 开始随倒计时渐强至 -10dB
- 鼓 UI 呼吸加快（周期从 2 秒缩为 1 秒）
- 鼓沿出现缓慢转动虚线（Shader 或 `_draw()` 实现）
- 画面底部短暂浮字（5 秒后淡出）：「敲鼓」　「等天亮」

**玩家点击鼓（敲鼓）**：执行第三节「敲鼓瞬间」流程，然后进入长夜（黑屏，「长夜」二字浮现 3 秒），今夜平安，无援军，5 秒后天亮。

**玩家不点击（撑到倒计时归零）**：心跳停，海浪声在 10 秒内升至 -8dB，画面左侧边缘出现鱼肚白渐变（`ColorRect` 渐变，10 秒内扩散），天亮。

---

### 步骤 7：第一夜早晨

- 画面：`village_dawn.jpg` 淡入（1 秒），镜头 ID `morning`
- 声音：清晨声景淡入（见第三节），约 5 秒后 `dawn_rooster.ogg` 触发一次
- 音乐：`music_morning_peace.ogg`（古琴竹笛，20 秒，从 -80dB 在 3 秒内淡入至 -12dB）

**结算账本**（叠在画面上，半透明暖米色背景卡片）：

若前夜敲了鼓（空敲）：
```
第一夜 · 初更
你敲了鼓。今夜平安。
镇上有人被惊醒，少睡了半夜。

信任  70 → 67（−3）
存活  20 / 20
```
播放 `chen_morning1_a.ogg`

若前夜未敲（平安等天亮）：
```
第一夜 · 初更
你没有敲鼓。今夜平安。

信任  70 → 72（+2）
存活  20 / 20
```
播放 `chen_morning1_b.ogg`

---

**石头事件**（账本显示完后，账本消失，出现叙事卡片）：

叙事文字：
> 一个少年躲在鼓楼柱后，手指在衣角上敲着什么。
> 你回头，他急忙把手藏到背后。

选项（两个等大按钮，无高亮无推荐）：
- 「让他敲一下鼓沿」→ stone_progress = 1，传承线开启
- 「让他先回家睡觉」→ 传承线关闭，本局不再出现

---

**陈伯离开**（石头事件结束后）：

播放 `chen_morning1_leave.ogg`（「第二夜起，我不在了。你自己听。」）

声音：脚步声（`assets/audio/environment/footsteps.ogg`）从画面内向画面外渐弱（Pan 从 0 到 -1，音量从 -6dB 到 -20dB，5 秒内完成）

音乐在 8 秒内淡出至 -80dB。鼓楼声景缓慢恢复（闷海浪 -16dB，风 -20dB）。

---

### 步骤 8：第二夜入夜前

- 叙事卡片替换为：
  - 大字：「第二夜 · 海面有声」
  - 小字（透明度 50%）：「今夜起，只有你。」
- 2 秒后出现按钮：「入　夜」
- 玩家点击，进入第二夜正式聆听阶段
- **教学结束。第二夜起，屏幕上不再出现任何提示文字。**

---

## 五、跳过键规则（全程统一）

| 位置 | 可跳过内容 | 跳过目标 | 键位 |
|---|---|---|---|
| 背景字幕段 | 全部字幕 | 步骤 4·第 4 步·递鼓槌 | Space / 触屏按钮 |
| 开场交接 | 第 1–3 步 | 第 4 步·递鼓槌（必须完成试鼓） | Space / 触屏按钮 |
| 第一夜 | **不可跳过** | — | — |
| 第一夜早晨 | 账本显示 | 石头事件 | Space |
| 结局 | **第一次不可跳过** | — | — |

跳过时音频在 0.3 秒内淡出（防炸耳），画面直接切到目标。

---

## 六、存档规则

- 仅在以下时刻自动存档：石头选择完成后、第二夜入夜前
- 夜晚中途退出 = 该夜重来（符合"长夜不可回头"设计）
- 存档内容：夜数、信任值、人命账本、石头进度、refused_first 标记

---

## 七、新增语音文件

需要额外生成一个：

| 文件 | 台词 | 参数 |
|---|---|---|
| `assets/audio/opening/chen_02_sea_end.ogg` | 「记住它。」 | 男声，58岁，沙哑低沉，尾音下沉，语速慢 |

---

*版本：v3 · 2026-12-04*
*范围：游戏启动到第二夜开始前*
*执行模型：Codex*
