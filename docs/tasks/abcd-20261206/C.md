# 《更》文档C：Agent 交互规格 · 后端任务单（修订版）

> **目标**：20个居民作为真正的 Agent 运转，可见的活着的感觉传达给玩家。
> **双模型**：jev（快，≤2s）+ MiniMax M3.1-Flash（慢，异步后台）
> **原则 1（局部知情）**：每个 Agent 只看自己能看到/听到/被告知的事，玩家在鼓楼的内部操作不直接传入居民输入。
> **原则 2（结构化输出）**：所有 jev 请求必须返回可校验 JSON，不接受纯文本。

---

## 一、双模型分工

| 场景 | 模型 | 延迟要求 | 输出 |
|---|---|---|---|
| 早晨光晕台词 | jev-1.13.0 | ≤2s | JSON：speech + demeanor |
| 路过旁白（bystander） | jev-1.13.0 | ≤2s | JSON：aside |
| 重大事件即时情绪 | jev-1.13.0 | ≤2s | JSON：speech + demeanor |
| 日记条目（每夜后台） | MiniMax-M3.1-Flash | 异步，不阻塞 | 纯文本 80–150字 |
| 传记（结局时） | MiniMax-M3.1-Flash | 异步 | 纯文本 300–500字 |
| 石头三次对话 | MiniMax-M3.1-Flash | 可接受3s | 纯文本 ≤60字 |

---

## 二、局部知情 —— 可见证据投影规则

**玩家的操作不直接传入居民输入**。可传入的 evidence 类型：

| evidence_kind | 来源 | 覆盖人群 | 传播时机 |
|---|---|---|---|
| `drum_heard` | 更夫敲鼓，全镇可闻 | 全部存活居民 | 当夜 |
| `no_drum` | 有威胁声音但鼓未响 | 被威胁涉及街道 | 次晨 |
| `rescue_seen` | 更夫下鼓楼救婆婆 | 古井巷居民（物理可见） | 当夜 / 次晨 |
| `watchman_on_tower` | 更夫整夜在鼓楼 | 无居民直接可见（夜晚） | — |
| `street_gossip` | 中间人传话（陈伯/田婶） | 经路径连通的居民 | +1天 |

**绝对禁止传入**：
- `focused_seconds`（更夫聚焦哪个方向多少秒）
- `hesitated_count`（举槌次数）
- `moon_used_on`（借月光目标）

这些是鼓楼内部操作，任何居民都不可见。林嫂不能说「昨晚你往城里听了十八秒」，只能说「更鼓响时，你在上面」。

**转述规则**：同边关系当夜即传；隔一边次日传；不连通街道经陈伯/田婶作中间人次日传。每轮传播冻结输入（不允许一次循环无限跳）。

---

## 三、请求 / 响应 JSON 契约

### 3.1 jev 请求体

```json
{
  "run_id": "abc123",
  "event_id": "n4-morning-granny-01",
  "resident_id": "granny",
  "state_rev": 7,
  "night": 4,
  "phase": "morning",
  "local_evidence": [
    {
      "kind": "drum_heard",
      "night": 3,
      "summary": "第三夜鼓响了，她在古井巷听到。"
    }
  ],
  "bystanders_at_anchor": ["fu"],
  "trust": 8,
  "last_line": "水放在井台上了。碗口盖着荷叶，温的。",
  "demeanor_last": "attentive_warm",
  "channel": "fast"
}
```

### 3.2 jev 响应体（必须是有效 JSON）

```json
{
  "run_id": "abc123",
  "event_id": "n4-morning-granny-01",
  "resident_id": "granny",
  "rev": 7,
  "speech": "网补了四十年了。换了一副，就不是这张网了。",
  "demeanor": "attentive_warm",
  "bystander_reaction": {
    "resident_id": "fu",
    "aside": "婆婆昨夜咳到三更，水桶是我替她瞒着提的。"
  },
  "duration_hint": 3.2
}
```

