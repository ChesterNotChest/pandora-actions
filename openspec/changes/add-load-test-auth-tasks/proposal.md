# Proposal

## Why

集中登录与不同角色的任务查询需要独立基线，混合负载还需要复用真实会话。

## What Changes

模块 A · 提供公共参数、合成账号模板、登录和任务查询 JMeter 脚本，交付给模块 B。

## Capabilities

### New Capabilities

无。

### Modified Capabilities

无。仅规划测试工具和证据，采用 skip_specs。

## Impact

范围限于独立性能测试环境和 performance/ 下的测试资产。使用合成数据，报告仅保存脱敏统计。

## 统一化与 200 人扩档修订（计划）

- 统一走 JMeter：保留既有业务 `performance/auth-tasks.jmx` 与 `performance/office.jmx`（不重写业务动作与断言）；`performance/runtime/load.py` 原小 Locust 驱动迁为共用 JMeter 驱动，并由 `performance/mysql/traffic.py` 复用。不再使用 Locust 施压。
- 一键入口 `performance/load.sh` 顺序调用各场景/脚本即可，不同时并开四套后端；保留既有 `performance/mysql/compose.yaml` overlay、运行时 compose、`dev`/`prod` profile、设施 prod 池 30 与 dev 池 10 配置及现有采集，不合并/删除 overlay、不改池配置。
- 合成基线扩到 200 个独立用户：20 部门、40 团队、20 负责人 + 180 员工，12000 个任务（每人 60，含 30 PERFMATCH、24 月视图），权限/任务关联/通知历史完整；每个用户/线程独占账号，不是 200 线程挤 50 账号。200 主要用于登录、任务浏览与混合办公等按并发用户计的场景，推送/队列、SQL/pool 等按自身单位统计，不机械套 200。
- 档位保留既有 10/30/50 证据原样，默认档可扩展新增 100/200；本轮新增 2 人校准 + 200 人正式（预热 60 s、采样 600 s），200 采样后降 10 人恢复观察 180 s。
- 容量按实际计算：runtime 5 键 × 200 = 1000，auth prime 2 键 × 200 = 400；不预设 1024 分窗设计，仅实际键数超容量时做最小必要分组，绝不调整生产容量。
- 短批 RPS 取最早请求 start 到最晚请求 end；样本 `utc_ms` 为完成时间，start = `utc_ms - elapsed`，不把 `utc_ms` 当 start。错误率按真实失败计数；失败仍保留报告，随后使验证返回非零。
- 以 JMeter 原生界面/聚合/HTML 完整查看指标（JTL 逐请求真实 elapsed/label/success 可见）并配合现有 Markdown；不建设自定义四指标仪表盘、复杂转换器或录制平台，也不专项做回放（现有 JMX 可重跑、JTL 可打开报告）；原始 CSV/JTL 不可改。
- 全部本机隔离、本地替身、无 ECS/Jenkins/云；保留旧实测事实（`20261215t145919z`、`20261215t153059z`）；新增任务未跑不勾选。
