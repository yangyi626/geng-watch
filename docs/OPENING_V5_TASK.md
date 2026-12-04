# 《更》序幕段 Codex任务单 v5

用户于2026-12-05提供；原消息重复两份相同内容，本文件保留单份执行规则。
范围：点「入夜」→纯黑字幕→光晕→2秒原图浮现→5段陈伯交接→「我接／我不接」两个选项出现。到选项出现停止，本轮不修改点选后的剧情逻辑。

核心：入夜后、轻触前纯黑，只有字和声；轻触后才出现原鼓楼插画；陈伯只有声音，无人物；按实际场景组织声景；全2D、无3D。

## 素材

原图直接使用：tower_night.jpg（交接）、harbor_dusk.jpg（听橹）。鼓图drum_ui.png：MiniMax正视更鼓，暗红木、皮革、铆钉、水墨暗调、透明PNG512×512。已匹配的成品无需重复提交。

现有陈伯：chen_01_lamp「这盏灯，留给你。」；chen_02_sea「听。这是海浪。潮起潮落，这是平安的声音。」；chen_03_oar「西埠有船靠岸。慢而匀，是归家的人。」；chen_04_stick「鼓槌，接着。轻敲鼓沿，试试手感。」；chen_05_duty「今夜起，这鼓楼交给你了。我今夜陪你守一更。」。附件chen_02_sea_end「记住它。」为MiniMax58岁低沉沙哑慢速男声。海浪ocean_waves_bed、风wind_soft为现有循环。

Suno独立古琴：

| 路径assets/audio/music/ | Prompt | 时长 |
|---|---|---|
|guqin_open.ogg|Single guqin harmonic note, deep and distant, ancient Chinese zither, 3 seconds, one note only, natural decay, no other instruments|3秒|
|guqin_tension.ogg|Two low guqin notes, second note slightly dissonant and unsettling, ancient Chinese zither, sparse, 6 seconds total|6秒|

ElevenLabs：

| 路径 | Prompt | 时长 |
|---|---|---|
|ui/drum_far.ogg|Large wooden drum strike, heavily muffled and distant, heard through walls, deep, reverb tail 2 seconds|3秒|
|ui/drum_mid.ogg|Large wooden drum strike, moderately distant, closer, deep resonant, reverb tail 2 seconds|3秒|
|ui/drum_near.ogg|Large wooden drum strike, close and clear, deep boom, full resonance, reverb tail 2 seconds|3秒|
|ui/drum_hit.ogg|Large wooden drum full strike, very deep and powerful boom, maximum resonance, reverb tail 2 seconds, ancient temple drum|3秒|
|ui/drum_trial.ogg|Light wooden drum tap, quiet test strike on drum rim,0.5seconds,short decay|0.5秒|
|ui/ui_alert.ogg|Single soft chime,0.2seconds,gentle,like distant wind chime,subtle|0.2秒|
|environment/tower_beam.ogg|Old wooden beam settling at night,single soft creak,0.4seconds,very quiet|0.4秒|
|environment/tower_flame.ogg|Oil lamp flame,small flicker and tiny crackle,0.3seconds,intimate|0.3秒|
|environment/harbor_water.ogg|Water lapping against wooden boat hull,rhythmic,6seconds loop|6秒|
|environment/harbor_rope.ogg|Mooring rope under tension,single low creak,0.5seconds|0.5秒|
|clues/oar_single.ogg|Single wooden oar in calm water,slow steady rhythm,4seconds|4秒|

## 镜头

|ID|scale|anchor|图|
|---|---:|---|---|
|lamp|1.22|(0.27,0.65)|tower_night|
|sea|1.35|(0.52,0.38)|tower_night|
|oar|1.45|(0.28,0.72)|harbor_dusk|
|stick|1.18|(0.88,0.72)|tower_night|
|watch|1.09|(0.50,0.42)|tower_night|

## 声景

