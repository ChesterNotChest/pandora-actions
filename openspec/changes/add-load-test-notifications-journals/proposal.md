# Proposal

## Why

dev 已用 EMAS 替代员工端通知轮询。原有前台、后台及恢复轮询场景已失去业务基线。通知负载改为业务触发、事务提交后调度和用户打开通知页面。

## What Changes

模块 B 延续现有 office 日志脚本与证据，补充通知生成、推送调度、列表与未读数、详情及标读和混合办公。以本机隔离应用、MySQL、JMeter 和推送替身组成完整负载测试环境。

## Capabilities

### New Capabilities

无。

### Modified Capabilities

无。测试计划采用 skip_specs，业务规格保持原有约定。

## Impact

使用合成账号和数据。交付本机可复测的脚本和脱敏证据。实际 EMAS 云端受理、真实设备送达和客户端点击跳转均不纳入本轮指标。

## 统一化与 200 人扩档修订（计划）

- 统一走 JMeter：`performance/runtime/load.py` 原小 Locust 驱动迁为共用 JMeter 驱动，`performance/mysql/traffic.py` 复用；既有业务 `performance/auth-tasks.jmx`/`performance/office.jmx` 继续，不重写业务动作与断言。
- 一键入口 `performance/load.sh` 顺序调用各场景/脚本，不同时并开四套后端；保留既有 `performance/mysql/compose.yaml` overlay、运行时 compose、`dev`/`prod` profile、prod 池 30/dev 池 10 配置及现有采集，不合并/删除 overlay、不改池配置；推送为本机替身，无真实设备/ECS/Jenkins/云。
- 200 个独立用户基线完整（20 部门/40 团队/12000 任务/权限/历史通知），每用户独占账号；200 主要适用于登录、浏览与混合办公等按用户量统计场景，推送队列/触发量、SQL/pool 按自身单位，不机械套 200。office 多并行 ThreadGroup 实际线程为各组 VU 之和，区分独立账号人数与并行请求 worker，不把每个 worker 组等同独立用户数或强行大改。
- 档位保留既有 10/30/50 证据原样，默认档可扩展新增 100/200；本轮新增 2 人校准 + 200 人正式（60 s 预热/600 s 采样），200 后降 10 人恢复观察 180 s。
- 不预设 1024 分窗：按实际计算 distinct 键（runtime 5 键×200=1000、auth prime 2 键×200=400），仅实际超容量时做最小必要分组，绝不调整生产容量。
- 短批 RPS 用最早 start 到最晚 end（现有样本 `utc_ms` 为完成时间，start=`utc_ms-elapsed`，不把 `utc_ms` 当 start）；错误率按真实失败计数，失败仍保留报告再验证非零；原始 CSV 不改。
- 以 JMeter 原生界面/聚合/HTML（JTL 逐请求真实 elapsed/label/success 可见）与现有 Markdown 查看指标；不建设自定义四指标仪表盘/复杂转换器/录制平台，不专项做回放；旧证据保留不改。
- 保留旧实测事实（日志 `20261215t150328z`/`20261215t150429z`，通知/mixed `20261215t162739z`/`20261215t163912z`）；新增任务未跑不勾选。