**demeanor 枚举（唯一合法值）**：
`working_calm` | `attentive_warm` | `guarded_cold` | `anxious_watchful` | `grieving_silent`

**校验拒绝条件**：
- `run_id` / `event_id` 与当前局不符 → 丢弃（旧请求）
- `resident_id` 居民当前已死 → 丢弃
- `bystander_reaction.resident_id` 不在 `bystanders_at_anchor` 列表 → 丢弃旁白字段
- `demeanor` 不在枚举值 → 降级为 `working_calm`

### 3.3 jev Prompt 模板（要求输出 JSON）

```
你是{name}，{role}，住在{street}，{age}岁。信任更夫：{trust}/10。
你上次对话说：「{last_line}」，这次不要重复同样的意思。

你昨夜/今晨能知道的事（只来自你的位置和你的关系网）：
{local_evidence_summary}

{secret_influence}

现在旁边还有：{bystanders_names}（{bystander_relations}）

请按以下 JSON 格式输出（不要加任何额外文字）：
{
  "speech": "你说的话，15–40字，文白夹杂，提及你能知道的事",
  "demeanor": "working_calm|attentive_warm|guarded_cold|anxious_watchful|grieving_silent",
  "bystander_reaction": {
    "resident_id": "旁观者id（如有）",
    "aside": "旁观者补的一句话，15字以内"
  }
}
如果不需要旁白，省略 bystander_reaction 字段。
```

---

## 四、等待态演出（2秒 API 延迟变戏剧停顿）

玩家点击光晕同一帧，**立刻**执行（不等 API 返回）：

1. 该居民劳作声停（`working_sound.stop()` + 0.3s 静默）
2. 居民叠加层从姿态A→姿态B（TextureRect modulate 切换，0.5s）
3. 放一声轻微器物声（来自第二节资源表「停动作」）-24dB
4. Camera2D Tween 极缓推进 zoom 1.00→1.035，1.8s，TRANS_SINE
5. 环境底噪压 -2.5dB（0.5s Tween）

**以上全部使用上一次已知的 demeanor**（`demeanor_last`）来决定动作：
- `guarded_cold`：**步骤1-5全部跳过**，不停工，不推镜头；居民继续劳作
- 首次交互 demeanor 未知时：只做步骤2（切到姿态B），不停劳作，不推镜
- 其余 demeanor：执行全部步骤

API 返回后，按新 demeanor 平滑过渡到最终状态。交互被取消、超时、切街、暂停时，恢复姿态A和劳作声。

---

## 五、物件信物流转状态机

### 5.1 PropTransfer 结构

```json
{
  "transfer_id": "medicine-granny-n6",
  "prop": "medicine_package",
  "from": "a-qing",
  "carrier": "fu",
  "to": "granny",
  "stage": "created",
  "created_night": 6,
  "delivered_night": null
}
```

**stage 状态机**：`created → in_transit → delivered → placed`

### 5.2 幂等与去重规则

- 同一 `(prop, from, to, created_night)` 组合只允许一次 transfer；重复触发无效
- 一次送药一包；不能同时在两端生成两包称为"同一包"
- 触发前置条件：from / carrier / to 全部存活
- 若 carrier 途中死亡：stage 停在 `in_transit`，next-morning 在 carrier 位置留 prop_note（字条表示遗物）

### 5.3 信物名称映射

| 游戏逻辑ID | 素材文件（文档B） |
|---|---|
| `medicine_package` | `prop_medicine.png` |
| `charcoal_gift` | `prop_charcoal.png` |
| `warm_bowl` | `prop_bowl_warm.png` |
| `cold_bowl` | `prop_bowl_cold.png` |
| `fresh_fish` | `prop_fish.png` |
| `folded_note` | `prop_note.png` |
| `gardenias` | `prop_flower.png` |
| `drum_wedge` | `prop_wedge.png` |

### 5.4 物件流转触发事件表

