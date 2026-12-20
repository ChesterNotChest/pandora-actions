# 模块 B 日志、通知与混合办公负载（本机基线）

## 日志单项（既有证据复用）

使用既有 run ID：校准 `20261215t150328z`，正式 `20261215t150429z`，版本 `a2b3bbcda6d19dbb5da1a36abe79c4ea79c4a9cc`。保留原有证据文件未重写，按同一日志创建/更新/回读断言复核通过。该旧运行没有设施 A/B 采集，设施列在总报告中标 N/A（未与新一轮窗口关联）。

|运行|人数|标签|样本|200|均值 ms|P95 ms|请求/s|错误|
|---|---|---|---|---|---|---|---|---|
|20261215t150328z|2|journal-create|2|2|248.629|248.633|2000.0|0|
|20261215t150328z|2|journal-update|2|2|134.684|134.686|2000.0|0|
|20261215t150328z|2|journal-readback|2|2|159.408|159.548|2000.0|0|
|20261215t150429z|10|journal-create|10|10|604.321|605.829|666.667|0|
|20261215t150429z|10|journal-update|10|10|349.477|350.063|5000.0|0|
|20261215t150429z|10|journal-readback|10|10|283.616|284.292|10000.0|0|
|20261215t150429z|30|journal-create|30|30|672.49|697.641|535.714|0|
|20261215t150429z|30|journal-update|30|30|595.273|606.912|1875.0|0|
|20261215t150429z|30|journal-readback|30|30|726.399|733.001|5000.0|0|
|20261215t150429z|50|journal-create|50|50|756.659|907.216|147.493|0|
|20261215t150429z|50|journal-update|50|50|638.549|647.492|5555.556|0|
|20261215t150429z|50|journal-readback|50|50|580.591|589.494|6250.0|0|

## 通知、推送与混合（EMAS 基线）

本机隔离应用、MySQL 9.3、JMeter 5.6.3 与推送替身同机运行；校准 `20261215t162739z`，正式 `20261215t163912z`，采集版本 `a2b3bbcda6d19dbb5da1a36abe79c4ea79c4a9cc`。专用 `loadtest` profile 保留生产 `NotificationPushScheduler`、有界队列、单次重试与事务提交后回调，仅把 `NotificationPushPort` 替换为本机记录型 `@Primary` 替身，EMAS 适配器未装配且 AppKey 为空。所有容量结果仅代表本机基线，不报告真实设备/云端送达率。

### 业务接口样本（measure 窗口）

