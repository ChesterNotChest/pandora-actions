# 压测报告：add-load-test-business-flows（20261217t172453Z + 补测 20261218t044833Z / 20261219t165226Z）

## 0. 主结论

- **正式采样规模与总体结果**：formal-results.jtl 共 310568 条样本、387 条失败、错误率 0.1246%；平均响应时间 1783.53 ms，P95 7529.10 ms，P99 20001.00 ms。
- **200 人任务读取**：task-deep 平均 1600.31 ms、P95 2575.00 ms、P99 3191.96 ms；task-default 平均 1597.82 ms、P95 2557.00 ms、P99 3153.40 ms；task-filter 平均 1651.77 ms、P95 2625.00 ms、P99 3198.29 ms；三个标签失败均为 0。
- **业务链混合**：10/30/50/100/200 五档均完成 60 s 预热 + 600 s 正式采样，六链整链合计 17065 样本、失败 193；200 档整链 4533 样本、失败 193、平均 25371.81 ms、P95 93649.90 ms、P99 113741.58 ms，步骤子结果 19372 样本、失败 193。200 档补测运行 20261219t165226Z 仅补测该档：原会话准备阶段 HTTP 500 已通过准备阶段共享登录并发门限 32 修复并完成全部 200 线程就绪；正式窗口内业务负载与 60/600 秒计时未变。200 档高并发混合链在共享 dev 连接池（上限 10）上出现 Hikari 10s 连接等待超时与 HTTP 500，实际失败样本按原样计入报告，未重试、未降级。
- **失败事实**：最终正式采样 310568 条中失败 387 条（错误率 0.1246%），其中主运行 MySQL与Hikari · 30人:task-deep 的 1 条响应码 0、响应消息 transport、耗时 25 ms；200 档业务链混合补测正式失败 386 条（整链 193 条、步骤子结果 193 条，均为 HTTP 500 或 timeout），系 200 并发混合链在共享 dev 连接池（上限 10）及 HTTP 30s/hikari 10s 超时下的实际负载结果。JTL 中无业务断言失败记录，未修改业务代码。
- **其他模块**：登录与任务、通知与日志、HTTP与JVM 正式采样失败均为 0；MySQL与Hikari 除上述 1 条外其余档位与标签失败为 0；业务链混合 200 档正式失败 386 条已按实测记录，200 档会话准备阻塞已修复并进入采样，原缺口关闭。预热阶段 200 档业务链混合另有 120 条 HTTP 500 记录，详见 3/5 节。
- **吞吐口径**：各档位、模块、操作串行执行，且补测与主运行之间存在时间间隔；报告只给出模块×档位×操作同期样本内的吞吐，不提供跨档位合并吞吐。


## 统计图与解读

### 图表来源与关键说明

最新完整原生 HTML 报告：[打开报告首页](/E:/AI/pandora-actions/outputs/load-test/analysis/merged-20261219t165226Z/report-full/index.html)。配套 [正式采样 JTL](/E:/AI/pandora-actions/outputs/load-test/analysis/merged-20261219t165226Z/formal-results.jtl) 共 310568 条、[完整阶段 JTL](/E:/AI/pandora-actions/outputs/load-test/analysis/merged-20261219t165226Z/complete-results.jtl) 共 375501 条，均从三份归档按合并记录生成，保留原始时间戳。HTML 的统计窗口设为 400000，覆盖全部正式样本。

本节既有截图保留 20261218 合并快照（286663 条正式样本、1 条失败），图源为 outputs/load-test/gui/20261217t172453Z/report/index.html 及其菜单页面 content/pages/OverTime.html、ResponseTimes.html、Throughput.html；下文截图图源中的 report/ 均指该历史目录。补测后的完整交互图表在上方最新 HTML 入口。

JMeter 5.6.3 默认 jmeter.reportgenerator.statistic_window=20000 对百分位做滑动样本窗口评估：首页 Statistics 表 Total 行的 median 3523.0 ms、P90 9453.9 ms、P95 14585.9 ms、P99 55789.49 ms 取自 JTL 末尾 20000 条业务链混合 100 人档样本；全量 286663 条的精确值为 median 197.0 ms、P90 2450.0 ms、P95 4211.80 ms、P99 11093.08 ms，本报告正文采用全量值。228 个标签各自最大 15533 条样本，按分钟聚合最大 4740 条，均小于 20000，按标签与按分钟的原生曲线未受该窗口截断。原生 Bytes Throughput Over Time 按 JTL bytes 字段绘制：230600 行为 2 字节、56062 行业务链步骤行为 0 字节、1 行为 9 字节，sentBytes 全部为 0，并非完整响应字节统计；Latency 在 230601 行为 0，Connect 在全部 286663 行为 0，筛选出的 task-default 样本 Latency 与 Connect 全为 0。

原生页面提供勾选式标签图例：含 228、229、456 个序列的原生图筛选登录与任务模块 10、30、50、100、200 人档 task-default（Transactions Per Second 为 task-default-success），因为原生图例页脚仍列出全部标签，这些图截取标题与绘图区，所选序列颜色见解读；其余原生图保留全部原生序列。Customs Graphs 页面在该报告中无自定义图。

可独立浏览的自绘 HTML：[打开可独立浏览的 HTML 图表](report-assets/performance-charts.html)。

### 自绘 HTML 图表（逐图）

#### 任务默认列表：响应时间

![任务默认列表响应时间对比](report-assets/custom-01-task-default-response.png)

图源：report-assets/performance-charts.html，任务默认列表：响应时间卡片。解读：task-default 在 10、30、50、100、200 人档平均响应时间为 134.62、112.17、115.56、263.62、1597.82 ms，P95 为 275.50、176.00、190.00、521.00、2557.00 ms，P99 为 557.90、218.00、261.92、756.98、3153.40 ms，200 人档三项同步抬升。

#### 任务筛选：响应时间

![任务筛选响应时间对比](report-assets/custom-02-task-filter-response.png)

图源：report-assets/performance-charts.html，任务筛选：响应时间卡片。解读：task-filter 在 10、30、50、100、200 人档平均响应时间为 168.54、144.88、157.44、315.30、1651.77 ms，P95 为 335.00、218.00、251.00、578.60、2625.00 ms，P99 为 612.38、257.00、338.00、819.76、3198.29 ms，30 人档最低、200 人档最高。

#### 通知列表：响应时间

![通知列表响应时间对比](report-assets/custom-03-notifications-list-response.png)

图源：report-assets/performance-charts.html，通知列表：响应时间卡片。解读：notifications-list 在 10、30、50、100、200 人档平均响应时间为 102.81、97.53、97.82、98.50、100.35 ms，P95 为 146.90、139.45、133.00、137.00、134.00 ms，P99 为 227.00、172.87、152.98、157.00、159.00 ms。30 人档以后曲线基本平坦，10 人档 P99 为五档最高，各档失败数均为 0。

#### 混合日历业务链：响应时间

![混合日历业务链响应时间对比](report-assets/custom-04-mixed-chain-response.png)

图源：report-assets/performance-charts.html，混合日历业务链：响应时间卡片。解读：混合日历业务链整链 10、30、50、100 人档平均响应时间为 935.29、16075.88、24234.35、51115.11 ms，P95 为 1351.15、26792.50、32141.25、63195.25 ms，P99 为 1951.96、31955.68、35191.31、67301.85 ms，30 人档起陡升、100 人档最高。200 人档会话准备 HTTP 500 未进入采样，图中 200 位置无数据点，曲线截至 100 人。

#### 任务默认列表：吞吐量

![任务默认列表吞吐量对比](report-assets/custom-05-task-default-throughput.png)

图源：report-assets/performance-charts.html，任务默认列表：吞吐量卡片。解读：task-default 在 10、30、50、100、200 人档同期样本吞吐为 2.891、8.837、14.642、25.746、25.132 样本/秒，10 至 100 人档近似线性上升，100 至 200 人档基本持平（图中显示为两位小数 2.89、8.84、14.64、25.75、25.13，正文表为三位小数全量 JTL 值）。200 人档吞吐持平而平均响应时间从 263.62 ms 升至 1597.82 ms，形成吞吐平台与延迟放大拐点。

#### MySQL 深分页：错误率

![MySQL 深分页错误率对比](report-assets/custom-06-mysql-deep-error-rate.png)

图源：report-assets/performance-charts.html，MySQL 深分页：错误率卡片。解读：MySQL/Hikari 的 task-deep 在 10、50、100、200 人档错误率为 0%，30 人档为 0.5000%（200 条中 1 条失败，响应码 0、响应消息 transport、耗时 25 ms）。该样本是正式采样及全部阶段的唯一失败，其余标签与档位失败数均为 0。

### 原生 JMeter 图表（逐图）

#### 首页 Dashboard

##### Requests Summary

![原生 JMeter Requests Summary](report-assets/native-dashboard-requests-summary.png)

图源：report/index.html，Requests Summary（flot-requests-summary）。解读：原生饼图按 286663 条正式样本绘制，PASS 286662 条、FAIL 1 条（0.0003%），标签四舍五入显示 PASS 100%、FAIL 0%。唯一失败为 MySQL/Hikari 30 人档 task-deep 的响应码 0、transport 样本。

#### OverTime 页面

##### Response Times Over Time

![原生 JMeter Response Times Over Time](report-assets/native-overtime-response-times.png)

图源：report/content/pages/OverTime.html，Response Times Over Time（flotResponseTimesOverTime）。解读：筛选登录与任务 task-default 的 10、30、50、100、200 人档，颜色依次为紫、金黄、红、近白、深灰蓝；10/30/50 人档平均响应时间约 100 至 200 ms，100 人档约 200 ms 并有一分钟尖峰接近 760 ms，200 人档约 1500 至 1750 ms。该分布与 2.2 节 task-default 平均 134.62、112.17、115.56、263.62、1597.82 ms 的档位趋势一致。

##### Response Time Percentiles Over Time (successful responses)

![原生 JMeter Response Time Percentiles Over Time](report-assets/native-overtime-response-time-percentiles.png)

图源：report/content/pages/OverTime.html，Response Time Percentiles Over Time (successful responses)（flotResponseTimePercentilesOverTime）。解读：原生图展示成功响应的 Min、Median、90th、95th、99th、Max 六条序列，早期窗口较低，约 02:00 附近抬升，后段高负载尾部急升，Max 约 69465 ms、99th 约 61622 ms。该形态与正式采样全量 P95 4211.80 ms、P99 11093.08 ms 及业务链混合 100 人档整链 P99 62769.11 ms 的长尾事实对应。

##### Active Threads Over Time

![原生 JMeter Active Threads Over Time](report-assets/native-overtime-active-threads.png)

图源：report/content/pages/OverTime.html，Active Threads Over Time（flotActiveThreadsOverTime）。解读：筛选登录与任务 10、30、50、100、200 人档，选中标签为黑色、未选为灰色，图中依次出现 10、30、50、100、200 五段活跃线程平台，对应五档串行执行。图例中业务链混合只有 10、30、50、100 四档，无 200 档，与 2.6.4 节 200 档未进入业务链采样一致。

##### Bytes Throughput Over Time

![原生 JMeter Bytes Throughput Over Time](report-assets/native-overtime-bytes-throughput.png)

图源：report/content/pages/OverTime.html，Bytes Throughput Over Time（flotBytesThroughputOverTime）。解读：原生图展示 Bytes received per second 与 Bytes sent per second 两条序列，接收方向在早期窗口达到峰值 158.5 Bytes/sec 后回落，发送方向全为 0。该图按 JTL bytes 字段以 60 秒桶汇总绘制（230600 行 2 字节、56062 行 0 字节、1 行 9 字节），单位为 Bytes/sec，并非完整响应字节统计。

##### Latencies Over Time

![原生 JMeter Latencies Over Time](report-assets/native-overtime-latencies.png)

图源：report/content/pages/OverTime.html，Latencies Over Time（flotLatenciesOverTime）。解读：筛选登录与任务 task-default 的 10、30、50、100、200 人档（颜色同 Response Times Over Time），五档曲线均贴在 0 ms，原生纵轴范围 -1 至 1 ms。JTL 中这 46716 条 task-default 样本的 Latency 字段实际采集为 0，图中没有档位间延迟差异。

##### Connect Time Over Time

![原生 JMeter Connect Time Over Time](report-assets/native-overtime-connect-time.png)

图源：report/content/pages/OverTime.html，Connect Time Over Time（flotConnectTimeOverTime）。解读：筛选登录与任务 task-default 的 10、30、50、100、200 人档（颜色同上），五档曲线均贴在 0 ms，原生纵轴范围 -1 至 1 ms。JTL 全部 286663 条样本的 Connect 字段实际采集为 0，这 46716 条 task-default 样本同样为 0。

#### ResponseTimes 页面

##### Response Time Percentiles

![原生 JMeter Response Time Percentiles](report-assets/native-responsetimes-percentiles.png)

图源：report/content/pages/ResponseTimes.html，Response Time Percentiles（flotResponseTimesPercentiles）。解读：筛选登录与任务 task-default 的 10、30、50、100、200 人档（颜色同 Response Times Over Time），10/30/50 人档曲线靠近底部，100 人档中高百分位抬升并在尾部上翘，200 人档整体最高、P90 之后明显变陡。该排序与 2.2 节 200 人档平均 1597.82 ms、P95 2557.00 ms、P99 3153.40 ms 和 100 人档平均 263.62 ms、P95 521.00 ms、P99 756.98 ms 一致。

##### Response Time Overview

![原生 JMeter Response Time Overview](report-assets/native-responsetimes-overview.png)

图源：report/content/pages/ResponseTimes.html，Response Time Overview（flotSyntheticResponseTimeDistribution）。解读：不超过 500 ms 的请求约 18 万条，500 至 1500 ms 约 4.2 万条，大于 1500 ms 约 6 万条，错误请求 1 条。大于 1500 ms 的柱体明显，对应正式采样平均 1129.96 ms、P95 4211.80 ms、P99 11093.08 ms 的长尾分布。

##### Time Vs Threads

![原生 JMeter Time Vs Threads](report-assets/native-responsetimes-time-vs-threads.png)

图源：report/content/pages/ResponseTimes.html，Time Vs Threads（flotTimesVsThreads）。解读：筛选登录与任务 task-default 的 10、30、50、100、200 人档原始标签，10/30/50 人档数据点集中在约 400 ms 以下，100 人档落在约 80 至 100 活跃线程、响应时间约 200 至 1400 ms，200 人档落在约 180 至 200 活跃线程、响应时间约 1600 至 3400 ms。同一任务响应时间随活跃线程数升高而抬升，与 2.2 节 task-default 各档数据一致。

##### Response Time Distribution

![原生 JMeter Response Time Distribution](report-assets/native-responsetimes-distribution.png)

图源：report/content/pages/ResponseTimes.html，Response Time Distribution（flotResponseTimeDistribution）。解读：筛选登录与任务 task-default 的 10、30、50、100、200 人档（颜色同 Response Times Over Time），10/30/50 人档集中在 300 ms 以下，100 人档尾部延伸至约 900 ms，200 人档形成约 600 至 3000 ms 以上宽分布、峰值约 1300 至 1500 ms。该分布与 2.2 节 200 人档平均 1597.82 ms、P95 2557.00 ms、P99 3153.40 ms 一致。

#### Throughput 页面

##### Hits Per Second

![原生 JMeter Hits Per Second](report-assets/native-throughput-hits-per-second.png)

图源：report/content/pages/Throughput.html，Hits Per Second（flotHitsPerSecond）。解读：原生图只有 hitsPerSecond 一条全标签汇总序列，峰值约 77 至 78 hits/s（约 02:10 至 02:25），后段约 14:00 附近约 30 至 38 hits/s，其余时段较低，阶段之间由原生折线连接。按 1.3 节口径，报告吞吐仍按模块×档位×操作同期样本列示。

##### Codes Per Second

![原生 JMeter Codes Per Second](report-assets/native-throughput-codes-per-second.png)

