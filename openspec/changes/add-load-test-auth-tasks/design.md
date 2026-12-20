# Design

## Context

模块 A 使用统一运行编号、版本、数据基线、并发档和采样起止时间关联四组记录。

## Goals / Non-Goals

提供公共参数、合成账号模板、登录和任务查询 JMeter 脚本，交付给模块 B。 范围限定为核心接口负载和同步观测，排除扩展专项及生产调优。

## Decisions

- 主要交付 performance/auth-tasks.jmx。每线程独占账号。登录批次同步起跑，每人一次 POST /api/auth/login，记录实际窗口。任务组预先登录，令牌按线程隔离。预置员工、部门负责人、跨部门不可见任务和可见对照集。
- 模块 A 提供账号和会话约定，两组设施同步采集模块 A、B 的流量。可用 1～5 人校验；默认按 10、30、50、100、200 人顺序分档。持续场景预热 1 分钟、采样 10 分钟，集中登录及单次写入记录实际批次窗口。
- 每档记录并发人数、样本数、平均耗时、P95、请求数每秒和错误率。HTTP 或业务断言失败按请求去重，合法 304 计成功。登录、任务组合查询、通知、日志 P95 暂参考 2 s、1 s、300 ms、1 s，非预期错误率参考低于 0.1%。

## Risks / Trade-offs

缺失指标标明来源与影响，禁止以零代替。各档恢复数据基线，分离预热及夹具请求。记录批次样本量，避免把单次写入的峰值外推为持续吞吐。

## 复审修订口径

本节优先于前述采样与采集约定。

| 标签（员工与负责人各自独立） | GET /api/tasks 参数 | 员工 total/last | 负责人 total/last |
|---|---|---|---|
| task-default | page=0&size=20 | 60/false | 600/false |
| task-filter | keyword=PERFMATCH&mineOnly=true&page=0&size=20 | 30/false | 30/false |
| task-deep | 员工 page=2，负责人 page=29，size=20 | 60/true | 600/true |

独立数据集含 20 部门、每部门 2 团队、200 账号（20 部门负责人和 180 员工），每人 60 个未归档自有任务、其中 30 个含 PERFMATCH，并为每人写入其 60 条任务的有效 task_user 关联（不额外关联他人任务）；共 12000 个任务，无跨部门关联。员工可见 60／不可见 11940，负责人可见本部门 600／不可见 11400。用固定业务排序及 ID 作为同值对照，并由种子清单按实际 API 排序生成逐页预期 ID；试跑冻结并校验清单，逐标签断言 total、按序 ID、last。各档由模块 A 恢复同一测试库快照和会话，复核组织及角色数据。

按 UTC/NTP 对齐 run ID、标签、角色、查询页、实际 VU、冷暖缓存与实例、预热/采样/降载和批次时间。首读及主动刷新普通 GET，轮询复用同查询 ETag。分别统计普通 200、条件请求 304 与带新正文的 200；通知条件组保持现有 200/304 分类，带新正文的 200 记为 recomputed，304 记为 stable 标签但仅表示条件 304，实际路径未分类，不声称提前命中或完整重算，也不凭状态码或耗时伪造路径证据。稳定组冻结相关写入，变化以业务路径提交并记录时间。每档恢复快照、清会话并预热单实例 1024 项 LRU，记录实际路由与键集。报告保存脱敏 JTL/CSV、JMX/参数、版本、角色与数据基线及机器/部署/池配置。以有效窗口剔除预热和探测，记录时长、样本量、均值、P95（原始样本排序 ceil(0.95×n)）、吞吐和 HTTP/业务错误率（失败请求去重除以有效请求），缺失标 N/A。

集中登录批次断言 HTTP 200、success=true 且 data.token 非空；GET /api/auth/me 使用 auth-me-probe 独立标签，以该 token 断言 200、data.user.userId 和 username 匹配线程账号；登录计时排除探测耗时。集中登录每档重复 5 批，每批每人一次。

复审补充细则。负责人深页 page=29，last=true，员工保持 page=2；同一键提前 304 要求原 ETag、空正文及列表 SQL 次数为 0（独占窗口，扣除准备请求）；修改可见任务后应返回 200、新正文与 ETag。

## 月视图及冷索引检查

月视图使用 GET /api/tasks，重复传 status=IN_PROGRESS、TO_BE_CLOSED、CLOSED，associatedOnly=true，page=0，size=100，rangeStart/rangeEnd 由客户端业务日期工具按实际显示区间转 UTC ISO（含首日开始与末日结束）。员工和负责人均读取本人关联视图。每人 60 条任务均写入本人有效 task_user 关联行（本人同时为负责人），其中恰好 24 条符合状态、区间及本人关联，且至少 1 条为可由本人编辑、不含 PERFMATCH 的 IN_PROGRESS，其他任务排除；清单固定预期 24 个有序 ID，total=24、last=true；准备时核对本人关联和跨部门对照。普通首读 200 建立缓存，15 秒轮询稳定返回同 ETag 的空正文 304；用业务路径 PUT /api/tasks/{id} 更新该条 IN_PROGRESS 匹配任务标题后，非自审编辑会将其转为 PENDING_REVIEW，月视图集合减少 1，轮询返回 200、正文不再含该 ID、total=23、last=true、新 ETag。该变更在 task-default/filter/deep 采样之后执行；同一档重跑前恢复快照。模块 A 将参数及三个标签交模块 B。

