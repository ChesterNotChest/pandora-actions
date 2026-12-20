# 2026-12-19 200 档业务链混合补测与索引 SQL 验证归档（20261219t165226Z）

原始 `raw.zip` 保留在运行机器，已加入 Git 忽略规则；此目录的说明、清单与汇总继续随仓库维护。

- 运行入口：`outputs/load-test/selective/20261219t165226Z` 的 `selective.jmx`，仅保留统一环境 setUp/cleanup、索引重启组、200 档业务链混合准备/采样组；没有重复其它已成功档位，业务链 200 档保持默认 60 s 预热 + 600 s 正式采样。
- 脱敏 raw（`raw.zip`）：沿用既有归档范围，只含 JTL、请求 CSV、日志、JVM/主机/MySQL/Hikari 采集、推送 sink 与 `index/1/windows.csv`；运行配置、令牌状态及夹具 JSON 不归档。
- 200 档会话准备修复：原 20261218 补测中 200 线程以 `ramp_up=0` 同时发起 2600 次初始登录，共享后端 dev 池上限 10 与 Tomcat 排队导致 `mixed-session-setup-failed:http-500`。`performance/business-flows/flow.groovy` 仅在准备阶段对混合会话登录使用共享并发门限 32；本次 200/200 线程完成就绪并进入共享窗口，窗口内业务需求、负载与 60/600 秒时长未改。
- 本次实测事实：200 档业务链混合预热整链 565 样本 / 失败 60、步骤 2407 / 失败 60（HTTP 500）；正式整链 4533 / 失败 193、步骤 19372 / 失败 193（HTTP 500 与 timeout，源于 200 并发混合链在共享 dev 池 10 下的连接/读超时）；失败按原始 JTL 保留，未重试、未降级、未改指标。
- 索引 SQL 对照：`index/1/windows.csv` 记录 `index-prime` 1200、`index-replay` 1200（>0）、`index-control` 0，统一 JMX `flow.groovy` 已用 `env_control.py task-fetch` 读取 Performance Schema `table_io_waits_summary_by_table` 并断言 replay>0/control=0。
- `merge.json`：记录与 `20261217t172453Z`、`20261218t044833Z` 的最终合并来源、替换文件、SHA-256、计数和整体指标；最终正式样本 310568（失败 387），完整阶段样本 375501（失败 507）。
- 独立复核：

```bash
python performance/archive/recompute_merge.py --merge performance/archive/20261219t165226Z/merge.json
```