|运行|场景|人数|标签/整体|状态分布|样本|均值 ms|P95 ms|请求/s|错误|
|---|---|---|---|---|---|---|---|---|---|
|20261215t162739z|notification|2|OVERALL||35|119.926|962.131|0.217|0|
|20261215t162739z|notification|2|notification-read|200:2|2|970.732|979.333|0.032|0|
|20261215t162739z|notification|2|notification-unread-count|200:12|12|69.065|188.025|0.085|0|
|20261215t162739z|notification|2|notifications-detail|200:4|4|28.586|33.056|0.055|0|
|20261215t162739z|notification|2|notifications-list|200:13|13|87.863|100.64|0.081|0|
|20261215t162739z|notification|2|notifications-trigger|200:4|4|42.651|48.915|0.055|0|
|20261215t162739z|mixed|2|OVERALL||39|46.956|147.177|0.259|0|
|20261215t162739z|mixed|2|journal-create|200:2|2|171.932|294.876|0.087|0|
|20261215t162739z|mixed|2|notification-unread-count|200:4|4|93.858|147.177|0.057|0|
|20261215t162739z|mixed|2|notifications-detail|200:4|4|29.757|34.713|0.056|0|
|20261215t162739z|mixed|2|notifications-list|200:4|4|86.125|102.843|0.056|0|
|20261215t162739z|mixed|2|notifications-trigger|200:4|4|47.116|48.133|0.055|0|
|20261215t162739z|mixed|2|task-calendar-full|200:2|2|56.408|56.905|0.743|0|
|20261215t162739z|mixed|2|task-calendar-stable|304:19|19|18.272|21.466|0.14|0|
|20261215t163912z|notification|10|OVERALL||475|79.076|361.356|0.818|0|
|20261215t163912z|notification|10|notification-read|200:9|9|559.037|783.718|0.018|0|
|20261215t163912z|notification|10|notification-unread-count|200:143|143|146.497|396.437|0.252|0|
|20261215t163912z|notification|10|notifications-detail|200:90|90|16.758|23.031|0.171|0|
|20261215t163912z|notification|10|notifications-list|200:143|143|55.6|103.742|0.252|0|
|20261215t163912z|notification|10|notifications-trigger|200:90|90|23.572|33.387|0.17|0|
|20261215t163912z|notification|30|OVERALL||1375|85.208|430.224|2.383|0|
|20261215t163912z|notification|30|notification-read|200:9|9|521.514|608.009|0.018|0|
|20261215t163912z|notification|30|notification-unread-count|200:416|416|192.953|519.598|0.734|0|
|20261215t163912z|notification|30|notifications-detail|200:267|267|17.993|23.86|0.505|0|
|20261215t163912z|notification|30|notifications-list|200:416|416|51.268|104.403|0.723|0|
|20261215t163912z|notification|30|notifications-trigger|200:267|267|22.723|33.049|0.503|0|
|20261215t163912z|notification|50|OVERALL||2241|84.033|417.772|3.851|0|
|20261215t163912z|notification|50|notification-read|200:9|9|524.171|652.232|0.018|0|
|20261215t163912z|notification|50|notification-unread-count|200:667|667|196.008|537.563|1.166|0|
|20261215t163912z|notification|50|notifications-detail|200:448|448|18.562|26.161|0.84|0|
|20261215t163912z|notification|50|notifications-list|200:669|669|51.55|84.646|1.151|0|
|20261215t163912z|notification|50|notifications-trigger|200:448|448|22.453|34.972|0.84|0|
|20261215t163912z|mixed|10|OVERALL||807|42.521|107.351|1.394|0|
|20261215t163912z|mixed|10|journal-create|200:10|10|34.995|168.518|0.036|0|
|20261215t163912z|mixed|10|notification-unread-count|200:115|115|168.186|498.122|0.213|0|
|20261215t163912z|mixed|10|notifications-detail|200:90|90|18.764|23.575|0.171|0|
|20261215t163912z|mixed|10|notifications-list|200:115|115|46.635|56.039|0.213|0|
|20261215t163912z|mixed|10|notifications-trigger|200:90|90|21.296|28.122|0.171|0|
|20261215t163912z|mixed|10|task-calendar-full|200:10|10|27.989|33.614|0.805|0|
|20261215t163912z|mixed|10|task-calendar-stable|304:377|377|14.258|19.552|0.669|0|
|20261215t163912z|mixed|30|OVERALL||2512|46.592|305.424|4.334|0|
|20261215t163912z|mixed|30|journal-create|200:30|30|23.599|20.791|0.071|0|
|20261215t163912z|mixed|30|notification-unread-count|200:390|390|182.846|481.871|0.692|0|
|20261215t163912z|mixed|30|notifications-detail|200:270|270|18.141|24.333|0.508|0|
|20261215t163912z|mixed|30|notifications-list|200:391|391|47.429|58.215|0.695|0|
|20261215t163912z|mixed|30|notifications-trigger|200:270|270|20.146|26.754|0.508|0|
|20261215t163912z|mixed|30|task-calendar-full|200:30|30|23.999|27.688|2.199|0|
|20261215t163912z|mixed|30|task-calendar-stable|304:1131|1131|13.633|19.284|2.003|0|
|20261215t163912z|mixed|50|OVERALL||4162|43.515|161.993|7.171|0|
|20261215t163912z|mixed|50|journal-create|200:50|50|21.479|22.344|0.117|0|
|20261215t163912z|mixed|50|notification-unread-count|200:639|639|169.694|455.888|1.133|0|
|20261215t163912z|mixed|50|notifications-detail|200:449|449|17.686|24.211|0.839|0|
|20261215t163912z|mixed|50|notifications-list|200:640|640|46.764|58.244|1.137|0|
|20261215t163912z|mixed|50|notifications-trigger|200:449|449|20.35|29.597|0.839|0|
|20261215t163912z|mixed|50|task-calendar-full|200:50|50|24.067|30.611|3.508|0|
|20261215t163912z|mixed|50|task-calendar-stable|304:1885|1885|12.408|18.003|3.335|0|

