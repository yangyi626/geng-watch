# 《更》导演级全剧本 v6

> 定位：这不是游戏设计文档，这是一部分镜剧本。每一秒、每个声音、每行字都已规定。Codex 只执行，不做任何设计判断。
>
> **魂（feel）**：用极致的声画讲守望。声音有暗喻，画面有留白，选择拷问人性，最后揭示九夜是一辈子。

---

## 〇、总铁律（Codex 必须遵守）

1. **全项目 2D**。禁止 3D 节点、3D 场景。
2. **禁止用代码拼画面、禁止 SVG 拼场景**。场景 = 插画图片（已有三张）+ AI 生成图片/视频。代码只做：时间轴、淡入淡出、粒子光效、shader 微动、UI。
3. **画面里永远没有人**。人物只存在于声音和文字里。
4. **声音按"这个场景里真实存在什么"设计**，每种环境音都有暗喻（见各夜标注）。
5. 规格里写了的时刻、音量、文字，逐项执行，不自行增删。

---

## 一、开场（点「入夜」→ 出现「我接。」「我不接。」）

### 1.1 黑屏字幕（约40秒）

全纯黑，无任何画面。右下角常驻「跳过 ⌴」，跳过直接到 1.1e 光晕处。

**1.1a 主音乐起（0–1.5秒）**
- 0.0s：纯黑，无声
- 0.0s 起：主背景音乐 `main_theme.ogg` 从 -60dB 淡入，1.5s 到 -14dB 稳定
- 情绪：苍凉、克制、有坚守感（Suno 生成，见素材表）

**1.1b 第一行字（2–10秒）**
- 2.0s：文字「明 · 洪武二十年」开始**逐字渐显**，每个字 0.4s 淡入，共 6 字符约 2.4s 显完
- 字色暖白 #E8DFC8，居中，仿古印刷体
- 文字渐显同时进入两个环境音：海浪（-14dB）+ **风吹门框**（`wind_door.ogg`，-16dB，悠长的木头吱呀）
- 文字完整后停 3s，淡出 1s
- **文字淡去后：风吹门框独奏一句**——只有 `wind_door.ogg` 清晰响一次（2s，-10dB），其余声音压低
- 暗喻：开国之初，功臣的血还没干，风声里都是不安

**1.1c 第二页文字（12–22秒）**
- 12.0s：两行同时淡入（1.5s）：
  - 「东南沿海，倭患方烈。」
  - 「一座卫所，兵力不足。」
- 停 5s，淡出 1.5s
- 声音：主音乐 + 海浪 + **兵器碰撞**（`weapons_distant.ogg`，-14dB，断续两三次，闷、冷）——**没有风吹门框**
- 暗喻：兵器声 = 倭寇猖獗，刀兵之灾悬在海平线上

**1.1d 三词三鼓（24–31秒）**
- 24.0s：「九夜。」出现（0.5s 淡入），**同帧鼓声** `drum_far.ogg` -18dB
- 25.7s：「一面鼓。」出现，鼓 `drum_mid.ogg` -12dB
- 27.4s：「一座镇子。」出现，鼓 `drum_near.ogg` -6dB
- 29.1s：一行稍大的字淡入：**「这，叫守望。」**，鼓 `drum_hit.ogg` 0dB，全重量
- 暗喻：九夜（时间）、一面鼓（武器）、一座镇子（人）——守望就是用时间做武器去守人

**1.1e 骤停 → 光晕（31秒起）**
- 31.0s：**所有声音硬切静音**（0.1s 内），包括主音乐
- 31.0–32.0s：一秒近乎绝对的静（只留 -30dB 极远海声）
- 32.0s：光晕出现——暖琥珀色 #C89B5A，中心实心圆（屏幕宽4%），外扩2–3圈，呼吸周期2s
- **同时响起呼吸灯的声音**：`breathing_light.ogg`（很轻很暖的随呼吸明灭的嗡鸣，-20dB，与光晕同步呼吸）
- 光晕下方：「轻触，开始」，透明度随光晕同步呼吸（峰60% 谷30%）
- 超 8s 未点击：每 10s 一声 `ui_alert.ogg` -20dB

**1.1f 点击光晕**
- 光晕 0.3s 涟漪扩散消失；「轻触，开始」0.2s 淡出
- `drum_trial.ogg` -10dB
- **鼓楼画面浮现**：`tower_night.jpg` 的 TextureRect modulate.a 0→1，Tween 2s；黑层同步降 0；`living_art.gdshader` 激活
- 主音乐在 2s 内交叉淡化成更低的夜曲底（-20dB，或直接淡出只留环境）

### 1.2 开场交接（约70秒，可跳过）

画面：`tower_night.jpg`，镜头只做裁切/缩放。陈伯只有声音。右下角「跳过 ⌴」，跳过直接到第4步·递鼓槌。

**第1步 灯下（0:00–0:18）**
- 镜头：画布 8s 内放大 15%，聚焦左下暖光区域
- 播 `chen_01_lamp.ogg`「这盏灯，留给你。」
- 语音后静 2s

**第2步 听海**
- 镜头上移聚焦海面月光带
- 海浪 2s 内升至 -8dB、解除低通（变清晰）
- 播 `chen_02_sea.ogg`「听。这是海浪。潮起潮落，这是平安的声音。」
- 交互按钮：「再听一遍」（海浪高音量重放 8s）／「我听清了」→ 播 `chen_02_sea_end.ogg`「记住它。」→ 下一步