| 触发 | prop | from→via→to | 显示时机 |
|---|---|---|---|
| N6 rescue=true | medicine_package | a-qing→fu→granny | N7 早晨石桥街+古井巷各放一份（物理同一包，显示两处） |
| 居民 demeanor=grieving 连续2夜 | charcoal_gift | deng→（无承运）→luo | 次日私塾门口出现 |
| N2 alarm=false 且 lin-cheng 存活 | fresh_fish | lin-cheng→（无）→lin | N3 西埠街摊位旁 |
| lin-cheng 死亡 | cold_bowl | （系统）→→lin | 此后每夜摊边出现，永远不撤 |
| granny 存活且 N7+ | warm_bowl | granny→→（井台） | 每天古井巷井台 |
| granny 死亡 | cold_bowl | （系统）→→（井台） | 此后每天井台，荷叶干枯版 |
| granny 死亡且 hong 存活 | gardenias | hong→→（井台） | 次日起每天 |
| xu demeanor=attentive_warm | drum_wedge | xu→→（鼓楼） | 次日鼓楼下 |

---

## 六、局部知情字段（居民 Agent 输入）

```json
{
  "me": "秋娘",
  "my_edges": [
    {"who": "婆婆", "id": "granny", "type": "同巷", "state": "第6夜死了", "weight": "强"},
    {"who": "邓伯", "id": "deng",   "type": "邻居", "state": "失序两天，没出摊", "weight": "中"}
  ],
  "i_know": "婆婆死了；更夫昨夜在鼓楼；巷里其他人还在",
  "i_do_not_know": "西埠街的情况；谁动的手"
}
```

台词规则：只提 `i_know` 里有的事；不提 `i_do_not_know` 里的事。

---

## 七、MiniMax Flash Prompt（日记 / 遗言 / 传记）

### 7.1 日记条目

```
你是{name}，{role}，住在{street}。今天是第{night}夜之后的早晨。

你能知道的事：{my_view_of_night}
你的心情：{mood}
今天发生在你身上的事：{daily_event}

写一条日记，80–150字，用你的文风：{style_hint}
日记是私密的，可以写不愿对外说的话。只从你自己的视角写，你不知道全部真相。
只输出日记正文，不加日期。
```

### 7.2 死者最后一条日记（日记结束的写法）

**关键约束**：居民死亡当天，使用他**死前知识快照**生成日记——他写这条时不知道今夜会死，所以不能有预感或遗言感。

```
{name}在第{night}夜的事件中死去。
这是他/她的最后一条日记——但他/她写的时候不知道这是最后一条。
他/她在今天早上还不知道今夜的事，只写今天的感受。
60–100字，风格是{style_hint}，自然平常的一天结尾，不要戏剧化，不要预感死亡。
这样才最沉重。只输出日记正文。
```

死者死亡后**不再生成**后续日记更新。

### 7.3 结局传记

```
九夜已过。你是{name}，{role}。
关键记忆：{key_events_list}
结局：{ending_type}。信任终值：{trust_final}/10。

写一篇传记，300–500字。
不是编年史，是你自己的感受和记忆，只写你真正记得的夜晚。
最后一段写"现在"——你今天的状态。
如果和你有关系的人死了，必须提到。
不要强行感恩更夫——你的感情取决于实际发生的事。
只输出传记正文。
```

---

## 八、异步结果绑定与降级

### 8.1 绑定规则

每个异步请求携带 `(run_id, state_rev)`。结果到达时：
- 若当前 `run_id` 与结果不匹配（玩家开了新局）→ 丢弃
- 若当前 `state_rev` 比结果里的更新 → 丢弃（旧结果不覆盖新卡）
- 通过校验 → 写入居民状态卡（下次 jev 快通道调用时读入 context）

### 8.2 超时处理

- jev 超时（>2.5s）→ 立即显示离线内容，不等待
- Flash 日记超时或不可用 → 显示日记封面 + 「（这一天，{name}没有留下字。）」

### 8.3 离线降级说明