图源：report/content/pages/Throughput.html，Codes Per Second（flotCodesPerSecond）。解读：原生图展示响应码 0、200、304 三条序列，200 序列占主体并在集中窗口达到约 77 至 78 responses/s，304 序列在若干读取窗口约 10 至 14 responses/s，0 序列贴近底部。0 对应 5.1 节唯一 1 条响应码 0 的 transport 失败，正式采样没有其他 4xx 或 5xx 序列。

##### Transactions Per Second

![原生 JMeter Transactions Per Second](report-assets/native-throughput-transactions-per-second.png)

图源：report/content/pages/Throughput.html，Transactions Per Second（flotTransactionsPerSecond）。解读：筛选登录与任务 task-default-success 的 10、30、50、100、200 人档（颜色依次为蓝灰、黄、紫、深灰蓝、红），五段阶梯平台吞吐约 2.89、8.84、14.64、25.75、25.13 transactions/s，与 2.2 节 2.891、8.837、14.642、25.746、25.132 样本/s 一致。每段末尾降至 0 是档位窗口结束后的阶段间隔。

##### Total Transactions Per Second

![原生 JMeter Total Transactions Per Second](report-assets/native-throughput-total-tps.png)

图源：report/content/pages/Throughput.html，Total Transactions Per Second（flotTotalTPS）。解读：原生图展示 Transaction-success 与 Transaction-failure 两条全标签汇总序列，成功序列与 Hits Per Second 形态一致，集中窗口峰值约 78 transactions/s；失败序列只有基线附近的极小点，对应唯一 1 条失败。该图为全部标签的全局汇总视图，没有按模块×档位×操作拆分。

##### Response Time Vs Request

![原生 JMeter Response Time Vs Request](report-assets/native-throughput-response-time-vs-request.png)

图源：report/content/pages/Throughput.html，Response Time Vs Request（flotResponseTimeVsRequest）。解读：全局请求约 1 至 50 requests/s 时响应时间中位数多在 500 ms 以下，约 50 至 105 requests/s 时中位数分散并出现约 1000 至 1750 ms 的高值；失败序列只有约 25 requests/s、25 ms 处的 1 个红点。全局请求数混合所有标签，高值对应高负载时段的长尾。

##### Latency Vs Request

![原生 JMeter Latency Vs Request](report-assets/native-throughput-latency-vs-request.png)

图源：report/content/pages/Throughput.html，Latency Vs Request（flotLatenciesVsRequest）。解读：成功点绝大多数贴近 0 ms，仅有约 75 ms 和 100 ms 两个孤立点，失败点接近 0 ms。JTL 中 230601 条样本 Latency 为 0（非零的 56062 条全部是业务链步骤），该图反映实际采集字段。

## 1. 数据来源、环境与口径

### 1.1 数据来源与样本总量

- 归档来源：主运行 performance/archive/20261217t172453Z/、补测运行 performance/archive/20261218t044833Z/、200 档业务链混合补测 performance/archive/20261219t165226Z/；最终合并记录见 performance/archive/20261219t165226Z/merge.json，各归档含脱敏 raw.zip、manifest.json、samples-summary.csv。
- 合并记录：主运行正式 218069，20261218 补测新增 business 10/30/50/100 四档 formal 68594 后正式 286663；本轮 20261219t165226Z 补测仅替换 200 档预热/正式（正式 23905、预热 2972）及索引重启记录后，完整样本 375501，正式样本 310568，正式失败 387。python performance/archive/recompute_merge.py --merge performance/archive/20261219t165226Z/merge.json 可从归档 raw 独立重算计数、失败数及正式平均/P95/P99。
- 核算文件：outputs/load-test/analysis/merged-20261219t165226Z/ 下的 formal-results.jtl、complete-results.jtl、report-full/statistics.json、merge.json，以及三份归档 raw 与合并记录。

| 文件 | 样本数 | 失败数 | 错误率 | 覆盖范围 |
| --- | --- | --- | --- | --- |
| formal-results.jtl | 310568 | 387 | 0.1246% | 正式采样阶段 |
| complete-results.jtl | 375501 | 507 | 0.1350% | 正式采样、预热及窗口外定量校验阶段 |

### 1.2 阶段维度与执行类型

阶段维度按 JTL 阶段划分：正式采样、预热、窗口外定量校验；执行类型按压测实现划分：持续负载与定量负载。正式采样阶段内同时包含持续执行与窗口内定量节拍执行，二者分列：

| 阶段维度 | 执行类型 | 模块 | 样本数 | 实现事实 |
| --- | --- | --- | --- | --- |
| 正式采样（600s 窗口） | 持续 | 登录与任务 | 139769 | 600s RunTime，1s ConstantTimer 节拍，task-default/task-filter/task-deep 在窗口内循环读取，无固定总量。 |
| 正式采样（600s 窗口） | 持续 | 通知与日志 | 31500 | 600s RunTime，各通知/日志标签按 10–60s 周期节拍在窗口内持续调度，无固定总量。 |
| 正式采样（600s 窗口） | 持续 | 业务链混合 10/30/50/100/200 | 92499 | 共享 60s 预热 + 600s 正式窗口；六链等权随机整链循环，预热与正式 JTL 分阶段；200 档由 20261219t165226Z 单独补测并合并。 |
| 正式采样（600s 窗口） | 定量（窗口内固定用量） | HTTP与JVM | 23400 | 每档每 VU 60 条样本，按 10s 节拍在 600s 窗口内执行；10/30/50/100/200 档合计 600/1800/3000/6000/12000 条。 |
| 正式采样（600s 窗口） | 定量（窗口内固定用量） | MySQL与Hikari | 23400 | 每档每 VU 60 条样本，按 10s 节拍在 600s 窗口内执行；10/30/50/100/200 档合计 600/1800/3000/6000/12000 条。 |
| 预热（准备） | 持续/窗口内定量按模块 | 已执行模块 | 39728 | 60s 预热阶段，模块执行类型与对应正式采样一致；含 200 档业务链混合预热 2972 条。 |
| 窗口外定量校验（准备/校验） | 定量（固定批次/路径） | 登录、固定检查、日志创建/回读、失效检查、恢复检查、停止检查、推送对账、标读检查、推送校准 | 25205 | 固定批次或固定路径，在正式采样窗口之外执行。 |

各类阶段样本量汇总：

| 类别 | 样本数 | 失败数 | 错误率 |
| --- | --- | --- | --- |
| 正式采样（持续 + 窗口内定量） | 310568 | 387 | 0.1246% |
| 预热（准备） | 39728 | 120 | 0.3021% |
| 窗口外定量校验（准备/校验） | 25205 | 0 | 0% |
| 合计（complete-results.jtl） | 375501 | 507 | 0.1350% |

### 1.3 指标口径

- 错误率 = success=false 样本数 ÷ 样本数。
- 平均响应时间、P95、P99 均取 JTL 的 elapsed 原始值；P95、P99 采用 JMeter 百分位口径（位置 p × (n + 1)，1 起始线性插值），与 report/statistics.json 中各标签的 pct2ResTime、pct3ResTime 一致。
- 吞吐仅在模块×档位×操作同期样本内计算：样本数 ÷（最晚 timeStamp+elapsed − 最早 timeStamp）的秒数；不同档位、阶段之间不合并吞吐。
- 业务链混合的整链标签 business-chain:场景 与步骤子结果标签 business-step:场景:步骤 分别汇总；整链吞吐只按整链样本计算，步骤吞吐单列，整链与步骤不合并为同一吞吐口径。

### 1.4 执行环境

- 运行入口与容器：统一原生计划 performance/gui/完整性能测试.jmx；env_control.py 通过 compose 项目 pandora-performance-unified 运行 1 个后端容器与 1 个 MySQL 容器，应用映射 http://127.0.0.1:18080，MySQL 映射 127.0.0.1:33306/runtime_test（env.json、env_control.py、performance/gui/compose.yaml）。
- 环境参数（env.json）：baseUrl=http://127.0.0.1:18080，dbHost=127.0.0.1，dbPort=33306，dbName=runtime_test，dbUser=fixture，业务链 200 档 profile=dev,loadtest，reuse_session=false，save_journal_state=true，窗口 business-200。
- 应用 profile：env_control.py 按域选择，MySQL/Hikari 域使用 prod（Hikari 池上限 30），其余业务域使用 dev,loadtest（池上限 10）；MySQL 版本记录为 8.4（db.log）。
- 施压端：本机 Windows 11、JMeter 5.6.3、Java 17.0.11，日志记录可用处理器 12、JMeter 最大堆 1024 MB（jmeter.log）。
- 被测应用 JVM（business-flows/30/out/gc.log 与 compose.yaml）：Java 17.0.21.1（Ubuntu）、G1 GC、CPU 12 total / 12 available、容器内存 7809 MB、堆 -Xms128m -Xmx512m、Tomcat 最大线程数 200。本次 formal-results.jtl、complete-results.jtl 未包含 CPU/内存利用率时间序列采样。
- 200 档业务链混合补测运行 20261219t165226Z 使用同一 dev,loadtest profile 与 60/600 秒窗口，准备阶段共享登录并发门限 32；索引 prime/replay/control 的 index/1/windows.csv 记录 task_fetch 为 1200/1200/0。

## 2. 正式采样阶段

正式采样阶段共 **310568** 条样本，失败 **387** 条，错误率 **0.1246%**，平均响应时间 **1783.53 ms**，P95 **7529.10 ms**，P99 **20001.00 ms**。各模块档位串行执行，吞吐按各模块×档位×操作同期样本列示。

### 2.1 正式采样阶段模块汇总

| 模块 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) |
| --- | --- | --- | --- | --- | --- | --- |
| HTTP与JVM | 23400 | 0 | 0% | 77.22 | 193.00 | 272.00 |
| MySQL与Hikari | 23400 | 1 | 0.0043% | 69.28 | 166.00 | 237.00 |
| 业务链混合 | 92499 | 386 | 0.4173% | 4923.87 | 15604.00 | 55181.00 |
| 登录与任务 | 139769 | 0 | 0% | 667.36 | 2151.00 | 2775.00 |
| 通知与日志 | 31500 | 0 | 0% | 55.55 | 105.00 | 136.00 |

注：业务链混合模块行包含整链行与步骤子结果行；整链口径见 2.6。

### 2.2 登录与任务 · 正式采样（持续）


##### task-deep

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 1728 | 0 | 0% | 135.31 | 304.55 | 530.23 | 2.892 |
| 30人 | 5291 | 0 | 0% | 111.83 | 176.00 | 220.00 | 8.841 |
| 50人 | 8761 | 0 | 0% | 114.65 | 192.00 | 272.00 | 14.642 |
| 100人 | 15474 | 0 | 0% | 266.66 | 533.00 | 771.75 | 25.756 |
| 200人 | 15201 | 0 | 0% | 1600.31 | 2575.00 | 3191.96 | 25.096 |

##### task-default

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 1734 | 0 | 0% | 134.62 | 275.50 | 557.90 | 2.891 |
| 30人 | 5311 | 0 | 0% | 112.17 | 176.00 | 218.00 | 8.837 |
| 50人 | 8807 | 0 | 0% | 115.56 | 190.00 | 261.92 | 14.642 |
| 100人 | 15533 | 0 | 0% | 263.62 | 521.00 | 756.98 | 25.746 |
| 200人 | 15331 | 0 | 0% | 1597.82 | 2557.00 | 3153.40 | 25.132 |

##### task-filter

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 1730 | 0 | 0% | 168.54 | 335.00 | 612.38 | 2.890 |
| 30人 | 5299 | 0 | 0% | 144.88 | 218.00 | 257.00 | 8.834 |
| 50人 | 8792 | 0 | 0% | 157.44 | 251.00 | 338.00 | 14.644 |
| 100人 | 15507 | 0 | 0% | 315.30 | 578.60 | 819.76 | 25.753 |
| 200人 | 15270 | 0 | 0% | 1651.77 | 2625.00 | 3198.29 | 25.074 |

### 2.3 通知与日志 · 正式采样（持续）


##### founder-observer:notification-unread-count

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 30 | 0 | 0% | 51.77 | 88.75 | 97.00 | 0.051 |
| 30人 | 30 | 0 | 0% | 46.83 | 75.60 | 80.00 | 0.051 |
| 50人 | 30 | 0 | 0% | 51.17 | 85.85 | 93.00 | 0.051 |
| 100人 | 30 | 0 | 0% | 62.13 | 105.60 | 110.00 | 0.051 |
| 200人 | 30 | 0 | 0% | 89.43 | 152.05 | 157.00 | 0.051 |

##### founder-observer:notifications-list

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 30 | 0 | 0% | 91.60 | 146.90 | 159.00 | 0.051 |
| 30人 | 30 | 0 | 0% | 86.03 | 124.85 | 132.00 | 0.051 |
| 50人 | 30 | 0 | 0% | 83.23 | 120.00 | 131.00 | 0.051 |
| 100人 | 30 | 0 | 0% | 86.00 | 131.25 | 134.00 | 0.051 |
| 200人 | 30 | 0 | 0% | 85.17 | 142.35 | 155.00 | 0.051 |

##### journal-create

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 10 | 0 | 0% | 119.20 | 446.00 | 446.00 | 0.037 |
| 30人 | 30 | 0 | 0% | 98.77 | 266.05 | 381.00 | 0.065 |
| 50人 | 50 | 0 | 0% | 90.66 | 119.90 | 342.00 | 0.108 |
| 100人 | 100 | 0 | 0% | 81.95 | 109.80 | 437.18 | 0.216 |
| 200人 | 200 | 0 | 0% | 94.52 | 168.00 | 253.99 | 0.412 |

##### journal-readback

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 10 | 0 | 0% | 55.50 | 83.00 | 83.00 | 0.037 |
| 30人 | 30 | 0 | 0% | 46.80 | 76.25 | 79.00 | 0.065 |
| 50人 | 50 | 0 | 0% | 54.66 | 97.75 | 150.00 | 0.108 |
| 100人 | 100 | 0 | 0% | 46.50 | 63.95 | 88.79 | 0.216 |
| 200人 | 200 | 0 | 0% | 48.12 | 66.85 | 93.94 | 0.412 |

##### journal-update

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 10 | 0 | 0% | 94.60 | 175.00 | 175.00 | 0.037 |
| 30人 | 30 | 0 | 0% | 92.60 | 138.50 | 144.00 | 0.065 |
| 50人 | 50 | 0 | 0% | 87.70 | 125.00 | 149.00 | 0.108 |
| 100人 | 100 | 0 | 0% | 80.54 | 111.85 | 163.80 | 0.216 |
| 200人 | 200 | 0 | 0% | 88.28 | 130.60 | 196.99 | 0.412 |

##### notification-unread-count

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 90 | 0 | 0% | 50.51 | 68.90 | 75.00 | 0.169 |
| 30人 | 270 | 0 | 0% | 50.15 | 73.45 | 91.03 | 0.504 |
| 50人 | 450 | 0 | 0% | 51.33 | 68.45 | 89.98 | 0.835 |
| 100人 | 900 | 0 | 0% | 51.00 | 70.00 | 84.99 | 1.657 |
| 200人 | 1800 | 0 | 0% | 53.08 | 70.00 | 87.00 | 3.313 |

##### notifications-detail

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 90 | 0 | 0% | 41.52 | 62.35 | 70.00 | 0.169 |
| 30人 | 270 | 0 | 0% | 39.00 | 52.90 | 71.29 | 0.504 |
| 50人 | 450 | 0 | 0% | 40.79 | 56.00 | 66.98 | 0.835 |
| 100人 | 900 | 0 | 0% | 40.92 | 56.00 | 73.98 | 1.657 |
| 200人 | 1800 | 0 | 0% | 43.12 | 57.95 | 68.00 | 3.313 |

##### notifications-list

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 90 | 0 | 0% | 102.81 | 146.90 | 227.00 | 0.169 |
| 30人 | 270 | 0 | 0% | 97.53 | 139.45 | 172.87 | 0.504 |
| 50人 | 450 | 0 | 0% | 97.82 | 133.00 | 152.98 | 0.835 |
| 100人 | 900 | 0 | 0% | 98.50 | 137.00 | 157.00 | 1.657 |
| 200人 | 1800 | 0 | 0% | 100.35 | 134.00 | 159.00 | 3.313 |