**第3步 听橹**
- 切 `harbor_dusk.jpg`（0.5s 过渡），港口声景：`harbor_water.ogg` -10dB + 偶发系船绳
- `oar_single.ogg` -6dB 慢节奏循环（播完停3s再播）
- 播 `chen_03_oar.ogg`「西埠有船靠岸。慢而匀，是归家的人。」
- 交互：「再听一遍」／「我听清了」
- **只教归船，不提威胁声音**

**第4步 递鼓槌（跳过落点，不可跳）**
- 切回 `tower_night.jpg`，镜头聚焦右下鼓区
- `drum_ui.png`（MiniMax 生成，透明底）出现在底部中央，呼吸光效
- 播 `chen_04_stick.ogg`「鼓槌，接着。轻敲鼓沿，试试手感。」
- **等待点击鼓**：shader impact 波纹 + `drum_trial.ogg` -8dB → 1s 后下一步
- 8s 未点击：鼓 UI 左右晃一次（±4px，0.4s）

**第5步 交接**
- 镜头回海面方向
- 播 `chen_05_duty.ogg`「今夜起，这鼓楼交给你了。我今夜陪你守一更。」

### 1.3 接更选择（本剧本终点）

- 画面压暗：ColorRect 黑叠层 0.8s 升至 alpha 0.5
- 字幕依次（每句淡入1.5s 停2s）：
  - 「更夫。九夜之后换防。」
  - 「这九夜，这一镇子里的人，就交给你了。」
  - 「你，接不接？」
- 1s 后选项出现：**「我 接 。」　　「我 不 接 。」**
- 后续逻辑见结局节（「那人不是我」）

---

## 二、夜晚通用系统

### 2.1 时长
安静夜 50–70s，事多之夜 100–120s，逐夜规定见第四节。

### 2.2 声景（按场景真实存在）
- **鼓楼内**：海浪挂低通（cutoff 1200Hz，隔墙闷声）-14dB；风 -18dB；偶发木梁 `tower_beam.ogg`（40–80s 间隔）、灯芯 `tower_flame.ogg`（25–50s 间隔）
- 聚焦海面：海浪升 -8dB、解除滤波
- 声音暗喻表（贯穿九夜）：
  - 风吹门框 = 开国血洗的不安
  - 兵器碰撞 = 倭患
  - 婴儿啼哭 = 镇子的血脉（你守的就是这些）
  - 犬吠两声即停 = 镇子在呼吸
  - 犬吠急而不停 = 岸边有脚步（陈伯第一夜教的）
  - 慢橹 = 归人；多橹错拍 = 船队
  - 更漏滴 = 时间本身在走

### 2.3 聚焦与重听
- 点方向标签 = 聚焦（该方向声音清晰、其余 -3dB）
- 已出现的线索可无限次点标签重听
- **敲鼓每夜只有一次，不可撤销**

### 2.4 打瞌睡系统（安静夜的压力来源）
- 鼠标/键盘无输入 15s 起：画面四周暗角收拢 + 全画面缓慢模糊（8s 到最深），环境音同步发闷
- 模糊到最深（约23s 无输入）：**错过一条线索**——账本记「（那阵声音来的时候，你睡着了。）」，该线索不可重听
- 任意输入：一声短促吸气 `sharp_inhale.ogg`，画面瞬间恢复，中央淡入一行小字「别睡着。」2s 消失
- 每夜最多错过 1 条（不叠加惩罚）
- 暗喻：守望最难敌的敌人是困、是无事发生

### 2.5 月光系统（每局限3次）
- 触发：玩家在某方向标签上悬停/反复切换 ≥3s（系统判定"疑惑"）
- 屏幕右下浮现极淡的月亮标记，一次性提示：「月亮还醒着。（点击，借一次光）」
- 点击：消耗 1 次，该方向被月光照 3s——该方向声音**干净完整重放一遍**，可听清真伪
- 用后一行小字：「月光移开了。剩下的，靠耳朵。」
- 3 次用完，月亮标记不再出现
- 暗喻：天只帮你三次，守望终究是人的事

### 2.6 彩蛋文本表（每夜每类最多触发一次）
| 触发条件 | 文本（依次淡入淡出） |
|---|---|
| 无操作 12s（夜晚） | 「太无聊了是吧。」→「大部分的夜晚，都是这样的。」→「可是你不知道，今夜是哪一种。」 |
| 鼠标急促乱晃（3s 内换向5次） | 「风没变。海没变。/ 稳住。」 |
| 第8夜无操作 12s | 「什么都没有发生。/ 这也是守望的一种。」 |
| 连续两夜未敲且皆平安 | 「你开始分得清，安静和死寂。/ 这是好事。」 |

---

## 三、九夜逐夜剧本

### 第一夜 · 初更（教学夜，70s，仅海面方向开放）

**声景（鼓楼内）**：海浪闷声 -14dB；灯芯 -22dB 偶发；无风

**流程**：陈伯全程陪（声音，不出现在画面），见 1.2 开场交接·第5步后延续

线索时序：
- 15s：海鸟 `seabird_flock.ogg` -10dB；标签金色脉动
  - 交互：「再听一遍」／「我听清了」→ 陈伯：「海鸟。浪高的时候它们才叫。不是人，不用管。」
- 35s：单橹 `oar_single.ogg` -8dB（和开场听橹是同一种，玩家有参照）
  - 交互：「再听一遍」／「我听清了」→ 陈伯：「橹声。——慢而匀。你听过了。」
- 55s：犬吠 `dog_calm.ogg` -8dB（3声停2声）
  - 交互：「再听一遍」／「我听清了」→ 陈伯沉默5s：「是威胁吗？（4s停）镇上的狗。不是。——岸边的狗被脚步惊了，叫得急，停不下来。那才要注意。」
