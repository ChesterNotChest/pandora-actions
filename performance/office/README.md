# 模块 B 日志、通知推送与混合办公负载

在仓库根目录运行。需要可连接的隔离 MySQL（运行器按档创建/删除测试库）、JDK 17、Maven、
Python 3.10+（PyMySQL、bcrypt）与 JMeter 5.6.3。应用以 `dev,loadtest` profile 启动：
`loadtest` 只装配本机记录型 `@Primary NotificationPushPort`（`LocalPushRecorder`），
生产 `NotificationPushScheduler`、有界队列、单次重试与事务提交后回调保持不变；
`pandora.push.emas.enabled=false`，EMAS 适配器不装载、AppKey 为空。测试结束会停止本次启动的应用。

```bash
export DB_HOST=127.0.0.1 DB_PORT=3306 DB_ADMIN_USER=root DB_ADMIN_PASSWORD=
export DB_USER=fixture DB_PASSWORD=... JMETER_BIN=/path/to/apache-jmeter-5.6.3/bin/jmeter
export JAVA_HOME=/path/to/jdk-17

python performance/office/run.py calibrate   # 2 VU：预检、慢响应与首次失败校准、通知/混合短采样
python performance/office/run.py measure     # 通知与 mixed 各自的 10/30/50 VU（预热 60s + 采样 600s）
python performance/office/run.py publish <cal-run> <measure-run>
bash performance/office.sh render
bash performance/office.sh mixed             # 以及 test-plan 中的各标签机械检查
```

## 数据基线
`fixture.py` 在模块 A 的 50 个合成账号/3000 任务/通知历史 20/100/500（未读 5/20/100）基础上，
增加 1 名在职创始人（user 51）、1 个独立未读探测账号（user 52，100 条未读）、50 个合成客户及
员工查看授权。非创始人 VU 使用 user 1..N，每人每 60 秒向授予其查看权的客户 POST
`/api/customers/{id}/liaisons` 创建唯一待审对接记录；预期收件人固定为创始人且不含作者。
日志写入账号当日无记录，由 `journal-create` 独立创建并单列更新/回读。

## 推送替身与证据
- 预检 `notification-push-preflight` 核对唯一 primary 端口为本机替身、调度器实际持有该替身、
  EMAS 关闭且无 AppKey，并触发一条真实业务事件确认到达替身。
- 校准 `notifications-push-calibration`：慢响应门闩阻塞时业务响应仍成功且替身入口用独立 JDBC 连接
  确认记录已提交，随后释放；首次失败模式对同一事件/收件人恰好两次尝试（先失败后成功，无第三次）。
- 业务 JTL/样本与推送证据分开：`push-sink.jsonl`、`triggers.csv`、`push-observation.csv`、
  `reconciliation.json`（逐事件关联 liaison、通知、收件关系与替身尝试）、`drain.json`（排空、
  未结算键、丢弃/终态失败日志计数）。
- 通知页面读取使用普通 GET；`notification-read` 仅由独立未读探测账号执行，断言本人未读数恰减一并
  校验读态持久化；详情检查在每 VU 首次请求附带一次跨账号无权读取拒绝断言。
- 混合场景并发运行任务月视图普通首读与 15 秒条件读取、每 VU 错峰一次日志写入，以及通知触发和
  页面读取；304 仅属于任务月视图，稳定提前命中由模块 A 的独立稳定窗口验收。
- 本机同机运行 JMeter、应用、MySQL、替身与设施采样；容量结果是本机基线，不报告真实设备送达率。