##### notifications-trigger

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 90 | 0 | 0% | 82.48 | 146.35 | 179.00 | 0.169 |
| 30人 | 270 | 0 | 0% | 73.87 | 99.00 | 151.44 | 0.504 |
| 50人 | 450 | 0 | 0% | 71.46 | 99.00 | 125.45 | 0.835 |
| 100人 | 900 | 0 | 0% | 70.28 | 103.95 | 135.96 | 1.657 |
| 200人 | 1800 | 0 | 0% | 71.44 | 114.00 | 171.96 | 3.313 |

##### task-calendar-full

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 10 | 0 | 0% | 66.80 | 90.00 | 90.00 | 0.213 |
| 30人 | 30 | 0 | 0% | 65.47 | 93.35 | 106.00 | 0.588 |
| 50人 | 50 | 0 | 0% | 70.16 | 97.25 | 105.00 | 0.914 |
| 100人 | 100 | 0 | 0% | 84.71 | 111.80 | 116.99 | 1.697 |
| 200人 | 200 | 0 | 0% | 106.75 | 337.15 | 846.90 | 3.320 |

##### task-calendar-stable

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 400 | 0 | 0% | 45.62 | 77.00 | 89.97 | 0.628 |
| 30人 | 1200 | 0 | 0% | 42.47 | 74.00 | 90.99 | 1.870 |
| 50人 | 2000 | 0 | 0% | 41.69 | 77.00 | 100.00 | 3.103 |
| 100人 | 4000 | 0 | 0% | 44.14 | 84.95 | 100.00 | 6.165 |
| 200人 | 8000 | 0 | 0% | 43.02 | 81.00 | 98.00 | 12.328 |

### 2.4 HTTP与JVM · 正式采样（窗口内定量节拍）

实现事实：每档每 VU 60 条样本，按 10s 节拍在 600s 窗口内执行；各档合计样本数为 10人 600、30人 1800、50人 3000、100人 6000、200人 12000，其中 200 人档固定在 12000 条。下表为该模块各档位、各标签的同期指标。


##### notifications-stable

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 200 | 0 | 0% | 43.59 | 161.45 | 186.00 | 0.348 |
| 30人 | 600 | 0 | 0% | 43.00 | 138.40 | 232.99 | 1.041 |
| 50人 | 1000 | 0 | 0% | 35.37 | 107.90 | 158.00 | 1.735 |
| 100人 | 2000 | 0 | 0% | 39.54 | 86.00 | 163.99 | 3.446 |
| 200人 | 4000 | 0 | 0% | 35.91 | 81.85 | 184.99 | 6.698 |

##### task-calendar-stable

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 200 | 0 | 0% | 56.76 | 93.95 | 102.00 | 0.348 |
| 30人 | 600 | 0 | 0% | 56.72 | 95.95 | 113.00 | 1.041 |
| 50人 | 1000 | 0 | 0% | 49.25 | 92.00 | 108.99 | 1.735 |
| 100人 | 2000 | 0 | 0% | 53.82 | 97.95 | 117.00 | 3.446 |
| 200人 | 4000 | 0 | 0% | 50.82 | 87.00 | 110.00 | 6.696 |

##### task-deep

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 67 | 0 | 0% | 125.36 | 181.40 | 194.00 | 0.116 |
| 30人 | 200 | 0 | 0% | 135.78 | 193.95 | 213.94 | 0.347 |
| 50人 | 333 | 0 | 0% | 157.69 | 315.90 | 379.64 | 0.578 |
| 100人 | 667 | 0 | 0% | 123.26 | 205.80 | 259.32 | 1.151 |
| 200人 | 1333 | 0 | 0% | 131.78 | 217.00 | 272.32 | 2.252 |

##### task-default

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 67 | 0 | 0% | 125.37 | 174.00 | 195.00 | 0.116 |
| 30人 | 200 | 0 | 0% | 138.75 | 199.90 | 241.92 | 0.347 |
| 50人 | 334 | 0 | 0% | 157.64 | 308.50 | 366.15 | 0.579 |
| 100人 | 667 | 0 | 0% | 125.11 | 215.20 | 264.60 | 1.149 |
| 200人 | 1334 | 0 | 0% | 131.67 | 215.00 | 285.95 | 2.237 |

##### task-filter

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 66 | 0 | 0% | 155.44 | 203.50 | 218.00 | 0.115 |
| 30人 | 200 | 0 | 0% | 162.11 | 212.90 | 254.89 | 0.347 |
| 50人 | 333 | 0 | 0% | 188.37 | 341.30 | 425.54 | 0.578 |
| 100人 | 666 | 0 | 0% | 148.00 | 236.00 | 276.99 | 1.147 |
| 200人 | 1333 | 0 | 0% | 158.32 | 245.30 | 303.00 | 2.270 |

### 2.5 MySQL与Hikari · 正式采样（窗口内定量节拍）

实现事实：每档每 VU 60 条样本，按 10s 节拍在 600s 窗口内执行；各档合计样本数为 10人 600、30人 1800、50人 3000、100人 6000、200人 12000，其中 200 人档固定在 12000 条。唯一 transport 失败位于 30 人档 task-deep。


##### notifications-stable

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 200 | 0 | 0% | 39.02 | 190.45 | 215.99 | 0.348 |
| 30人 | 600 | 0 | 0% | 50.09 | 357.25 | 432.98 | 1.042 |
| 50人 | 1000 | 0 | 0% | 34.77 | 93.55 | 247.99 | 1.735 |
| 100人 | 2000 | 0 | 0% | 33.34 | 101.40 | 229.85 | 3.427 |
| 200人 | 4000 | 0 | 0% | 32.70 | 80.00 | 296.98 | 6.834 |

##### task-calendar-stable

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 200 | 0 | 0% | 50.84 | 71.90 | 83.95 | 0.348 |
| 30人 | 600 | 0 | 0% | 51.69 | 101.00 | 143.00 | 1.042 |
| 50人 | 1000 | 0 | 0% | 47.30 | 72.00 | 98.00 | 1.735 |
| 100人 | 2000 | 0 | 0% | 46.50 | 79.00 | 99.00 | 3.427 |
| 200人 | 4000 | 0 | 0% | 44.86 | 73.00 | 94.00 | 6.833 |

##### task-deep

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 67 | 0 | 0% | 110.12 | 137.60 | 159.00 | 0.117 |
| 30人 | 200 | 1 | 0.5000% | 140.60 | 219.95 | 313.96 | 0.348 |
| 50人 | 333 | 0 | 0% | 114.53 | 191.30 | 213.00 | 0.578 |
| 100人 | 667 | 0 | 0% | 115.59 | 187.60 | 232.96 | 1.148 |
| 200人 | 1333 | 0 | 0% | 117.65 | 172.30 | 247.66 | 2.282 |

##### task-default

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 67 | 0 | 0% | 114.25 | 151.80 | 157.00 | 0.117 |
| 30人 | 200 | 0 | 0% | 136.51 | 205.45 | 332.96 | 0.348 |
| 50人 | 334 | 0 | 0% | 113.25 | 173.00 | 208.00 | 0.580 |
| 100人 | 667 | 0 | 0% | 114.10 | 180.20 | 228.76 | 1.143 |
| 200人 | 1334 | 0 | 0% | 118.40 | 177.00 | 274.20 | 2.279 |

##### task-filter

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 66 | 0 | 0% | 138.88 | 171.60 | 183.00 | 0.115 |
| 30人 | 200 | 0 | 0% | 167.47 | 239.90 | 346.95 | 0.348 |
| 50人 | 333 | 0 | 0% | 141.85 | 207.60 | 245.98 | 0.578 |
| 100人 | 666 | 0 | 0% | 139.65 | 211.65 | 253.32 | 1.142 |
| 200人 | 1333 | 0 | 0% | 144.75 | 210.00 | 282.64 | 2.281 |

### 2.6 业务链混合 · 正式采样（持续）

#### 2.6.1 整链档位汇总

| 档位 | 整链样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 整链吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 2508 | 0 | 0% | 2394.64 | 9357.40 | 11931.41 | 4.156 |
| 30人 | 2747 | 0 | 0% | 6534.59 | 18430.60 | 26666.60 | 4.546 |
| 50人 | 3571 | 0 | 0% | 8339.81 | 27056.80 | 32036.40 | 5.888 |
| 100人 | 3706 | 0 | 0% | 15927.98 | 56491.35 | 62769.11 | 6.093 |
| 200人 | 4533 | 193 | 4.2577% | 25371.81 | 93649.90 | 113741.58 | 7.405 |

10/30/50/100/200 五档六链整链合计与步骤子结果合计（跨档位只汇总样本与延迟，不合并吞吐）：
| 口径 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) |
| --- | --- | --- | --- | --- | --- | --- |
| 整链合计 | 17065 | 193 | 1.1310% | 13347.63 | 57298.80 | 97351.08 |
| 步骤子结果合计（单独汇总） | 75434 | 193 | 0.2559% | 3018.21 | 9999.50 | 16105.25 |

#### 2.6.2 六条业务链整链指标

| 档位 | 业务链 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | customer-query | 508 | 0 | 0% | 95.94 | 160.00 | 258.28 | 0.856 |
| 10人 | journal-write | 77 | 0 | 0% | 433.94 | 980.80 | 2589.00 | 0.131 |
| 10人 | task-calendar-browse | 478 | 0 | 0% | 935.29 | 1351.15 | 1951.96 | 0.797 |
| 10人 | task-query | 459 | 0 | 0% | 253.25 | 380.00 | 934.60 | 0.771 |
| 10人 | task-review-and-acceptance | 457 | 0 | 0% | 7661.39 | 12143.00 | 15340.06 | 0.757 |
| 10人 | task-write | 529 | 0 | 0% | 3514.24 | 5911.00 | 6870.30 | 0.877 |
| 30人 | customer-query | 507 | 0 | 0% | 1029.24 | 2060.00 | 2878.40 | 0.845 |
| 30人 | journal-write | 186 | 0 | 0% | 2265.48 | 4550.60 | 8531.80 | 0.313 |
| 30人 | task-calendar-browse | 525 | 0 | 0% | 16075.88 | 26792.50 | 31955.68 | 0.871 |
| 30人 | task-query | 523 | 0 | 0% | 2613.57 | 4828.40 | 8218.08 | 0.871 |
| 30人 | task-review-and-acceptance | 527 | 0 | 0% | 8891.31 | 15191.60 | 20310.00 | 0.872 |
| 30人 | task-write | 479 | 0 | 0% | 5250.26 | 8902.00 | 13702.80 | 0.796 |
| 50人 | customer-query | 691 | 0 | 0% | 1548.10 | 2755.60 | 3633.28 | 1.150 |
| 50人 | journal-write | 258 | 0 | 0% | 3245.10 | 5444.35 | 6333.79 | 0.429 |
| 50人 | task-calendar-browse | 650 | 0 | 0% | 24234.35 | 32141.25 | 35191.31 | 1.074 |
| 50人 | task-query | 655 | 0 | 0% | 3971.81 | 6364.20 | 7229.08 | 1.089 |
| 50人 | task-review-and-acceptance | 658 | 0 | 0% | 9162.47 | 12268.75 | 13395.37 | 1.086 |
| 50人 | task-write | 659 | 0 | 0% | 5298.49 | 7370.00 | 8094.20 | 1.089 |
| 100人 | customer-query | 651 | 0 | 0% | 3240.57 | 5484.60 | 7247.68 | 1.082 |
| 100人 | journal-write | 376 | 0 | 0% | 7585.01 | 10869.75 | 13661.96 | 0.627 |
| 100人 | task-calendar-browse | 654 | 0 | 0% | 51115.11 | 63195.25 | 67301.85 | 1.077 |
| 100人 | task-query | 698 | 0 | 0% | 7993.05 | 11947.10 | 14751.01 | 1.163 |
| 100人 | task-review-and-acceptance | 687 | 0 | 0% | 14860.11 | 19787.00 | 22008.56 | 1.131 |
| 100人 | task-write | 640 | 0 | 0% | 7578.43 | 10686.70 | 12863.49 | 1.058 |
| 200人 | customer-query | 812 | 14 | 1.7241% | 6141.24 | 13293.85 | 22206.79 | 1.349 |
| 200人 | journal-write | 518 | 10 | 1.9305% | 14655.71 | 28882.20 | 44642.85 | 0.861 |
| 200人 | task-calendar-browse | 788 | 102 | 12.9442% | 80503.76 | 115069.30 | 143913.26 | 1.288 |
| 200人 | task-query | 770 | 24 | 3.1169% | 14077.56 | 26542.90 | 31767.98 | 1.270 |
| 200人 | task-review-and-acceptance | 823 | 34 | 4.1312% | 22838.61 | 37319.80 | 55832.08 | 1.352 |
| 200人 | task-write | 822 | 9 | 1.0949% | 11385.91 | 21482.00 | 33114.66 | 1.361 |

#### 2.6.3 业务链步骤子结果指标