- 65s：远橹 `oar_distant.ogg` -14dB，只响一次不重复；鼓楼所有声音压至 -22dB 持续4s
  - 交互：只有「我听到了」→ 陈伯文字回应：「这橹声慢，今夜平安。先记住它。明夜起，敲还是不敲，都由你自己。」不再播放旧的“现在，只有你能决定”录音。
  - 陈伯第一晚全程陪守，玩家尝试点击鼓面、触屏或按Space时，他会按住举槌的手腕：「慢着。你这一敲，全村的人都得起来。先听清楚，别急着落槌。」鼓槌停在鼓面上方，不响、不触发村民惊醒、不记作虚警。重复尝试给予简短劝阻，演出期间连按不重启。
  - 开场陈伯允许的轻敲鼓沿试手保留；正式报警从第二夜开始交给玩家。劝阻文字淡入淡出、暂停期间冻结，播放中的教学语音自然结束，线索钟等待劝阻结束，不抢走后续教学。

**收更**：第一晚由陈伯把关，最后提示「继续听海／不敲鼓，收更E」。此前的第一夜独立误报警/居民惊醒演出不再由正常玩法触发；历史记录与规则工具保留兼容。
- 尝试敲鼓：被陈伯拦住，保持未报警，不扣信任、不提前结算。实际交棒从第二夜开始。
- 不敲：倒计时归零，海浪10s升至-8dB，画面左侧鱼肚白渐变，天亮。信任 70→72（+2）

**早晨事件**（见早晨系统）+ 石头第一次出现

---


### 第二夜 · 归船（平安夜·陷阱，90s，海面+西埠）

**真相**：林成归船（平安，正确决策=不敲）
**鼓 UI**：全程可用（第二夜起入夜即可敲）

**入夜**
- -5.0s：钟声 `bell.ogg` -10dB，余韵3s
- -2.0s：无台词（陈伯不在了。钟声之后只有海——玩家会察觉）
- 0.0s：倒计时环亮（白色，90s）；声景：海浪 -14dB（挂低通）+ 风 -18dB

**0–9s：纯环境**
- 4.0s：`tower_flame.ogg` -22dB（灯芯一次）
- 这9s是"独自守夜"的第一次真实体验

**10.0s：线索1 · 远处单橹（西埠）**
- 10.0s：`oar_single.ogg` -12dB，4s一划，慢节奏
- 10.0s：「◀ 西埠」标签呼吸式亮起，停在亮态
- 第二夜起线索无「我听清了」按钮，玩家自己判断；点标签可重听

**20.0s：线索2 · 婴儿啼哭（城里）**
- 20.0s：`baby_cry.ogg` -14dB，断续3声约4s
- 「▼ 城里」标签亮（背景生活声，不可聚焦为主方向）
- 暗喻：你守的就是这些
- 35.0s：婴啼第二阵（-14dB，5s），叠入 `hush_voice.ogg` -16dB
- 45.0s：婴啼渐止

**30.0s：线索1发展 · 橹声渐近**
- 30.0s：`oar_single.ogg` 升至 -8dB（慢、匀、稳——归船特征）
- 30.5s：`man_cough.ogg` -14dB（归人低咳一声）
- 32.0s：`harbor_plank.ogg` -18dB（船板轻响）
- 此刻证据：慢橹+人声+船板——全指向归人，玩家不知道

**50.0s：环境插曲**
- 50.0s：`dog_calm.ogg` -16dB（镇狗两声即停，被归船惊了一下）
- 55.0s：`tower_beam.ogg` -20dB（木梁一声）

**65.0s：线索3 · 靠岸**
- 65.0s：`harbor_rope.ogg` -14dB（系船绳，紧）
- 65.5s：`harbor_water.ogg` -12dB（水拍船身，持续到夜末）
- 66.0s：橹声停（靠岸，不再划）
- 67.0s：`footsteps_gravel.ogg` -16dB（4步，向镇子方向，渐远至-24dB）
- 西埠标签60s→70s渐暗

**70–90s：收尾安静**
- 海浪 -14dB，水拍船身 -12dB，风 -18dB
- 80.0s：`door_open.ogg` -20dB（归人到家，一声）

**倒计时最后20s（70s起）**：通用心跳系统

**决断**：

**敲鼓（错误）**：
- 通用敲鼓流程（静音→0dB鼓→白闪→黑屏「长夜」）
- +1s：绝对静
- +2s：`door_open.ogg` ×3（-12dB，间隔0.8s）
- +4s：`footsteps_gravel.ogg` -10dB，10s
- +6s：`crowd_night.ogg` -14dB，断续
- +8s：画面码头方向浮起十余个橙色光点（GPUParticles2D，光点，无人形），轻微晃动
- +12s：`fisherman_who.ogg`（37岁粗嗓，茫然）：「谁……谁啊？」
- +14s：文字叠出：「火把照亮了码头。是林成。/ 他举着手，眯眼挡着光。/ 有人在笑，有人在骂。」
- +20s：光点3s熄灭，脚步散去
- 信任 -8；早晨：林嫂摊没开

**不敲（正确）**：通用天亮流程；信任 +2；早晨：林嫂多一勺，没说话，只是笑了

---

### 第三夜 · 婴啼（平安夜·练习，70s，全4方向）

**真相**：平安，0威胁。全夜只有生活声。
**本夜核心**：月光系统教学（免费1次）；打瞌睡风险最高

**入夜**
- -5.0s：钟声 -10dB
- 0.0s：倒计时环（白色，70s）；声景：海浪 -16dB（比前两夜更闷），风 -20dB

