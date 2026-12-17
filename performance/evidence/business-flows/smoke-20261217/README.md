# 业务链本机冒烟证据（2026-12-17）

本目录仅包含**窗口缩短的 1 线程冒烟运行**脱敏证据，用于验证六条业务链脚本、共享会话校验、日志池与结果汇总链路，**不是** `openspec/changes/add-load-test-business-flows` 要求的 60 秒预热 / 600 秒正式采样 10／30／50 档证据，不能替代正式档位报告。

- 运行环境：本机原生 Java 17 + JMeter 5.6.3 + MySQL 9.3（`127.0.0.1:33306/runtime_test`）+ 后端 `dev,loadtest`（`127.0.0.1:18080`），业务夹具由 `performance/gui/env_control.py::seed_fixture` 在真实迁移库上播种。
- 共享 GUI 运行环境缺口：本机无 Docker/Docker Compose 运行时，无法按统一 GUI 容器生命周期执行；以下会话文件手工按同一端口、profile、manifest/baseline 格式构造。
- 日历链：Android 模拟器运行时缺失，`calendar-capture.json` 明确为 `blocked`；使用临时测试录制清单仅在本地验证过回放代码，未作为正式证据保留。

| 链 | 实际窗口（预热/采样） | 整链样本 | 整链 P95(ms) | 整链吞吐(样本/秒) | 整链错误率 | 步骤数 |
| --- | --- | --- | --- | --- | --- | --- |
| `task-query` | 3s/5s | 24 | 112 | 4.8 | 0.0 | 2 |
| `task-write` | 3s/5s | 12 | 250 | 2.4 | 0.0 | 3 |
| `customer-query` | 3s/5s | 25 | 39 | 5.0 | 0.0 | 2 |
| `task-review-and-acceptance` | 3s/5s | 13 | 420 | 2.6 | 0.0 | 7 |
| `journal-write` | 1s/1s | 1 | 89 | 1.0 | 0.0 | 3 |

- `journal-write` 冒烟的创建、同键更新、回读均成功，数据库实际新日志 2 条（预热键与采样键各 1 条），`check_journal_keys` 通过。
- 共享夹具检查 `check_shared_fixture` 已在真实数据库播种后的 manifest/baseline 上通过：日志账号 550 个，10/30/50 档容量 110/330/550，原 200 业务账号、创始人 201、探针 202 与客户/任务派生 ID 保持不变，负向拒绝路径全部触发。
- 未执行的正式内容：`task-calendar-browse` 的实际模拟器录制与回放；全部六条链的 60 秒/600 秒 1～2 用户校准；全部六条链独立的 10／30／50 并发三档正式采样；混合负载与 EMAS 专项留待后续。
