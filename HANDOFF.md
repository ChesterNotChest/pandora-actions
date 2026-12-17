# `add-load-test-business-flows` 交接文档

> 2026-12-17 晚更新：GPT 接手后已完成六条链的 1 线程单次业务路径核对（`performance/evidence/business-flows/path-check/`），并已在本机 Android 模拟器实际录制并更新 `performance/business-flows/calendar-capture.json`。用户明确当前阶段为复杂操作测试，操作完成即可停止，不再以 600 秒采样或 10/30/50 档为当前缺口；下文中的“尚未完成”段落为交接时的历史状态。

## 1. 基本信息

- 工作区：`D:/Mine/code/thirdP/demo-pr-business-flows`（稀疏检出 worktree，已加入 `performance/business-flows` 与 `performance/evidence/business-flows`）。
- 当前本地分支：`feat/implement-load-test-business-flows`。
- 规划合入基线提交：`c85bc368c8d8b458c4fcab3b8120aa57c3036b6f`（PR #151 已从 `dev` 调整目标为远程 `test/backend-performance-200` 后合入，差异仅包含 `openspec/changes/add-load-test-business-flows/` 下 4 个规划文件）。
- 实现提交：`d2cce31e`（本地提交，**尚未推送**，等待用户推送指令）。
- 目标变更：`openspec/changes/add-load-test-business-flows/`，请继续以最新版 `design.md`、`test-plan.md`、`review.md`、`tasks.md` 为准。
- 本仓库要求：任何工作开展前先执行 `git fetch --all --prune`；保护已有未提交修改；中文输出；提交信息按仓库格式 `- NEW|AMEND|FIX 中文短句`，不要添加 `Co-Authored-By` / 生成标记；未经用户明确指令不要推送。

## 2. 已完成的实现

### 共享 GUI 接线

- `performance/gui/env_control.py`
  - `seed_fixture(state, tier, journal_threads=0, journal_warmup_seconds=60, journal_sample_seconds=600)`：默认不追加日志账号；显式传入时在原有 auth-tasks + office 夹具之后追加日志账号池。
  - `prepare_database_and_app` 与 `prepare-tier` 支持日志池参数：`--journal-threads`、`--journal-warmup-seconds`、`--journal-sample-seconds`。
  - 沿用原有端口/profile 常量：`APP_PORT=18080`、`DB_PORT=33306`、`MANAGEMENT_PORT=9280`、`DB_NAME=runtime_test`、`PROJECT=pandora-performance-unified`；`public_props` 补充 `dbHost`、`dbPort`、`dbName`、`dbUser`、`profile`、`baselineFile`；profile 为 `dev,loadtest`（mysql 域为 `prod`）。
  - `domain_dir` 增加 `business` / `business-flows` -> `business-flows`。

### 业务链实现

- `performance/business-flows.jmx`：六个独立线程组和对应 JSR223 sampler，名称精确为：
  `task-query`、`task-write`、`task-calendar-browse`、`journal-write`、`customer-query`、`task-review-and-acceptance`。
  各自线程数通过 `-Jtask_query_threads`、`-Jtask_write_threads`、`-Jtask_calendar_threads`、`-Jjournal_threads`、`-Jcustomer_query_threads`、`-Jtask_review_threads` 设置，未选场景默认 0；脚本通过 `flow.groovy` 属性加载。
- `performance/business-flows/flow.groovy`
  - 预登录会话在窗口开始前完成，不计入业务流程计时；多线程用 `expected_threads` 属性做会话就绪屏障。
  - `task-query`：固定 `PERFMATCH` + `mineOnly=true` 列表，校验 20 条及顺序，提取选中 ID 后读取详情。
  - `task-write`：普通员工带有效部门与至少一名关联人创建（`PENDING_REVIEW`），负责人更新并回读。
  - `task-calendar-browse`：从 `calendarCapture` 清单读取非 `local_only` 步骤回放，仅发实际录制请求；录制文件已完成实际录制（`recorded=true`），未录制时会明确报错，不伪造请求。
  - `journal-write`：按 60 秒桶启动，预热池与采样池独立，每线程预登录本线程全部键账号；创建、同键更新（`PUT /api/journals/daily`）、按 ID 回读；遇键池耗尽、跨业务日等中止。
  - `customer-query`：使用原业务池有客户查看授权的账号查询并读取详情。
  - `task-review-and-acceptance`：同一线程维护负责人和部门负责人独立会话，完成待审核→进行中→待验收→已完成→终态回读，失败步骤写入样本。
  - 每个线程输出 `captureDir/samples-<scenario>-<thread>.csv`：同时包含 `sample_type=chain` 与 `step` 样本；整链与步骤分开计量。
