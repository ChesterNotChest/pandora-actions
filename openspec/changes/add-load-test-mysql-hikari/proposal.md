# Proposal

## Why

数据库执行耗时与连接等待可能同时影响接口延迟，需要按同一负载窗口区分。

## What Changes

提供 MySQL 与 HikariCP 只读采集步骤、分档结果表和定位记录。

## Capabilities

### New Capabilities

无。

### Modified Capabilities

无。仅规划测试工具和证据，采用 skip_specs。

## Impact

范围限于独立性能测试环境和 performance/ 下的测试资产。使用合成数据，报告仅保存脱敏统计。

## 统一 JMeter 入口与 200 人分档

- 四部分共同使用一个原生 JMeter 总计划，加载登录与任务、通知与日志、HTTP/JVM、MySQL/Hikari 已接入的测试和观测。mixed-calendar、mixed-journal 与 founder-observer 已接入统一 JMX 的通知与日志线程组，保持 N 个独立业务用户并另设 1 个独立观察者，在同一正式窗口执行；独立 office runner 现有能力保留。树节点按业务、观测内容及并发档命名，沿用 JMeter 原生线程组、Start、监听器和启用/禁用操作。
- `performance/load.cmd` / `performance/load.ps1` 打开总计划，环境启动在点击 JMeter Start 后进行。开始菜单中的 Apache JMeter 是普通中文 JMeter 快捷方式。
- JMeter 的 setUp Thread Group 调用外部环境脚本，启动同一套后端容器和 MySQL 容器，完成容器就绪检查与建库迁移；合成业务数据、会话及采集由各场景准备；tearDown Thread Group 调用清理脚本结束采集并停止这两个容器。停止测试和失败退出同样接入清理。
- GUI 与 CLI 复用同一总计划、业务动作、断言、档位与采样参数；`performance/load.sh` 的命令行运行沿用同一容器环境和生命周期。原有分项脚本保留其复核能力。
- 默认顺序执行 10/30/50/100/200 人档。持续场景每档预热 60 s、正式采样 600 s，200 人后降至 10 人观察恢复 180 s；集中登录每档保持 5 批。人员数适用于按用户量统计的场景，推送、SQL、锁和连接池沿用各自计量单位。
- 200 个独立业务账号对应 20 部门、40 团队、12000 个任务，保留权限、关联及通知历史。每线程使用独立用户会话；报告分别记录独立账号数与并行请求 worker 数。
- 复用既有 runtime compose、MySQL overlay、Performance Schema 和采集脚本；dev 池 10、prod 池 30 保持原值，按场景顺序切换同一后端容器的配置，并记录实例和窗口边界。
- 保留全部业务检查、通知重试与对账、索引重启、月视图及设施观测。JMeter 原生聚合报告、JTL 和 HTML 展示并发、响应时间、吞吐量及错误率，历史 JTL 从原生监听器载入；旧原始证据保留。
- 短批 RPS 使用最早请求开始到最晚请求结束，错误率取真实失败数；失败时保存证据及错误。新入口及容器生命周期按 tasks.md 的待办完成并核对。