| 档位 | 业务链 | 步骤 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | customer-query | customer-detail | 508 | 0 | 0% | 44.75 | 68.65 | 144.20 | 0.856 |
| 10人 | customer-query | customer-list | 508 | 0 | 0% | 47.06 | 72.55 | 139.00 | 0.856 |
| 10人 | journal-write | journal-create | 77 | 0 | 0% | 135.04 | 388.10 | 610.00 | 0.131 |
| 10人 | journal-write | journal-readback | 77 | 0 | 0% | 103.94 | 326.20 | 617.00 | 0.131 |
| 10人 | journal-write | journal-update | 77 | 0 | 0% | 191.01 | 394.00 | 1733.00 | 0.131 |
| 10人 | task-calendar-browse | calendar-day | 478 | 0 | 0% | 113.17 | 184.20 | 265.66 | 0.798 |
| 10人 | task-calendar-browse | calendar-month | 2868 | 0 | 0% | 101.45 | 157.00 | 269.24 | 4.785 |
| 10人 | task-calendar-browse | calendar-week | 478 | 0 | 0% | 106.98 | 154.05 | 306.66 | 0.798 |
| 10人 | task-calendar-browse | task-detail | 478 | 0 | 0% | 95.85 | 150.00 | 250.10 | 0.798 |
| 10人 | task-query | task-detail | 459 | 0 | 0% | 102.97 | 153.00 | 491.00 | 0.772 |
| 10人 | task-query | task-list | 459 | 0 | 0% | 145.32 | 212.00 | 471.20 | 0.772 |
| 10人 | task-review-and-acceptance | acceptance-eligibility | 457 | 0 | 0% | 92.24 | 153.00 | 290.42 | 0.766 |
| 10人 | task-review-and-acceptance | acceptance-request | 457 | 0 | 0% | 2078.53 | 3725.50 | 5075.10 | 0.763 |
| 10人 | task-review-and-acceptance | acceptance-review | 457 | 0 | 0% | 1925.90 | 3403.00 | 4782.00 | 0.765 |
| 10人 | task-review-and-acceptance | final-readback | 457 | 0 | 0% | 94.05 | 147.80 | 234.88 | 0.766 |
| 10人 | task-review-and-acceptance | review-accept | 457 | 0 | 0% | 1912.84 | 3391.90 | 4893.42 | 0.762 |
| 10人 | task-review-and-acceptance | review-eligibility | 457 | 0 | 0% | 91.08 | 139.00 | 314.40 | 0.762 |
| 10人 | task-review-and-acceptance | review-task-create | 457 | 0 | 0% | 1461.70 | 2678.70 | 3962.40 | 0.761 |
| 10人 | task-write | task-create | 529 | 0 | 0% | 1387.36 | 2676.50 | 3761.80 | 0.878 |
| 10人 | task-write | task-readback | 529 | 0 | 0% | 113.35 | 168.50 | 386.30 | 0.882 |
| 10人 | task-write | task-update | 529 | 0 | 0% | 2009.55 | 3446.50 | 4788.40 | 0.878 |
| 30人 | customer-query | customer-detail | 507 | 0 | 0% | 508.61 | 1108.60 | 1834.48 | 0.845 |
| 30人 | customer-query | customer-list | 507 | 0 | 0% | 515.43 | 1210.00 | 1955.04 | 0.845 |
| 30人 | journal-write | journal-create | 186 | 0 | 0% | 840.76 | 2025.90 | 3091.01 | 0.314 |
| 30人 | journal-write | journal-readback | 186 | 0 | 0% | 534.33 | 1265.05 | 1896.47 | 0.314 |
| 30人 | journal-write | journal-update | 186 | 0 | 0% | 885.66 | 1870.30 | 4854.18 | 0.313 |
| 30人 | task-calendar-browse | calendar-day | 525 | 0 | 0% | 1949.21 | 3845.80 | 6035.52 | 0.885 |
| 30人 | task-calendar-browse | calendar-month | 3150 | 0 | 0% | 1932.80 | 3791.45 | 5741.68 | 5.231 |
| 30人 | task-calendar-browse | calendar-week | 525 | 0 | 0% | 1929.13 | 3980.70 | 5733.14 | 0.884 |
| 30人 | task-calendar-browse | task-detail | 525 | 0 | 0% | 590.40 | 1249.80 | 2293.00 | 0.886 |
| 30人 | task-query | task-detail | 523 | 0 | 0% | 610.00 | 1439.40 | 2304.36 | 0.874 |
| 30人 | task-query | task-list | 523 | 0 | 0% | 1998.30 | 3781.20 | 6609.44 | 0.872 |
| 30人 | task-review-and-acceptance | acceptance-eligibility | 527 | 0 | 0% | 622.36 | 1407.00 | 2378.52 | 0.881 |
| 30人 | task-review-and-acceptance | acceptance-request | 527 | 0 | 0% | 1303.57 | 2922.00 | 4232.60 | 0.879 |
| 30人 | task-review-and-acceptance | acceptance-review | 527 | 0 | 0% | 1080.73 | 2278.20 | 3412.96 | 0.881 |
| 30人 | task-review-and-acceptance | final-readback | 527 | 0 | 0% | 617.25 | 1409.60 | 2287.64 | 0.881 |
| 30人 | task-review-and-acceptance | review-accept | 527 | 0 | 0% | 1077.74 | 2519.60 | 3708.52 | 0.880 |
| 30人 | task-review-and-acceptance | review-eligibility | 527 | 0 | 0% | 646.92 | 1476.80 | 2414.28 | 0.881 |
| 30人 | task-review-and-acceptance | review-task-create | 527 | 0 | 0% | 3536.79 | 6542.80 | 9518.92 | 0.876 |
| 30人 | task-write | task-create | 479 | 0 | 0% | 3425.19 | 6094.00 | 10734.60 | 0.799 |
| 30人 | task-write | task-readback | 479 | 0 | 0% | 610.27 | 1175.00 | 2001.80 | 0.803 |
| 30人 | task-write | task-update | 479 | 0 | 0% | 1209.63 | 2543.00 | 4019.20 | 0.802 |
| 50人 | customer-query | customer-detail | 691 | 0 | 0% | 794.98 | 1635.40 | 2381.76 | 1.151 |
| 50人 | customer-query | customer-list | 691 | 0 | 0% | 748.83 | 1456.60 | 1889.20 | 1.152 |
| 50人 | journal-write | journal-create | 258 | 0 | 0% | 1238.23 | 2196.35 | 3524.16 | 0.431 |
| 50人 | journal-write | journal-readback | 258 | 0 | 0% | 783.43 | 1613.20 | 2113.97 | 0.431 |
| 50人 | journal-write | journal-update | 258 | 0 | 0% | 1219.22 | 2356.20 | 3048.59 | 0.431 |
| 50人 | task-calendar-browse | calendar-day | 650 | 0 | 0% | 2916.52 | 5005.70 | 5915.34 | 1.117 |
| 50人 | task-calendar-browse | calendar-month | 3900 | 0 | 0% | 2926.60 | 4973.75 | 6051.83 | 6.450 |
| 50人 | task-calendar-browse | calendar-week | 650 | 0 | 0% | 2922.09 | 5016.10 | 5841.34 | 1.109 |
| 50人 | task-calendar-browse | task-detail | 650 | 0 | 0% | 828.36 | 1724.60 | 2559.83 | 1.125 |
| 50人 | task-query | task-detail | 655 | 0 | 0% | 870.15 | 1753.60 | 2341.96 | 1.094 |
| 50人 | task-query | task-list | 655 | 0 | 0% | 3097.13 | 5251.20 | 6110.88 | 1.090 |
| 50人 | task-review-and-acceptance | acceptance-eligibility | 658 | 0 | 0% | 826.07 | 1664.45 | 2467.56 | 1.098 |
| 50人 | task-review-and-acceptance | acceptance-request | 658 | 0 | 0% | 1290.07 | 2288.25 | 2855.23 | 1.096 |
| 50人 | task-review-and-acceptance | acceptance-review | 658 | 0 | 0% | 1163.19 | 2051.55 | 2834.34 | 1.098 |
| 50人 | task-review-and-acceptance | final-readback | 658 | 0 | 0% | 824.15 | 1638.20 | 2266.98 | 1.100 |
| 50人 | task-review-and-acceptance | review-accept | 658 | 0 | 0% | 1175.31 | 2071.00 | 2666.46 | 1.096 |
| 50人 | task-review-and-acceptance | review-eligibility | 658 | 0 | 0% | 862.56 | 1585.30 | 2514.25 | 1.096 |
| 50人 | task-review-and-acceptance | review-task-create | 658 | 0 | 0% | 3015.88 | 4543.50 | 5348.16 | 1.093 |
| 50人 | task-write | task-create | 659 | 0 | 0% | 3124.07 | 4730.00 | 5237.40 | 1.092 |
| 50人 | task-write | task-readback | 659 | 0 | 0% | 902.12 | 1695.00 | 2639.40 | 1.096 |
| 50人 | task-write | task-update | 659 | 0 | 0% | 1268.00 | 2083.00 | 2654.00 | 1.095 |
| 100人 | customer-query | customer-detail | 651 | 0 | 0% | 1605.53 | 2996.00 | 4707.16 | 1.085 |
| 100人 | customer-query | customer-list | 651 | 0 | 0% | 1630.87 | 3090.00 | 4293.36 | 1.084 |
| 100人 | journal-write | journal-create | 376 | 0 | 0% | 2947.95 | 4869.65 | 6074.37 | 0.630 |
| 100人 | journal-write | journal-readback | 376 | 0 | 0% | 1687.76 | 3215.20 | 4200.91 | 0.633 |
| 100人 | journal-write | journal-update | 376 | 0 | 0% | 2945.24 | 5029.75 | 6143.66 | 0.632 |
| 100人 | task-calendar-browse | calendar-day | 654 | 0 | 0% | 6025.14 | 10066.50 | 12469.95 | 1.154 |
| 100人 | task-calendar-browse | calendar-month | 3924 | 0 | 0% | 6233.71 | 9678.50 | 11836.00 | 6.468 |
| 100人 | task-calendar-browse | calendar-week | 654 | 0 | 0% | 6099.13 | 9571.00 | 11756.65 | 1.145 |
| 100人 | task-calendar-browse | task-detail | 654 | 0 | 0% | 1580.53 | 2979.00 | 4053.50 | 1.173 |
| 100人 | task-query | task-detail | 698 | 0 | 0% | 1682.09 | 3217.35 | 4275.15 | 1.173 |
| 100人 | task-query | task-list | 698 | 0 | 0% | 6306.50 | 9985.40 | 11448.01 | 1.163 |
| 100人 | task-review-and-acceptance | acceptance-eligibility | 687 | 0 | 0% | 1633.79 | 3284.20 | 4109.08 | 1.149 |
| 100人 | task-review-and-acceptance | acceptance-request | 687 | 0 | 0% | 2108.29 | 3829.40 | 5100.08 | 1.146 |
| 100人 | task-review-and-acceptance | acceptance-review | 687 | 0 | 0% | 1913.98 | 3254.20 | 4507.80 | 1.151 |
| 100人 | task-review-and-acceptance | final-readback | 687 | 0 | 0% | 1632.74 | 3183.20 | 4380.52 | 1.155 |
| 100人 | task-review-and-acceptance | review-accept | 687 | 0 | 0% | 1987.39 | 3521.40 | 4532.28 | 1.143 |
| 100人 | task-review-and-acceptance | review-eligibility | 687 | 0 | 0% | 1720.84 | 3122.00 | 4197.56 | 1.141 |
| 100人 | task-review-and-acceptance | review-task-create | 687 | 0 | 0% | 3857.47 | 6020.00 | 7088.84 | 1.137 |
| 100人 | task-write | task-create | 640 | 0 | 0% | 3779.61 | 5840.15 | 7017.01 | 1.060 |
| 100人 | task-write | task-readback | 640 | 0 | 0% | 1726.52 | 3211.65 | 4220.52 | 1.066 |
| 100人 | task-write | task-update | 640 | 0 | 0% | 2067.98 | 3555.75 | 4459.81 | 1.065 |
| 200人 | customer-query | customer-detail | 801 | 3 | 0.3745% | 3037.65 | 6868.00 | 11101.82 | 1.335 |
| 200人 | customer-query | customer-list | 812 | 11 | 1.3547% | 3137.17 | 7444.45 | 12286.89 | 1.357 |
| 200人 | journal-write | journal-create | 518 | 7 | 1.3514% | 6095.71 | 14321.45 | 20447.29 | 0.865 |
| 200人 | journal-write | journal-readback | 509 | 1 | 0.1965% | 2833.95 | 5689.00 | 7316.10 | 0.860 |
| 200人 | journal-write | journal-update | 511 | 2 | 0.3914% | 5848.81 | 11916.40 | 19067.20 | 0.859 |
| 200人 | task-calendar-browse | calendar-day | 703 | 15 | 2.1337% | 9771.70 | 18912.40 | 30005.96 | 1.272 |
| 200人 | task-calendar-browse | calendar-month | 4507 | 69 | 1.5310% | 10552.57 | 19970.20 | 30005.92 | 7.375 |
| 200人 | task-calendar-browse | calendar-week | 719 | 16 | 2.2253% | 9990.70 | 18773.00 | 30012.00 | 1.282 |
| 200人 | task-calendar-browse | task-detail | 688 | 2 | 0.2907% | 2639.40 | 5784.65 | 11837.19 | 1.278 |
| 200人 | task-query | task-detail | 746 | 0 | 0% | 2720.78 | 5135.85 | 7398.85 | 1.253 |
| 200人 | task-query | task-list | 770 | 24 | 3.1169% | 11434.01 | 23712.20 | 30014.00 | 1.271 |
| 200人 | task-review-and-acceptance | acceptance-eligibility | 799 | 3 | 0.3755% | 2831.57 | 5693.00 | 9446.00 | 1.346 |
| 200人 | task-review-and-acceptance | acceptance-request | 802 | 3 | 0.3741% | 3238.11 | 6176.85 | 10523.71 | 1.344 |
| 200人 | task-review-and-acceptance | acceptance-review | 796 | 3 | 0.3769% | 3019.14 | 5939.50 | 10696.64 | 1.346 |
| 200人 | task-review-and-acceptance | final-readback | 793 | 4 | 0.5044% | 2851.74 | 6452.30 | 12543.50 | 1.346 |
| 200人 | task-review-and-acceptance | review-accept | 809 | 7 | 0.8653% | 3260.52 | 7076.50 | 10697.30 | 1.351 |
| 200人 | task-review-and-acceptance | review-eligibility | 813 | 4 | 0.4920% | 3178.64 | 7218.00 | 11340.20 | 1.355 |
| 200人 | task-review-and-acceptance | review-task-create | 823 | 10 | 1.2151% | 4914.66 | 9831.40 | 16550.08 | 1.363 |
| 200人 | task-write | task-create | 822 | 5 | 0.6083% | 4940.42 | 10294.85 | 15726.94 | 1.365 |
| 200人 | task-write | task-readback | 814 | 1 | 0.1229% | 3067.64 | 6690.50 | 11037.00 | 1.371 |
| 200人 | task-write | task-update | 817 | 3 | 0.3672% | 3423.49 | 6782.90 | 11083.14 | 1.368 |

#### 2.6.4 200 档业务链混合补测结果

20261218 补测中 200 档会话准备阶段因 200 线程以 ramp_up=0 同时发起 2600 次初始登录（每线程主/审核会话与 11 个日志键账号），共享后端 dev 池（上限 10）与 Tomcat 出现排队，observer 记录 37 次 HTTP 5xx、active=10/pending 最高约 185，导致 mixed-session-setup-failed:http-500。修正仅在准备阶段为混合会话登录增加共享并发门限 32（flow.groovy），不重试、不预跑、不改正式窗口业务负载及 60/600 秒时长。补测运行 20261219t165226Z 中 200 线程全部就绪并完成预热与正式采样：200 档整链 4533 样本、失败 193、平均 25371.81 ms、P95 93649.90 ms、P99 113741.58 ms；步骤子结果 19372 样本、失败 193；预热整链 565 样本、失败 60，步骤 2407 样本、失败 60。正式阶段失败为 HTTP 500（Hikari 连接池等待 10s 超时）与 timeout（HTTP 30s 读超时），按原样计入报告，无业务断言失败；该档正式窗口与业务需求未降级。

## 3. 预热阶段（准备）

预热阶段共 **39728** 条样本，失败 **120** 条，错误率 **0.3021%**，平均响应时间 **1913.69 ms**，P95 **8626.10 ms**，P99 **23028.91 ms**。预热数据作为准备阶段单列，不并入正式采样。

### 3.1 预热阶段模块汇总

| 模块 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) |
| --- | --- | --- | --- | --- | --- | --- |
| HTTP/JVM 混合负载 | 2340 | 0 | 0% | 159.33 | 674.95 | 1255.77 |
| MySQL/Hikari 同窗负载 | 2340 | 0 | 0% | 106.36 | 420.90 | 785.85 |
| 业务链混合 | 10555 | 120 | 1.1369% | 5971.14 | 19878.00 | 68405.28 |
| 登录与任务 | 13973 | 0 | 0% | 690.92 | 2160.00 | 2833.78 |
| 通知与日志 | 10520 | 0 | 0% | 259.11 | 977.95 | 2318.32 |

注：业务链混合模块预热汇总包含整链行与步骤子结果行；整链与步骤分别见 3.6。

### 3.2 登录与任务 · 预热（持续）


##### task-deep

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 170 | 0 | 0% | 130.65 | 205.45 | 225.29 | 3.050 |
| 30人 | 512 | 0 | 0% | 113.65 | 177.35 | 215.61 | 8.818 |
| 50人 | 852 | 0 | 0% | 110.54 | 184.35 | 268.88 | 14.560 |
| 100人 | 1498 | 0 | 0% | 282.08 | 646.10 | 903.09 | 25.464 |
| 200人 | 1489 | 0 | 0% | 1601.62 | 2612.00 | 3175.20 | 23.835 |

##### task-default

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 180 | 0 | 0% | 143.62 | 321.90 | 368.38 | 3.023 |
| 30人 | 540 | 0 | 0% | 122.80 | 191.00 | 248.77 | 9.034 |
| 50人 | 900 | 0 | 0% | 114.25 | 187.00 | 369.97 | 14.977 |
| 100人 | 1553 | 0 | 0% | 218.39 | 480.60 | 776.14 | 24.815 |
| 200人 | 1627 | 0 | 0% | 1549.74 | 2489.60 | 3052.32 | 23.710 |

##### task-filter

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 171 | 0 | 0% | 171.44 | 230.40 | 239.56 | 2.915 |
| 30人 | 521 | 0 | 0% | 190.48 | 315.90 | 391.36 | 8.795 |
| 50人 | 900 | 0 | 0% | 171.57 | 310.90 | 473.91 | 15.038 |
| 100人 | 1500 | 0 | 0% | 469.66 | 883.00 | 1118.98 | 25.425 |
| 200人 | 1560 | 0 | 0% | 1685.46 | 2778.80 | 3502.41 | 24.035 |

### 3.3 通知与日志 · 预热（持续）


