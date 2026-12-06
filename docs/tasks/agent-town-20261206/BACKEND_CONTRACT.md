# 自主邻里后端协议（#88）

这一任务只新增后台事件、来源和页面生成调度。人物反应来自#87既有people字段，街景与总览分别消费#89/#90；没有玩家问话接口、规则改写或新的付费音视频。

## 公开快照

- `epoch`：回档重建世界后更新，普通导航/状态轮询不更新。客户端须把播放范围绑定run/epoch/night，另存播放/打断状态。
- `social_scenes`：当前晨已提交且双方仍存活的场景。每街至多一项，稳定ID为`social:<night>:<street>`。字段`id,night,street,speakers,status,mode,cause,source,lines`；status仅ready，mode仅live/authored，每句`resident_id,speech,demeanor`。
- `knowledge`：按居民分组，只含其本地已知的安全证据字段（id/kind/original_kind/night/subject/street/summary/source/heard_from/heard_night）。死者使用生前最后的证据快照；不外发private_memory、prompt、关系秘密或未公开的守夜操作。
- `provenance`：既有真实事件的安全投影。id/night/kind/summary/street/source/subject/known；known按居民给出via/night/hop。社会交流的summary仅记录“某人说过”，不证明所说的死亡/归来/送物已发生。每晨冻结来源，只沿关系边前进一步。
- `social_archive`（可选，新增并已与前端/总览协调）：全部已提交场景的安全原话，同场景字段，最多36项，用于sidecar保留过去双方记忆。导入后以authored标记（当前服务无法验证旧供应商收据），不重新生成或声称live。老sidecar缺省空数组。恢复前按报告中的死亡日期检查双方在该晨仍活着，当夜已失去的人不能出现在翌晨交流；死者最后证据只追加死亡前已知的归档发言，保留原生前快照，不用当前晨的知识/记忆覆盖。
- `diary_status`（可选）：按居民给出queued/submitted/completed/failed/unknown_after_restart/discarded_superseded，描述本晨生成状态，不替代日记正文的mode来源。已提交而不确定的页不自动重发。

fixture在同目录`social-fixture.json`，是纯静态协议示例，不能当成真实供应商输出。

## 请求与预算

原居民服务新增`POST /social {run_id,street}`和`POST /diary {run_id,resident_id}`，匿名试玩服务对应`/residents/social`与`/residents/diary`。均使用原会话/局归属与输入限制。sync优先井边第一场，visit/social优先当前街；state只读已提交内容。四组为井边婆婆/阿福、药铺小月/阿青、码头何三/林成、木作许木匠/周阿爹，均共享原有anchor，禁止远隔关系人物硬同框。

双人各一次独立推理，第二人只接第一人真实发言，不拿对方输入。两次各自消耗实际决策+文本额度。决策动作集合只允许none，不让交谈偷偷提交送物或关窗。双方证据不足/失败时整场采用明确authored保底，不把部分成功当成完整live。

后台为单个有界优先队列：当前街场景优先于尚未执行的日记；日记改为按人请求，每局最多两篇待处理，不再sync自动排20篇。正在执行的付费请求不能撤销/重发，新的高优先级任务在它自然结束后先于排队日记。原全局/每玩家配额不提高。slow日记只使用文本模型，总期限不超过30秒；后台额度等待计入同一期限，避免一篇日记在队首等待120秒。

场景/日记都在供应商提交前持久化状态。同晨重复请求复用已提交结果；重启后不确定的场景转authored、日记保留旧页并标unknown_after_restart，不再次调用供应商。换街在提交前可采用authored，已经执行的调用只受原结果epoch/night/生死守卫；旧结果不串新世界。后台内容提交不递增前台动作state_rev，避免无关事件使玩家正在等待的回复失效。

## 检查边界

按用户最新指令未运行测试、Godot、录屏、假/真供应商或付费媒体。仅审阅源码、数据、路由/幂等/截止时间与差异。原型先前测试不列为本次通过，也不声称已完成实时小镇或实际连续声画验收。
