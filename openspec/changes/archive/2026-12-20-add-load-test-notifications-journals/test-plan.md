# Test Plan

skip_specs: true。本 Change 无规格场景映射。勾选表示具体检查及其断言已核对。运行结果保存于证据文件。

- Test/check:
  - [X] performance/office.jmx::notification-push-preflight
- Assertion scope: 预检确认运行的测试应用唯一 primary 端口是本机替身、EMAS 关闭、受控校准事件实际到达替身，否则停止。

- Test/check:
  - [X] performance/office.jmx::notifications-trigger
- Assertion scope: 向授予 VU 查看权的独立客户追加对接记录。每条待审记录只产生对应请求事件，收件人等于夹具中唯一创始人，逐键与替身调用核对。启动校准验证仅本机替身装配，替身入口使用独立数据库连接确认记录已提交，正式采样不执行逐次探针。

- Test/check:
  - [X] performance/office.jmx::notifications-push-calibration
- Assertion scope: 在慢响应门闩释放前，确认业务响应及已提交的事实已产生。首次失败模式按事件和收件人断言恰好两次尝试、先失败再成功，排空后无后续尝试。

- Test/check:
  - [X] performance/office.jmx::notifications-list
  - [X] performance/office.jmx::notification-unread-count
  - [X] performance/office.jmx::notifications-detail
  - [X] performance/office.jmx::notification-read
- Assertion scope: 用户动作触发普通列表、未读数与详情/标读，分别计量。校验总数、本人记录、未读变化和无权读取的响应。标读探测排除在读取接口口径之外。

- Test/check:
  - [X] performance/office.jmx::journal-create
  - [X] performance/office.jmx::journal-update
  - [X] performance/office.jmx::journal-readback
- Assertion scope: 创建与更新分别计量，回读验证日期、正文和 ID，独立于写入样本。既有成功分档证据可引用其 run ID。

- Test/check:
  - [X] performance/office.jmx::mixed
  - [X] performance/gui/完整性能测试.jmx::mixed-calendar / mixed-journal / founder-observer
- Assertion scope: 独立 office runner 同机执行任务日历、日志及通知业务和页面读取流量。独立列出各标签，并以相同 UTC 窗口与两组设施证据关联。保留共享修订失效重算和真实采样占比，整体 P95 按原始样本计算。统一 JMX 在既有 office ThreadGroup 内以 N 业务用户 + 1 独立观察者分支在同一正式窗口执行 mixed-calendar、mixed-journal 与通知动作，不复制多份 N 业务用户，观察者单列为独立账号。

**覆盖说明** 上述为独立 office runner 与统一 JMX 的既有通知、日志和 mixed 检查；统一 JMX 包含通知/日志/预检/校准/对账及 founder-observer，观察者为独立账号；总计划其余容器接线已完成核对。

## 统一与 200 人扩档检查

- Test/check:
  - [X] performance/office/fixture.py::200-independent-users
- Assertion scope: 200 独立用户（20 部门/40 团队/12000 任务/权限/历史通知完整）、200 客户授权/创始人(201)/未读探针(202)，通知历史 20/100/500 与未读 5/20/100 按桶；校验据 manifest 实际人数，每用户/线程独占账号。200 主要用于登录/浏览/混合办公等按用户量场景，推送队列/触发量按自身单位。

- Test/check:
  - [X] performance/office/run.py::tier-set-and-fallback
- Assertion scope: 既有 10/30/50 证据原样保留，可扩展新增 100/200；默认完整 10/30/50/100/200 档（warmup 预热保留；calibrate 保留为历史可选能力，不作本轮门槛）（按用户量场景，60 s 预热/600 s 采样），200 后降 10 人恢复观察 180 s；通知与 mixed 场景（统一 JMX 与独立 runner）沿用同一档位规则，统一 JMX 保持 N 业务用户并另设 1 独立观察者。

- Test/check:
  - [X] performance/office/run.py::user-session-vs-worker
- Assertion scope: office 多并行 ThreadGroup 实际线程为各组 VU 之和，精确区分独立账号人数与并行请求 worker；不把每个请求 worker 组等同独立用户数或强行大改，复用业务 auth-tasks.jmx/office.jmx 的请求语义和断言，按原业务节奏调度用户会话。

- Test/check:
  - [X] performance/office/run.py::push-reconciliation-and-calibration
- Assertion scope: 触发/推送/收件/替身三方对账按 manifest 实际 VU/账号与事件自身单位，不机械按 200 放大；慢响应与首次失败重试、提交可见性探针仍仅在校准窗口，正式窗后只读对账；无真实设备/云。

- Test/check:
  - [X] performance/office/report.py::rps-and-error-rate
- Assertion scope: 短批 RPS 用最早 start 到最晚 end（现有样本 `utc_ms` 为完成时间，start=`utc_ms-elapsed`，不把 `utc_ms` 当 start），原始 CSV 不改；错误率按真实失败计数，失败保留报告后验证返回非零。

- Test/check:
  - [X] performance/office/report.py::native-jmeter-and-markdown