**0–14s：极静开场**
- 海浪 -16dB，风 -20dB
- 8.0s：`tower_flame.ogg` -22dB
- 打瞌睡系统从0s计时（本夜没有任何引导声，第一秒就可能触发）

**15.0s：线索1 · 婴儿啼哭（城里）**
- 15.0s：`baby_cry.ogg` -12dB，5s断续
- 「▼ 城里」标签亮（本夜城里可聚焦——扩展教学）
- 25.0s：`hush_voice.ogg` -16dB（低哄）
- 30.0s：婴啼渐止（`baby_cry.ogg` volume Tween -12dB→-30dB，6s）

**35.0s：线索2 · 夜鹭（东礁）**
- 35.0s：`night_heron.ogg` -14dB，单声，1s
- 「▶ 东礁」标签轻闪一次

**50.0s：线索3 · 远处系绳（西埠）**
- 50.0s：`harbor_rope.ogg` -20dB，0.5s，极远
- 「◀ 西埠」标签轻闪一次

**月光系统免费教学（本夜特有）**
- 触发：玩家在任意方向标签悬停/反复切换 ≥3s
- 右下浮现月亮标记 + 文字：「月亮还醒着。（点击，借一次光）」
- 点击：**本夜不消耗配额**（教学），月光效果：画面叠一层冷白（ColorRect #F0F4F4，alpha 0.15，Tween 3s淡入淡出），该方向声音干净重放一遍
- 结束小字：「月光移开了。剩下的，靠耳朵。」
- 第四夜起正常消耗3次总配额

**彩蛋触发**：12s无操作（本夜几乎必触发）→「太无聊了是吧。」→「大部分的夜晚，都是这样的。」→「可是你不知道，今夜是哪一种。」

**倒计时归零 → 天亮**

**敲鼓**：
- 通用流程后：`baby_cry_harder.ogg` -10dB，8s
- 文字：「把娃惊着了。」信任 -6

**不敲**：信任 +2；早晨文字：「谁家的娃昨夜哭了两阵。今早见着，眼睛还肿着。」

---

### 第四夜 · 初敌（威胁夜，110s，全4方向）

**真相**：倭寇小股来袭（正确决策=敲鼓）
**视觉**：暗角比前三夜重5%（ColorRect 暗角 alpha 0.05→0.10）

**入夜**
- -5.0s：钟声 -10dB
- 0.0s：倒计时环（白色，110s）；声景：海浪 -14dB，风 -18dB

**0–9s：安静**
- 4.0s：`tower_beam.ogg` -20dB

**10.0s：线索1 · 远橹（预警）**
- 10.0s：`oar_distant.ogg` -12dB，3s，只播一次
- 「▲ 海面」标签轻闪一次
- 15–24s：海浪 -14dB，刻意留白——远橹之后什么都没有，像是错觉

**25.0s：线索2 · 多橹错拍（关键证据）**
- 25.0s：`oar_group.ogg` -8dB（多支橹，节奏错拍，持续——和N1/N2单橹截然不同）
- 25.0s：「▲ 海面」标签金色脉动（L2级关键线索信号）
- 海浪自动 duck -6dB（让出空间）
- 播放模式：5s错拍，停2s，再5s（判断水道的节奏）

**35.0s：线索3 · 铁器**
- 35.0s：`weapons_distant.ogg` -8dB，两声碰撞，间隔1.5s
- 标签持续金色
- 铁器+多橹同时存在，第一次出现威胁组合

**45.0s：线索4 · 东礁犬吠急促（陈伯N1的话应验）**
- 45.0s：`dog_frantic.ogg` -8dB，急促不停，6s
- 「▶ 东礁」标签亮起脉动
- 应验：「岸边的狗被脚步惊了，叫得急，停不下来。那才要注意。」

**60.0s：线索5 · 低语**
- 60.0s：`whisper_group.ogg` -10dB，海面，3s
- 标签金色持续

**85.0s：线索6 · 上岸脚步**
- 85.0s：`footsteps_shore.ogg` -8dB，4–5步停
- 此刻是最后决断窗口

**倒计时最后20s（90s起）**：心跳 -18dB→-8dB，暗角再加重5%

**敲鼓（正确）**：
- 通用流程 + 声音战斗（鼓声余韵后0.5s静，然后：`shout_defense.ogg` -8dB + `weapons_close.ogg` -6dB + `footsteps_running.ogg` -8dB + 村民响应鼓点 -10dB，8s渐弱）
- 文字：「那夜的事，没人说得清。/ 只知道天亮时，墙上的人都还活着。」
- 信任 +5；早晨（若信任≥40）陈伯：「昨夜的事，镇上人后怕。可没人知道，如果那声鼓没响——」

**不敲（错误）**：
- 天亮，早晨名单逐条出现（3–5人，每条间隔1.5s）；信任 -15
- 早晨画面：`village_dawn.jpg` + 冷色叠层（ColorRect #2A3540 alpha 0.25）

---

### 第五夜 · 潮落（喘息夜，60s，全4方向）

**真相**：平安，唯一"疑点"是30s闷响（真相：礁石撞浪）

**入夜**
- -5.0s：钟声 -10dB
- 0.0s：倒计时环（白色，60s）；声景：海浪 -15dB，风 -20dB

**0–11s：纯静**
- 海浪 -15dB

**12.0s：彩蛋（本夜几乎必触发）**
- 12.0s 无操作：「太无聊了是吧。」（淡入2s，停3s，淡出2s）
- 19.0s：「大部分的夜晚，都是这样的。」（同节奏）
- 26.0s：「可是你不知道，今夜是哪一种。」（同节奏）