- `performance/business-flows/fixture.py`
  - 计算规则：`线程数 × ceil(窗口秒数 / 60)`，默认 10/30/50 档分别 110/330/550。
  - 独立部门 `perfjournal-dept-YYYYMMDD`、用户名 `perfjournal-YYYYMMDD-nnnn`，数据库自增主键，不依赖固定偏移；插入后按业务键回查主键与部门外键。
  - 保留原 200 业务账号、创始人 201、探针 202、客户/任务/日历派生 ID 和 manifest `accounts` 数组；manifest 追加 `journal_pool`（分窗口/线程/迭代键清单、实际用户 ID、业务日期、容量、分档元数据），baseline 保留原基线及 `original` 快照、追加计数、无重叠、当天日志为空检查。
- `performance/business-flows/validate.py`
  - 运行前校验会话 URL、MySQL 主机/端口/库/用户、profile、manifest/baseline 原业务基线与派生 ID、业务日期、日志池窗口与容量、键唯一/互斥、当天已有日志；包含 JMeter properties 文件读取和 `verify_runner_rejections` 负向检查。
- `performance/business-flows/checks.py`
  - `check_shared_fixture`：共享会话/JMeter 参数一致性、10/30/50 容量与默认 110/330/550、原业务基线保持、负向拒绝路径；支持传 `threads` 检查单档（默认检查 10/30/50 三档均满足，因此默认需要 550 账号池）。
  - `check_calendar_capture`：要求 `recorded=true`、`redacted=true`、来源为本机 Android 模拟器、默认月视图、实际进入周/日视图、详情请求、`local_only` 无请求且无敏感凭据；可选校验 JMX/flow 文本。
  - `check_journal_keys`：校验键池隔离、创建/更新/回读同一记录与正文、无键复用/耗尽、每线程创建间隔 >= 60000ms、可选数据库实际行核对。
  - `check_run_report`：校验六条链均有 1～2 线程校准和 10/30/50 三档独立结果、实际采样窗口、整链/步骤 P95、吞吐、错误率、聚合标志与样本重算。
- `performance/business-flows/run.py`
  - 从统一 GUI 运行目录读取 `env.json`、`state.json`，绑定 manifest/baseline 和数据库连接；启动前做会话、参数、日期、容量和数据库预检；拒绝非空日志业务日。
  - 启动 JMeter、合并样本、计算整链/步骤指标，写脱敏 `run.json`、`metrics.json`、`checks.json`、`samples.csv`、`results.jtl`、`jmeter.log`；日志链会查询数据库实际新日志写 `journal-db.json` 并执行 `check_journal_keys`。
  - `aggregate` 子命令扫描 `<evidence>/<scenario>/<label>/run.json` 生成 `summary.json`；`check_run_report` 可校验。
  - 支持 `--calendar-capture` 覆盖录制路径，但仍必须通过录制脱敏检查。
- 文档与录制清单：
  - `performance/business-flows/README.md`
  - `performance/business-flows/calendar-recording-checklist.md`
  - `performance/business-flows/calendar-capture.json`（已完成 Android 模拟器实际录制）

## 3. 已验证内容

- 单元测试：
  - `python performance/business-flows/test_business_flows.py` -> 8 项通过。
  - `python performance/gui/test_env_control.py` -> 12 项通过。
  - Groovy 3 解析 `flow.groovy` 通过。
- 真实本地 MySQL 9.3 迁移库（使用既有 jar `D:/Mine/code/thirdP/demo/pandora_server/target/server-1.0.0.jar`）上实际执行 `seed_fixture(journal_threads=50, warmup=60, sample=600)`：
  - 追加 550 个日志账号、部门 ID 21、预热键 50、采样键 500。
  - `check_shared_fixture` 通过，10/30/50 档容量 110/330/550，原业务基线/派生 ID 保持，7 项负向拒绝均触发。
