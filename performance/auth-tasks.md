# 模块 A 登录与任务列表负载观测

正式运行 [20261215t153059z](evidence/auth-tasks/20261215t153059z)，校准 [20261215t145919z](evidence/auth-tasks/20261215t145919z)。采集版本 `a2b3bbcda6d19dbb5da1a36abe79c4ea79c4a9cc`。样本来自本机隔离测试库（MySQL 9.3）与单个应用实例，使用 JMeter 5.6.3 执行 `performance/auth-tasks.jmx`。结果仅反映本次机器与合成数据。

## 任务列表标签

每档先预热 60 秒，再以 `task_pace_ms` 独立节奏采样 10 分钟（校准为 60 秒）。员工与部门负责人分别按种子清单断言 total、有序 ID 与 last；样本按 label/role 分开统计。

|运行|人数|标签|角色|样本|200|均值 ms|P95 ms|请求/s|错误|
|---|---|---|---|---|---|---|---|---|---|
|20261215t145919z|2|task-default|head|18|18|41.256|107.936|0.334|0|
|20261215t145919z|2|task-default|employee|18|18|44.066|108.093|0.334|0|
|20261215t145919z|2|task-filter|head|18|18|58.46|106.683|0.334|0|
|20261215t145919z|2|task-filter|employee|18|18|58.219|112.225|0.334|0|
|20261215t145919z|2|task-deep|head|17|17|38.612|64.048|0.335|0|
|20261215t145919z|2|task-deep|employee|17|17|41.166|65.604|0.335|0|
|20261215t153059z|10|task-default|head|190|190|31.552|41.565|0.321|0|
|20261215t153059z|10|task-default|employee|1710|1710|32.519|43.137|2.875|0|
|20261215t153059z|10|task-filter|head|190|190|46.324|68.971|0.321|0|
|20261215t153059z|10|task-filter|employee|1705|1705|49.666|67.599|2.871|0|
|20261215t153059z|10|task-deep|head|190|190|29.928|43.419|0.321|0|
|20261215t153059z|10|task-deep|employee|1701|1701|31.546|43.252|2.875|0|
|20261215t153059z|30|task-default|head|463|463|62.444|295.789|0.782|0|
|20261215t153059z|30|task-default|employee|4146|4146|68.526|306.202|6.977|0|
|20261215t153059z|30|task-filter|head|463|463|699.3|1166.167|0.782|0|
|20261215t153059z|30|task-filter|employee|4139|4139|717.912|1212.005|6.987|0|
|20261215t153059z|30|task-deep|head|462|462|72.953|332.916|0.782|0|
|20261215t153059z|30|task-deep|employee|4127|4127|72.266|317.973|6.988|0|
|20261215t153059z|50|task-default|head|476|476|712.328|2074.131|0.8|0|
|20261215t153059z|50|task-default|employee|4214|4214|743.77|2017.85|7.083|0|
|20261215t153059z|50|task-filter|head|473|473|1881.271|3458.825|0.798|0|
|20261215t153059z|50|task-filter|employee|4204|4204|1873.516|3457.502|7.089|0|
|20261215t153059z|50|task-deep|head|472|472|672.757|1765.533|0.802|0|
|20261215t153059z|50|task-deep|employee|4185|4185|735.858|2002.006|7.087|0|

### 集中登录

每档 5 批，每批每人一次登录，批次通过同步定时器同时起跑；`auth-me-probe` 独立采样并核对账号身份，不计入登录耗时。

|运行|人数|批次数|批次秒合计|登录样本|登录 200|均值 ms|P95 ms|批次请求/s|探测样本|探测 200|
|---|---|---|---|---|---|---|---|---|---|---|
|20261215t145919z|2|5|0.034|10|10|488.46|835.103|294.118|10|10|
|20261215t153059z|10|5|0.91|50|50|760.731|1153.882|54.945|50|50|
|20261215t153059z|30|5|7.267|150|150|1316.936|2334.436|20.641|150|150|
|20261215t153059z|50|5|13.474|250|250|1959.068|3397.487|18.554|250|250|

### 条件读取、失效与索引缺失

`stable` 窗口冻结写入，页面表示索引命中时返回 304 且任务表读取增量为 0；`mutate` 通过业务路径编辑任务并验证失效重算；`index-replay` 在受控重启后带原 ETag 重放，完整列表 SQL 导致 task 表读取增量 > 0；`index-control` 紧随其后命中提前 304，增量为 0。