**20.0s：环境**
- 20.0s：`tower_flame.ogg` -22dB

**30.0s：唯一疑点 · 礁石闷响**
- 30.0s：`muffled_boom.ogg` -18dB，2s，低沉模糊
- 「▲ 海面」标签轻闪一次
- 玩家点标签重听——那声音不再来（单次），只有海浪
- 40.0s：`ocean_irregular.ogg` -16dB，3s（不规则浪声——礁石撞浪的佐证，很轻）
- 心理战：疑点单次出现，无后续证据，考验克制

**50–60s：恢复纯静**
- 海浪 -15dB，风 -20dB

**倒计时最后20s（40s起）**：通用心跳系统

**敲鼓**：
- 信任 -8
- 文字：「鼓声响过。海面什么都没有。/ 远处只有浪，拍在礁石上。」
- 早晨（若连续空敲2次）陈伯：「更夫，今晚……忍一忍。」

**不敲**：信任 +2
- 早晨（若信任≥60）陈伯：「昨夜那一更，敲得准。」
- 石头第二次对话（需 progress=1，本早晨触发）

---

### 第六夜 · 井边（电车夜，100s，全4方向）

**这是整个游戏情感最重的一夜。**

**真相（每局随机）**：版本A=商船（非敌）/ 版本B=倭寇（威胁）

**入夜**
- -5.0s：钟声 -10dB
- 0.0s：倒计时环（白色，100s）；声景：海浪 -14dB，风 -18dB
- 灯芯偶发频率加倍：8.0s / 20.0s / 32.0s / 44.0s 各一次 `tower_flame.ogg` -20dB（焦灼感）

**0–4s：安静**

**5.0s：海面线索（版本分流）**
- 5.0s：`oar_single.ogg` -10dB，4s一划
- 10.0s（版本B限定）：`oar_tap.ogg` -18dB（第二支橹偶尔错拍，极轻，可疑）——版本A无此声
- 15.0s：「▲ 海面」标签呼吸式亮起
- 差异极微妙：A=单橹稳定，B=单橹+偶发错拍

**25.0s：城里 · 弱呼救**
- 25.0s：`well_cry.ogg` -14dB（68岁女声，虚弱）：「救人……有人吗……」（3s）
- 「▼ 城里」标签亮起

**30.0s：呼救清晰**
- 30.0s：`well_cry.ogg` -10dB，2s，更清楚

**35.0s：落井**
- 35.0s：`well_cry.ogg` -8dB：「——救！」（1s，尖锐）
- 35.5s：`well_splash.ogg` -10dB（水声扑腾，1s）

**35.5s：选择 UI 触发（不可关闭，必须选，等待无限）**：

```
「下鼓楼救人」              「守在鼓前」
（此夜不能敲鼓）            （可选择是否敲鼓）
```

---

**选「下鼓楼救人」**：

声音序列（黑屏，只有声音+文字）：
- 36.0s：`stairs_run.ogg` -8dB（急速下楼，2s）
- 38.0s：`rope_pull.ogg` -10dB（绳子，3s）
- 41.0s：`well_splash.ogg` -12dB（入水拉绳）
- 43.0s：`breath_relief.ogg` -12dB（喘息，2s）
- 45.0s：`elder_cough.ogg` -12dB（婆婆咳嗽）

文字逐行（每行2s淡入，停2s）：「你跑下去了。」→「绳子。冷水。」→「她上来了。」

离开期间（35–100s，海面继续，你不在鼓前）：
- 版本A：单橹80s自然停（商船靠港），平安。婆婆活。信任+1
  - 早晨：她端水来，手还抖着：「碗还是昨晚那只。」
- 版本B：橹声继续，85s `footsteps_shore.ogg`（上岸，无警报，你不在鼓前）
  - 名单（2–3人）；婆婆活
  - 早晨文字：「井边婆婆活了下来。/ 可是那夜，你不在。」

---

**选「守在鼓前」**：

呼救渐弱序列：
- 40.0s：`well_cry.ogg` -14dB（「有人吗……」更弱）
- 55.0s：-20dB（断续，气息不稳）
- 70.0s：**停**（她放弃了，或没有力气了）

早晨账本（无论A/B）：「井边婆婆（第六夜）」

海面（版本分流）：
- A：单橹80s停（商船靠港）。敲鼓=-8（空敲+婆婆死），不敲=+2（但婆婆死了）
- B：橹声+错拍继续。敲鼓=守住+5（但婆婆死），不敲=失守+名单（婆婆也死）

**四种结果的早晨文字**：
- 救人+版本A（最干净）：「她活着。码头平安。/ 你把绳子绕在了手上，手印还在。」信任+1
- 救人+版本B（最痛）：「她活着。/ 账本上却多了别人的名字。/ 那一夜，你不在。」信任-5
- 守鼓+版本A敲鼓（鼓对，人死）：「她的名字进了账本。/ 鼓却敲错了。」信任-8，早晨账本有婆婆
- 守鼓+版本A不敲（克制，人死）：「她的名字进了账本。/ 海面平安，这一夜没有威胁。/ 你守住了。但守住了什么？」信任+2，账本有婆婆
- 守鼓+版本B敲鼓（守住全镇，人死）：「她的名字进了账本。/ 墙上的人，都还活着。/ 这就是守望。」信任+5，账本有婆婆
- 守鼓+版本B不敲（都失去）：名单+婆婆名；信任-15

---

### 第七夜 · 众声（大举，120s，全4方向，威胁3）