**当前无完整预设日记池**（20人×9夜=180条，尚未编写）。交付前需明确：

- P1 交付前完成"最小离线池"：每人 1 条通用日记（20条），可对应不同outcome
- 完整覆盖需在 P2 阶段完成；日记翻阅功能上线前离线池必须可用
- 不允许模型凭空生成并假称"离线内容"，离线内容只能是人工校验的文本

---

## 九、20人简表（Prompt 注入用）

| id | name | role | street | age | trust初值 | style_hint | secret_influence |
|---|---|---|---|---|---|---|---|
| chen | 陈伯 | 里正 | 石桥街 | 58 | 5 | 克制有分寸 | 儿子三年前倭患失踪 |
| lin | 林嫂 | 豆腐摊主 | 西埠街 | 34 | 3 | 朴素藏心事 | 每天去码头确认林成"还在" |
| granny | 婆婆 | 补网人 | 古井巷 | 68 | 8 | 絮叨温少字 | 网是亡夫的，不肯换 |
| stone | 石头 | 学鼓少年 | 鼓楼巷 | 11 | 10 | 稚嫩直接 | 能背出更夫鼓点，不敢让妈知道 |
| lin-cheng | 林成 | 渔夫 | 西埠街 | 37 | 5 | 海上隐语 | 海上见过不该在的船，从不说 |
| a-qing | 阿青 | 药铺学徒 | 石桥街 | 16 | 6 | 医者视角 | — |
| xu | 许木匠 | 木匠 | 东关街 | 45 | 7 | 极短动词 | — |
| he | 何三 | 船工 | 西埠街 | 32 | 7 | 酒气认真 | 小指是十年前倭患丢的 |
| qiu | 秋娘 | 织布人 | 古井巷 | 42 | 6 | 布料比喻 | — |
| luo | 罗先生 | 私塾先生 | 石桥街 | 55 | 7 | 有引用 | — |
| hong | 阿红 | 卖花姑娘 | 鼓楼巷 | 14 | 8 | 以花说人 | — |
| zhou | 周阿爹 | 磨刀人 | 东关街 | 60 | 5 | 判断人像战况 | 曾是个兵，磨过剑 |
| yue | 小月 | 药铺掌柜 | 石桥街 | 48 | 7 | 冷静像病历 | 抽屉压着没人催的药钱账 |
| deng | 邓伯 | 卖炭人 | 古井巷 | 62 | 7 | 以冷暖量度 | 入冬多给井边那户一块炭 |
| song | 宋婶 | 缝衣人 | 鼓楼巷 | 38 | 5 | 圆心是石头 | — |
| bao | 包师傅 | 烧饼铺主 | 东关街 | 50 | 6 | 烟火气 | — |
| fu | 阿福 | 挑水人 | 古井巷 | 29 | 7 | 务实计量 | — |
| yan | 燕娘 | 晒鱼人 | 西埠街 | 36 | 6 | 感官丰富 | — |
| yuan | 袁七 | 守门兵 | 东关街 | 26 | 6 | 军人简短 | — |
| tian | 田婶 | 卖米人 | 石桥街 | 52 | 5 | 精确像账本 | — |

---

## 十、验收标准

1. 同一居民同一局两次台词不同，第二次明确承接第一次和新事件
2. 点击光晕 0.3s 内劳作声停/剪影切换（`guarded_cold` 除外），2.5s 内台词出现
3. jev 响应为有效 JSON，不接受纯文本
4. 林嫂台词不出现「你聚焦了多少秒」「你举了几次槌」之类更夫内部操作
5. N6 救婆婆后 N7 石桥街+古井巷各有 prop_medicine，同一 transfer_id
6. 死者死后无新日记更新；死前最后日记无预感/遗言感
7. 离线降级：jev 超时 → 立即显示「（{name}低着头没有说话。）」；Flash 超时 → 日记封面+留白句

---

*文档C · 修订版 2026-12-06 · 对照核查意见 X01–X02、C01–C06*