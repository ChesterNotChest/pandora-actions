# Proposal

## Why

需要区分 HTTP 请求排队、登录计算开销和 JVM 暂停对响应时间的影响。

## What Changes

设施 B · 提供 HTTP 线程、JVM 和主机资源采集步骤，形成与各接口时间对齐的观测表。

## Capabilities

### New Capabilities

无。

### Modified Capabilities

无。仅规划测试工具和证据，采用 skip_specs。

## Impact

范围限于独立性能测试环境和 performance/ 下的测试资产。使用合成数据，报告仅保存脱敏统计。

## 统一化与 200 人扩档修订（计划）

- 统一走 JMeter：`performance/runtime/load.py` 的原小 Locust 驱动迁为共用 JMeter 驱动，并由 `performance/mysql/traffic.py` 复用；既有业务 `performance/auth-tasks.jmx` 与 `performance/office.jmx` 继续，不重写业务动作与断言。
- 一键入口 `performance/load.sh` 顺序调用各场景/脚本即可，不同时并开四套后端；保留既有 `performance/mysql/compose.yaml` overlay、运行时 compose、`dev`/`prod` profile、设施 prod 池 30 与 dev 池 10 配置及现有采集，不合并/删除 overlay、不改池配置。
- 200 个独立用户基线（来自模块 A 的 20 部门/40 团队/12000 任务完整数据）；200 主要适用于登录、浏览与混合办公等按用户量统计场景，推送队列/触发量、SQL/pool 按自身单位。office 多并行 ThreadGroup 区分独立账号人数与并行请求 worker，不把每个 worker 组等同独立用户数或强行大改。
- 档位保留既有 10/30/50 证据原样，默认档可扩展新增 100/200；本轮新增 2 人校准 + 200 人正式（60 s 预热、600 s 采样），200 采样后降 10 人恢复观察 180 s。
- 不预设 1024 分窗：按实际计算 distinct 键（runtime 5 键×200=1000、auth prime 2 键×200=400），仅实际超容量时做最小必要分组，绝不调整生产容量。
- 计量：短批 RPS 取最早 start 到最晚 end（现有样本 `utc_ms` 为完成时间，start=`utc_ms-elapsed`，不把 `utc_ms` 当 start）；错误率按真实失败计数，失败仍保留报告再使验证返回非零；原始 CSV 不改。
- 以 JMeter 原生界面/聚合/HTML 完整查看指标（JTL 逐请求真实 elapsed/label/success 可见）并配合现有 Markdown；不建设自定义四指标仪表盘/复杂转换器/录制平台，不专项做回放；本地替身，无 ECS/Jenkins/云。
- 保留旧实测事实（`20261213t080613z`、`20261213t080935z`）；新增任务未跑不勾选。
