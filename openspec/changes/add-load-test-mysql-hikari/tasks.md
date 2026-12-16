# Tasks

## 1. 设施 A准备与实现

- [x] 1.1 确认 MySQL 只读采集权限、池上限和实例标识，准备起止快照与采样记录模板。
- [x] 1.2 在 performance/database.sh 中实现 mysql 采集；performance/database.md 仅作输出报告。按 SQL 摘要计算窗口差值，分析耗时查询的执行计划与锁等待。按实例窗口记录死锁和磁盘 I/O，核对日志写入事务计时来源，已有范围不变。
- [x] 1.3 在 performance/database.sh 中实现 pool 采集；performance/database.md 仅作输出报告。将等待时段、超时与数据库事务及接口延迟对齐，已有范围不变。

## 2. 验证与交付

- [x] 2.1 以 1～5 人试跑核对 test-plan.md 的检查点、时间窗和采集缺口。
- [x] 2.2 同步采集两组模块的 10、30、50 人负载，记录各档样本量、响应时间、吞吐量和错误率。
- [x] 2.3 按运行编号整理脱敏证据、异常及复测记录。交付模块 B 汇总。

## 原任务的复审补充

1.1 按修订设计恢复数据，核查采集通道、部署基线和路由。1.2、1.3 落实独立标签及断言。2.1 试跑核对冷首轮、预热、稳定和失效组。2.2、2.3 按修订窗口采样，保存原始记录并按同 run ID 交由模块 B 汇总。

## 3. 统一与 200 人扩档（代码完成，真实运行待执行）

- [X] 3.1 `performance/mysql/traffic.py` 复用 `runtime/load.py` 迁出的共用 JMeter 驱动替换 Locust，保留 Boundary 锚定采样；保留 `performance/mysql/compose.yaml` overlay 与 runtime compose、dev/prod profile、prod 池 30/dev 池 10 与既有采集，不合并/删除 overlay、不改池配置；既有 auth-tasks.jmx/office.jmx 不重写。
- [X] 3.2 一键入口 `performance/load.sh` 顺序调用各场景/脚本，不同时并开四套后端；`database.sh` 复核入口保留；report 按实际数字档位发现 100/200，保留旧证据版本。
- [ ] 3.3 既有 10/30/50 证据与档位保留，可扩展新增 100/200；本轮新增 2 人校准 + 200 人正式（60 s 预热/600 s 采样），200 后降 10 人恢复观察 180 s；200 用户基线与 manifest 实际人数主要用于登录/浏览/混合办公等按用户量场景，SQL/锁、连接池、触发量/队列按自身单位；按实际计算 distinct 键（runtime 5×200=1000、auth prime 2×200=400），仅实际超容量时最小必要分组，绝不调整生产容量。
- [X] 3.4 以 JMeter 原生界面/聚合/HTML 与 JTL 逐请求真实 elapsed/label/success 及现有 Markdown 查看指标并保留 MySQL/SQL、Hikari 观测；不建设自定义四指标仪表盘/复杂转换器/录制平台，不专项做回放；短批 RPS 用最早 start 到最晚 end（`utc_ms` 为完成时间，start=`utc_ms-elapsed`，不把 `utc_ms` 当 start）；错误率按真实失败计数，失败保留报告后验证返回非零；原始 CSV/JTL 不可改；保留全部采集/校验与 N/A 缺口。旧 `20261213` 证据保留；真实分档运行仍由主代理执行。