鼓楼：海浪低通1200Hz、−14dB循环；风−18dB循环；木梁Timer随机40–80秒／−20dB，灯芯25–50秒／−22dB。聚焦海面2秒内海浪至−8dB并解除滤波。

港口：海水−10dB循环，绳索15–30秒随机／−16dB，单橹−6dB每次4秒后停3秒再播；回鼓楼时港口0.5秒淡出，鼓楼淡入。

## A：24秒纯黑字幕

presentation隐藏，黑ColorRect alpha1；文字和跳过位于黑层上方。点入夜的0秒海浪从−80线性在1.5秒内升至−12。

| 时间 | 字幕 | 淡入／保持／淡出 | 声音 |
|---|---|---|---|
|0–4.5|明 · 洪武二十年|1／2.5／1秒|0秒guqin_open，自然余韵|
|4.5–5|空档|0.5秒|海浪持续|
|5–13|东南沿海，倭患方烈。／一座卫所，兵力不足。|两行同时，1／6／1秒|5秒guqin_tension；风从−20在8秒内升至−14并保持|
|13–13.5|空档|0.5秒|底音持续|
|13.5–19|守夜的人，守了九夜。|1／3.5／1秒|14秒drum_far−18dB，800Hz低通|
|19–19.5|空档|0.5秒|底音持续|
|19.5–23.5|这叫守望。|字号大10%，1／2.5／0.5秒|19.5秒drum_mid−12dB／2000Hz；22秒drum_near−6dB／无滤波|
|23.5–24|空档|0.5秒|底音持续|

A跳过在0.3秒声音淡出后到B光晕。原文A段把光晕写作「阶段C」；按末尾跳过汇总明确的「阶段B」实施。

## B：光晕等待

24秒出现琥珀#C89B5A光晕，同帧drum_hit0dB。中心实心圆直径屏宽4%，2–3圈，外圈近透明；Tween循环scale1↔1.06、TRANS_SINE、2秒周期。下方「轻触，开始」透明度随呼吸30%↔60%。未点8秒响ui_alert−20dB，之后每10秒。背景仍全黑。

## C：轻触

光晕0.3秒涟漪扩散；提示0.2秒淡出；drum_trial−10dB；原tower_night TextureRect.modulate.a在2秒内从0→1，黑层alpha同步1→0，living_art shader活跃。设lamp镜头并开始补间。2秒完成后D。

## D：交接，前3步可跳到第4步

C完成后才激活鼓楼内部声景。

1. 灯下：lamp镜头8秒缩放／位移。chen_01_lamp，语音结束后静默2秒。
2. 听海：sea镜头1秒。海浪2秒至−8、解除滤波。chen_02_sea后显示同等按钮「再听一遍／我听清了」。重听重置海浪约8秒，按钮保留。确认播sea_end，播完后1秒进3。
3. 听橹：0.5秒转harbor_dusk／oar；鼓楼0.5秒淡出、港口淡入。「◀ 西埠」50%透明。chen_03_oar后同等重听／确认按钮。重听橹从头，确认进4。
4. 递鼓槌：回tower_night／stick、鼓楼声景；下方中央透明鼓UI，alpha0.85↔1、Tween2秒周期。提示「轻触鼓沿，试试手感」3秒后淡出。chen_04_stick。必须点击鼓：shaderimpact＋波纹，trial−8dB，1秒后进5。未点8秒左右±4px晃动一次，共0.4秒。不可跳过。
5. 交接：watch镜头1秒，海浪−12dB，chen_05_duty，播完后1秒进E。

跳过始终0.3秒淡声，不能硬切。陈伯不重叠、不显示人物。

## E：本任务终点

保留原tower_night／watch画面；黑叠层0.8秒至alpha0.5；海浪−18dB。
三句逐次1.5秒淡入、保持2秒：

1. 更夫。九夜之后换防。
2. 这九夜，这一镇子里的人，就交给你了。
3. 你，接不接？

第三句出现1秒后显示同等「我 接 。／我 不 接 。」。本轮停止于两个选项出现，点选后逻辑不在范围内。
