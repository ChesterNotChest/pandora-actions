# 模块 A 登录与任务列表负载

在仓库根目录运行。需要可连接的 MySQL（默认 127.0.0.1:3306，测试库由运行器按档创建/删除）、
JDK 17、Maven、Python 3.10+（PyMySQL、bcrypt）与 JMeter 5.6.3。JMeter 的 Groovy 引擎需要
JDK 17 运行，脚本只在隔离测试库与合成数据上执行，不连接 ECS、不读取 `.env`。

```bash
# 环境变量（示例）
export DB_HOST=127.0.0.1 DB_PORT=3306 DB_ADMIN_USER=root DB_ADMIN_PASSWORD=
export DB_USER=fixture DB_PASSWORD=... JMETER_BIN=/path/to/apache-jmeter-5.6.3/bin/jmeter
export JAVA_HOME=/path/to/jdk-17

bash performance/auth-tasks.sh build          # 可选：构建 pandora_server/target/server-1.0.0.jar
bash performance/auth-tasks.sh calibrate      # 2 人试跑：预热 60s + 采样 60s
bash performance/auth-tasks.sh measure        # 10/30/50 人：预热 60s + 采样 600s
bash performance/auth-tasks.sh publish <calibrate-run> <measure-run>
```

运行器每档创建空数据库，依次执行 Flyway V1～V48 基线、组织迁移预检和启动迁移；应用以
`dev,loadtest` profile 启动以加载本机设施采样端点（不影响业务行为），随后由 `fixture.py`
种入 5 部门/10 团队/50 合成账号/3000 任务/每人 24 条当月任务及通知日志基线，并输出
`manifest.json` 中的逐页预期有序 ID。每个 JMeter 阶段前后采集 MySQL `performance_schema`
digest 与全局状态，运行中每 5 秒采集应用 JVM/GC/Tomcat/Hikari MBean 快照，写入
`mysql-digests.csv` 与 `facility-samples.jsonl`。所有档位结束后自动停止应用实例。

## 机械检查

`performance/auth-tasks.jmx` 包含按 test-plan 命名的检查标签；真实执行记录写入
`performance/.runtime/auth-tasks/<run>/<vu>/`。提交证据后可用下列命令逐项复核，
同时验证 JMeter 与 Groovy 流程记录的样本数和状态一致：

```bash
bash performance/auth-tasks.sh login-batch
bash performance/auth-tasks.sh auth-me-probe
bash performance/auth-tasks.sh task-default
bash performance/auth-tasks.sh task-filter
bash performance/auth-tasks.sh task-deep
bash performance/auth-tasks.sh task-full
bash performance/auth-tasks.sh task-stable-early
bash performance/auth-tasks.sh task-invalidated-recompute
bash performance/auth-tasks.sh task-index-miss
bash performance/auth-tasks.sh task-calendar-full
bash performance/auth-tasks.sh task-calendar-stable
bash performance/auth-tasks.sh task-calendar-changed
python -m unittest discover -s performance/auth-tasks
```

## 采集口径

- 每 VM 线程绑定一个合成账号 `perf<uid>`；每档清空会话与进程表示索引条目；账号角色为每
  10 人中 1 名部门负责人、9 名员工。
- `task-default` / `task-filter` / `task-deep` 在预热后按 `TASK_PACE_MS`（默认 1000 ms）
  独立计量；`task-deep` 员工 page=2、负责人 page=29，均断言 total、按序 ID 与 last。
- `task-full` 建立普通 GET 的 ETag；`task-stable-early` 同键条件 GET 断言 304、同 ETag、
  空正文，runner 在窗口前后读取 `performance_schema.table_io_waits_summary_by_table` 的
  task 表 `count_fetch` 增量，稳定窗必须为 0。
- `task-calendar-*` 使用业务月首日 00:00 至末日 23:59:59.999 的 UTC 范围、重复 status 与
  `associatedOnly=true`、page=0&size=100；`changed` 通过 PUT 修改本人第一条当月任务标题，
  断言 PUT 转为 `PENDING_REVIEW` 且月视图随后 200、total=23、不再含该 ID、新 ETag。
- `task-index-miss` 单账号单线程：先建立 ETag，受控重启应用清空进程内表示索引，带原 ETag
  重放断言 304 且 task 表读取增量 > 0；紧随的对照重放断言提前 304 且增量为 0。
- 登录每档 5 批，每批每人一次；`auth-me-probe` 独立采样并核对 userId/username，不计入
  登录耗时。输出 `samples.csv`、`windows.csv`、JMeter JTL 与 `baseline.json`/`manifest.json`；
  不保存口令、令牌或真实业务正文。缺失通道或预检失败返回非零，不填零代替。