- Assertion scope: 以 JMeter 原生界面/聚合/HTML 与 JTL 逐请求真实 elapsed/label/success 及现有 Markdown 查看指标；不建设自定义四指标仪表盘/复杂转换器/录制平台，不专项做回放；原始 CSV/JTL 不可改。

- Test/check:
  - [X] performance/office/run.py::cache-keys-actual
- Assertion scope: 通知列表条件读取不预设 1024 分窗；按实际计算 distinct 键（runtime 5×200=1000、auth prime 2×200=400），仅实际超容量时最小必要分组并记录实际键数，绝不调整生产容量。

- Coverage note: 以上统一与 200 扩档检查已按实现和归档证据核对；既有通知/日志/mixed 检查保留不变（mixed 已接入统一 JMX 且独立 runner 保留），旧证据保留。

## 原生总计划与容器生命周期检查

- Test/check:
  - [X] performance/load.cmd / performance/load.ps1
- Assertion scope: 打开同一份原生 JMeter 总计划，包含登录与任务、通知与日志（含 mixed-calendar/mixed-journal 与 founder-observer，观察者为独立账号）、HTTP/JVM、MySQL/Hikari 已接入场景和观测。打开阶段完成计划装载，点击 Start 后开始容器准备、就绪请求和数据种入；开始菜单快捷方式启动普通中文 JMeter。

- Test/check:
  - [X] performance/gui/*.jmx::准备测试环境 / 清理测试环境
  - [X] performance/gui/env_control.py
- Assertion scope: 原生 setUp 调外部脚本启动一个后端容器与一个 MySQL 容器，完成容器就绪与建库迁移，各场景负责合成业务基线、会话和采集；各场景共用同一套容器，按 profile 顺序切换后端。prepare、推送校验或对账失败实际阻止后续业务请求；tearDown 保存本轮结果、结束采集并停止两个容器；正常结束、用户停止和准备失败均能执行相应清理。

- Test/check:
  - [X] performance/gui/*.jmx::分档与原生报告
- Assertion scope: 原生线程组默认启用 10/30/50/100/200 档并顺序执行，可逐组启停；持续场景预热 60 s、采样 600 s，200 后 10 人恢复 180 s，登录每档 5 批。GUI 与 CLI 共用测试、断言及参数；原生聚合报告按逐请求 JTL 展示耗时、吞吐及真实错误，历史结果通过原生监听器载入。

- 原生总计划执行类型/阶段备忘：每档准备数据使用前置单线程 `准备 · <线程组>` ThreadGroup + 共享 `performance/gui/prepare-tier.bsh`（原生 `BeanShellSampler` 实现 `Interruptible` 与 `interrupt()`，停止时终止 `prepare-tier` 子进程树；已核实 JMeter 5.6.3 OS Process Sampler/`SystemSampler` 未实现 `Interruptible`），准备成功仍 `SampleResult.setIgnore()`，准备失败/停止不执行后续业务；统一 JMX 的 office 线程组采用 N 业务用户 + 1 独立观察者的原生 controller 分支，mixed-calendar/mixed-journal 与通知动作在同一正式窗口执行，独立 office runner 保留。持续负载每档 10/30/50/100/200 人：预热 60 s、正式 600 s；登录固定 5 批；固定次数功能/预检/校准/对账/索引重启/失效重算/停止采样保持固定次数或单次；恢复观察 180 s（通知 200 档与 runtime/mysql 50、200 档）。阶段与执行类型由原生控制器、线程组和监听器 scope 区分：子树 `ResultCollector(SimpleDataWriter)` 分别写 `auth|office|runtime|mysql-<tier>-warmup.jtl`、`...-formal.jtl`、`...-recovery.jtl` 与固定路径 `...-login.jtl`/`...-fixed.jtl`/`...-checks.jtl`/`...-reconcile.jtl`/`...-journal-create.jtl`/`...-journal-probe.jtl`/`...-invalidation.jtl`/`...-stop.jtl` 等；动作 sampler 标签不变，flow 的 switch label 分派保持正确。根 `全阶段聚合` 写 `results.jtl` 仅供排查；正式阶段用原生 JMeter 打开对应 `*-formal.jtl` 或 `jmeter -g <phase>.jtl -o <dir>`，不把预热/固定路径/恢复与正式阶段混计；采集频率（1/2/10 s）保持不变。

## 归档核对（2026-12-20）

- 已核对统一原生入口、五档配置、夹具与会话隔离、分阶段样本及报告计算；核对依据为实现、既有定向测试记录与三次实际运行归档。
- 原始运行：`performance/archive/20261217t172453Z/`、`performance/archive/20261218t044833Z/`、`performance/archive/20261219t165226Z/`；最终合并记录为第三份归档的 `merge.json`。
- [最终报告](../2026-12-20-add-load-test-business-flows/performance-report.md)：正式样本 310568 条、失败 387 条；全部阶段 375501 条。勾选表示对应检查及断言已核对，实测失败和采集缺项按报告保留。