整体 P95 由同一窗口原始有效样本合并计算；`session-setup` 不含在指标中。普通通知列表/未读数/详情/标读均为普通 GET/PUT，预期 200；任务月视图稳定条件读取预期 304。

### 推送事务提交后调度、校准与对账

|运行|场景|人数|校准/预检|结果|细节|
|---|---|---|---|---|---|
|20261215t162739z|notification|2|notification-push-preflight|ok|port=com.pandora.server.loadtest.LocalPushRecorder, emas=False, event=10141|
|20261215t162739z|notification|2|push-slow|ok|blocked=1, committed=True, business_ms=47|
|20261215t162739z|notification|2|push-first-failure|ok|[{'attempt': 1, 'outcome': 'fail'}, {'attempt': 2, 'outcome': 'success'}]|
|20261215t162739z|mixed|2|notification-push-preflight|ok|port=com.pandora.server.loadtest.LocalPushRecorder, emas=False, event=10141|
|20261215t163912z|notification|10|notification-push-preflight|ok|port=com.pandora.server.loadtest.LocalPushRecorder, emas=False, event=10141|
|20261215t163912z|notification|30|notification-push-preflight|ok|port=com.pandora.server.loadtest.LocalPushRecorder, emas=False, event=10141|
|20261215t163912z|notification|50|notification-push-preflight|ok|port=com.pandora.server.loadtest.LocalPushRecorder, emas=False, event=10141|
|20261215t163912z|mixed|10|notification-push-preflight|ok|port=com.pandora.server.loadtest.LocalPushRecorder, emas=False, event=10141|
|20261215t163912z|mixed|30|notification-push-preflight|ok|port=com.pandora.server.loadtest.LocalPushRecorder, emas=False, event=10141|
|20261215t163912z|mixed|50|notification-push-preflight|ok|port=com.pandora.server.loadtest.LocalPushRecorder, emas=False, event=10141|

|运行|场景|人数|触发记录|liaison Δ|通知已核对|收件集合正确|排除作者|替身成功调用|替身唯一成功键|缺口|
|---|---|---|---|---|---|---|---|---|---|---|
|20261215t162739z|notification|2|4|4|4|4|4|4|4|0|
|20261215t162739z|mixed|2|4|4|4|4|4|4|4|0|
|20261215t163912z|notification|10|90|90|90|90|90|90|90|0|
|20261215t163912z|notification|30|267|267|267|267|267|267|267|0|
|20261215t163912z|notification|50|448|448|448|448|448|448|448|0|
|20261215t163912z|mixed|10|90|90|90|90|90|90|90|0|
|20261215t163912z|mixed|30|270|270|270|270|270|270|270|0|
|20261215t163912z|mixed|50|449|449|449|449|449|449|449|0|

|运行|场景|人数|排空秒|未结算键|注入队列丢弃日志|终态失败日志|
|---|---|---|---|---|---|---|
|20261215t162739z|notification|2|0.009|0|0|0|
|20261215t162739z|mixed|2|0.014|0|0|0|
|20261215t163912z|notification|10|0.012|0|0|0|
|20261215t163912z|notification|30|0.007|0|0|0|
|20261215t163912z|notification|50|0.01|0|0|0|
|20261215t163912z|mixed|10|0.006|0|0|0|
|20261215t163912z|mixed|30|0.007|0|0|0|
|20261215t163912z|mixed|50|0.009|0|0|0|

