# Tasks

## 1. 本机测试入口与读业务链

- [ ] 1.1 取得共享 GUI 基线并记录来源提交，核实原环境和夹具格式后，将单场景 JMeter 入口接入统一 GUI 的现有容器、端口和 profile。在 env_control.py 的 seed_fixture 实现可选日志账号池，接入 manifest、baseline 与派生 ID，运行 check_shared_fixture 并以 1～2 用户校准。
- [ ] 1.2 实现 `task-query` 和 `customer-query`，校准 GET /api/tasks 与 GET /api/customers 筛选结果及选中 ID 与相应详情一致，客户夹具使用当前有有效查看授权的账号。
- [ ] 1.3 在模拟器实际录制月、周、日和详情操作，提交脱敏清单。运行 `check_calendar_capture` 并校准 `task-calendar-browse`。

## 2. 写业务链与跨角色流转

- [ ] 2.1 实现 `task-write`，校准有有效部门的普通员工用 POST /api/tasks 创建，assigneeUserIds 至少一名有效员工，由负责人 PUT /api/tasks/{id} 修改并 GET 回读。
- [ ] 2.2 接入 `journal-write` 并提供分窗口的独立键池和容量检查。运行 `check_journal_keys`，校准 PUT /api/journals/daily 的当日新键创建与同键修改，并用 GET /api/journals/{id} 回读。
- [ ] 2.3 实现 `task-review-and-acceptance`，以有效部门和至少一名有效关联人创建独立任务，通过 POST /api/tasks/{id}/review 的 ACCEPT 审核、POST /api/tasks/{id}/terminate 申请验收、再以 review 的 ACCEPT 完成，校准四阶段及失败步骤标记。

## 3. 分档采样与结果

- [ ] 3.1 六条链独立运行 10、30、50 并发，保存脱敏样本和配置。运行 `check_run_report`，核对实际并发、采样窗口、整链及分步骤指标。