**入夜**
- -5.0s：钟声 -8dB（比前六夜响——钟自己也紧张了），余韵4s
- 0.0s：倒计时环（白色，120s）；声景：海浪 -12dB，风 -16dB
- 视觉：暗角加重至10%（alpha 0.10），`tower_night.jpg` 叠冷白月光（ColorRect #F0F4F4 alpha 0.08）

**5.0s：海面 · 多橹（持续）**
- 5.0s：`oar_group.ogg` -8dB，**持续**（不再断续，大队人马）
- 「▲ 海面」标签金色脉动
- 海浪 duck -6dB

**15.0s：西埠 · 单橹+低语**
- 15.0s：`oar_single.ogg` -8dB（西埠也有船）
- 15.0s：`whisper_group.ogg` -10dB
- 「◀ 西埠」标签亮起脉动
- 两方向同时活跃，信息量陡增

**25.0s：东礁 · 铁器+脚步**
- 25.0s：`weapons_distant.ogg` -8dB（铁器，两次）
- 25.5s：`footsteps_shore.ogg` -8dB
- 「▶ 东礁」标签亮起
- 三方向同时活跃

**35.0s：城里 · 诱饵哭声**
- 35.0s：`woman_lure.ogg` -10dB（女声哭，城里——音色刻意接近N6婆婆呼救，让救过婆婆的玩家心里一紧）
- 「▼ 城里」标签亮
- 四方向全部活跃，史上最难

**50.0s：海面低语增强**
- 50.0s：`whisper_group.ogg` 升至 -8dB

**70.0s：心跳提前进入**
- 70.0s：心跳 -20dB起（比平时早10s，因为夜长且密集）
- 所有标签轻微抖动（±2px，0.5s周期）

**85.0s：铁器近了**
- 85.0s：`weapons_close.ogg` -6dB

**95.0s：跑动**
- 95.0s：`footsteps_running.ogg` -8dB

**倒计时最后20s（100s起）**：心跳 -18dB→-6dB，暗角再加5%（累计15%）

**敲鼓（正确）**：
- 声音战斗（规模最大）：喊声+铁器+乱步+鼓点，8s；信任+5
- 早晨（若信任≥60）陈伯：「昨夜的事，就不细说了。」

**不敲（错误）**：名单5–8人；信任-15；失守晨画面

---

### 第八夜 · 静潮（死寂，50s，全4方向）

**最短的夜，心理战最强的夜。**

**入夜**
- -5.0s：钟声 -12dB（大战后，连钟都轻了），余韵2s
- 0.0s：倒计时环（白色，50s）；声景：海浪 -18dB（极低），风 -24dB
- 视觉：月光变白而冷（ColorRect #E8EDEF alpha 0.12），海面 shader motion 参数降至 0.1（几乎不动的海面）

**全夜只有3个声音：**
- 15.0s：`wind_soft.ogg` 一阵（-20dB，3s，单次，不持续）
- 30.0s：`night_heron.ogg` -14dB（单声，1s）
- 40.0s：`water_drip.ogg` -18dB（更漏滴，一声，0.3s，清脆）

**0s起打瞌睡+彩蛋双触发风险最高**

**12.0s 无操作 → 彩蛋**：「什么都没有发生。」（淡入2s，停3s）→「这也是守望的一种。」（同节奏）

**倒计时最后15s（35s起）**：通用心跳系统（但比其他夜轻2dB——心跳在死寂中更显孤独）

**敲鼓**：
- 信任 -10（全游戏最重空敲惩罚）
- 鼓声后：绝对静6s
- 文字逐行（每行2s）：「鼓声在空巷里回荡很久。」「没有人跑出来。」「也没有什么来。」
- 早晨：孩子学鼓声跑散

**不敲**：信任 +3（全游戏最高克制奖励）

**早晨**：
- 若N7守住，陈伯送油：「灯要亮着，我再给你添一勺。」
- 石头第三次对话（progress=2 → stone_complete=true）

---

### 第九夜 · 总账（动态，100s，全4方向）

**入夜前：第九夜门槛选择**（第八夜早晨账本结束后，进入第九夜前）

文字逐行（无配音，玩家内心）：
- 「八夜了。」（淡入2s，停2s，淡出1s）
- 「你的手在鼓槌上生了茧，耳中的海声换了八种。」
- 「有人信你，有人不再信。」
- 「最后一夜。」（稍大字号）
- 「你是否愿意，忍受这最后的煎熬，守望这个镇子？」

选项：「我 守 。」　　「我 放 手 。」

「我放手」→ 鼓槌轻放下（`drum_trial.ogg` -18dB，极轻），进结局「你放下了鼓」

---

**「我守」→ 进入第九夜**

**声景与视觉（按信任四档）**：

| 信任 | 色调 | 标签行为 | 海浪 | 钟声 |
|---|---|---|---|---|
| ≥70且存活20 | 深金（ColorRect #8B7340 alpha 0.08） | 稳定发光 | -12dB | -8dB（有力） |
| 40–69 | 橙红（#7A3A20 alpha 0.10） | 不规律闪烁 | -12dB | -10dB |
| <40 | 深红（#6B2020 alpha 0.12） | 抖动+每10s消失1s | -14dB | -12dB（弱） |
| =0 | 血红（#5A1010 alpha 0.18） | 完全消失 | -16dB | 无钟声 |

**声音设计（从前8夜声音池中随机抽取）**：

声音池：`seabird_flock` / `oar_single` / `oar_group` / `weapons_distant` / `dog_calm` / `dog_frantic` / `whisper_group` / `footsteps_shore` / `baby_cry` / `night_heron` / `muffled_boom` / `well_cry`（婆婆的声音——井边没有人，但你会认出来）

