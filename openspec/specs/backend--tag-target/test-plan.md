# backend--tag-target 测试覆盖

规格：[spec.md](spec.md)

本台账为本分支增量：只记录 `feat-tag-n-comment` 新增的标签—目标关系场景；覆盖状态表示断言覆盖，运行结果单列。

## 当前场景映射

| Requirement | Scenario | 覆盖状态 | 测试位置与 nodeid/参数 | 验证范围或缺口 |
|---|---|---|---|---|
| 标记关系以类型区分目标并保持唯一 | 重复添加 | 已覆盖 | [AnnotationMysqlTest.java](../../../pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java)::selectionOrderSurvivesRetriesRemovalReadditionAndDefinitionChanges<br>[AnnotationMysqlTest.java](../../../pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java)::concurrentSelectionsHaveOneStableServerOrder | 同一用户重复添加同一标签不新增关系；并发添加两个不同标签后恰好两条不同 `selection_order`，关系表唯一约束也在迁移中建立。 |
| 第一个所选标签决定任务颜色 | 移除与重新添加 | 部分覆盖 | [AnnotationMysqlTest.java](../../../pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java)::selectionOrderSurvivesRetriesRemovalReadditionAndDefinitionChanges | 服务端顺序 B、A 在移除/重加后正确；首标签颜色在任务详情/首页/日历的映射由前端 `tag_color_test.dart`、`home_density_test.dart`、`calendar` 回归覆盖，未在 MySQL 测试中直接断言颜色值。 |
| 标记接口返回完整有序结果 | 重复移除不重排 | 已覆盖 | [AnnotationMysqlTest.java](../../../pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java)::selectionOrderSurvivesRetriesRemovalReadditionAndDefinitionChanges | 连续移除 A 两次返回 B；重新添加 A 后为 B、A；原文不变。 |
| 客户端读取真实标记编辑资格 | 只读目标不出现标记编辑 | 已覆盖 | [AnnotationMysqlTest.java](../../../pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java)::historicalAndClosedTargetsAllowCommentsButNotTags | 窗口外日志和已关闭任务的资格接口为 false，直接写仍返回 409；未覆盖“无查看权限时接口返回 403/404”的 HTTP 细节。 |

## 新增场景索引

- `AnnotationMysqlTest::viewPermissionNeverGrantsTagWritesOrBreaksEditableReads`：查看不赋予标签写权限；只读资格查询不破坏事务。
- `AnnotationMysqlTest::recentJournalTagsFollowTheSameEditWindowAsContent`：今天、昨天、前天允许；窗口外、未来日志拒绝。
- `AnnotationMysqlTest::subordinateJournalTagsAreBatchedAndFailuresRemainVisible`：仅对当前授权页批量查一次，空标签保留空数组，空页不查询，真实批量失败继续报错。
- `journal_api_test.dart` 下级日志用例：有/无标签同页只请求一次列表，不请求逐条标签接口。

## Current Mapping

### Requirement: 标记写入遵循目标的完整编辑资格

#### Scenario: 查看不等于标记资格

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::journalTagWriteRequiresTodayAndViewOnlyCanRead
  - [X] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::historicalAndClosedTargetsAllowCommentsButNotTags
- Assertion scope: 历史日志与已关闭任务可评论但不能标记；有查看无编辑/历史日期时资格 false、写 409/403，只读查看仍可得到原标签。

#### Scenario: 日志正文与标签使用相同修改窗口

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::journalTagEligibilityUsesTodayOnly
- Assertion scope: 仅今天日志可增删，顺序稳定；D-1/D-2 只读展示，普通写拒绝；正文/报告不变。

#### Scenario: 当天日志正文与标签使用同一编辑状态

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::viewOnlyUserHasFalseTagEditableAndForbiddenWrite
- Assertion scope: 对今天日志仅有查看资格的用户 tag-editable=false，写接口 403，但仍可读取已有标签。

#### Scenario: 刚补写的历史日志不可再加标签

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::backfilledJournalTagEditsRejected
- Assertion scope: 补写成功即 tag-editable=false，写 409，初始标签仍可见。

#### Scenario: 跨业务日后标签资格立即失效

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::tagEligibilityRollsBackAcrossMidnight
- Assertion scope: 跨日后写入回滚，正文与标签保持。
