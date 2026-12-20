# Tasks

## 1. 登录与任务准备及实现

- [X] 1.1 建立 JMeter 公共参数、按线程分配的合成账号清单与角色可见性对照表，将会话和运行编号约定交付模块 B。已完成初始 5 部门/50 账号/3000 任务基线，为每人 60 条任务写入本人有效 task_user 关联并保留 24 条月视图匹配任务（至少 1 条 IN_PROGRESS）。记录角色分布、固定页大小和筛选值；200 人基线按 3.1 扩展。
- [X] 1.2 在 performance/auth-tasks.jmx 中落实检查。实现 login-batch 集中登录及独立会话探测，隔离令牌与业务计时。
- [X] 1.3 实现 task-default/task-filter/task-deep 三个标签，覆盖两种角色的默认页、组合筛选、深分页及结果集合断言。

## 2. 验证与交付

- [X] 2.1 以 1～5 人试跑核对 test-plan.md 的检查点、时间窗和采集缺口。
- [X] 2.2 与两组设施协调后执行 10、30、50 人负载，记录各档样本量、响应时间、吞吐量和错误率。
- [X] 2.3 按运行编号整理脱敏证据、异常及复测记录。交付模块 B 汇总。

## 原任务的复审补充

1.1 按修订设计恢复数据，核查采集通道、部署基线和路由。1.2、1.3 落实独立标签及断言。2.1 试跑核对冷首轮、预热、稳定和失效组。2.2、2.3 按修订窗口采样，保存原始记录并按同 run ID 交由模块 B 汇总。

- [X] 1.4 实现 task-calendar-full/stable/changed 和 task-index-miss，独立 auth-tasks runner 验证参数、预期分页及既有 `windows.csv` SQL 对照，交模块 B 调用月视图标签；统一 JMX 的索引 prime/replay/control 已通过 `env_control.py task-fetch` 复用 `performance_schema.table_io_waits_summary_by_table`（collector 只读权限）采集并写入同一 `windows.csv`，断言 replay `task_fetch>0`、control `task_fetch=0`。

## 3. 统一 JMeter、容器生命周期与 200 人扩档

- [X] 3.1 将 `performance/auth-tasks/fixture.py` 基线扩到 200 个独立用户（20 部门/40 团队/20 负责人 + 180 员工、每人 60 任务含 30 PERFMATCH 与 24 月视图、task_user 仅本人、12000 任务、通知历史 20/100/500 及未读 5/20/100），权限/历史通知完整；manifest 记录实际计数；`office/fixture.py` 同基线扩到 200 客户/创始人(201)/读针(202)。200 主要用于登录/浏览/混合办公等按用户量统计的场景，推送/队列/SQL/pool 按自身单位。统一计划与各档准备已使用该基线。
- [X] 3.2 `performance/auth-tasks/run.py` 改为档位表驱动：保留既有 10/30/50 证据与档位，支持 100/200；默认完整 10/30/50/100/200 档（warmup 预热保留；calibrate 保留为历史可选能力，不作本轮门槛）（60 s 预热 / 600 s 采样），200 采样后降 10 人恢复观察 180 s；去掉 10/30/50 写死。
- [X] 3.3 按实际计算 distinct 条件读取键（runtime 5 键×200=1000、auth prime 2 键×200=400）；不预设 1024 分窗设计，仅实际超容量时做最小必要分组并记录实际键数，绝不调整生产容量。统一计划五档已按该口径运行。
- [X] 3.4 修正 `performance/auth-tasks/report.py`、`performance/report.py`：短批 RPS 用最早 start 到最晚 end（现有 `utc_ms` 为完成时间，start=`utc_ms-elapsed`，不把 `utc_ms` 当 start）；错误率按真实失败计数（去除写死 0）；有失败仍保留报告再使验证返回非零；原始 CSV 不改。
- [X] 3.5 以 JMeter 原生界面/聚合/HTML 与 JTL 逐请求真实 elapsed/label/success 及现有 Markdown 查看指标；不建设自定义四指标仪表盘/复杂转换器/录制平台，不专项做回放（现有 JMX 可重跑、JTL 可打开报告）；原始 CSV/JTL 不可改。
- [X] 3.6 校验据 manifest 实际人数，保留登录/身份、业务授权、304、失效重算、索引缺失、月视图、推送对账、事务提交检查，不裁剪。统一计划 10/30/50/100/200 正式采样已完成并归档（`20261217t172453Z`、`20261218t044833Z` 及本轮 200 档补测）；既有 `20261215` 实测事实保留。
- [X] 3.7 将四部分完整测试装入同一原生 JMeter 总计划，节点按业务/观测内容及档位命名；复用全部业务动作、标签、断言与采样参数，提供原生启停、聚合报告及 JTL 载入。移除旧自制 GUI、历史扫描树及整轮黑盒入口。
- [X] 3.8 对齐加载与运行边界：load.cmd/load.ps1 打开总计划；JMeter setUp 调外部脚本启动同一套后端/MySQL 容器并等待容器就绪；各场景准备本档业务数据、会话和采集；tearDown 结束采集及停止两容器，接通停止/失败清理；GUI 与 CLI 复用生命周期；统一 CLI 运行后复用 `checks.py unified-run` 校验正式 JTL 档位/样本/准备失败/失败样本。
- [X] 3.9 核对总计划完整包含登录、身份、查询授权、稳定 304、失效重算、受控重启后的索引缺失和月视图；统一 JMX 的索引 prime/replay/control 现由 `env_control.py task-fetch` 采集同一 Performance Schema `task_fetch` 并写入 `windows.csv`，`flow.groovy` 断言 replay `task_fetch>0`、control `task_fetch=0`（同时保留 304、原 ETag、空正文）；核对默认全量档位、60/600 s 持续窗口、200 后 10 人恢复 180 s，以及 Start 前环境未启动、结束后容器已停止。

- 原生总计划执行类型/阶段备忘：每档准备数据使用前置单线程 `准备 · <线程组>` ThreadGroup + 共享 `performance/gui/prepare-tier.bsh`（原生 `BeanShellSampler` 实现 `Interruptible` 与 `interrupt()`，停止时终止 `prepare-tier` 子进程树；已核实 JMeter 5.6.3 OS Process Sampler/`SystemSampler` 未实现 `Interruptible`），准备成功仍 `SampleResult.setIgnore()`，准备失败/停止不执行后续业务。持续负载每档 10/30/50/100/200 人：预热 60 s、正式 600 s；登录固定 5 批；固定次数功能/预检/校准/对账/索引重启/失效重算/停止采样保持固定次数或单次；恢复观察 180 s（通知 200 档与 runtime/mysql 50、200 档）。阶段与执行类型由原生控制器、线程组和监听器 scope 区分：子树 `ResultCollector(SimpleDataWriter)` 分别写 `auth|office|runtime|mysql-<tier>-warmup.jtl`、`...-formal.jtl`、`...-recovery.jtl` 与固定路径 `...-login.jtl`/`...-fixed.jtl`/`...-checks.jtl`/`...-reconcile.jtl`/`...-journal-create.jtl`/`...-journal-probe.jtl`/`...-invalidation.jtl`/`...-stop.jtl` 等；动作 sampler 标签不变，flow 的 switch label 分派保持正确。根 `全阶段聚合` 写 `results.jtl` 仅供排查；正式阶段用原生 JMeter 打开对应 `*-formal.jtl` 或 `jmeter -g <phase>.jtl -o <dir>`，不把预热/固定路径/恢复与正式阶段混计；采集频率（1/2/10 s）保持不变。