- 本机原生 Java 17 + JMeter 5.6.3 + 本地 MySQL/后端（同端口 18080/33306、同 profile `dev,loadtest`）完成缩短窗口 1 线程冒烟：
  - 五条可运行链实际通过：`task-query`、`task-write`、`customer-query`、`task-review-and-acceptance`、`journal-write`。
  - 冒烟指标与证据见 `performance/evidence/business-flows/smoke-20261217/`（含 README 明说不是正式档位）。
  - `journal-write` 实际数据库创建 2 条新日志且 `check_journal_keys` 通过。
  - `task-calendar-browse` 代码路径曾用 `.cache/calendar-capture-smoke.json` 临时测试清单冒烟通过，但该临时文件不是实际录制，**不得作为正式证据**，也不得据此把 `calendar-capture.json` 改成已录制。
- 验证结束后已停止本地后端和本地 MySQL 进程；`.cache` 为本机忽略目录，保留 JMeter、Java 17 路径、MySQL 数据目录和冒烟临时文件。

## 4. 尚未完成的缺口

1. **正式长窗口档位全部未跑**：六条链的 60 秒预热/600 秒正式采样 1～2 用户校准，以及独立 10/30/50 并发三档均未执行。当前只有缩短窗口 1 线程冒烟，不能替代正式结果。
2. **共享 GUI Docker 容器生命周期未实际运行**：本机无 Docker/Docker Compose 可执行环境，`env_control.py prepare-tier` 的容器部分未在本机验证；原生冒烟手工构造了同格式 `env.json`/`state.json`。
3. **日历真实录制缺失**：本机 Android SDK 无 emulator/system-images/AVD，`adb` 无设备，虚拟化未启用；`calendar-capture.json` 仍为 `blocked`，正式日历回放未执行。
4. **混合负载与 EMAS 专项**：按规划留待后续，不在本次范围内。
5. **OpenSpec `tasks.md` 尚未勾选完成**，不应在正式证据齐全前虚报完成。

## 5. 本机可复用资产与路径

- JMeter 5.6.3：`D:/Mine/code/thirdP/demo-pr-business-flows/.cache/tools/apache-jmeter-5.6.3/bin/jmeter.bat`（`.cache` 被 git 忽略；JMeter 5.6.3 的 Groovy 3 需 Java 17；可 `export PATH="/c/Users/28637/.jdks/ms-17.0.19/bin:$PATH"` 或将 `JAVA_HOME` 指向 `C:/Users/28637/.jdks/ms-17.0.19`，运行器会优先将其 `bin` 加入子进程 PATH）。
- 本地 MySQL 二进制：`D:/Program Files (x86)/mysql-9.3.0-winx64/bin/mysqld.exe`；上次原生验证数据目录 `.cache/local-mysql/data`、端口 `33306`（已停止，可复用或重新初始化）。
- 既有后端 jar：`D:/Mine/code/thirdP/demo/pandora_server/target/server-1.0.0.jar`（注意工作区代码版本可能不同，正式运行最好从当前 worktree 构建或确认 jar 对应基线）。
- 本地原生启动曾使用 `log_bin_trust_function_creators=1` 以允许 `fixture` 用户执行 V62 等迁移函数；空库需先执行 `OrganizationMigrationCli baseline` 和 `legacy-affiliation-preflight.py --decisions`，再启动应用完成剩余 Flyway 迁移。
- 冒烟证据：`performance/evidence/business-flows/smoke-20261217/`。
- 临时合成日历清单：`.cache/calendar-capture-smoke.json`（只用于验证代码，正式录制时必须替换/删除，不能提交为录制结果）。
- 交接文档本身（`HANDOFF.md`、`HANDOFF_PROMPT.md`）由本次交接生成，当前工作树中为未跟踪文件，后续应保留或按需要提交。

## 6. 建议的后续执行顺序