抽取规则：
- 信任≥70：威胁2，抽6–7条，真假比约3:3，可辨
- 信任40–69：威胁3，抽8–9条，真假比约5:4，混乱
- 信任<40：威胁1，抽9–10条，全部混杂，极难辨
- 信任=0：威胁0，抽5条，全部是生活声（你无法敲鼓——哑鼓结局）

每条线索间隔8–12s，共100s

**哑鼓结局（信任=0）**：
- 敲鼓流程执行，但鼓声0dB后……
- 2s静
- `crowd_night.ogg` -18dB（极远，没人跑出来）
- 文字：「你敲了。/ 鼓声在空巷里回荡。/ 没有脚步声响起。/ 一盏灯，都没有亮。」
- 进入结局「哑鼓」



## 四、早晨系统

**晨间过渡**：失守时 `village_dawn.jpg`（冷色叠层）+ 失守晨配乐；平安时正常暖色

**账本**：人名逐条出现（非数字）——「这夜，失去的是：XX（第X夜）」

**居民反应**：Agent 生成（3–5人，≤40字/人）；降级=预设池，详见《更_居民Agent接入方案.md》

**陈伯 preset 对话**（固定触发，非Agent）：
| 触发条件 | 台词 |
|---|---|
| N5早晨，信任≥60 | 「昨夜那一更，敲得准。」 |
| N5早晨，连续空敲2次 | 「更夫，今晚……忍一忍。」 |
| N8早晨，N7守住 | 「灯要亮着，我再给你添一勺。」（送油） |
| 结局·传灯，十年后 | 「这孩子，比你当年稳。」 |

**石头三次对话**（传承线，详见已有规划书）

三次清晨的接受与拒绝均先显示选择回应，再进入走街。第一晨接受时以一声轻试鼓表现“先听，再敲”，第五晨接受时两声试鼓间留出潮声，第八晨接受时表现起鼓、收声与停顿；拒绝分别回应回望离开、收起木棍、不再追问，以及临走系紧鼓绳。使用已有试鼓/脚步音效，不触发正式报警，也不新增付费配音。

回应文字渐显；动作与短音效结束后可用继续按钮或Space推进，也可按文字阅读时间自然转入街景。选择只提交一次，回应阶段不再接受原选项，不接收晚到的在线石头短句。沿用原暂停与检查点规则，不改变传承进度、关闭条件、结局或存档格式。

---

## 五、结局与「九夜是一辈子」

### 5.1 结局树（七种）

| 结局名 | 触发 |
|---|---|
| **传灯**（真结局） | 九夜守完，信任≥70，stone_complete=true |
| **万家灯火** | 信任≥50，存活≥80% |
| **长夜未尽** | 九夜守完，中等 |
| **哑鼓** | 信任归零 |
| **空巷** | 人命损失过半 |
| **你放下了鼓** | 第九夜前选「我放手」 |
| **那人不是我** | 开场选「我不接」 |

所有七种结局结算页顶部都显示：
> **这是你的结局。**
> **所有结局，只要你能接受，它就是你的。**

### 5.2 「九夜是一辈子」揭示（所有结局共用，在最终字幕最后出现）

```
九，是极数。

你以为你守了九夜。

其实是有人守了一辈子，
我们把它浓缩成九夜，给你看。

守望不是九夜。
是每一个不想守却还是守了的夜，
连成的一辈子。
```

然后进入汤和信俗尾声（已有文案，见守望_更_游戏设计文档.md 六.4）

---

## 六、素材生成总表（Codex 执行前生成齐）

### Suno 生成（音乐）

| 文件 | Prompt | 时长 |
|---|---|---|
| `main_theme.ogg` | Ancient Chinese ambient theme, solo guqin with low erhu, melancholic but resolute, slow 50 BPM, sparse, builds quiet tension, no vocals, 90 seconds loop | 90s |
| `music_morning_peace.ogg` | Guqin and bamboo flute, peaceful morning, traditional Chinese, 60 BPM, 20 seconds, no vocals | 20s |
| `music_morning_loss.ogg` | Erhu solo, minor key, somber, 50 BPM, 20 seconds, no vocals | 20s |
| `music_ending_legacy.ogg` | Guqin grows to full Chinese ensemble, legacy theme, 60 seconds, ends in silence | 60s |

### MiniMax 生成（语音）

陈伯所有台词：**男声，58岁，沙哑低沉，尾音下沉，语速慢，停顿感强**（已有 chen_01–05 + night1系列，补充：`chen_02_sea_end.ogg`「记住它。」）

婆婆呼救：**女声，68岁，气音重，惊慌中带虚弱**，台词：「救人……有人吗……」→「——救！」（两段）→文件 `well_cry.ogg`

林成归船：**男声，37岁，粗嗓，茫然**，台词：「谁……谁啊？」→ `fisherman_who.ogg`

### ElevenLabs 生成（音效）

