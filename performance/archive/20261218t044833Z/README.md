# 2026-12-18 补测归档（20261218t044833Z）

原始 `raw.zip` 保留在运行机器，已加入 Git 忽略规则；此目录的说明、清单与汇总继续随仓库维护。

- 运行入口：`outputs/load-test/selective/20261218t044833Z` 的 `selective.jmx`，源计划来自 `performance/gui/完整性能测试.jmx`，基线提交 `c8480b1d`。
- 本归档仅保存脱敏 raw（`raw.zip`），沿用主归档范围：JTL、请求 CSV、日志、JVM/主机/MySQL/Hikari 采集和推送 sink；运行配置、令牌状态及夹具 JSON 不归档。
- `samples-summary.csv`：按源阶段 JTL 和请求标签统计样本数、失败数、错误率、平均耗时与 P95。
- `merge.json`：记录与主运行 `20261217t172453Z` 的合并来源、替换关系、单个源文件样本数与 SHA-256、最终样本数口径。
- 合并结果：正式样本 286663（主运行正式 218069 + 补测 business 10/30/50/100 四档 formal 68594）、失败 1（MySQL/Hikari 30 人 task-deep transport）；完整阶段样本 348624。
- 补测运行中 business 200 档会话准备出现 HTTP 500，`business-200-warmup.jtl` 与 `business-200-formal.jtl` 均为 0 样本；该缺口记录在 `merge.json` 的 `businessMixed` 中，并已由 `performance/archive/20261219t165226Z/` 的 200 档补测关闭。
- 独立复核：

```bash
python performance/archive/recompute_merge.py --merge performance/archive/20261218t044833Z/merge.json
```