独立 auth-tasks runner 的 `windows.csv` 对照（统一 JMX 仅断言 HTTP 304、原 ETag、空正文，不做 SQL 窗口断言）：固定单实例路由，先以同一账号、同一会话令牌、同一查询和页码 GET 建立 ETag，冻结相关写入，受控重启仅清除进程表示索引，等待健康后在其他流量进入前带原 ETag 重放。断言 304、原 ETag、空正文，窗口内完整列表 SQL > 0；紧接同键重放对照提前 304 的完整列表 SQL = 0。

错误类型分列 HTTP 状态、业务码、超时和断言。

## 统一 JMeter 与 200 人分档

基线和分档按下述统一参数执行，原始证据继续保留。

### 数据基线到 200 个独立用户

- `performance/auth-tasks/fixture.py`：账号/组织/task_user/通知基线由 50 扩到 200 个独立用户（`perf1`..`perf200`），每个用户/线程独占一个账号，任何并发档不得让多线程共用同一账号。200 用户要求主要适用于登录、浏览与混合办公等按用户量统计的场景；推送队列/触发量、SQL/连接池等按自身单位统计，不机械乘 200。
- 组织与权限沿用既有构造比例：每部门 10 账号（1 名负责人 + 9 名员工），共 20 部门、40 团队、20 负责人 / 180 员工；每人 60 个自有未归档任务（30 条含 PERFMATCH、24 条月视图匹配），`task_user` 仅本人有效关联、无跨部门关联，共 12000 任务。通知历史 20/100/500、未读 5/20/100 按账号桶分配；负责人默认可见 600、员工 60，负责人深页 page=29、员工 page=2，组合筛选 30。权限/通知历史完整。
- `manifest.json` 记录实际计数（department/team/app_user/task/task_user/notification/notification_user 及每账号角色、部门、桶、历史/未读、逐页预期有序 ID），`seed` 与报告校验一律据 manifest 实际人数，不再写死 50/52/3000/10140/60/24 等常数。
- `performance/office/fixture.py` 依赖同一基线扩到 200 用户/200 客户查看授权/创始人(201)/独立未读探针(202)，其校验同样据 manifest；office 多并行 ThreadGroup 的账号与请求 worker 口径见模块 B 修订。

### 分档与回落

- 既有 10/30/50 证据与档位原样保留；档位表可扩展新增 100/200。默认完整 10/30/50/100/200 档（warmup 预热保留，60 s 预热/600 s 采样；calibrate 保留为历史可选能力，不作本轮门槛）；200 采样后降 10 人恢复观察 180 s，准备/种入/预热在有效窗口外剔除。非用户量指标在同一窗口按自身单位采集，不机械套 200。`performance/auth-tasks/run.py` 去掉 10/30/50 写死档位，改为档位表驱动。

### 容量与实际键数

- 不预设 1024 项分窗复杂设计。按实际计算 distinct 条件读取键：runtime 5 键 × 200 = 1000，auth prime 2 键 × 200 = 400；仅当实际计算超过实例容量时才做最小必要分组并记录实际键数，绝不调整生产容量。

### 计量口径修正

- 短批 RPS 用最早请求 start 到最晚请求 end：现有 auth 样本 `utc_ms` 为完成时间，每样本 start = `utc_ms - elapsed_ms`、end = `utc_ms`，窗口秒 = max(end) - min(start)；`login-batch` 各批求和 span 同理，不把 `utc_ms` 当 start。修正 `performance/auth-tasks/report.py` 与顶层 `performance/report.py` 现用的 `max(utc_ms)-min(utc_ms)` 起始跨度，原始 CSV 不改。
- 错误率按真实失败计数（行内 error 非空计失败）除以有效请求，不得写死 0；修正 `auth-tasks/report.py` 的 `error_pct=0.0`。有失败时仍先保留并写出报告，再使验证返回非零。

### 保留全部既有校验

- 校验不因扩档而裁剪：登录 HTTP 200/success/token 与 `auth-me-probe` 身份、业务授权、稳定 304、失效重算 200、受控重启后的索引缺失请求（统一 JMX 断言 304、原 ETag、空正文；完整列表 SQL > 0 对照提前 304 SQL = 0 仍由独立 auth-tasks runner 既有 `windows.csv` 对照核对，统一入口不声称做该 SQL 窗口断言）、月视图、通知推送对账与事务提交后可见性（见模块 B）、跨账号无权读取拒绝。`test-plan.md` 既有检查保留，新增档位/基线/口径作为新增检查。

### 报告与查看