| 文件 | Prompt | 时长 |
|---|---|---|
| `breathing_light.ogg` | Soft warm shimmer, gentle breathing rhythm, like a lantern flame pulsing slowly, 6 seconds loop, very quiet | 6s |
| `wind_door.ogg` | Old wooden door frame creaking in wind, single long creak then settle, 2 seconds, hollow, cold night | 2s |
| `weapons_distant.ogg` | Distant metal weapons clashing, muffled, 2 impacts, 4 seconds, cold and unsettling | 4s |
| `drum_far.ogg` | Large wooden drum, heavily muffled and distant, through walls, deep, reverb 2s | 3s |
| `drum_mid.ogg` | Large wooden drum, moderately distant, closer, deep resonant, reverb 2s | 3s |
| `drum_near.ogg` | Large wooden drum, close and clear, full resonance, reverb 2s | 3s |
| `drum_hit.ogg` | Large wooden drum full strike, maximum resonance, reverb 2s, ancient temple drum | 3s |
| `drum_trial.ogg` | Light wooden drum tap, quiet test strike on rim, 0.5 seconds | 0.5s |
| `tower_beam.ogg` | Old wooden beam settling at night, single soft creak, 0.4 seconds | 0.4s |
| `tower_flame.ogg` | Oil lamp flame, small flicker and crackle, 0.3 seconds | 0.3s |
| `harbor_water.ogg` | Water lapping wooden boat hull, rhythmic, 6 seconds loop | 6s |
| `harbor_rope.ogg` | Mooring rope under tension, single low creak, 0.5 seconds | 0.5s |
| `harbor_plank.ogg` | Wet wooden plank groaning, single sound, 0.4 seconds | 0.4s |
| `oar_single.ogg` | Single wooden oar in calm water, slow steady, 4 seconds | 4s |
| `oar_distant.ogg` | Single oar, very far away, almost inaudible, 3 seconds | 3s |
| `oar_group.ogg` | Multiple wooden paddles rowing, slightly out of sync, 5 seconds | 5s |
| `oar_tap.ogg` | Second oar occasionally tapping water, irregular, 3 seconds | 3s |
| `dog_calm.ogg` | Dog barking 3 times then stopping, calm, distant, 2 seconds | 2s |
| `dog_frantic.ogg` | Dog barking rapidly, urgent, not stopping, 6 seconds | 6s |
| `baby_cry.ogg` | Newborn crying at night, intermittent, distant, 4 seconds | 4s |
| `baby_cry_harder.ogg` | Baby crying loudly startled, 3 seconds | 3s |
| `hush_voice.ogg` | Adult softly hushing baby, gentle shh, 1 second | 1s |
| `night_heron.ogg` | Single night heron call, distant, 1 second | 1s |
| `muffled_boom.ogg` | Distant dull underwater boom, single, 2 seconds | 2s |
| `man_cough.ogg` | Middle-aged man coughing once, tired, 1 second | 1s |
| `well_splash.ogg` | Person falling into water, splash, 1 second | 1s |
| `rope_pull.ogg` | Rope being pulled under tension, creaking, 2 seconds | 2s |
| `stairs_run.ogg` | Footsteps running down wooden stairs, fast, 2 seconds | 2s |
| `breath_relief.ogg` | Exhausted person catching breath after effort, 2 seconds | 2s |
| `door_open.ogg` | Wooden door opening at night, creak, 0.5 seconds | 0.5s |
| `footsteps_gravel.ogg` | Multiple footsteps on gravel, confused, 3 seconds | 3s |
| `crowd_night.ogg` | Small village crowd, night murmurs, confused voices, 4 seconds | 4s |
| `whisper_group.ogg` | Muffled group whispering, low voices, secretive, 3 seconds | 3s |
| `footsteps_shore.ogg` | Footsteps on beach gravel, 4-5 steps then stop, cautious, 2 seconds | 2s |
| `sharp_inhale.ogg` | Sudden sharp inhale, startled, 0.3 seconds | 0.3s |
| `ui_alert.ogg` | Single soft chime, 0.2 seconds, gentle wind chime | 0.2s |
| `shout_defense.ogg` | Villagers shouting in defense, multiple male voices, urgent, 3 seconds | 3s |
| `weapons_close.ogg` | Metal weapons clashing close up, intense, 2 impacts, 2 seconds | 2s |
| `footsteps_running.ogg` | Multiple people running on stone, urgent, 3 seconds | 3s |
| `ocean_irregular.ogg` | Ocean waves hitting rocks unevenly, irregular splashing, 3 seconds | 3s |
| `elder_cough.ogg` | Elderly woman coughing weakly after exertion, 1 second | 1s |
| `woman_lure.ogg` | Woman crying distantly, similar tone to elderly woman in distress, 3 seconds | 3s |
| `water_drip.ogg` | Single water drop in a stone cistern, clear resonant drip, 0.3 seconds | 0.3s |

### MiniMax 图片生成

| 文件 | Prompt |
|---|---|
| `drum_ui.png` | 明代更鼓正面，鼓面皮革纹理，鼓身暗红木质，铆钉排列，水墨暗调，背景完全透明，正视角，512×512 |

### 已有（确认存在，直接使用）
- `assets/art/tower_night.jpg` / `harbor_dusk.jpg` / `village_dawn.jpg`
- `assets/audio/opening/chen_01–05.ogg` + night1系列 + morning系列
- `assets/audio/environment/ocean_waves_bed.ogg` + `wind_soft.ogg`
- `assets/audio/opening/bell.ogg`

---

## 七、待确认（4点，你定了我更新）

1. **「这，叫守望。」**：我在三词三鼓之后加了第四行字+最重一声鼓，用来点出守望。你之前要求过点出守望。如果你想删掉，直接去掉这行字，三词三鼓即收尾。
2. **电车夜真相随机**：每局 N6 海面橹声是商船还是倭寇随机决定（让重玩有不同结局）。如果你想让它固定（每局 N6 总是倭寇），告诉我。
3. **月光系统 3次/局**：用完没有更多。可调成 2 次或不限次（不限次则失去稀缺感）。
4. **打瞌睡 → 错过线索**：我设计为最多1条/夜，错过的线索记入账本但不影响信任（只是叙事）。如果你想加信任惩罚，告诉我。

---

*版本：v6 · 2026-12-05*
*范围：全剧本（开场+九夜+结局）*
*执行模型：Codex*