|运行|人数|阶段|标签|样本|200|304|P95 ms|task 行读取 Δ|
|---|---|---|---|---|---|---|---|---|
|20261215t145919z|2|prime|task-calendar-full|2|2|0|28.546|3600|
|20261215t145919z|2|prime|task-full|2|2|0|29.831|3600|
|20261215t145919z|2|stable|task-calendar-stable|2|0|2|8.935|0|
|20261215t145919z|2|stable|task-stable-early|2|0|2|97.171|0|
|20261215t145919z|2|mutate|task-calendar-changed|2|2|0|28.31|3638|
|20261215t145919z|2|mutate|task-invalidated-recompute|2|2|0|35.455|3638|
|20261215t153059z|10|prime|task-calendar-full|10|10|0|110.95|18000|
|20261215t153059z|10|prime|task-full|10|10|0|56.858|18000|
|20261215t153059z|10|stable|task-calendar-stable|10|0|10|27.403|0|
|20261215t153059z|10|stable|task-stable-early|10|0|10|193.088|0|
|20261215t153059z|10|mutate|task-calendar-changed|10|10|0|51.092|18206|
|20261215t153059z|10|mutate|task-invalidated-recompute|10|10|0|56.663|18206|
|20261215t153059z|30|prime|task-calendar-full|30|30|0|333.23|54000|
|20261215t153059z|30|prime|task-full|30|30|0|1428.6|54000|
|20261215t153059z|30|stable|task-calendar-stable|30|0|30|34.906|0|
|20261215t153059z|30|stable|task-stable-early|30|0|30|349.253|0|
|20261215t153059z|30|mutate|task-calendar-changed|30|30|0|1645.877|54618|
|20261215t153059z|30|mutate|task-invalidated-recompute|30|30|0|304.663|54618|
|20261215t153059z|50|prime|task-calendar-full|50|50|0|581.324|90000|
|20261215t153059z|50|prime|task-full|50|50|0|2788.236|90000|
|20261215t153059z|50|stable|task-calendar-stable|50|0|50|41.641|0|
|20261215t153059z|50|stable|task-stable-early|50|0|50|546.418|0|
|20261215t153059z|50|mutate|task-calendar-changed|50|50|0|3098.033|91030|
|20261215t153059z|50|mutate|task-invalidated-recompute|50|50|0|580.281|91030|

|运行|人数|窗口|模式|状态码|task 行读取 Δ|耗时 ms|
|---|---|---|---|---|---|---|
|20261215t145919z|2|index-prime|prime|200|1200|36.305|
|20261215t145919z|2|index-replay|replay|304|1200|350.6641|
|20261215t145919z|2|index-control|control|304|0|106.7418|
|20261215t153059z|10|index-prime|prime|200|1200|28.3812|
|20261215t153059z|10|index-replay|replay|304|1200|555.3585|
|20261215t153059z|10|index-control|control|304|0|116.6233|
|20261215t153059z|30|index-prime|prime|200|1200|24.8495|
|20261215t153059z|30|index-replay|replay|304|1200|347.2918|
|20261215t153059z|30|index-control|control|304|0|119.0929|
|20261215t153059z|50|index-prime|prime|200|1200|24.12|
|20261215t153059z|50|index-replay|replay|304|1200|388.2726|
|20261215t153059z|50|index-control|control|304|0|118.7557|

### 复现与证据

```bash

bash performance/auth-tasks.sh calibrate

bash performance/auth-tasks.sh measure

bash performance/auth-tasks.sh publish <calibration> <measurement>

bash performance/auth-tasks.sh task-default   # 逐项机械检查，标签同 test-plan

```

原始样本见 `samples.csv`（window/batch/utc_ms/elapsed_ms/label/uid/role/query/page/mode/code/error/etag），阶段边界与 task 表读取增量见 `windows.csv`，JMeter 原始记录见 `requests.jtl`，数据基线见 `baseline.json` 与 `manifest.json`。所有账号、任务、通知与日志均为合成数据，未保存真实口令、令牌或正文。

### 环境与复测说明

- 本机隔离 MySQL 9.3 测试库，每档重建空库执行正式迁移基线、组织预检与启动迁移；应用单实例
  监听 127.0.0.1，Tomcat 最大 200 线程，Hikari 2～10 连接、获取超时 10 秒，JDK 17。
- JMeter 5.6.3 执行 `performance/auth-tasks.jmx`，JSR223 Groovy 流程使用 Java HttpClient，
  每线程独立会话令牌与 ETag，超时 30 秒，禁用重定向。所有账号、任务、通知、日志为合成数据。
- `samples.csv` 每行记录窗口、登录批次、UTC 毫秒、耗时、标签、账号序号、角色、查询名、页码、
  模式、HTTP 状态、错误类别与 ETag（仅头部值）。`windows.csv` 记录每次 JMeter 阶段的实际
  起止、时长、退出码及 task 表行读取增量。
- 登录批次以同步定时器同时起跑；`auth-me-probe` 单独标签并独立计时。任务三标签按线程独占
  账号、固定角色和分页；`task-pace` 为每标签请求间隔。P95 取升序原始样本第 ceil(0.95×n) 项。
- 基线、预期有序 ID 清单与运行时参数由 `fixture.py` 生成；口令只在进程环境变量中传递，
  不写入清单、样本或日志。证据目录只保留合成数据与脱敏统计。