1. 同步并检查 worktree：`git fetch --all --prune`，确认实现提交和未跟踪交接文档都在；不要覆盖用户改动。
2. 恢复/确认环境：Docker Desktop + Docker Compose 可用；或明确使用与统一 GUI 同端口/profile 的原生等价环境。准备 Java 17/JMeter 5.6.3；确认共享 GUI 基线会话可 `prepare-tier`。
3. 日历录制：
   - 安装/启用 Android emulator、system-image、AVD（或由用户提供已可用模拟器）；准备测试构建。
   - 按 `performance/business-flows/calendar-recording-checklist.md` 在模拟器实际走默认月视图、进入周视图、进入日视图、打开任务详情；只记录实际发出的业务请求，本地切换标记 `local_only=true` 且 `request=null`。
   - 脱敏后更新 `performance/business-flows/calendar-capture.json`（`recorded=true`、`redacted=true`、来源注明本机 Android 模拟器），运行 `check_calendar_capture`。
4. 正式运行准备：
   - 用统一入口准备每档会话；日志池推荐 `--journal-threads 50 --journal-warmup-seconds 60 --journal-sample-seconds 600` 生成 550 账号池（可覆盖 10/30/50 三档），或按单档容量播种并在 `check_shared_fixture` 传 `threads` 检查。
   - 日志链每次正式运行前必须是业务日无日志的新数据库/新会话；当前实现会在预检拒绝当天已有日志，不能在同库重跑；其他链建议也按统一入口每档重置，保证基线干净。
   - 每场景、每档独立串行运行，不要把多场景并发到同一后端却称为独立负载结果。
5. 正式运行示例（每条链校准 1～2 用户，再 10/30/50）：
   ```bash
   # 统一 GUI 会话准备（Docker 环境恢复后）
   python performance/gui/env_control.py prepare-tier --run <gui-run-dir> \
     --domain business --tier 10 \
     --journal-threads 50 --journal-warmup-seconds 60 --journal-sample-seconds 600

   # 单场景运行；日志链每次运行前重置夹具/数据库
   python performance/business-flows/run.py run --run <gui-run-dir> \
     --scenario task-query --threads 1 --label calibration
   python performance/business-flows/run.py run --run <gui-run-dir> \
     --scenario task-query --threads 10 --label 10

   # 汇总与检查
   python performance/business-flows/run.py aggregate \
     --evidence performance/evidence/business-flows \
     --out performance/evidence/business-flows/summary.json
   python performance/business-flows/checks.py run-report \
     --report performance/evidence/business-flows/summary.json
   ```
6. 正式证据应包含每个场景的校准记录与 10/30/50 三档，脱敏样本/配置/指标齐全；报告数值从 `summary.json` 与 `samples.csv` 汇总，不得把冒烟证据混入正式 summary。
7. 若修改规划语义（例如调整窗口、容量、接口或日历回放契约），按 Anvil 流程重新评审并更新 `review.md`；仅执行实现和补证据时不要擅自修改已批准计划。完成并获用户确认后再提交、归档、推送。

## 7. 常见坑

- JMeter 5.6.3 在 Java 24 下 Groovy 3 会报 `Unsupported class file major version 68`；使用 Java 17，或通过 `JAVA_HOME` 让运行器 prepend `bin` 到子进程 PATH。
- `check_shared_fixture` 默认检查 10/30/50 三档全部满足；只播种单档时需传 `threads=<档位>`，正式 50 档池默认应满足 110/330/550。
- 日志链 `run.py` 预检会检查数据库当天无日志、账号主键/部门与 manifest 一致；正式运行前要重新准备空库，否则会被拒绝。此前本地数据库中的冒烟日志是否仍存在取决于数据库重置；当前本地 MySQL 已停止。
- 不要修改 `calendar-capture.json` 为 `recorded=true` 除非真的完成模拟器录制与脱敏；`check_calendar_capture` 和 `flow.groovy` 都会拒绝未录制清单。
- `run.py` 的默认证据根目录是 `performance/evidence/business-flows`，`aggregate` 只扫描 `<evidence>/<scenario>/<label>/run.json`；不要把冒烟证据放到这些正式路径。
- 工作区为稀疏检出，若新增需要提交的目录，先 `git sparse-checkout add <dir>` 再 `git add`。
- 本地临时密码、令牌和原生日志不要写入仓库或证据；`.cache` 已忽略。
