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
