# Design

## 基线与环境

以运行清单里的 dev 提交为准。a2b3bbcd 已包含 996d78f1 的 EMAS 改造，通知请求由实际用户动作驱动。保留模块 A 的任务月历及条件读取模型。已有日志 10/30/50 档证据继续使用，并在本轮报告明确其独立 run ID 和提交。

JMeter、应用、隔离 MySQL、推送替身和设施采集全部在同一台电脑。本机允许 WSL 等同机运行环境。专用本机性能测试启动配置加载记录型 @Primary NotificationPushPort，关闭真实 EMAS 配置。若 disabled 模式仍装配 no-op，验证调度器实际选择的是唯一 primary 替身，保留生产调度器、异步有界队列和事务提交后回调。使用可确定的快速成功、固定延迟和首次失败后成功模式。禁止启用真实厂商端口或加载云凭据。替身只接受本机配置，原始证据只保留合成标识和统计。报告声明施压端与服务共用资源，容量结果按本机基线解释。

## 流量与检查

- 保留 2 人校准，默认顺序执行 10、30、50、100、200 VU，稳态预热 60 秒、采样 600 秒，采样后最多观察排空 60 秒，超时分列未结算键和有明确日志的丢弃。账号数据按轮恢复，通知历史 20/100/500 和未读基数 5/20/100 继续使用。种入在计时窗外，预检 total 与未读数。日志已有证据可以复用，混合轮仍按约定由每人错峰写一次。
- notifications-trigger 用在职非创始人 VU 向已授权的合成客户 POST /api/customers/{id}/liaisons，每次创建唯一待审记录。隔离库只配置一名在职创始人，预期收件集合固定为该账号且不含作者。按场景清单与通知、收件关系及替身调用三方核对，以目标记录和事件 ID 关联。每 VU 每 60 秒一次并确定性错峰。2 人校准时在替身入口使用独立数据库连接验证记录已提交。正式采样关闭逐次 SQL 探针，事后只读对账。启动预检必须证明唯一注入的 NotificationPushPort 为本机替身并实际接收一条校准通知，检查 EMAS provider 未装配且不加载云凭据；失败即停止。
- notifications-list 使用普通 GET /api/notifications，默认 page=0、size=20。notification-unread-count 使用普通 GET /api/notifications/unread-count。两者按独立 samplers 统计。JMeter 模拟每人每 30～60 秒打开页面或主动刷新一次，间隔固定种子可复现，作为初始负载假设。正式档的非创始人 VU 读取各自预置通知；统一 JMX 与独立 office runner 的同机创始人观察线程均使用独立账号另列样本及数量，定向核对本轮产生的真实事件。统一 JMX 在既有 office ThreadGroup 内用原生 controller 区分 N 个独立业务用户与 1 个独立观察者，不复制多份 N 冒充人数。notifications-detail 模拟打开自己的通知，后以 notification-read 发起 PUT /api/notifications/{id}/read，核对本人读态和计数变化。标读探测使用不接收本轮推送的独立读账号及预置未读样本，断言本人未读数恰减一。纯读 VU 使用自己的预置历史。其他账号不得读取无权限记录。
- mixed 复用模块 A 的 task-calendar-full 与实际有写入时的 task-calendar-changed，并加入日志及通知触发和页面访问。混合中的 304 按状态与实际执行路径分组，稳定提前命中由模块 A 的独立稳定窗口验收。记录各线程组 VU 分配、实际请求占比和相同 UTC 时窗。统一 JMX 的 mixed 在既有 office ThreadGroup 内按 N 个业务用户 + 1 个独立观察者分支组织，将任务日历、日志写入（mixed-journal）与通知触发/页面读取放在同一正式采样窗并发执行，不是顺序线程组伪装；独立 office runner（office.jmx/run.py）现有场景保留不删。
- 业务请求 JTL 与异步推送证据分开。报告 API P95、吞吐量、业务错误率，另列推送尝试、重试、失败及丢弃计数，并记录从业务响应前后已知时间点到替身接收的观测时差及其计算基准。只有接入真实调度时间和队列指标时才报告队列等待和峰值，否则标 N/A。失败后的重试与最终调用均按同一键归并。校准慢响应使用可释放的本机门闩，确认替身仍被阻塞时业务响应和已提交事实已可读，然后释放并核对成功。首次失败模式对同一事件及收件人记录恰好两次尝试，先失败再成功，排空后无第三次。统计限流或队列饱和时以实际日志为准，不为了凑数字强制制造饱和。

## 交付

