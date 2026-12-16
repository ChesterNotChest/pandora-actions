# Tasks

## 1. 设施 B准备与实现

- [X] 1.1 核查容器指标、JMX 与主机采集来源，记录线程上限、核数和堆配置。
- [X] 1.2 在 performance/runtime.sh 中实现 http 采集；performance/runtime.md 仅作输出报告。对比高档混合与降回低档后三分钟内的线程、队列和请求耗时，已有范围不变。
- [X] 1.3 在 performance/runtime.sh 中实现 jvm 采集；performance/runtime.md 仅作输出报告。按实例关联 CPU、进程内存、堆使用和 GC 暂停。短登录批次补采前后进程 CPU 时间差，已有范围不变。

## 2. 验证与交付

- [X] 2.1 以 1～5 人试跑核对 test-plan.md 的检查点、时间窗和采集缺口。
- [X] 2.2 同步采集两组模块的 10、30、50 人负载，记录各档样本量、响应时间、吞吐量和错误率。
- [X] 2.3 按运行编号整理脱敏证据、异常及复测记录。交付模块 B 汇总。

## 原任务的复审补充

1.1 按修订设计恢复数据，核查采集通道、部署基线和路由。1.2、1.3 落实独立标签及断言。2.1 试跑核对冷首轮、预热、稳定和失效组。2.2、2.3 按修订窗口采样，保存原始记录并按同 run ID 交由模块 B 汇总。

## 3. 统一与 200 人扩档（代码完成，真实运行待执行）

- [X] 3.1 新增一键入口 `performance/load.sh` 顺序调用各场景/脚本，不同时并开四套后端；保留既有 mysql compose overlay、runtime compose、dev/prod profile、prod 池 30/dev 池 10 与现有采集，不合并/删除 overlay、不改池配置；无外网/ECS/Jenkins/云调用。失败 trap 清理本轮本地 DB 容器。
- [X] 3.2 `performance/runtime/load.py` 原小 Locust 驱动迁为共用 JMeter 驱动，`mysql/traffic.py` 复用同驱动并保留 `Boundary` 采样；既有 `auth-tasks.jmx`/`office.jmx` 不重写；少新增结构。真实 HTTP stub 单测已核对 JTL/CSV 计时、label、success。
- [ ] 3.3 `runtime/load.py` recovery 按档位驱动；既有 10/30/50 证据保留，可扩展新增 100/200；本轮新增 2 人校准 + 200 人正式（60 s 预热/600 s 采样），200 后降 10 人恢复 180 s；200 独立用户与 manifest 实际人数仅用于登录/浏览/混合办公等按用户量场景，推送队列/SQL/pool 按自身单位；office 多并行 ThreadGroup 实际线程为各组 VU 之和，区分独立账号与并行请求 worker，不把每个 worker 组等同独立用户数或强行大改；条件读取按实际计算键数（runtime 5×200=1000、auth prime 2×200=400），仅实际超容量时最小必要分组，绝不调整生产容量。
- [X] 3.4 以 JMeter 原生界面/聚合/HTML 与 JTL 逐请求真实 elapsed/label/success 及现有 Markdown 查看指标；不建设自定义四指标仪表盘/复杂转换器/录制平台，不专项做回放；短批 RPS 用最早 start 到最晚 end（`utc_ms` 为完成时间，start=`utc_ms-elapsed`，不把 `utc_ms` 当 start），错误率按真实失败计数，失败保留报告后验证返回非零；原始 CSV/JTL 不可改。旧 `20261213` 证据保留；真实分档运行仍由主代理执行。