##### founder-observer:notification-unread-count

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10业务用户 + 1观察者 | 3 | 0 | 0% | 43.00 | 56.00 | 56.00 | 0.074 |
| 30业务用户 + 1观察者 | 3 | 0 | 0% | 54.67 | 70.00 | 70.00 | 0.074 |
| 50业务用户 + 1观察者 | 3 | 0 | 0% | 46.33 | 77.00 | 77.00 | 0.074 |
| 100业务用户 + 1观察者 | 3 | 0 | 0% | 209.33 | 515.00 | 515.00 | 0.073 |
| 200业务用户 + 1观察者 | 3 | 0 | 0% | 38.00 | 44.00 | 44.00 | 0.074 |

##### founder-observer:notifications-list

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10业务用户 + 1观察者 | 3 | 0 | 0% | 109.67 | 119.00 | 119.00 | 0.074 |
| 30业务用户 + 1观察者 | 3 | 0 | 0% | 102.67 | 120.00 | 120.00 | 0.074 |
| 50业务用户 + 1观察者 | 3 | 0 | 0% | 91.33 | 98.00 | 98.00 | 0.074 |
| 100业务用户 + 1观察者 | 3 | 0 | 0% | 231.67 | 351.00 | 351.00 | 0.073 |
| 200业务用户 + 1观察者 | 3 | 0 | 0% | 105.33 | 160.00 | 160.00 | 0.074 |

##### notification-unread-count

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10业务用户 + 1观察者 | 70 | 0 | 0% | 114.21 | 208.80 | 474.00 | 0.716 |
| 30业务用户 + 1观察者 | 210 | 0 | 0% | 117.33 | 278.55 | 902.01 | 2.077 |
| 50业务用户 + 1观察者 | 350 | 0 | 0% | 103.93 | 237.35 | 381.41 | 3.275 |
| 100业务用户 + 1观察者 | 689 | 0 | 0% | 234.73 | 887.50 | 1389.70 | 6.253 |
| 200业务用户 + 1观察者 | 1386 | 0 | 0% | 218.47 | 883.75 | 1796.53 | 12.150 |

##### notifications-detail

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10业务用户 + 1观察者 | 70 | 0 | 0% | 97.19 | 149.60 | 525.00 | 0.717 |
| 30业务用户 + 1观察者 | 210 | 0 | 0% | 96.02 | 215.45 | 711.13 | 2.079 |
| 50业务用户 + 1观察者 | 350 | 0 | 0% | 92.31 | 182.95 | 555.76 | 3.276 |
| 100业务用户 + 1观察者 | 653 | 0 | 0% | 190.30 | 776.60 | 1302.04 | 5.934 |
| 200业务用户 + 1观察者 | 1268 | 0 | 0% | 216.93 | 867.85 | 1869.41 | 11.118 |

##### notifications-list

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10业务用户 + 1观察者 | 74 | 0 | 0% | 217.38 | 450.00 | 1312.00 | 0.694 |
| 30业务用户 + 1观察者 | 225 | 0 | 0% | 202.31 | 351.70 | 1816.90 | 2.058 |
| 50业务用户 + 1观察者 | 388 | 0 | 0% | 184.30 | 362.00 | 880.14 | 3.494 |
| 100业务用户 + 1观察者 | 697 | 0 | 0% | 435.48 | 1592.20 | 2216.60 | 6.199 |
| 200业务用户 + 1观察者 | 1399 | 0 | 0% | 464.13 | 1898.00 | 3522.00 | 12.218 |

##### task-calendar-stable

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10业务用户 + 1观察者 | 70 | 0 | 0% | 105.73 | 291.45 | 780.00 | 0.718 |
| 30业务用户 + 1观察者 | 210 | 0 | 0% | 101.20 | 280.25 | 883.91 | 2.081 |
| 50业务用户 + 1观察者 | 350 | 0 | 0% | 96.19 | 261.50 | 853.43 | 3.279 |
| 100业务用户 + 1观察者 | 608 | 0 | 0% | 303.98 | 1214.55 | 2549.67 | 5.637 |
| 200业务用户 + 1观察者 | 1213 | 0 | 0% | 327.73 | 1371.10 | 3280.86 | 11.502 |

### 3.4 HTTP/JVM 混合负载 · 预热（窗口内定量节拍）


##### notifications-stable

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 20 | 0 | 0% | 44.20 | 59.95 | 60.00 | 0.659 |
| 30人 | 60 | 0 | 0% | 38.17 | 63.90 | 69.00 | 1.946 |
| 50人 | 100 | 0 | 0% | 25.59 | 54.00 | 58.97 | 3.162 |
| 100人 | 200 | 0 | 0% | 20.64 | 30.90 | 38.99 | 5.919 |
| 200人 | 400 | 0 | 0% | 114.48 | 383.90 | 463.86 | 7.832 |

##### task-calendar-stable

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 20 | 0 | 0% | 53.65 | 73.00 | 73.00 | 0.659 |
| 30人 | 60 | 0 | 0% | 42.97 | 72.75 | 83.00 | 1.945 |
| 50人 | 100 | 0 | 0% | 38.22 | 50.00 | 59.91 | 3.157 |
| 100人 | 200 | 0 | 0% | 44.90 | 63.00 | 78.94 | 5.918 |
| 200人 | 400 | 0 | 0% | 60.48 | 89.00 | 186.30 | 7.689 |

##### task-deep

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 6 | 0 | 0% | 111.00 | 123.00 | 123.00 | 0.197 |
| 30人 | 20 | 0 | 0% | 177.85 | 436.15 | 437.00 | 0.641 |
| 50人 | 33 | 0 | 0% | 149.06 | 293.90 | 324.00 | 1.034 |
| 100人 | 66 | 0 | 0% | 378.24 | 952.65 | 1283.00 | 1.894 |
| 200人 | 133 | 0 | 0% | 399.35 | 1274.90 | 1540.00 | 3.127 |

##### task-default

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 7 | 0 | 0% | 110.14 | 120.00 | 120.00 | 0.230 |
| 30人 | 20 | 0 | 0% | 158.75 | 350.95 | 352.00 | 0.643 |
| 50人 | 33 | 0 | 0% | 146.79 | 238.90 | 248.00 | 1.040 |
| 100人 | 67 | 0 | 0% | 383.28 | 1078.20 | 1259.00 | 1.987 |
| 200人 | 133 | 0 | 0% | 426.40 | 1103.00 | 1312.28 | 2.875 |

##### task-filter

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 7 | 0 | 0% | 150.43 | 158.00 | 158.00 | 0.230 |
| 30人 | 20 | 0 | 0% | 227.75 | 574.75 | 584.00 | 0.641 |
| 50人 | 34 | 0 | 0% | 173.88 | 284.75 | 323.00 | 1.065 |
| 100人 | 67 | 0 | 0% | 423.76 | 1178.60 | 1467.00 | 1.936 |
| 200人 | 134 | 0 | 0% | 434.45 | 1357.50 | 1458.85 | 2.553 |

### 3.5 MySQL/Hikari 同窗负载 · 预热（窗口内定量节拍）


##### notifications-stable

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 20 | 0 | 0% | 41.25 | 54.85 | 55.00 | 0.659 |
| 30人 | 60 | 0 | 0% | 28.05 | 34.00 | 35.00 | 1.968 |
| 50人 | 100 | 0 | 0% | 25.17 | 44.00 | 47.99 | 3.176 |
| 100人 | 200 | 0 | 0% | 22.66 | 28.00 | 42.00 | 5.158 |
| 200人 | 400 | 0 | 0% | 21.61 | 35.95 | 45.98 | 10.132 |

##### task-calendar-stable

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 20 | 0 | 0% | 59.85 | 64.00 | 64.00 | 0.659 |
| 30人 | 60 | 0 | 0% | 50.65 | 62.00 | 66.00 | 1.966 |
| 50人 | 100 | 0 | 0% | 43.37 | 67.00 | 68.99 | 3.176 |
| 100人 | 200 | 0 | 0% | 47.28 | 63.95 | 68.00 | 5.152 |
| 200人 | 400 | 0 | 0% | 43.98 | 70.00 | 80.99 | 10.117 |

##### task-deep

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 6 | 0 | 0% | 133.00 | 137.00 | 137.00 | 0.197 |
| 30人 | 20 | 0 | 0% | 177.50 | 230.70 | 231.00 | 0.652 |
| 50人 | 33 | 0 | 0% | 196.58 | 373.90 | 376.00 | 1.036 |
| 100人 | 66 | 0 | 0% | 197.33 | 394.65 | 454.00 | 1.730 |
| 200人 | 133 | 0 | 0% | 256.80 | 785.30 | 936.84 | 3.427 |

##### task-default

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 7 | 0 | 0% | 130.00 | 138.00 | 138.00 | 0.230 |
| 30人 | 20 | 0 | 0% | 176.20 | 218.70 | 219.00 | 0.653 |
| 50人 | 33 | 0 | 0% | 191.27 | 386.00 | 393.00 | 1.046 |
| 100人 | 67 | 0 | 0% | 208.87 | 449.60 | 550.00 | 1.846 |
| 200人 | 133 | 0 | 0% | 283.92 | 706.10 | 996.48 | 3.415 |

##### task-filter

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 7 | 0 | 0% | 161.43 | 172.00 | 172.00 | 0.230 |
| 30人 | 20 | 0 | 0% | 209.50 | 242.95 | 243.00 | 0.652 |
| 50人 | 34 | 0 | 0% | 227.85 | 411.50 | 437.00 | 1.085 |
| 100人 | 67 | 0 | 0% | 245.19 | 512.60 | 598.00 | 1.704 |
| 200人 | 134 | 0 | 0% | 336.22 | 929.50 | 1153.35 | 3.304 |

### 3.6 业务链混合 · 预热

#### 3.6.1 整链预热指标

| 档位 | 业务链 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | customer-query | 43 | 0 | 0% | 103.84 | 308.00 | 339.00 | 0.718 |
| 10人 | journal-write | 10 | 0 | 0% | 434.40 | 909.00 | 909.00 | 0.282 |
| 10人 | task-calendar-browse | 45 | 0 | 0% | 833.98 | 1057.10 | 1285.00 | 0.753 |
| 10人 | task-query | 48 | 0 | 0% | 221.12 | 443.90 | 564.00 | 0.799 |
| 10人 | task-review-and-acceptance | 61 | 0 | 0% | 6461.43 | 9179.70 | 10307.00 | 0.978 |
| 10人 | task-write | 55 | 0 | 0% | 2928.55 | 4589.20 | 5427.00 | 0.880 |
| 30人 | customer-query | 78 | 0 | 0% | 1001.32 | 2333.55 | 3013.00 | 1.288 |
| 30人 | journal-write | 27 | 0 | 0% | 2573.30 | 4501.00 | 4793.00 | 0.454 |
| 30人 | task-calendar-browse | 47 | 0 | 0% | 16127.70 | 19140.20 | 20027.00 | 0.669 |
| 30人 | task-query | 72 | 0 | 0% | 2668.40 | 4626.55 | 6098.00 | 1.163 |
| 30人 | task-review-and-acceptance | 63 | 0 | 0% | 7839.78 | 10912.60 | 12748.00 | 0.949 |
| 30人 | task-write | 65 | 0 | 0% | 4834.17 | 7117.20 | 8330.00 | 1.043 |
| 50人 | customer-query | 65 | 0 | 0% | 1714.06 | 4637.80 | 5098.00 | 1.072 |
| 50人 | journal-write | 33 | 0 | 0% | 4402.15 | 8851.10 | 8989.00 | 0.520 |
| 50人 | task-calendar-browse | 70 | 0 | 0% | 25356.69 | 29903.55 | 30884.00 | 0.841 |
| 50人 | task-query | 65 | 0 | 0% | 4317.54 | 6475.00 | 11125.00 | 1.028 |
| 50人 | task-review-and-acceptance | 76 | 0 | 0% | 9617.11 | 13996.75 | 15526.00 | 1.091 |
| 50人 | task-write | 64 | 0 | 0% | 5496.88 | 9205.25 | 9768.00 | 0.996 |
| 100人 | customer-query | 72 | 0 | 0% | 3806.01 | 9143.00 | 10368.00 | 1.165 |
| 100人 | journal-write | 52 | 0 | 0% | 12003.92 | 18661.65 | 19427.00 | 0.865 |
| 100人 | task-calendar-browse | 66 | 0 | 0% | 56037.23 | 69366.70 | 71330.00 | 0.569 |
| 100人 | task-query | 82 | 0 | 0% | 9892.67 | 16165.65 | 18037.00 | 1.183 |
| 100人 | task-review-and-acceptance | 75 | 0 | 0% | 17426.33 | 26417.80 | 29367.00 | 1.042 |
| 100人 | task-write | 76 | 0 | 0% | 9560.03 | 15817.70 | 17790.00 | 1.128 |
| 200人 | customer-query | 81 | 23 | 28.3951% | 9650.43 | 12998.90 | 14257.00 | 1.216 |
| 200人 | journal-write | 72 | 11 | 15.2778% | 20041.71 | 28843.55 | 30461.00 | 0.977 |
| 200人 | task-calendar-browse | 101 | 0 | 0% | 91881.36 | 108403.00 | 115853.94 | 0.713 |
| 200人 | task-query | 97 | 0 | 0% | 20090.90 | 27579.10 | 30876.00 | 1.316 |
| 200人 | task-review-and-acceptance | 101 | 12 | 11.8812% | 29182.87 | 44859.60 | 47348.00 | 1.235 |
| 200人 | task-write | 113 | 14 | 12.3894% | 15768.57 | 24256.90 | 30008.14 | 1.566 |

#### 3.6.2 步骤子结果预热指标