performance/report.md 引用同一 run ID、UTC 窗口、实例、场景标签和并发档的两组设施证据。分列 JTL 样本、200/304、均值、P95、RPS、错误率及错误类型。保留 SQL digest、次数、窗口 P95、扫描行、锁/死锁，Hikari active/max/idle/pending/acquire/timeout，以及 CPU、堆、GC 停顿的来源和单位。整体 P95 由有效原始样本计算。混合窗口共享的指标标为共享。缺失指标注明原因，缺失的设施证据保持待办。

## 统一 JMeter 与 200 人分档

统一入口中，创始人观察者的 JTL 样本使用 `founder-observer:` 前缀，与业务请求分行统计；脚本动作名与业务分派保持不变。

- 基线到 200 独立用户：`office/fixture.py` 依赖模块 A 的 200 独立用户基线（20 部门/40 团队/12000 任务/权限/通知历史完整），扩到 200 客户与客户查看授权、创始人(201)、独立未读探针(202)；通知历史 20/100/500、未读 5/20/100 按桶；校验据 manifest 实际人数。每用户/线程独占账号，非多线程共用。200 主要适用于登录、浏览与混合办公等按用户量统计场景，推送队列/触发量、SQL/pool 按自身单位，不机械套 200。
- 共用环境与既有配置：GUI 与 CLI 总计划共用一个后端容器和一个 MySQL 容器；复用 runtime compose、MySQL overlay、dev/prod profile、池 10/30 及现有采集。dev,loadtest 装配本机记录型 @Primary NotificationPushPort，保留生产调度器、有界队列、事务提交后回调和单次重试。
- office 账号与 worker 口径：现有多个并行 ThreadGroup 各带 VU，实际线程数为各组 VU 之和。需精确区分独立账号人数与并行请求 worker；不把每个请求 worker 组等同独立用户数或据此强行大改，也复用 `auth-tasks.jmx`/`office.jmx` 的请求语义与断言，按原业务节奏调度用户会话。
- 推送替身范围：全部为本机替身，不报告真实设备送达率；慢响应门闩、首次失败重试、提交可见性探针仍仅在校准窗口，正式窗后只读对账。推送队列/触发量/尝试次数按实际事件与日志自身单位报告。
- 档位与回落：既有 10/30/50 证据与档位原样保留，可扩展新增 100/200；默认完整 10/30/50/100/200 档（warmup 预热保留；calibrate 保留为历史可选能力，不作本轮门槛）（按用户量场景；60 s 预热/600 s 采样），200 后降 10 人恢复观察 180 s；通知与 mixed 场景（统一 JMX 与独立 runner）沿用同一档位规则，统一 JMX 的 mixed 由 N 业务用户 + 1 独立观察者线程组承载。
- 触发/推送规模：`notifications-trigger` 按场景自身节奏（每 VU 每 60 s）与 manifest 实际 VU/账号向授权客户追加待审记录，预期收件固定为创始人且不含作者；触发量、推送尝试/重试/丢弃与对账均按实际事件计量，不机械按 200 放大；`notifications-list` 200/304 分列、`unread-count` 普通 200、详情/标读独立采样；每 VU 首次详情附带跨账号无权读取拒绝。
- 容量按实际计算（通知列表也走条件读取）：runtime 5 键×200=1000、auth prime 2 键×200=400；不预设 1024 分窗设计，仅实际键数超实例容量时才做最小必要分组并记录实际键数，绝不调整生产容量。
- 计量与查看：短批 RPS 用最早 start 到最晚 end（现有样本 `utc_ms` 为完成时间，start=`utc_ms-elapsed`，不把 `utc_ms` 当 start），原始 CSV 不改；错误率按真实失败计数，有失败仍保留报告再使验证返回非零。以 JMeter 原生界面/聚合/HTML（JTL 逐请求真实 elapsed/label/success 可见）与现有 Markdown（`performance/office.md`、`performance/report.md`）查看指标；不建设自定义四指标仪表盘/复杂转换器/录制平台，不专项做回放；原始 CSV/JTL 不可改。
- 保留全部既有检查：业务触发/推送对账（liaison/notification/收件/替身三方）、慢响应与首次失败重试、提交后可见性、跨账号无权读取拒绝、访问权限/304/失效、日志创建/更新/回读；统一 JMX 与独立 office runner 的 mixed 各类标签均保留。统一 JMX 实际包含通知触发/列表/未读/详情/标读、日志创建/更新/回读、推送预检/校准/对账、任务查询以及 mixed-calendar、mixed-journal 与 founder-observer；既有 N 个独立业务用户不重复扩份，观察者为独立账号。

### 原生 JMeter 总计划与容器生命周期