- 重点是用 JMeter 原生界面/聚合/HTML 完整查看指标：JTL 逐请求真实 elapsed/label/success 等可见；配合现有 Markdown（`performance/report.md`、`performance/auth-tasks.md` 等）。不建设自定义四指标仪表盘、复杂转换器或录制平台，也不专项做回放（现有 JMX 可重跑、JTL 可打开报告）；原始 CSV/JTL 不可改。

### 原生 JMeter 总计划与容器生命周期

1. `performance/load.cmd` 调用 `performance/load.ps1`，打开 `performance/gui/` 下的同一份完整原生总计划。打开阶段完成路径、参数和计划文件装载；容器启动、健康请求、数据种入及采集均由 JMeter Start 触发。Windows 开始菜单快捷方式启动普通中文 JMeter。
2. 总计划完整包含四部分：登录与任务查询（含授权、稳定 304、失效重算、冷索引重启及月视图）；通知与日志（含业务触发、事务提交可见性、重试、对账及 mixed）；HTTP 线程/JVM/主机观测；MySQL SQL/锁/事务/Hikari 观测。可见节点用内容名称，移除“模块 A/B”“设施 A/B”“入口控制/入口对齐”等标签。删除自制 NativeJtlGui、历史扫描树及实时结果注入。
3. 以原生线程组、控制器和请求 sampler 展示各场景及 10/30/50/100/200 档，默认启用并顺序运行，用户可原生禁用某组。复用原业务 flow 的请求语义、标签和断言；每次请求的耗时与成败独立进入 JTL，整个测试集合保留可展开的业务节点。
4. setUp Thread Group“准备测试环境”调用 `performance/gui/env_control.py` 的环境准备能力，启动一个 MySQL 容器和一个后端容器，等待容器就绪并完成建库迁移；各场景负责合成基线、会话准备与采集启动。所有场景及 GUI/CLI 共用这套容器，后端 JVM 在容器内运行。
5. 复用 `performance/runtime/compose.yaml`、`performance/mysql/compose.yaml` 及所需本机连接配置。dev/loadtest 使用池 10，prod 观测使用池 30；场景切换时顺序重建同一后端容器，记录配置和实例变化。MySQL Performance Schema、history_long、管理端点、采集账户和原采集能力保持，管理连接限定在本机测试环境。
6. GUI 和 CLI 复用同一总计划与参数。默认全量分档为 10/30/50/100/200，持续场景预热 60 s、采样 600 s，200 后回落至 10 人观察 180 s；登录保持每档 5 批。原有通知排空、独立校准和断言口径保留。显式试跑参数使用独立运行记录，正式采样参数保持原值。
7. tearDown Thread Group“清理测试环境”调用外部脚本，结束采集、保存本轮 JTL/日志/观测数据并停止后端和 MySQL 容器。开启停止后执行 tearDown；准备失败或强制退出后的手动清理复用同一清理方法，结束后释放本轮容器资源。每个可继续执行的场景失败均记录原因，最后汇总实际失败。
8. 原生聚合报告查看逐请求结果，历史 JTL 从原生监听器载入。JTL、采集、日志、截图写入忽略目录 `outputs/load-test/`，按同一 run ID、场景、档位和 UTC 时窗关联。既有原始证据原样保留。

- 原生总计划执行类型/阶段备忘：每档准备数据使用前置单线程 `准备 · <线程组>` ThreadGroup + 共享 `performance/gui/prepare-tier.bsh`（原生 `BeanShellSampler` 实现 `Interruptible` 与 `interrupt()`，停止时终止 `prepare-tier` 子进程树；已核实 JMeter 5.6.3 OS Process Sampler/`SystemSampler` 未实现 `Interruptible`），准备成功仍 `SampleResult.setIgnore()`，准备失败/停止不执行后续业务。持续负载每档 10/30/50/100/200 人：预热 60 s、正式 600 s；登录固定 5 批；固定次数功能/预检/校准/对账/索引重启/失效重算/停止采样保持固定次数或单次；恢复观察 180 s（通知 200 档与 runtime/mysql 50、200 档）。阶段与执行类型由原生控制器、线程组和监听器 scope 区分：子树 `ResultCollector(SimpleDataWriter)` 分别写 `auth|office|runtime|mysql-<tier>-warmup.jtl`、`...-formal.jtl`、`...-recovery.jtl` 与固定路径 `...-login.jtl`/`...-fixed.jtl`/`...-checks.jtl`/`...-reconcile.jtl`/`...-journal-create.jtl`/`...-journal-probe.jtl`/`...-invalidation.jtl`/`...-stop.jtl` 等；动作 sampler 标签不变，flow 的 switch label 分派保持正确。根 `全阶段聚合` 写 `results.jtl` 仅供排查；正式阶段用原生 JMeter 打开对应 `*-formal.jtl` 或 `jmeter -g <phase>.jtl -o <dir>`，不把预热/固定路径/恢复与正式阶段混计；采集频率（1/2/10 s）保持不变。