| 档位 | 业务链 | 步骤 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | customer-query | customer-detail | 43 | 0 | 0% | 42.19 | 70.40 | 72.00 | 0.721 |
| 10人 | customer-query | customer-list | 43 | 0 | 0% | 57.28 | 229.40 | 255.00 | 0.719 |
| 10人 | journal-write | journal-create | 10 | 0 | 0% | 219.50 | 693.00 | 693.00 | 0.283 |
| 10人 | journal-write | journal-readback | 10 | 0 | 0% | 83.00 | 181.00 | 181.00 | 0.288 |
| 10人 | journal-write | journal-update | 10 | 0 | 0% | 123.30 | 209.00 | 209.00 | 0.288 |
| 10人 | task-calendar-browse | calendar-day | 45 | 0 | 0% | 98.82 | 137.80 | 146.00 | 0.769 |
| 10人 | task-calendar-browse | calendar-month | 270 | 0 | 0% | 91.37 | 135.00 | 189.16 | 4.551 |
| 10人 | task-calendar-browse | calendar-week | 45 | 0 | 0% | 93.56 | 131.90 | 141.00 | 0.769 |
| 10人 | task-calendar-browse | task-detail | 45 | 0 | 0% | 82.82 | 98.10 | 108.00 | 0.769 |
| 10人 | task-query | task-detail | 48 | 0 | 0% | 84.38 | 131.40 | 153.00 | 0.804 |
| 10人 | task-query | task-list | 48 | 0 | 0% | 132.50 | 301.10 | 383.00 | 0.800 |
| 10人 | task-review-and-acceptance | acceptance-eligibility | 61 | 0 | 0% | 74.02 | 95.30 | 107.00 | 1.073 |
| 10人 | task-review-and-acceptance | acceptance-request | 61 | 0 | 0% | 1751.13 | 2703.10 | 2737.00 | 1.062 |
| 10人 | task-review-and-acceptance | acceptance-review | 61 | 0 | 0% | 1625.25 | 2528.20 | 2610.00 | 1.042 |
| 10人 | task-review-and-acceptance | final-readback | 61 | 0 | 0% | 78.05 | 93.00 | 105.00 | 1.064 |
| 10人 | task-review-and-acceptance | review-accept | 61 | 0 | 0% | 1601.34 | 2566.80 | 2629.00 | 1.057 |
| 10人 | task-review-and-acceptance | review-eligibility | 61 | 0 | 0% | 72.52 | 98.00 | 106.00 | 1.060 |
| 10人 | task-review-and-acceptance | review-task-create | 61 | 0 | 0% | 1253.92 | 2895.30 | 3561.00 | 1.018 |
| 10人 | task-write | task-create | 55 | 0 | 0% | 1238.76 | 2705.00 | 3510.00 | 0.914 |
| 10人 | task-write | task-readback | 55 | 0 | 0% | 90.56 | 122.20 | 138.00 | 0.904 |
| 10人 | task-write | task-update | 55 | 0 | 0% | 1593.91 | 2671.20 | 2910.00 | 0.896 |
| 30人 | customer-query | customer-detail | 78 | 0 | 0% | 467.13 | 1254.10 | 1575.00 | 1.298 |
| 30人 | customer-query | customer-list | 78 | 0 | 0% | 523.41 | 1493.05 | 2571.00 | 1.301 |
| 30人 | journal-write | journal-create | 27 | 0 | 0% | 984.19 | 1819.80 | 1837.00 | 0.473 |
| 30人 | journal-write | journal-readback | 27 | 0 | 0% | 624.41 | 1055.40 | 1131.00 | 0.470 |
| 30人 | journal-write | journal-update | 27 | 0 | 0% | 949.93 | 2375.00 | 2717.00 | 0.469 |
| 30人 | task-calendar-browse | calendar-day | 47 | 0 | 0% | 1692.85 | 2729.60 | 3035.00 | 0.869 |
| 30人 | task-calendar-browse | calendar-month | 282 | 0 | 0% | 1990.12 | 3362.90 | 5025.11 | 4.135 |
| 30人 | task-calendar-browse | calendar-week | 47 | 0 | 0% | 1858.55 | 3176.40 | 3793.00 | 0.861 |
| 30人 | task-calendar-browse | task-detail | 47 | 0 | 0% | 620.62 | 1663.20 | 1844.00 | 0.892 |
| 30人 | task-query | task-detail | 72 | 0 | 0% | 652.06 | 1231.15 | 3301.00 | 1.183 |
| 30人 | task-query | task-list | 72 | 0 | 0% | 2007.40 | 3235.60 | 5300.00 | 1.183 |
| 30人 | task-review-and-acceptance | acceptance-eligibility | 63 | 0 | 0% | 600.52 | 1314.80 | 2202.00 | 1.043 |
| 30人 | task-review-and-acceptance | acceptance-request | 63 | 0 | 0% | 1104.62 | 2082.60 | 3223.00 | 1.032 |
| 30人 | task-review-and-acceptance | acceptance-review | 63 | 0 | 0% | 842.44 | 1395.40 | 1743.00 | 1.043 |
| 30人 | task-review-and-acceptance | final-readback | 63 | 0 | 0% | 555.56 | 1091.60 | 2674.00 | 1.056 |
| 30人 | task-review-and-acceptance | review-accept | 63 | 0 | 0% | 912.29 | 1639.00 | 3732.00 | 1.027 |
| 30人 | task-review-and-acceptance | review-eligibility | 63 | 0 | 0% | 571.54 | 1250.60 | 2070.00 | 1.028 |
| 30人 | task-review-and-acceptance | review-task-create | 63 | 0 | 0% | 3245.06 | 5795.00 | 6160.00 | 0.995 |
| 30人 | task-write | task-create | 65 | 0 | 0% | 3120.18 | 5001.30 | 6006.00 | 1.073 |
| 30人 | task-write | task-readback | 65 | 0 | 0% | 579.60 | 1119.80 | 1520.00 | 1.086 |
| 30人 | task-write | task-update | 65 | 0 | 0% | 1126.35 | 2900.40 | 3539.00 | 1.076 |
| 50人 | customer-query | customer-detail | 65 | 0 | 0% | 843.52 | 1902.70 | 3328.00 | 1.084 |
| 50人 | customer-query | customer-list | 65 | 0 | 0% | 858.66 | 2620.50 | 3861.00 | 1.089 |
| 50人 | journal-write | journal-create | 33 | 0 | 0% | 2145.61 | 5353.10 | 5484.00 | 0.539 |
| 50人 | journal-write | journal-readback | 33 | 0 | 0% | 736.33 | 1175.30 | 1232.00 | 0.592 |
| 50人 | journal-write | journal-update | 33 | 0 | 0% | 1504.79 | 2976.20 | 3140.00 | 0.572 |
| 50人 | task-calendar-browse | calendar-day | 70 | 0 | 0% | 2762.84 | 4661.65 | 5031.00 | 1.277 |
| 50人 | task-calendar-browse | calendar-month | 420 | 0 | 0% | 3158.95 | 5491.90 | 9687.53 | 5.548 |
| 50人 | task-calendar-browse | calendar-week | 70 | 0 | 0% | 2809.94 | 4605.80 | 5443.00 | 1.282 |
| 50人 | task-calendar-browse | task-detail | 70 | 0 | 0% | 813.91 | 1504.65 | 2250.00 | 1.264 |
| 50人 | task-query | task-detail | 65 | 0 | 0% | 1187.80 | 3823.60 | 3898.00 | 1.050 |
| 50人 | task-query | task-list | 65 | 0 | 0% | 3118.32 | 5561.50 | 10414.00 | 1.045 |
| 50人 | task-review-and-acceptance | acceptance-eligibility | 76 | 0 | 0% | 876.11 | 1450.90 | 1790.00 | 1.325 |
| 50人 | task-review-and-acceptance | acceptance-request | 76 | 0 | 0% | 1203.88 | 2032.15 | 2365.00 | 1.307 |
| 50人 | task-review-and-acceptance | acceptance-review | 76 | 0 | 0% | 1160.51 | 1930.15 | 2384.00 | 1.307 |
| 50人 | task-review-and-acceptance | final-readback | 76 | 0 | 0% | 881.13 | 1499.80 | 2747.00 | 1.311 |
| 50人 | task-review-and-acceptance | review-accept | 76 | 0 | 0% | 1168.36 | 2084.40 | 2264.00 | 1.311 |
| 50人 | task-review-and-acceptance | review-eligibility | 76 | 0 | 0% | 989.82 | 2123.95 | 3501.00 | 1.259 |
| 50人 | task-review-and-acceptance | review-task-create | 76 | 0 | 0% | 3322.25 | 5784.50 | 7727.00 | 1.228 |
| 50人 | task-write | task-create | 64 | 0 | 0% | 3330.58 | 6176.25 | 7360.00 | 1.023 |
| 50人 | task-write | task-readback | 64 | 0 | 0% | 875.28 | 1850.00 | 1970.00 | 1.094 |
| 50人 | task-write | task-update | 64 | 0 | 0% | 1279.95 | 2328.00 | 3285.00 | 1.048 |
| 100人 | customer-query | customer-detail | 72 | 0 | 0% | 2185.03 | 8432.20 | 9577.00 | 1.178 |
| 100人 | customer-query | customer-list | 72 | 0 | 0% | 1614.33 | 3278.05 | 8139.00 | 1.188 |
| 100人 | journal-write | journal-create | 52 | 0 | 0% | 6388.94 | 12402.70 | 13635.00 | 0.920 |
| 100人 | journal-write | journal-readback | 52 | 0 | 0% | 1769.46 | 3010.40 | 3499.00 | 1.119 |
| 100人 | journal-write | journal-update | 52 | 0 | 0% | 3839.13 | 6374.50 | 6717.00 | 1.036 |
| 100人 | task-calendar-browse | calendar-day | 66 | 0 | 0% | 6211.11 | 8994.30 | 9659.00 | 1.039 |
| 100人 | task-calendar-browse | calendar-month | 396 | 0 | 0% | 6973.11 | 11656.15 | 17956.26 | 3.897 |
| 100人 | task-calendar-browse | calendar-week | 66 | 0 | 0% | 6221.82 | 8740.05 | 9205.00 | 0.996 |
| 100人 | task-calendar-browse | task-detail | 66 | 0 | 0% | 1755.06 | 3421.40 | 3685.00 | 1.104 |
| 100人 | task-query | task-detail | 82 | 0 | 0% | 2044.16 | 4166.00 | 9570.00 | 1.210 |
| 100人 | task-query | task-list | 82 | 0 | 0% | 7843.27 | 14883.30 | 16181.00 | 1.209 |
| 100人 | task-review-and-acceptance | acceptance-eligibility | 75 | 0 | 0% | 1731.04 | 3544.00 | 3864.00 | 1.421 |
| 100人 | task-review-and-acceptance | acceptance-request | 75 | 0 | 0% | 2077.19 | 3305.80 | 3809.00 | 1.419 |
| 100人 | task-review-and-acceptance | acceptance-review | 75 | 0 | 0% | 2153.55 | 3351.20 | 4739.00 | 1.399 |
| 100人 | task-review-and-acceptance | final-readback | 75 | 0 | 0% | 1818.97 | 3343.40 | 4246.00 | 1.438 |
| 100人 | task-review-and-acceptance | review-accept | 75 | 0 | 0% | 2075.39 | 3791.60 | 4363.00 | 1.398 |
| 100人 | task-review-and-acceptance | review-eligibility | 75 | 0 | 0% | 2630.72 | 7126.80 | 8953.00 | 1.224 |
| 100人 | task-review-and-acceptance | review-task-create | 75 | 0 | 0% | 4933.17 | 12216.20 | 14449.00 | 1.209 |
| 100人 | task-write | task-create | 76 | 0 | 0% | 4564.41 | 11595.90 | 13261.00 | 1.198 |
| 100人 | task-write | task-readback | 76 | 0 | 0% | 1974.72 | 3478.95 | 3585.00 | 1.362 |
| 100人 | task-write | task-update | 76 | 0 | 0% | 3015.38 | 8585.45 | 9656.00 | 1.194 |
| 200人 | customer-query | customer-detail | 80 | 22 | 27.5000% | 6420.57 | 10951.55 | 11649.00 | 1.240 |
| 200人 | customer-query | customer-list | 81 | 1 | 1.2346% | 3277.79 | 5115.70 | 11055.00 | 1.284 |
| 200人 | journal-write | journal-create | 72 | 11 | 15.2778% | 9509.25 | 12988.15 | 15072.00 | 1.147 |
| 200人 | journal-write | journal-readback | 61 | 0 | 0% | 3829.54 | 6775.10 | 7995.00 | 1.144 |
| 200人 | journal-write | journal-update | 61 | 0 | 0% | 8551.48 | 16278.10 | 18263.00 | 0.921 |
| 200人 | task-calendar-browse | calendar-day | 101 | 0 | 0% | 9040.27 | 13316.20 | 16254.42 | 1.805 |
| 200人 | task-calendar-browse | calendar-month | 606 | 0 | 0% | 11958.78 | 20790.15 | 25667.71 | 5.098 |
| 200人 | task-calendar-browse | calendar-week | 101 | 0 | 0% | 8304.92 | 12957.30 | 15862.34 | 1.840 |
| 200人 | task-calendar-browse | task-detail | 101 | 0 | 0% | 2644.60 | 4832.20 | 5558.30 | 1.993 |
| 200人 | task-query | task-detail | 97 | 0 | 0% | 4026.88 | 7088.40 | 9083.00 | 1.719 |
| 200人 | task-query | task-list | 97 | 0 | 0% | 16023.77 | 23897.10 | 26214.00 | 1.383 |
| 200人 | task-review-and-acceptance | acceptance-eligibility | 89 | 0 | 0% | 3767.66 | 6476.50 | 8122.00 | 1.644 |
| 200人 | task-review-and-acceptance | acceptance-request | 89 | 0 | 0% | 3809.29 | 6157.00 | 7644.00 | 1.590 |
| 200人 | task-review-and-acceptance | acceptance-review | 89 | 0 | 0% | 3940.99 | 6820.00 | 8363.00 | 1.680 |
| 200人 | task-review-and-acceptance | final-readback | 89 | 0 | 0% | 3458.30 | 6614.00 | 8681.00 | 1.801 |
| 200人 | task-review-and-acceptance | review-accept | 89 | 0 | 0% | 4251.18 | 6287.50 | 8047.00 | 1.607 |
| 200人 | task-review-and-acceptance | review-eligibility | 91 | 2 | 2.1978% | 5254.60 | 10865.80 | 12044.00 | 1.357 |
| 200人 | task-review-and-acceptance | review-task-create | 101 | 10 | 9.9010% | 7451.09 | 12825.60 | 16753.72 | 1.523 |
| 200人 | task-write | task-create | 113 | 13 | 11.5044% | 7481.44 | 15081.00 | 16978.34 | 1.731 |
| 200人 | task-write | task-readback | 99 | 0 | 0% | 3921.63 | 6679.00 | 7571.00 | 1.779 |
| 200人 | task-write | task-update | 100 | 1 | 1.0000% | 5410.79 | 10274.25 | 12781.08 | 1.477 |

200 档业务链混合预热已有样本（整链 565 条、步骤 2407 条），执行事实见 2.6.4。

## 4. 定量负载 · 窗口外准备/校验阶段

窗口外定量校验阶段共 **25205** 条样本，失败 **0** 条，错误率 **0%**，平均响应时间 **1799.06 ms**，P95 **7975.70 ms**，P99 **11001.88 ms**。

### 4.1 定量阶段模块汇总

| 模块 | 阶段 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| HTTP/JVM 恢复 | 恢复检查 | 360 | 0 | 0% | 85.81 | 178.90 | 205.12 |
| HTTP/JVM 混合负载 | 固定检查 | 7020 | 0 | 0% | 2106.75 | 8227.65 | 11786.38 |
| HTTP/JVM 混合负载 | 日志创建 | 390 | 0 | 0% | 311.23 | 693.35 | 952.86 |
| HTTP/JVM 混合负载 | 日志回读 | 390 | 0 | 0% | 76.01 | 136.00 | 182.00 |
| MySQL/Hikari 同窗负载 | 固定检查 | 7020 | 0 | 0% | 2160.24 | 8720.00 | 12110.66 |
| MySQL/Hikari 同窗负载 | 日志创建 | 390 | 0 | 0% | 294.06 | 757.55 | 912.45 |
| MySQL/Hikari 同窗负载 | 日志回读 | 390 | 0 | 0% | 79.40 | 132.00 | 151.27 |
| MySQL/Hikari 恢复 | 恢复检查 | 360 | 0 | 0% | 69.16 | 152.00 | 198.78 |
| 任务索引重启（受控重启） | 固定检查 | 4 | 0 | 0% | 11350.25 | 44571.00 | 44571.00 |
| 停止 MySQL/Hikari 采样 | 停止检查 | 5 | 0 | 0% | 4872.00 | 6412.00 | 6412.00 |
| 推送预检与校准（1用户） | 推送校准 | 3 | 0 | 0% | 295.67 | 797.00 | 797.00 |
| 条件读取失效（HTTP） | 失效检查 | 11 | 0 | 0% | 388.55 | 907.00 | 907.00 |
| 登录与任务 | 固定检查 | 1560 | 0 | 0% | 864.65 | 2431.70 | 3069.13 |
| 登录与任务 | 登录 | 4290 | 0 | 0% | 2561.02 | 7952.45 | 8217.09 |
| 登录与任务失效重算 | 失效检查 | 780 | 0 | 0% | 2833.39 | 9022.70 | 10543.80 |
| 登录与任务恢复 | 恢复检查 | 1587 | 0 | 0% | 126.64 | 182.60 | 206.00 |
| 通知与日志 | 固定检查 | 395 | 0 | 0% | 494.36 | 970.40 | 1406.40 |
| 通知恢复 | 恢复检查 | 243 | 0 | 0% | 69.66 | 173.40 | 367.80 |
| 通知推送对账 | 推送对账 | 5 | 0 | 0% | 749.60 | 1059.00 | 1059.00 |
| 通知标记已读（独立未读探针） | 标读检查 | 2 | 0 | 0% | 489.50 | 822.00 | 822.00 |

### 4.2 定量阶段明细

#### 4.2.1 HTTP/JVM 恢复 · 恢复检查


##### notifications-stable

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 50人（10用户180秒） | 60 | 0 | 0% | 42.43 | 80.00 | 82.00 | 0.396 |
| 200人（10用户180秒） | 60 | 0 | 0% | 48.12 | 74.00 | 77.00 | 0.396 |

##### task-calendar-stable

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 50人（10用户180秒） | 60 | 0 | 0% | 55.72 | 92.00 | 108.00 | 0.396 |
| 200人（10用户180秒） | 60 | 0 | 0% | 75.15 | 102.95 | 104.00 | 0.396 |

