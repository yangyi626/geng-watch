# 自主小镇并行接口与接手边界

这是未完成的工作原型，基于 main d125f47 + PR84(0e2254f)，不是已验收功能。当前 main 后续增加 PR80 的试玩反馈与结局图，接手时须更新基线。本目录用于数位 Agent 并行，用户决定最终合并。

## 四个工作包

- #83：人物反应/文字。接手草稿 PR84。拥有 reactions.json、offline_lines.json、offline_diaries.json、人物朝向/情绪/劳作节奏契约。审核长期悲伤、共享窗状态、日记事实与声画，不将固定反应表冒称在线自主推理。World._morning 与 ResidentState.advance 内的反应段由此任务维护。
- 后台自主事件：拥有 server/residents/social.py、独立场景调度/归档、provenance/knowledge投影、后台额度与 diary 请求路由。service.py只加相关钩子，不改#83反应段。负责版本/生死/幂等、来源隔离与不会饿死场景的预算。
- 街景呈现：拥有 ResidentSocial/ResidentSocialView、新增 scene 消费、resident_street_view 和 resident_client 的相关连接。情绪/劳作字段读#83，不再独立算一套；地图导航区域交给#81以独立函数连接。先婆婆/阿福，之后药铺、码头与木作；不把石头/宋婶远近位置强演为双人戏。
- #81：拥有新全镇视图、居所/窗户映射、灯火卷替换、手札和主流程入口。先用下列fixture开发，不等后台完成；只在最终接到真实事件后显示“已发生”路径。不要另写后台推理或重改街景字幕。生成的拂晓底图在 feat/town-overview；夜间 hearth_town.jpg 另在 main，可按时段复用，不再额外生图。

## 数据协议 v1（新增字段均可缺省，兼容旧 sidecar）

世界快照仍为version1/run_id/state_rev/night/history/people/transfers/diaries。

social_scenes: 当前晨已提交、参与者仍活着的场景数组。

```json
{"id":"social:1:jing","night":1,"street":"jing","speakers":["granny","fu"],"status":"ready","mode":"authored","cause":"quiet","source":"同处一地的交谈","lines":[{"resident_id":"granny","speech":"水别倒满，肩膀也得留口气。","demeanor":"attentive_warm"},{"resident_id":"fu","speech":"我倒一点。您也别总往井边挪。","demeanor":"working_calm"}]}
```

mode为live或authored；不得用“今晨新记”掩盖来源。live必须真有对应调用，测试替身不算live供应商证据。一次事件提交后普通导航不得重生成；客户端播放/打断记录与居民实际已发生的交流记录分开。

provenance: 可观察的往来记录。id/night/kind/summary/street/source/subject/known。known按居民ID记录via/night/hop；每晨冻结源集合，只前进一步，不把听闻升级成事实。

```json
{"id":"social:1:jing","night":1,"kind":"neighbor_exchange","summary":"婆婆与阿福在井边说了两句。","street":"jing","source":"granny","subject":"granny","known":{"granny":{"via":"granny","night":1,"hop":0},"fu":{"via":"granny","night":1,"hop":0},"a-qing":{"via":"fu","night":2,"hop":1}}}
```

knowledge: 按居民ID分组的已知证据，沿用local_evidence安全子集：id/kind/original_kind/night/summary/source/heard_from/heard_night。没有某条证据就不显示；不是补一条“未知他人秘密”的全知提示。不得含private_memory、模型prompt或更夫未公开的聚焦/月光数据。

people可增加labor_rate/labor_gain；缺省1.0/0.0，数值范围由后台约束。居民窗状态仍只有已有open/half/closed，药铺无半窗图不能假关。

## 当前原型已做与未做

已做：四组独立输入的后台双人场景原型；离线保底与已知来源；肩头串行微语/停手及取消；日记按查看对象生成、排在已排邻里任务后。没有玩家问话输入。

待负责人确认：后台队列恢复/多次启动/手札暂停请求与计费预算完整性；听闻内容不得脱离各人证据；离线按报告推进的知识与真正线上实现保持一致；字幕/角色姿态实际连续审阅；跨街“余温”目前只有真实传入记录的短注，没有假装行走的背影。

素材没有行走帧，不平移站姿冒充行走。没有到访事件时不得播放“有人刚离开”的脚步。微语生成人次是真实两人各自调用，不能按每街一次虚报预算。

## 验收

需真实Godot加载、连续场景与声音；脚本退出码0不足以排除Parse Error。离线/在线/伪供应商分别记录；暂停/离开/死亡/回档/同晨重进保证无重复演出与收费。每个工作包单独PR，集成验收由最后主流程协调者完成，不能一个子任务通过就宣称完整小镇已完成。
