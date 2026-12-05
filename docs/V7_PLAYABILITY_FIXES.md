# V7 已确认体验问题修复

基础：`main 5d5f34f`，Godot 4.7 Standard / 2D。实现分支：`fix/v7-playability`。按独立根因分开提交，并建立依赖清楚的审阅分支；没有将实时居民设计混入本轮修复。

## 当前变化

- 城里线索单次、循环与回放接入独立Town声道；方向聚焦只衰减一次，实际捕获混音证明城里聚焦不会压低自身。
- 方向点击只听实时声，R/回听专门重放旧线索并标记；重复当前方向或0返回环听。
- 第三夜起月光有可见按钮，Q/点击均可使用，目标独立锁定，余量可见；保留首次免费及整局三次规则。
- 有存档时继续排首位，另起九夜先确认。导出/导入统一使用校验过的V7检查点；坏档保持原文件，读档保留门槛选择。
- J更簿、L街坊、灯火集和V7暂停帮助接回当前流程，七个结局均能收集。未通过改写`game.phase`误启动旧流程。
- Space或可见继续按钮推进已读段落、晨间及结局页，语音先淡出；试鼓、第一夜聆听、接更/救人/传承/放手等玩家选择不能被自动代选。
- 标题和暂停使用同一设置；试听使用当前海浪及声道。大字号覆盖当前字幕/按钮，低画质真实关闭插画shader动画；声音方向环与意象字幕都有实际呈现路径。
- 放手结局三段正文恢复。离线晨间片段按实际结果与存活者选择，并记录已展示片段，耗尽后留白而不是强行重复；这仍是离线作者内容，不能称作实时Agent。
- 陈伯清晨配音结束后才开始居民片段的阅读计时，片段长度决定最短停留时间，玩家读完可主动继续。
- 默认静置聆听不受惩罚；原犯困机制保留在明确的「困倦挑战」开关。开启时每夜最多一条实际不播放的漏听，与记事/不可回听一致。
- 呼救等可辨人声显示真实台词；其他线索可用可关闭的声音描述，只描述材质、节奏与方位，不揭示敌情。方向声音环由waves开关控制。
- 键盘焦点边框、按压和禁用颜色清楚；M有持续静音角标。减少动态覆盖白闪和后期按钮抖动；现有二维鼓槌绘制接回正式敲鼓。
- 制作页保持不透明；完整引擎英文许可移到单独入口，第三方声明与许可文本仍随包提供。

## 验证方法

`tests/godot/v7_regressions.gd`对本轮缺陷做实际节点、输入、存档和音频总线回归，使用隔离用户目录。`director_rules.gd`验证九夜规则和结局判定，`director_integration.gd`验证强制教学、借光、存档等交互。`director_record.gd`的七条无渲染快速逻辑路线验证实际流程能抵达七个结局。

七结局快速逻辑检查不等于七条新完整视频，也不等于声画感受合格。新的声画样段在指定8核服务器上以Godot4.7实际渲染；采样PTS、字幕、声音和中间帧后再连续回看。旧版完整录像及宣传片继续保留。

源码命令：

```sh
GODOT_SILENCE_ROOT_WARNING=1 XDG_DATA_HOME="$PWD/.local/geng-godot-test-v7-regressions" "$GENG_GODOT" --headless --path . --script res://tests/godot/v7_regressions.gd
GODOT_SILENCE_ROOT_WARNING=1 "$GENG_GODOT" --headless --path . --script res://tests/godot/director_rules.gd
GODOT_SILENCE_ROOT_WARNING=1 XDG_DATA_HOME="$PWD/.local/geng-godot-test-v7-integration" "$GENG_GODOT" --headless --path . --script res://tests/godot/director_integration.gd
python3 -m unittest discover -s tests -p 'test_*.py'
```

本轮未改第六夜A/B证据强度、九夜/七结局判定、已接受的插画和听觉线索素材，也未新增付费素材。第六夜的现实设备可辨度仍需盲听，不当作已修复的代码Bug；Web约100MB体积属于另行优化的交付风险，当前仍按三平台分别打包。