##### task-deep

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 50人（10用户180秒） | 20 | 0 | 0% | 142.20 | 201.20 | 202.00 | 0.132 |
| 200人（10用户180秒） | 20 | 0 | 0% | 128.55 | 157.70 | 158.00 | 0.132 |

##### task-default

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 50人（10用户180秒） | 20 | 0 | 0% | 147.95 | 195.35 | 196.00 | 0.132 |
| 200人（10用户180秒） | 20 | 0 | 0% | 136.45 | 161.85 | 162.00 | 0.132 |

##### task-filter

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 50人（10用户180秒） | 20 | 0 | 0% | 169.25 | 213.80 | 214.00 | 0.132 |
| 200人（10用户180秒） | 20 | 0 | 0% | 155.90 | 187.90 | 188.00 | 0.132 |

#### 4.2.2 HTTP/JVM 混合负载 · 固定检查


##### auth-me-probe

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 50 | 0 | 0% | 37.16 | 62.95 | 71.00 | 214.592 |
| 30人 | 150 | 0 | 0% | 78.42 | 145.45 | 207.13 | 66.905 |
| 50人 | 250 | 0 | 0% | 137.94 | 267.90 | 334.00 | 73.292 |
| 100人 | 500 | 0 | 0% | 373.12 | 871.25 | 1203.98 | 52.994 |
| 200人 | 1000 | 0 | 0% | 608.11 | 1646.65 | 2251.97 | 48.750 |

##### login

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 50 | 0 | 0% | 498.24 | 845.45 | 848.00 | 19.320 |
| 30人 | 150 | 0 | 0% | 1133.45 | 1527.25 | 1640.45 | 22.841 |
| 50人 | 250 | 0 | 0% | 1828.09 | 2648.30 | 2953.37 | 24.169 |
| 100人 | 500 | 0 | 0% | 3841.55 | 5942.90 | 6886.89 | 22.973 |
| 200人 | 1000 | 0 | 0% | 7331.97 | 12111.20 | 14330.80 | 23.730 |

##### notifications-full

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 10 | 0 | 0% | 274.60 | 282.00 | 282.00 | 35.336 |
| 30人 | 30 | 0 | 0% | 425.03 | 594.80 | 641.00 | 15.584 |
| 50人 | 50 | 0 | 0% | 655.62 | 1052.25 | 1111.00 | 14.104 |
| 100人 | 100 | 0 | 0% | 1221.23 | 1944.10 | 2339.80 | 13.405 |
| 200人 | 200 | 0 | 0% | 2111.76 | 3527.15 | 4152.74 | 8.117 |

##### notifications-stable

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 10 | 0 | 0% | 24.90 | 27.00 | 27.00 | 153.846 |
| 30人 | 30 | 0 | 0% | 45.80 | 98.85 | 106.00 | 45.455 |
| 50人 | 50 | 0 | 0% | 90.66 | 218.45 | 283.00 | 29.727 |
| 100人 | 100 | 0 | 0% | 167.27 | 465.75 | 1125.76 | 28.877 |
| 200人 | 200 | 0 | 0% | 307.62 | 984.40 | 1416.58 | 9.355 |

##### task-calendar-full

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 10 | 0 | 0% | 264.90 | 269.00 | 269.00 | 37.037 |
| 30人 | 30 | 0 | 0% | 539.13 | 728.50 | 756.00 | 13.986 |
| 50人 | 50 | 0 | 0% | 854.88 | 1454.75 | 1575.00 | 12.054 |
| 100人 | 100 | 0 | 0% | 1732.65 | 3361.00 | 3882.26 | 11.246 |
| 200人 | 200 | 0 | 0% | 3040.95 | 5184.00 | 6155.51 | 8.265 |

##### task-calendar-stable

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 10 | 0 | 0% | 47.00 | 53.00 | 53.00 | 117.647 |
| 30人 | 30 | 0 | 0% | 117.30 | 262.15 | 277.00 | 34.286 |
| 50人 | 50 | 0 | 0% | 196.12 | 412.45 | 452.00 | 24.752 |
| 100人 | 100 | 0 | 0% | 433.15 | 1145.00 | 1484.77 | 25.126 |
| 200人 | 200 | 0 | 0% | 908.87 | 2271.55 | 3185.88 | 9.278 |

##### task-deep

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 10 | 0 | 0% | 114.30 | 121.00 | 121.00 | 78.740 |
| 30人 | 30 | 0 | 0% | 312.23 | 500.75 | 553.00 | 23.981 |
| 50人 | 50 | 0 | 0% | 494.14 | 858.35 | 927.00 | 19.486 |
| 100人 | 100 | 0 | 0% | 1160.33 | 1845.50 | 2608.18 | 17.391 |
| 200人 | 200 | 0 | 0% | 1990.52 | 3476.10 | 4409.03 | 8.591 |

##### task-default

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 10 | 0 | 0% | 122.40 | 128.00 | 128.00 | 73.529 |
| 30人 | 30 | 0 | 0% | 468.93 | 691.65 | 712.00 | 16.750 |
| 50人 | 50 | 0 | 0% | 821.66 | 1359.05 | 1527.00 | 14.144 |
| 100人 | 100 | 0 | 0% | 1477.27 | 2317.20 | 2743.55 | 13.644 |
| 200人 | 200 | 0 | 0% | 2892.03 | 4535.25 | 5887.90 | 7.972 |

##### task-filter

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 10 | 0 | 0% | 175.70 | 185.00 | 185.00 | 53.191 |
| 30人 | 30 | 0 | 0% | 444.17 | 648.70 | 652.00 | 17.094 |
| 50人 | 50 | 0 | 0% | 727.28 | 1166.50 | 1222.00 | 14.201 |
| 100人 | 100 | 0 | 0% | 1520.46 | 2256.85 | 2546.89 | 14.345 |
| 200人 | 200 | 0 | 0% | 2531.79 | 4328.25 | 5886.32 | 7.700 |

##### unread

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 10 | 0 | 0% | 92.90 | 98.00 | 98.00 | 91.743 |
| 30人 | 30 | 0 | 0% | 154.93 | 256.15 | 282.00 | 19.023 |
| 50人 | 50 | 0 | 0% | 250.26 | 461.05 | 584.00 | 16.756 |
| 100人 | 100 | 0 | 0% | 532.73 | 1044.80 | 1459.56 | 15.860 |
| 200人 | 200 | 0 | 0% | 848.81 | 1739.85 | 1942.94 | 8.431 |

#### 4.2.3 HTTP/JVM 混合负载 · 日志创建


##### journal-create

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 10 | 0 | 0% | 311.70 | 489.00 | 489.00 | 20.450 |
| 30人 | 30 | 0 | 0% | 302.60 | 571.30 | 590.00 | 31.414 |
| 50人 | 50 | 0 | 0% | 180.10 | 554.50 | 572.00 | 28.217 |
| 100人 | 100 | 0 | 0% | 349.20 | 682.65 | 728.70 | 20.387 |
| 200人 | 200 | 0 | 0% | 326.31 | 804.20 | 1045.56 | 9.028 |

#### 4.2.4 HTTP/JVM 混合负载 · 日志回读


##### journal-probe

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 10 | 0 | 0% | 123.00 | 136.00 | 136.00 | 70.922 |
| 30人 | 30 | 0 | 0% | 58.20 | 90.15 | 94.00 | 16.243 |
| 50人 | 50 | 0 | 0% | 111.68 | 188.30 | 288.00 | 24.510 |
| 100人 | 100 | 0 | 0% | 66.60 | 107.70 | 142.93 | 15.101 |
| 200人 | 200 | 0 | 0% | 72.11 | 117.85 | 151.95 | 9.265 |

#### 4.2.5 MySQL/Hikari 同窗负载 · 固定检查


##### auth-me-probe

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 50 | 0 | 0% | 31.02 | 59.70 | 64.00 | 153.374 |
| 30人 | 150 | 0 | 0% | 93.01 | 200.05 | 325.68 | 66.254 |
| 50人 | 250 | 0 | 0% | 141.02 | 260.25 | 353.84 | 69.969 |
| 100人 | 500 | 0 | 0% | 254.75 | 604.40 | 832.94 | 36.903 |
| 200人 | 1000 | 0 | 0% | 626.20 | 1618.70 | 2915.98 | 50.155 |

##### login

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 50 | 0 | 0% | 542.08 | 842.80 | 845.00 | 17.123 |
| 30人 | 150 | 0 | 0% | 1297.08 | 1725.80 | 1783.80 | 20.900 |
| 50人 | 250 | 0 | 0% | 2146.74 | 3267.40 | 3495.23 | 21.110 |
| 100人 | 500 | 0 | 0% | 4181.17 | 6978.15 | 7661.66 | 20.864 |
| 200人 | 1000 | 0 | 0% | 8163.81 | 12640.25 | 14785.17 | 21.737 |

##### notifications-full

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 10 | 0 | 0% | 248.70 | 257.00 | 257.00 | 38.610 |
| 30人 | 30 | 0 | 0% | 573.77 | 685.05 | 756.00 | 23.024 |
| 50人 | 50 | 0 | 0% | 555.36 | 662.95 | 790.00 | 27.473 |
| 100人 | 100 | 0 | 0% | 1116.10 | 1912.40 | 2372.08 | 8.097 |
| 200人 | 200 | 0 | 0% | 1975.46 | 3891.15 | 4874.86 | 10.014 |

##### notifications-stable

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 10 | 0 | 0% | 29.00 | 32.00 | 32.00 | 285.714 |
| 30人 | 30 | 0 | 0% | 60.10 | 138.80 | 141.00 | 78.329 |
| 50人 | 50 | 0 | 0% | 76.30 | 176.25 | 226.00 | 38.344 |
| 100人 | 100 | 0 | 0% | 192.25 | 660.05 | 871.38 | 11.025 |
| 200人 | 200 | 0 | 0% | 270.29 | 955.45 | 1258.52 | 20.163 |

##### task-calendar-full

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 10 | 0 | 0% | 263.00 | 265.00 | 265.00 | 37.736 |
| 30人 | 30 | 0 | 0% | 476.27 | 1275.70 | 1279.00 | 14.402 |
| 50人 | 50 | 0 | 0% | 677.32 | 1350.80 | 1359.00 | 18.629 |
| 100人 | 100 | 0 | 0% | 1182.48 | 2089.65 | 2421.15 | 7.765 |
| 200人 | 200 | 0 | 0% | 2406.56 | 4389.65 | 5750.78 | 9.681 |

##### task-calendar-stable

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 10 | 0 | 0% | 57.20 | 60.00 | 60.00 | 156.250 |
| 30人 | 30 | 0 | 0% | 161.93 | 231.15 | 235.00 | 56.818 |
| 50人 | 50 | 0 | 0% | 181.64 | 333.40 | 376.00 | 34.270 |
| 100人 | 100 | 0 | 0% | 454.81 | 1119.70 | 2123.37 | 9.840 |
| 200人 | 200 | 0 | 0% | 683.05 | 1739.00 | 3232.46 | 17.892 |

##### task-deep

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 10 | 0 | 0% | 135.60 | 140.00 | 140.00 | 70.423 |
| 30人 | 30 | 0 | 0% | 345.37 | 407.55 | 418.00 | 37.831 |
| 50人 | 50 | 0 | 0% | 488.96 | 668.90 | 714.00 | 28.490 |
| 100人 | 100 | 0 | 0% | 982.26 | 1727.45 | 2310.52 | 9.049 |
| 200人 | 200 | 0 | 0% | 1492.91 | 3021.45 | 4050.47 | 15.232 |

##### task-default

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 10 | 0 | 0% | 154.30 | 160.00 | 160.00 | 60.606 |
| 30人 | 30 | 0 | 0% | 346.50 | 401.90 | 403.00 | 29.297 |
| 50人 | 50 | 0 | 0% | 517.52 | 773.55 | 872.00 | 28.217 |
| 100人 | 100 | 0 | 0% | 1200.88 | 1978.25 | 2116.92 | 8.200 |
| 200人 | 200 | 0 | 0% | 2303.41 | 5025.40 | 6823.03 | 10.902 |

##### task-filter

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 10 | 0 | 0% | 199.00 | 202.00 | 202.00 | 48.780 |
| 30人 | 30 | 0 | 0% | 463.73 | 508.25 | 511.00 | 27.125 |
| 50人 | 50 | 0 | 0% | 577.14 | 755.10 | 780.00 | 25.549 |
| 100人 | 100 | 0 | 0% | 1265.31 | 2096.60 | 2538.59 | 8.172 |
| 200人 | 200 | 0 | 0% | 1937.21 | 3301.65 | 5520.77 | 11.299 |

##### unread

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 10 | 0 | 0% | 103.70 | 110.00 | 110.00 | 84.034 |
| 30人 | 30 | 0 | 0% | 305.07 | 354.70 | 369.00 | 32.120 |
| 50人 | 50 | 0 | 0% | 271.00 | 414.60 | 465.00 | 31.827 |
| 100人 | 100 | 0 | 0% | 513.81 | 950.55 | 1233.30 | 8.565 |
| 200人 | 200 | 0 | 0% | 910.57 | 2045.60 | 3255.72 | 11.402 |

#### 4.2.6 MySQL/Hikari 同窗负载 · 日志创建


##### journal-create

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 10 | 0 | 0% | 906.20 | 940.00 | 940.00 | 10.627 |
| 30人 | 30 | 0 | 0% | 644.60 | 842.25 | 845.00 | 34.404 |
| 50人 | 50 | 0 | 0% | 204.30 | 308.60 | 537.00 | 27.902 |
| 100人 | 100 | 0 | 0% | 208.78 | 373.95 | 401.99 | 10.815 |
| 200人 | 200 | 0 | 0% | 275.95 | 618.95 | 744.18 | 19.292 |

#### 4.2.7 MySQL/Hikari 同窗负载 · 日志回读


##### journal-probe

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 10 | 0 | 0% | 70.40 | 127.00 | 127.00 | 20.619 |
| 30人 | 30 | 0 | 0% | 80.00 | 105.45 | 106.00 | 24.793 |
| 50人 | 50 | 0 | 0% | 78.12 | 116.00 | 118.00 | 22.873 |
| 100人 | 100 | 0 | 0% | 81.61 | 141.95 | 148.99 | 9.740 |
| 200人 | 200 | 0 | 0% | 78.97 | 131.85 | 154.99 | 17.570 |

#### 4.2.8 MySQL/Hikari 恢复 · 恢复检查


##### notifications-stable

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 50人（10用户180秒） | 60 | 0 | 0% | 31.03 | 55.90 | 56.00 | 0.396 |
| 200人（10用户180秒） | 60 | 0 | 0% | 27.25 | 45.80 | 52.00 | 0.397 |

##### task-calendar-stable

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 50人（10用户180秒） | 60 | 0 | 0% | 54.47 | 76.00 | 85.00 | 0.396 |
| 200人（10用户180秒） | 60 | 0 | 0% | 49.33 | 63.95 | 70.00 | 0.397 |

##### task-deep

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 50人（10用户180秒） | 20 | 0 | 0% | 125.75 | 159.55 | 160.00 | 0.132 |
| 200人（10用户180秒） | 20 | 0 | 0% | 103.80 | 131.30 | 132.00 | 0.132 |

##### task-default

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 50人（10用户180秒） | 20 | 0 | 0% | 128.00 | 162.35 | 163.00 | 0.132 |
| 200人（10用户180秒） | 20 | 0 | 0% | 103.90 | 120.85 | 121.00 | 0.132 |

##### task-filter

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 50人（10用户180秒） | 20 | 0 | 0% | 163.85 | 219.40 | 220.00 | 0.132 |
| 200人（10用户180秒） | 20 | 0 | 0% | 133.40 | 156.75 | 157.00 | 0.132 |

#### 4.2.9 任务索引重启（受控重启） · 固定检查


##### task-index-miss

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| — | 3 | 0 | 0% | 276.67 | 507.00 | 507.00 | 0.064 |

##### 重启后端容器（清除索引）

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| — | 1 | 0 | 0% | 44571.00 | 44571.00 | 44571.00 | 0.022 |

