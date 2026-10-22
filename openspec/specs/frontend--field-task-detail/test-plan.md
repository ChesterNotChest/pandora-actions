# frontend--field-task-detail 测试覆盖

规格：[spec.md](spec.md)

本台账为本轮增量：只记录本 change 涉及或改变的 Requirement/Scenario；未涉及的既有映射未逐条重审。新增/变化行已复核实际断言与本轮运行结果。

## 当前场景映射

| Requirement | Scenario | 覆盖状态 | 测试位置与 nodeid/参数 | 验证范围或缺口 |
|---|---|---|---|---|
| 新建任务表单以日期与时刻选择起止时间 | 新建任务选择日期与时分 | 已覆盖 | [task_create_page_test.dart](../../../pandora_actions/test/field/task_detail/task_create_page_test.dart)::newTask_usesDateAndTimePickers_andSubmitsSelectedMinutes | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 新建任务表单以日期与时刻选择起止时间 | 取消日期或时刻选择 | 已覆盖 | [task_create_page_test.dart](../../../pandora_actions/test/field/task_detail/task_create_page_test.dart)::newTask_cancelDateOrTime_keepsDraft | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 新建任务表单以日期与时刻选择起止时间 | 无自由文本且提交中不可改 | 已覆盖 | [task_create_page_test.dart](../../../pandora_actions/test/field/task_detail/task_create_page_test.dart)::newTask_timeEntryIsReadOnly_andDisabledWhileSubmitting | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 新建任务按业务时区提交完整时分 | 默认时刻跨业务日界 | 已覆盖 | [task_create_page_test.dart](../../../pandora_actions/test/field/task_detail/task_create_page_test.dart)::newTask_defaultStartRoundsUp_toNextHalfHourAcrossDay | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 新建任务按业务时区提交完整时分 | 分钟级逆序被拦下 | 已覆盖 | [task_create_page_test.dart](../../../pandora_actions/test/field/task_detail/task_create_page_test.dart)::newTask_rejectsReversedMinuteDeadline | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 新建任务按业务时区提交完整时分 | 一般编辑与重提仍保留原时刻 | 已覆盖 | [task_detail_page_test.dart](../../../pandora_actions/test/field/task_detail/task_detail_page_test.dart)::editAndResubmit_preserveStoredMinutes_whenOnlyDateChanges | 已复核断言并运行；本轮结果与边界见下方验证记录。 |

## 最近验证

- 时间：2026-10-22 +08:00；交付实现 `68d4f35`、`a07569b`、`88319b2`、`eb930f2`。
- 主 spec SHA256：`a2967f32e37cf4be2b704e2c3da1e1b337f1b96f52e8ec977e40d3cbcca6dbde`。
- 前端：`flutter test --no-pub --reporter expanded` → 2316 通过、0 失败、0 跳过；进程内清空 HTTP(S) 代理，`NO_PROXY=localhost,127.0.0.1,::1`。
- 后端对应认证/权限：`mvnw.cmd -q -Dtest=AuthServiceTest,AuthControllerTest,PermissionEvaluatorTest test` → 23 通过、0 失败、0 跳过。仅对应本轮后端行；不代表数据库或外部模型全套通过。
- 构建：`flutter build web --no-pub -t lib/main_admin.dart --base-href=/admins/` 成功；静态分析无问题。
- 后端全套真实 MySQL：`mvnw.cmd test`，`PANDORA_MYSQL_TEST=true`、`AI_REAL_MODEL_TEST=false` → 778 项中 777 通过、0 失败/错误、1 外部模型人工验收跳过；隔离库与账号已清理。
- 范围：本轮只更新上述变化场景；未受影响的既有条目与有效历史记录保留。完整验证及限制见 [verify.md](../../changes/refine-calendar-time-admin-scope/verify.md)。
