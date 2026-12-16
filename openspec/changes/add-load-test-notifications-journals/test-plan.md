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
- Assertion scope: 同机执行任务日历、日志及通知业务和页面读取流量。独立列出各标签，并以相同 UTC 窗口与两组设施证据关联。保留共享修订失效重算和真实采样占比，整体 P95 按原始样本计算。

**覆盖说明** 新的推送和混合定位待实现。日志定位及既有分档证据由实现方逐项复核后确认。

## 统一与 200 人扩档检查（未实现，未勾选）

- Test/check:
  - [ ] performance/office/fixture.py::200-independent-users
- Assertion scope: 200 独立用户（20 部门/40 团队/12000 任务/权限/历史通知完整）、200 客户授权/创始人(201)/未读探针(202)，通知历史 20/100/500 与未读 5/20/100 按桶；校验据 manifest 实际人数，每用户/线程独占账号。200 主要用于登录/浏览/混合办公等按用户量场景，推送队列/触发量按自身单位。

- Test/check:
  - [ ] performance/office/run.py::tier-set-and-fallback
- Assertion scope: 既有 10/30/50 证据原样保留，可扩展新增 100/200；本轮新增 2 人校准 + 200 人正式（按用户量场景，60 s 预热/600 s 采样），200 后降 10 人恢复观察 180 s；通知与 mixed 沿用同一档位规则。

- Test/check:
  - [ ] performance/office/run.py::user-session-vs-worker
- Assertion scope: office 多并行 ThreadGroup 实际线程为各组 VU 之和，精确区分独立账号人数与并行请求 worker；不把每个请求 worker 组等同独立用户数或强行大改，不重写业务 auth-tasks.jmx/office.jmx，按原业务节奏调度用户会话。

- Test/check:
  - [ ] performance/office/run.py::push-reconciliation-and-calibration
- Assertion scope: 触发/推送/收件/替身三方对账按 manifest 实际 VU/账号与事件自身单位，不机械按 200 放大；慢响应与首次失败重试、提交可见性探针仍仅在校准窗口，正式窗后只读对账；无真实设备/云。

- Test/check:
  - [ ] performance/office/report.py::rps-and-error-rate
- Assertion scope: 短批 RPS 用最早 start 到最晚 end（现有样本 `utc_ms` 为完成时间，start=`utc_ms-elapsed`，不把 `utc_ms` 当 start），原始 CSV 不改；错误率按真实失败计数，失败保留报告后验证返回非零。

- Test/check:
  - [ ] performance/office/report.py::native-jmeter-and-markdown
- Assertion scope: 以 JMeter 原生界面/聚合/HTML 与 JTL 逐请求真实 elapsed/label/success 及现有 Markdown 查看指标；不建设自定义四指标仪表盘/复杂转换器/录制平台，不专项做回放；原始 CSV/JTL 不可改。

- Test/check:
  - [ ] performance/office/run.py::cache-keys-actual
- Assertion scope: 通知列表条件读取不预设 1024 分窗；按实际计算 distinct 键（runtime 5×200=1000、auth prime 2×200=400），仅实际超容量时最小必要分组并记录实际键数，绝不调整生产容量。

- Coverage note: 以上为统一与 200 扩档新增项，未实现/未运行，全部未勾选；既有通知/日志/mixed 检查保留不变，旧证据保留。