索引 SQL 对照见 20261219t165226Z/index/1/windows.csv：prime task_fetch=1200，replay task_fetch=1200（>0），control task_fetch=0。

#### 4.2.10 停止 MySQL/Hikari 采样 · 停止检查


##### 停止 SQL/池/JVM 采样

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 1 | 0 | 0% | 2462.00 | 2462.00 | 2462.00 | 0.406 |
| 30人 | 1 | 0 | 0% | 6412.00 | 6412.00 | 6412.00 | 0.156 |
| 50人 | 1 | 0 | 0% | 5786.00 | 5786.00 | 5786.00 | 0.173 |
| 100人 | 1 | 0 | 0% | 6295.00 | 6295.00 | 6295.00 | 0.159 |
| 200人 | 1 | 0 | 0% | 3405.00 | 3405.00 | 3405.00 | 0.294 |

#### 4.2.11 推送预检与校准（1用户） · 推送校准


##### notification-push-preflight

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| — | 1 | 0 | 0% | 19.00 | 19.00 | 19.00 | 52.632 |

##### notifications-push-calibration

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| — | 1 | 0 | 0% | 71.00 | 71.00 | 71.00 | 14.085 |

##### session-setup

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| — | 1 | 0 | 0% | 797.00 | 797.00 | 797.00 | 1.255 |

#### 4.2.12 条件读取失效（HTTP） · 失效检查


##### edit

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| — | 1 | 0 | 0% | 780.00 | 780.00 | 780.00 | 1.282 |

##### login

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| — | 2 | 0 | 0% | 906.50 | 907.00 | 907.00 | 2.205 |

##### notifications-changed

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| — | 2 | 0 | 0% | 149.50 | 152.00 | 152.00 | 13.158 |

##### notifications-full

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| — | 2 | 0 | 0% | 241.50 | 242.00 | 242.00 | 8.264 |

##### task-calendar-changed

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| — | 2 | 0 | 0% | 126.50 | 128.00 | 128.00 | 15.504 |

##### task-calendar-full

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| — | 2 | 0 | 0% | 323.00 | 323.00 | 323.00 | 6.192 |

#### 4.2.13 登录与任务 · 固定检查


##### task-calendar-full

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 10 | 0 | 0% | 142.80 | 145.00 | 145.00 | 68.493 |
| 30人 | 30 | 0 | 0% | 140.93 | 272.70 | 287.00 | 18.282 |
| 50人 | 50 | 0 | 0% | 223.50 | 410.20 | 477.00 | 21.997 |
| 100人 | 100 | 0 | 0% | 828.07 | 1296.25 | 1508.79 | 19.790 |
| 200人 | 200 | 0 | 0% | 1839.32 | 3103.35 | 3741.89 | 18.307 |

##### task-calendar-stable

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 10 | 0 | 0% | 41.00 | 44.00 | 44.00 | 136.986 |
| 30人 | 30 | 0 | 0% | 55.57 | 134.90 | 136.00 | 20.548 |
| 50人 | 50 | 0 | 0% | 90.96 | 195.30 | 247.00 | 23.127 |
| 100人 | 100 | 0 | 0% | 331.02 | 780.95 | 1066.21 | 22.826 |
| 200人 | 200 | 0 | 0% | 705.17 | 1582.05 | 2452.81 | 23.389 |

##### task-full

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 10 | 0 | 0% | 105.40 | 114.00 | 114.00 | 71.429 |
| 30人 | 30 | 0 | 0% | 143.53 | 277.25 | 280.00 | 17.878 |
| 50人 | 50 | 0 | 0% | 227.68 | 380.80 | 424.00 | 20.877 |
| 100人 | 100 | 0 | 0% | 926.59 | 1448.85 | 1595.60 | 20.317 |
| 200人 | 200 | 0 | 0% | 1897.48 | 2977.10 | 3629.78 | 17.434 |

##### task-stable-early

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 10 | 0 | 0% | 46.20 | 56.00 | 56.00 | 135.135 |
| 30人 | 30 | 0 | 0% | 59.93 | 150.05 | 155.00 | 19.802 |
| 50人 | 50 | 0 | 0% | 101.30 | 229.60 | 267.00 | 22.936 |
| 100人 | 100 | 0 | 0% | 393.95 | 815.10 | 1186.13 | 21.200 |
| 200人 | 200 | 0 | 0% | 824.88 | 1769.45 | 2731.77 | 21.229 |

#### 4.2.14 登录与任务 · 登录


##### auth-me-probe

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 50 | 0 | 0% | 66.28 | 169.35 | 172.00 | 18.847 |
| 30人 | 150 | 0 | 0% | 57.91 | 120.80 | 132.98 | 29.047 |
| 50人 | 250 | 0 | 0% | 66.56 | 120.80 | 144.00 | 30.686 |
| 100人 | 500 | 0 | 0% | 107.64 | 214.00 | 267.96 | 31.468 |
| 200人 | 1000 | 0 | 0% | 198.31 | 378.85 | 476.00 | 30.482 |

##### login-batch

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 50 | 0 | 0% | 653.08 | 1182.00 | 1182.00 | 11.913 |
| 30人 | 150 | 0 | 0% | 1060.62 | 1389.90 | 1397.49 | 22.523 |
| 50人 | 250 | 0 | 0% | 1738.45 | 2229.90 | 2240.49 | 23.965 |
| 100人 | 500 | 0 | 0% | 3312.54 | 4132.10 | 4278.97 | 24.936 |
| 200人 | 1000 | 0 | 0% | 6626.05 | 8102.00 | 8268.95 | 24.465 |

##### session-setup

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 10 | 0 | 0% | 446.10 | 474.00 | 474.00 | 21.008 |
| 30人 | 30 | 0 | 0% | 1052.37 | 1179.00 | 1179.00 | 25.168 |
| 50人 | 50 | 0 | 0% | 1703.08 | 1959.75 | 1973.00 | 25.202 |
| 100人 | 100 | 0 | 0% | 3244.12 | 3844.90 | 3858.98 | 25.733 |
| 200人 | 200 | 0 | 0% | 6758.52 | 8287.95 | 8369.75 | 23.384 |

#### 4.2.15 登录与任务失效重算 · 失效检查


##### task-calendar-changed

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 10 | 0 | 0% | 76.40 | 106.00 | 106.00 | 4.228 |
| 30人 | 30 | 0 | 0% | 983.97 | 1986.50 | 2025.00 | 11.732 |
| 50人 | 50 | 0 | 0% | 1633.48 | 2944.90 | 3063.00 | 14.180 |
| 100人 | 100 | 0 | 0% | 3228.15 | 5441.75 | 6097.38 | 15.468 |
| 200人 | 200 | 0 | 0% | 6351.65 | 10458.05 | 11817.69 | 15.343 |

##### task-invalidated-recompute

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 10 | 0 | 0% | 82.00 | 117.00 | 117.00 | 4.288 |
| 30人 | 30 | 0 | 0% | 325.93 | 491.95 | 498.00 | 32.895 |
| 50人 | 50 | 0 | 0% | 432.58 | 599.25 | 617.00 | 53.648 |
| 100人 | 100 | 0 | 0% | 1016.48 | 1522.00 | 1625.99 | 49.776 |
| 200人 | 200 | 0 | 0% | 1855.36 | 2684.05 | 3235.87 | 46.490 |

#### 4.2.16 登录与任务恢复 · 恢复检查


##### task-deep

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 200人（10用户180秒） | 523 | 0 | 0% | 112.57 | 150.80 | 166.76 | 2.960 |

##### task-default

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 200人（10用户180秒） | 532 | 0 | 0% | 116.29 | 150.00 | 162.00 | 2.976 |

##### task-filter

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 200人（10用户180秒） | 532 | 0 | 0% | 150.83 | 200.00 | 215.00 | 2.976 |

#### 4.2.17 通知与日志 · 固定检查


##### founder-observer:session-setup

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10业务用户 + 1观察者 | 1 | 0 | 0% | 346.00 | 346.00 | 346.00 | 2.890 |
| 30业务用户 + 1观察者 | 1 | 0 | 0% | 1118.00 | 1118.00 | 1118.00 | 0.894 |
| 50业务用户 + 1观察者 | 1 | 0 | 0% | 367.00 | 367.00 | 367.00 | 2.725 |
| 100业务用户 + 1观察者 | 1 | 0 | 0% | 741.00 | 741.00 | 741.00 | 1.350 |
| 200业务用户 + 1观察者 | 1 | 0 | 0% | 414.00 | 414.00 | 414.00 | 2.415 |

##### session-setup

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10业务用户 + 1观察者 | 10 | 0 | 0% | 484.40 | 1035.00 | 1035.00 | 0.207 |
| 30业务用户 + 1观察者 | 30 | 0 | 0% | 487.97 | 967.10 | 1175.00 | 0.572 |
| 50业务用户 + 1观察者 | 50 | 0 | 0% | 406.00 | 518.15 | 839.00 | 0.897 |
| 100业务用户 + 1观察者 | 100 | 0 | 0% | 567.25 | 1101.85 | 1334.51 | 1.668 |
| 200业务用户 + 1观察者 | 200 | 0 | 0% | 478.89 | 991.10 | 1445.70 | 3.339 |

#### 4.2.18 通知恢复 · 恢复检查


##### founder-observer:notification-unread-count

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10业务用户 + 1观察者（180秒） | 9 | 0 | 0% | 141.67 | 174.00 | 174.00 | 0.055 |

##### founder-observer:notifications-list

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10业务用户 + 1观察者（180秒） | 9 | 0 | 0% | 102.44 | 131.00 | 131.00 | 0.055 |

##### founder-observer:session-setup

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10业务用户 + 1观察者（180秒） | 1 | 0 | 0% | 325.00 | 325.00 | 325.00 | 3.077 |

##### journal-create

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10业务用户 + 1观察者（180秒） | 4 | 0 | 0% | 81.25 | 97.00 | 97.00 | 0.108 |

##### notification-unread-count

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10业务用户 + 1观察者（180秒） | 20 | 0 | 0% | 47.20 | 58.95 | 59.00 | 0.239 |

##### notifications-detail

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10业务用户 + 1观察者（180秒） | 20 | 0 | 0% | 41.50 | 74.55 | 75.00 | 0.239 |

##### notifications-list

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10业务用户 + 1观察者（180秒） | 20 | 0 | 0% | 95.25 | 148.25 | 149.00 | 0.239 |

##### notifications-trigger

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10业务用户 + 1观察者（180秒） | 20 | 0 | 0% | 70.15 | 113.70 | 114.00 | 0.239 |

##### session-setup

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10业务用户 + 1观察者（180秒） | 10 | 0 | 0% | 343.00 | 374.00 | 374.00 | 0.427 |

##### task-calendar-full

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10业务用户 + 1观察者（180秒） | 10 | 0 | 0% | 70.80 | 134.00 | 134.00 | 0.431 |

##### task-calendar-stable

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10业务用户 + 1观察者（180秒） | 120 | 0 | 0% | 40.50 | 74.00 | 84.16 | 0.634 |

#### 4.2.19 通知推送对账 · 推送对账


##### 通知推送对账

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10人 | 1 | 0 | 0% | 579.00 | 579.00 | 579.00 | 1.727 |
| 30人 | 1 | 0 | 0% | 572.00 | 572.00 | 572.00 | 1.748 |
| 50人 | 1 | 0 | 0% | 1059.00 | 1059.00 | 1059.00 | 0.944 |
| 100人 | 1 | 0 | 0% | 751.00 | 751.00 | 751.00 | 1.332 |
| 200人 | 1 | 0 | 0% | 787.00 | 787.00 | 787.00 | 1.271 |

#### 4.2.20 通知标记已读（独立未读探针） · 标读检查


##### notification-read

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| — | 1 | 0 | 0% | 157.00 | 157.00 | 157.00 | 6.369 |

##### session-setup

| 档位 | 样本数 | 失败数 | 错误率 | 平均(ms) | P95(ms) | P99(ms) | 吞吐(样本/s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| — | 1 | 0 | 0% | 822.00 | 822.00 | 822.00 | 1.217 |

## 5. 失败样本与 200 档业务链混合执行事实

### 5.1 失败样本

最终正式采样失败 387 条，预热失败 120 条，窗口外定量校验失败 0 条，全部阶段 complete-results 合计失败 507 条。

| 类别 | 样本数 | 失败数 | 错误率 | 事实 |
| --- | --- | --- | --- | --- |
| 正式采样 | 310568 | 387 | 0.1246% | 主运行 MySQL与Hikari · 30人:task-deep 1 条 transport；200 档业务链混合 386 条（整链 193、步骤 193，HTTP 500/timeout） |
| 预热 | 39728 | 120 | 0.3021% | 200 档业务链混合预热 HTTP 500（整链 60、步骤 60） |
| 窗口外定量校验 | 25205 | 0 | 0% | 0 |
| 合计（complete-results.jtl） | 375501 | 507 | 0.1350% | 正式 1 条 transport + 业务链 200 档 HTTP 500/timeout 实测失败 |

主运行唯一传输失败样本：

| 项目 | 内容 |
| --- | --- |
| 标签 | MySQL与Hikari · 30人:task-deep（全部阶段对应 MySQL/Hikari 同窗负载 · 30人 · 正式采样:task-deep） |
| 响应码 / 响应消息 / 耗时 | 0 / transport / 25 ms |
| 线程名 | MySQL/Hikari 同窗负载 · 30人 57-15 |
| 所属阶段 | 正式采样阶段（窗口内定量节拍） |
| 标签样本数 / 失败数 | 200 / 1；标签错误率 0.5000% |
| 全部正式样本 / 失败数 | 310568 / 387，错误率 0.1246% |
| 全部阶段样本 / 失败数 | 375501 / 507，错误率 0.1350% |

200 档业务链混合正式失败为 Hikari 连接等待 10s 超时（HTTP 500，整链 96/步骤 96）与 HTTP 30s 读超时（timeout，整链 97/步骤 97），均为 200 并发混合链在共享 dev 池 10 下的实际负载失败；JTL 中无业务断言失败记录，未修改业务代码或正式负载。

### 5.2 200 档业务链混合

业务链混合 10/30/50/100 四档由 20261218 补测进入统计；200 档由 20261219t165226Z 单独补测完成并合并进入本报告，正式整链 4533 样本、失败 193，步骤 19372 样本、失败 193，预热整链 565 样本、失败 60，步骤 2407 样本、失败 60。200 档登录与任务、通知与日志、HTTP与JVM、MySQL与Hikari 四个模块仍保留主运行正式结果；该档会话准备缺口已关闭，正式高并发下 Hikari 连接等待超时与 HTTP 500 按实际失败样本保留。

## 6. 结论性事实汇总

- 正式采样阶段：310568 样本，387 失败，错误率 0.1246%，平均 1783.53 ms，P95 7529.10 ms，P99 20001.00 ms；吞吐按各模块×档位×操作同期样本列示，不合并跨档位总吞吐。
- 200 人任务读取：task-deep 平均 1600.31 ms、P95 2575.00 ms；task-default 平均 1597.82 ms、P95 2557.00 ms；task-filter 平均 1651.77 ms、P95 2624.55 ms；三个标签失败均为 0。
- 业务链混合 10/30/50/100/200 五档完成，六链整链合计 17065 样本、失败 193；200 档整链 4533 样本、平均 25371.81 ms、P95 93649.90 ms、P99 113741.58 ms、失败 193；200 档补测修复会话准备登录并发门限后完成，正式负载与 60/600 秒窗口未变。
- 正式采样失败 387 条：MySQL与Hikari 30 人 task-deep 1 条 transport 与 200 档业务链混合 386 条（整链 193、步骤 193，HTTP 500/timeout，共享 dev 池 10 超时）；登录与任务、通知与日志、HTTP与JVM 正式采样失败均为 0。
- 预热阶段 39728 样本、失败 120（200 档业务链混合预热 HTTP 500：整链 60、步骤 60）；窗口外定量校验阶段 25205 样本、失败 0。200 档业务链混合会话准备缺口已关闭并完成正式采样，正式阶段存在上述超时失败，整体结果按事实记录。