|运行|场景|人数|推送调用|尝试/结果分布|入口记录|
|---|---|---|---|---|---|
|20261215t162739z|notification|2|4|a1:success=4|4|
|20261215t162739z|mixed|2|4|a1:success=4|4|
|20261215t163912z|notification|10|90|a1:success=90|90|
|20261215t163912z|notification|30|267|a1:success=267|267|
|20261215t163912z|notification|50|448|a1:success=448|448|
|20261215t163912z|mixed|10|90|a1:success=90|90|
|20261215t163912z|mixed|30|270|a1:success=270|270|
|20261215t163912z|mixed|50|449|a1:success=449|449|

替身观测时差（同一主机 UTC 毫秒；业务响应完成时间取触发请求返回后的 flow 记录时间，替身接收时间取记录型端口入口 `atMs`；同一主机时钟无 NTP 偏移，时差可为负，表示推送线程在响应返回前已进入替身）：

|运行|场景|人数|样本|最小 ms|中位 ms|最大 ms|计算基准|
|---|---|---|---|---|---|---|---|
|20261215t162739z|notification|2|4|-4|-3|-2|stub entry atMs - business response utc_ms (same host UTC ms)|
|20261215t162739z|mixed|2|4|-4|-2|-1|stub entry atMs - business response utc_ms (same host UTC ms)|
|20261215t163912z|notification|10|90|-3|-1|0|stub entry atMs - business response utc_ms (same host UTC ms)|
|20261215t163912z|notification|30|267|-5|-1|0|stub entry atMs - business response utc_ms (same host UTC ms)|
|20261215t163912z|notification|50|448|-7|-1|129|stub entry atMs - business response utc_ms (same host UTC ms)|
|20261215t163912z|mixed|10|90|-2|-1|0|stub entry atMs - business response utc_ms (same host UTC ms)|
|20261215t163912z|mixed|30|270|-2|-1|0|stub entry atMs - business response utc_ms (same host UTC ms)|
|20261215t163912z|mixed|50|449|-15|-1|0|stub entry atMs - business response utc_ms (same host UTC ms)|

推送队列容量 256、2 个推送线程来自生产调度器；正常压测未人为制造饱和或丢弃。首次失败模式在 2 人校准中按同一事件和收件人恰好记录两次尝试（先失败后成功，无第三次）；慢响应模式在替身门闩释放前已确认业务响应成功、已提交事实在独立数据库连接中可见。真实设备送达率、真实 EMAS 云端受理与终端点击跳转不在本机报告范围。

同机资源竞争限制：JMeter、应用、隔离 MySQL、替身与设施采样共享同一台机器的 CPU、内存和磁盘，容量结果仅作为本机基线；跨运行窗口的设施数据不相互关联，详见 `performance/report.md`。

详见 `performance/report.md` 的同 run ID/UTC 窗口设施关联表（SQL digest、Hikari、JVM/CPU/GC）以及完整分档原始证据；缺失指标在总报告中按 N/A 及原因列出。

### 环境、口径与复测说明

