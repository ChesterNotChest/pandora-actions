# 2026-12-18 本机压测记录

运行目录：outputs/load-test/gui/20261217t172453Z；开始时间为北京时间 2026-12-18 01:24，结束于 06:47。性能分支基线为 e90841dd。原始数据和失败样本原样保留，正式采样与其他阶段分开阅读。

## 查看结果

- 浏览器：outputs/load-test/gui/20261217t172453Z/report/index.html，为原生 JMeter HTML Dashboard。
- JMeter：在聚合报告或汇总报告监听器中载入 outputs/load-test/gui/20261217t172453Z/formal-results.jtl；标签带模块和档位，包含四类已执行测试的正式采样。
- 全部阶段：解压 raw.zip 后载入 results.jtl，或选择单个分阶段 JTL。
- samples-summary.csv：各阶段、请求标签的样本数、失败数、错误率、平均耗时及 P95。
- manifest.json：归档文件数量、大小、SHA-256 和报告输入说明。raw.zip 沿用上一轮归档范围，包含 JTL、请求 CSV、运行日志、JVM/主机/MySQL/Hikari 采集及推送 sink。

## 本轮值得关注的结果

1. 任务列表正式采样：100 人为 46,514 次请求、0 错误、约 77 请求/秒、P95 548ms；200 人为 45,802 次、0 错误、约 75 请求/秒、P95 2590ms。200 人正式窗口 Hikari 平均 active 9.9、pending 116.6；GC 约 1.94 秒。
2. 月历失效集中重算：200 人 task-calendar-changed 共 200 次、全部成功、P95 10402ms、最长 12211ms；task-invalidated-recompute P95 2647ms。100 人前者 P95 5418ms。
3. 通知与日志 200 人正式采样：16060 次请求、0 错误、P95 107ms；通知推送对账成功。
4. MySQL 30 人正式采样中 task-deep 有 1 次 transport 失败；其他 MySQL 正式档和全部 HTTP/JVM 正式档均为 0 错误。

## 漏测与错测待处理

- 六链混合 10/30/50/100/200 档的预热与正式 JTL 均只有表头，全部阶段 results.jtl 中也没有混合业务样本。对应数据准备日志存在；需修复执行接线后选择性补测，补测前保持空结果。
- 通知与日志各档预热 task-calendar-stable 收到 HTTP 200 后被断言为失败，10/30/50/100/200 档分别 70/210/350/700/1400 次；正式阶段该标签均成功。需要核对预热的 ETag 初始化和断言预期。
- runtime-invalidation 固定场景中出现一次 edit HTTP 403，紧随的 notifications-changed 为 304 并判失败；同组其他操作结果一并保存在原 JTL。需核对操作者权限、数据前置与断言后再决定补测范围。

## 补测合并方式

后续可针对漏测/错测选择性执行，更新同一份汇总报告中的对应模块、档位和阶段，标记补测运行目录、代码版本及时间。原始 raw.zip 和本轮原始汇总保留。已有有效测量继续保留；后端实现或测试负载发生变化的结果在汇总中列明版本。
