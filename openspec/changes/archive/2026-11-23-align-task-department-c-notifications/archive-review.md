# 归档核对

日期：2026-11-23。范围：分工 C 的既有规格及 A/B/C 接口整合。沿用用户分配的 change，不另建规格。

- 两份 delta 已同步主规格。历史关系补齐限于开放审核/验收请求；结果、评论、日志评论及历史关联事件重试不补建收件关系。
- 通知仍为请求式权限与多对多模型；无 `delivery_active`、脱敏详情或接收旁路。分页与 count 使用数据库中的同一过滤谓词，消费 B 的查看范围与当前唯一审核人。
- 普通读取不补关系；归档由普通 getter 排除，不触发通知工作；个人删除在关系不存在时幂等成功。
- 组织修正端口接入真实 A/B 能力，操作者由写命令显式传入，删除首用户及 0 的猜测回退。

`NotificationApiMysqlTest` 9 项、`NotificationDeliveryMysqlTest` 6 项及 `NotificationMysqlTest` 18 项已在隔离真实 MySQL 通过；多收件人的已读、个人删除和未读独立性使用真实评论事件验证，请求仍只采用当前唯一审核人。保留无旧通知关系的当前审核人从任务入口处理、不补建已处理旧请求关系，以及共享请求处理人、时间、结果和不可再次处理的断言。

通知分页查询归回通知表唯一的 `NotificationRepository`，列表/count 同一数据库谓词，未另留查询仓储或内存回退。`NotificationCorrectionServiceTest` 12 项、`TaskNotificationInboxContractTest` 21 项、`TaskSchemaContractTest` 13 项及真实 A/B/C SQLite 联合测试 8 项通过；新增无权威处理人时不建关系、不造结果或轮次的负向断言，仓储文件清单核对覆盖全部 24 张当前表。

主代理已核对生产改动、测试断言和 63 个场景的 108 行实际定位；无合法处理人场景映射到对应负向用例，未再借用“迟到的合格审核人”正向用例。review.md 中各轮旧测试结果保留为对应提交的历史记录；当前契约、客户端和主规格同步结果见 B/A 的归档核对。

最后一批在 `01049581`、`1caebea5` 上执行 `pandora_server/mvnw.cmd -q clean test-compile` 成功，清除旧查询仓储编译产物。随后执行：

```powershell
# 在 pandora_server 下运行；MySQL 用任务隔离库，DB_* 由本地配置提供。
.\mvnw.cmd "-Dtest=TaskSchemaContractTest,TaskNotificationInboxContractTest,TaskAutomaticApprovalNotificationTest,NotificationCorrectionServiceTest,OrganizationTaskNotificationSqliteTest" test
.\mvnw.cmd "-Dtest=NotificationApiMysqlTest,NotificationDeliveryMysqlTest,NotificationMysqlTest" "-Dlogging.level.root=WARN" "-Dlogging.level.org.hibernate=WARN" "-Dlogging.level.org.springframework=WARN" test
```

第一组 57 项、第二组真实 MySQL 33 项均为 0 failure、0 error、0 skipped；主代理已核对本轮 surefire XML、相关源码和断言。旧全量日志和报告已保存在本机任务临时目录的 `pandora-abc-validation/evidence-final`，没有将不同轮次报告混算为一次运行。