1. `performance/load.cmd` 调用 `performance/load.ps1`，打开 `performance/gui/` 下的同一份完整原生总计划。打开阶段完成路径、参数和计划文件装载；容器启动、健康请求、数据种入及采集均由 JMeter Start 触发。Windows 开始菜单快捷方式启动普通中文 JMeter。
2. 总计划实际包含四部分：登录与任务查询（含授权、稳定 304、失效重算、冷索引重启及月视图）；通知与日志（含业务触发、事务提交可见性、重试、预检/校准、对账、mixed-calendar、mixed-journal 及 founder-observer 观察；mixed 在既有 office ThreadGroup 的同一正式窗口执行，业务用户保持 N 个独立账号并另设 1 个独立观察者）；HTTP 线程/JVM/主机观测；MySQL SQL/锁/事务/Hikari 观测。可见节点用内容名称，移除“模块 A/B”“设施 A/B”“入口控制/入口对齐”等标签。删除自制 NativeJtlGui、历史扫描树及实时结果注入。
3. 以原生线程组、控制器和请求 sampler 展示各场景及 10/30/50/100/200 档，默认启用并顺序运行，用户可原生禁用某组。复用原业务 flow 的请求语义、标签和断言；每次请求的耗时与成败独立进入 JTL，整个测试集合保留可展开的业务节点。
4. setUp Thread Group“准备测试环境”调用 `performance/gui/env_control.py` 的环境准备能力，启动一个 MySQL 容器和一个后端容器，等待容器就绪并完成建库迁移；各场景负责合成基线、会话准备与采集启动。所有场景及 GUI/CLI 共用这套容器，后端 JVM 在容器内运行。
5. 复用 `performance/runtime/compose.yaml`、`performance/mysql/compose.yaml` 及所需本机连接配置。dev/loadtest 使用池 10，prod 观测使用池 30；场景切换时顺序重建同一后端容器，记录配置和实例变化。MySQL Performance Schema、history_long、管理端点、采集账户和原采集能力保持，管理连接限定在本机测试环境。
6. GUI 和 CLI 复用同一总计划与参数。默认全量分档为 10/30/50/100/200，持续场景预热 60 s、采样 600 s，200 后回落至 10 人观察 180 s；登录保持每档 5 批。原有通知排空、独立校准和断言口径保留。显式试跑参数使用独立运行记录，正式采样参数保持原值。
7. tearDown Thread Group“清理测试环境”调用外部脚本，结束采集、保存本轮 JTL/日志/观测数据并停止后端和 MySQL 容器。开启停止后执行 tearDown；prepare、推送校验或对账失败必须实际阻止后续业务请求并接入清理，准备失败或强制退出后的手动清理复用同一清理方法，结束后释放本轮容器资源。每个可继续执行的场景失败均记录原因，最后汇总实际失败。
8. 原生聚合报告查看逐请求结果，历史 JTL 从原生监听器载入。JTL、采集、日志、截图写入忽略目录 `outputs/load-test/`，按同一 run ID、场景、档位和 UTC 时窗关联。既有原始证据原样保留。

- 原生总计划执行类型/阶段备忘：每档准备数据使用前置单线程 `准备 · <线程组>` ThreadGroup + 共享 `performance/gui/prepare-tier.bsh`（原生 `BeanShellSampler` 实现 `Interruptible` 与 `interrupt()`，停止时终止 `prepare-tier` 子进程树；已核实 JMeter 5.6.3 OS Process Sampler/`SystemSampler` 未实现 `Interruptible`），准备成功仍 `SampleResult.setIgnore()`，准备失败/停止不执行后续业务。持续负载每档 10/30/50/100/200 人：预热 60 s、正式 600 s；登录固定 5 批；固定次数功能/预检/校准/对账/索引重启/失效重算/停止采样保持固定次数或单次；恢复观察 180 s（通知 200 档与 runtime/mysql 50、200 档）。阶段与执行类型由原生控制器、线程组和监听器 scope 区分：子树 `ResultCollector(SimpleDataWriter)` 分别写 `auth|office|runtime|mysql-<tier>-warmup.jtl`、`...-formal.jtl`、`...-recovery.jtl` 与固定路径 `...-login.jtl`/`...-fixed.jtl`/`...-checks.jtl`/`...-reconcile.jtl`/`...-journal-create.jtl`/`...-journal-probe.jtl`/`...-invalidation.jtl`/`...-stop.jtl` 等；动作 sampler 标签不变，flow 的 switch label 分派保持正确。根 `全阶段聚合` 写 `results.jtl` 仅供排查；正式阶段用原生 JMeter 打开对应 `*-formal.jtl` 或 `jmeter -g <phase>.jtl -o <dir>`，不把预热/固定路径/恢复与正式阶段混计；采集频率（1/2/10 s）保持不变。
