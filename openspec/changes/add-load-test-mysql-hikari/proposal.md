# Proposal

## Why

数据库执行耗时与连接等待可能同时影响接口延迟，需要按同一负载窗口区分。

## What Changes

设施 A · 提供 MySQL 与 HikariCP 只读采集步骤、分档结果表和定位记录。

## Capabilities

### New Capabilities

无。

### Modified Capabilities

无。仅规划测试工具和证据，采用 skip_specs。

## Impact

范围限于独立性能测试环境和 performance/ 下的测试资产。使用合成数据，报告仅保存脱敏统计。

## 统一化与 200 人扩档修订（计划）

- 走 JMeter：`performance/runtime/load.py` 原小 Locust 驱动迁为共用 JMeter 驱动，`performance/mysql/traffic.py` 复用同驱动替换 Locust 流量，并保留其 Performance Schema 锚定（`Boundary`）采集；既有业务 `auth-tasks.jmx`/`office.jmx` 继续，不重写。
- 一键入口 `performance/load.sh` 顺序调用各场景/脚本，不同时并开四套后端；保留既有 `performance/mysql/compose.yaml` overlay、运行时 compose、`dev`/`prod` profile、设施 prod 池 30/dev 池 10 与现有采集，不合并/删除 overlay、不改池配置。
- 200 个独立用户基线（来自模块 A 完整数据）主要用于登录/浏览/混合办公等按用户量场景；SQL/锁、连接池、触发量/队列等按自身单位统计，不机械套 200。档位保留既有 10/30/50 证据原样，默认档可扩展新增 100/200；本轮新增 2 人校准 + 200 人正式（60 s 预热/600 s 采样），200 后降 10 人恢复观察 180 s。
- 不预设 1024 分窗：按实际计算 distinct 键（runtime 5 键×200=1000、auth prime 2 键×200=400），仅实际超容量时做最小必要分组，绝不调整生产容量。
- 短批 RPS 用最早 start 到最晚 end（现有样本 `utc_ms` 为完成时间，start=`utc_ms-elapsed`，不把 `utc_ms` 当 start）；错误率按真实失败计数，失败仍保留报告再验证非零；原始 CSV 不改。
- 以 JMeter 原生界面/聚合/HTML（JTL 逐请求真实 elapsed/label/success 可见）与现有 Markdown 查看指标并保留 MySQL/SQL、Hikari 观测；不建设自定义四指标仪表盘/复杂转换器/录制平台，不专项做回放；本地替身，无云。
- 保留旧实测事实（`20261213t181547z`、`20261213t191126z`）；新增任务未跑不勾选。
