# frontend--field-task-detail 测试覆盖

规格：[spec.md](spec.md)

本台账为本轮增量：只记录本 change 涉及或改变的 Requirement/Scenario；未涉及的既有映射未逐条重审。所有新增/变化行在 apply 前均为待复核，不把旧测试通过当作本轮证据。

## 当前场景映射

| Requirement | Scenario | 覆盖状态 | 测试位置与 nodeid/参数 | 验证范围或缺口 |
|---|---|---|---|---|
| 新建任务表单以日期与时刻选择起止时间 | 新建任务选择日期与时分 | 待复核 | [task_create_page_test.dart](../../../pandora_actions/test/field/task_detail/task_create_page_test.dart)::newTask_usesDateAndTimePickers_andSubmitsSelectedMinutes | 变更覆盖；apply 时运行并核对断言 |
| 新建任务表单以日期与时刻选择起止时间 | 取消日期或时刻选择 | 待复核 | [task_create_page_test.dart](../../../pandora_actions/test/field/task_detail/task_create_page_test.dart)::newTask_cancelDateOrTime_keepsDraft | 变更覆盖；apply 时运行并核对断言 |
| 新建任务表单以日期与时刻选择起止时间 | 无自由文本且提交中不可改 | 待复核 | [task_create_page_test.dart](../../../pandora_actions/test/field/task_detail/task_create_page_test.dart)::newTask_timeEntryIsReadOnly_andDisabledWhileSubmitting | 变更覆盖；apply 时运行并核对断言 |
| 新建任务按业务时区提交完整时分 | 默认时刻跨业务日界 | 待复核 | [task_create_page_test.dart](../../../pandora_actions/test/field/task_detail/task_create_page_test.dart)::newTask_defaultStartRoundsUp_toNextHalfHourAcrossDay | 变更覆盖；apply 时运行并核对断言 |
| 新建任务按业务时区提交完整时分 | 分钟级逆序被拦下 | 待复核 | [task_create_page_test.dart](../../../pandora_actions/test/field/task_detail/task_create_page_test.dart)::newTask_rejectsReversedMinuteDeadline | 变更覆盖；apply 时运行并核对断言 |
| 新建任务按业务时区提交完整时分 | 一般编辑与重提仍保留原时刻 | 待复核 | [task_detail_page_test.dart](../../../pandora_actions/test/field/task_detail/task_detail_page_test.dart)::editAndResubmit_preserveStoredMinutes_whenOnlyDateChanges | 变更覆盖；apply 时运行并核对断言 |

## 最近验证

- 时间：2026-10-22 +08:00（仅记录）；基线 `74f20ca`，工作区含本轮未提交规格/计划改动。
- 命令与结果：本轮未运行新增或变化后的测试；旧行为基线（日期计算 10 条、创建/日期/准入 22 条）由父代理报告通过，不作为本 change 的新增证据。
- 限制：所有行待 apply 按真实测试运行后再更新状态；未运行不写成通过。