- 本机 Windows 11 + JDK 17 + MySQL 9.3（隔离实例端口 33306，数据目录 `.runtime/mysql-data`）+ Apache JMeter 5.6.3 + Spring Boot 应用单实例；每档重建独立测试库并执行正式 Flyway 迁移基线、组织预检和启动迁移，种入 52 个账号（含 1 名创始人和 1 个独立未读探测账号）、3000 任务、10140 条通知基线、50 个合成客户及员工查看授权。
- 应用以 `dev,loadtest` profile 启动；`loadtest` 配置只替换 `NotificationPushPort` 为本机 `LocalPushRecorder`（`@Primary`），保留生产 `NotificationPushScheduler` 的 after-commit 登记、256 容量有界队列、2 推送线程、单次重试与异常隔离。预检确认 EMAS 适配器未装配、AppKey 为空且调度器实际持有该替身。真实设备送达率、真实 EMAS 云端受理与客户端点击跳转不在本机报告范围。
- 业务 HTTP 与推送证据分列：`samples.csv` 记录每个 JMeter sampler 标签、UTC 毫秒、耗时、账号、角色、状态和错误；`push-sink.jsonl` 记录替身每次入口与结果；`triggers.csv` 记录业务触发记录；`reconciliation.json` 按 liaison、通知事件、收件关系与替身唯一键逐项对账；`drain.json` 记录采样后最多 60 秒排空的耗时、未结算键和丢弃/终态失败日志数；`push-observation.csv` 记录业务响应完成到替身入口的同机 UTC 毫秒时差。
- 正式通知与 mixed 场景均执行 10/30/50 VU，独立预热 60 秒、采样窗口约 600 秒；2 人校准为缩短窗口（180 秒），用于断言、慢响应、首次失败重试和推送对账验证。登录错峰、通知触发每 VU 60 秒确定性错峰、列表/未读数每 VU 30～60 秒固定种子节奏、详情独立采样、标读由独立未读探测账号执行并断言本人未读数恰减一并核验读态持久化；每个 VU 首次详情请求附带跨账号无权读取拒绝断言。
- `notifications-trigger` 向该 VU 获授权的独立客户追加唯一待审对接记录，预期收件集合固定为创始人且不含作者；正式档不在业务窗口内做逐次 SQL 探针，采样后只读对账。慢响应校准在替身入口用独立 JDBC 连接确认通知事件和收件关系已提交，门闩释放前业务响应成功、释放后成功；首次失败模式对同一事件和收件人恰好两次尝试（先失败后成功，无第三次）。
- 混合场景并发运行任务月视图普通首读与 15 秒条件读取、每 VU 10 分钟内错峰一次日志创建、通知触发及列表/未读数/详情读取；任务月视图稳定 304 与失效路径按标签和状态分组，稳定提前命中的独立验收见模块 A 的稳定窗口证据。
- 缺失指标不填零：Hikari acquire 毫秒与 timeout 计数器在 Hikari MBean 未暴露，标 N/A；Recv-Q/accept backlog（Windows 无 `ss`）、RSS、主机磁盘 I/O、GC 单次最长暂停未采集，标 N/A；SQL 窗口 P95 因只保留 digest 累计值标 N/A。所有组件同机运行，容量结果仅作本机基线。

### 失败与复测记录

|尝试/阶段|观察|处置与复核|
|---|---|---|
|`notification 30 VU` 第一次|4/262 触发请求在 60 秒轮询间隔后复用被服务端关闭的客户端长连接失败（客户端 transport，服务端无对应请求）；并非业务字段错误|将 office Groovy 客户端改为每次请求显式关闭连接的 `HttpURLConnection`，重跑 30 VU 后 267/267 业务事件、通知与替身调用一致，0 错误|
|`notification 50 VU` 第一次|202 个线程同时登录导致 43 个客户端连接失败；失败线程又因未设置 `periodMs` 产生无延迟空转，产生大量 401/传输失败样本|清理该失败档；将确定性错峰等待移到登录之前并始终先写入 `periodMs`，重跑 50 VU 后 448/448 对账一致，0 错误|
|`mixed 10 VU` 第一次|运行期间主机休眠，JMeter 线程被暂停后恢复导致采样窗不连续、仅 65 个样本|判定证据无效并清理，唤醒后重跑 10 VU，90/90 事件与替身对账一致，0 错误|
|`mixed 30 VU` / `mixed 50 VU`|均一次运行通过；分别 270/270、449/449 触发与替身对账一致，0 错误、0 丢弃、0 未结算|纳入正式证据|

### 运行编号与证据

- 校准：`20261215t162739z`（2 VU notification + mixed，含推送预检、慢响应门闩、首次失败重试与独立数据库提交核对）。
- 正式：`20261215t163912z`（notification 10/30/50 VU；mixed 10/30/50 VU；全部 600s 采样窗口；触发对账 90/267/448 与 90/270/449）。
- 产物：`performance/evidence/office/`（既有日志 `20261215t150328z`、`20261215t150429z` 保留未改；新增校准与正式证据）、`performance/office.md`、`performance/report.md`。原始 JMeter JTL/CSV、每个阶段窗口、设施 5 秒采样、SQL digest、推送入口/结果与对账明细均在对应档位目录内；未保存真实口令、令牌或正文。
