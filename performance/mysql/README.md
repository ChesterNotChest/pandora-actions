# MySQL 与 HikariCP 采集（设施 A）

入口是仓库根目录的 `performance/database.sh`。本目录放采集、校验与渲染脚本；
`performance/database.md` 由已发布证据渲染，不是手写报告。

## 运行编号与可追溯性

| 角色 | 运行编号 | 原采集工具 commit | 被测服务 jar SHA256 | 服务源码 tree |
|---|---|---|---|---|
| 2 人校准 | `20261213t181547z` | `5df3a14a8d3634e975f9bd5b63bec3dd88cf7fca` | `d39e2d57eb88d2d6d62aa2e4bebf317c7a8cab84b312aa3cb6881808f28b2d04` | `28dfdfc6c8867ad1de9cb4a362a223b59559aec8` |
| 10/30/50 正式 | `20261213t191126z` | `606d2596bb4b9454992e2514a4c8ac25cebaeb97` | `d39e2d57eb88d2d6d62aa2e4bebf317c7a8cab84b312aa3cb6881808f28b2d04` | `28dfdfc6c8867ad1de9cb4a362a223b59559aec8` |

最终整理把采集/分析提交合并为 4 个能力提交，原采集 commit 在 PR 历史中不再直接可见；
上表的服务 jar SHA256 与服务源码 tree 在两轮完全一致，可据此追溯被测服务包。各 run 的
`version.txt` 保留原采集工具 commit，`service.txt` 记录 jar/tree，未改写任何证据 CSV。

`publish`/`render` 校验 `service.txt` 的 jar SHA256 与源码 tree，不要求采集工具 commit
相同，因此“校准修了工具、正式换了 commit”不会被误判成“服务包不同”。

## 一次性事实

- MySQL `8.4.10`，`performance_schema=ON`；正式语句/事务 history_long 容量
  `200000`/`50000`（30 档 cold 真实业务峰 10846 条/s，按 5 s×2 需 108460，故取 200000）。
- 五个 consumer 在最终 mysqld 启动参数中打开（init 脚本阶段会被 entrypoint 重启丢弃）。
- 死锁来源是 `information_schema.INNODB_METRICS.lock_deadlocks`；MySQL 8.4 没有
  `SHOW GLOBAL STATUS` 的 `Innodb_deadlocks`。
- `iostat -dx -t 5` 的真实输出是“时间戳行 + Device 表头 + 设备行”，解析器按此读取。
- probe 镜像在本机以 `ubuntu:22.04 + OpenJDK 17.0.21.1 + sysstat 12.5.2` 构建；
  `Probe.Dockerfile` 的 base 已参数化，默认仍是官方 maven 镜像，未伪造官方 tag。
- 连接池计数以 `0.0`/`30.0` 输出，校验与渲染统一走 `int(float(...))`。
- 缺失通道一律 `N/A` 并附原因，不以 0 代替。
- 每档预热 60 s、mixed 600 s；仅 50 档额外跑 recovery 180 s。

## 构建

默认 `build` 需要本机有 Maven 3.9.x 和 Java 17（`mvn` 在 PATH），并会构建
`pandora_server/target/server-1.0.0.jar`、`pandora-runtime-probe`、`pandora-runtime-load`。

本机 Docker Hub 不可达时，实际使用的 override 命令如下（真实 Ubuntu 基础镜像，
不是伪造 maven tag）：

```bash
PROBE_BASE_IMAGE=ubuntu:22.04 \
PROBE_APT_PACKAGES="openjdk-17-jre-headless curl sysstat iproute2" \
PROBE_APT_MIRROR=0 \
bash performance/database.sh build
```

## 命令

```bash
bash performance/database.sh build
bash performance/database.sh calibrate
bash performance/database.sh measure
python performance/mysql/report.py mysql-preflight <run>
python performance/mysql/report.py mysql <run>
python performance/mysql/report.py pool <run>
python performance/mysql/report.py publish <calibration-run> <measurement-run>
python performance/mysql/report.py render
```
