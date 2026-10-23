# backend--tag-target 测试覆盖

规格：[spec.md](spec.md)

本台账为本分支增量：只记录 `feat-tag-n-comment` 新增的标签—目标关系场景；覆盖状态表示断言覆盖，运行结果单列。

## 当前场景映射

| Requirement | Scenario | 覆盖状态 | 测试位置与 nodeid/参数 | 验证范围或缺口 |
|---|---|---|---|---|
| 标记关系以类型区分目标并保持唯一 | 重复添加 | 已覆盖 | [AnnotationMysqlTest.java](../../../pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java)::selectionOrderSurvivesRetriesRemovalReadditionAndDefinitionChanges<br>[AnnotationMysqlTest.java](../../../pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java)::concurrentSelectionsHaveOneStableServerOrder | 同一用户重复添加同一标签不新增关系；并发添加两个不同标签后恰好两条不同 `selection_order`，关系表唯一约束也在迁移中建立。 |
| 标记写入遵循目标的完整编辑资格 | 查看不等于标记资格 | 已覆盖 | [AnnotationMysqlTest.java](../../../pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java)::historicalAndClosedTargetsAllowCommentsButNotTags | 窗口外日志、已关闭任务写入均 409 且 `editable=false`；另由 `viewPermissionNeverGrantsTagWritesOrBreaksEditableReads` 覆盖普通用户可看不可改；`recentJournalTagsFollowTheSameEditWindowAsContent` 覆盖近三天、窗口外及未来日志。 |
| 第一个所选标签决定任务颜色 | 移除与重新添加 | 部分覆盖 | [AnnotationMysqlTest.java](../../../pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java)::selectionOrderSurvivesRetriesRemovalReadditionAndDefinitionChanges | 服务端顺序 B、A 在移除/重加后正确；首标签颜色在任务详情/首页/日历的映射由前端 `tag_color_test.dart`、`home_density_test.dart`、`calendar` 回归覆盖，未在 MySQL 测试中直接断言颜色值。 |
| 标记接口返回完整有序结果 | 重复移除不重排 | 已覆盖 | [AnnotationMysqlTest.java](../../../pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java)::selectionOrderSurvivesRetriesRemovalReadditionAndDefinitionChanges | 连续移除 A 两次返回 B；重新添加 A 后为 B、A；原文不变。 |
| 客户端读取真实标记编辑资格 | 只读目标不出现标记编辑 | 已覆盖 | [AnnotationMysqlTest.java](../../../pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java)::historicalAndClosedTargetsAllowCommentsButNotTags | 窗口外日志和已关闭任务的资格接口为 false，直接写仍返回 409；未覆盖“无查看权限时接口返回 403/404”的 HTTP 细节。 |

## 新增场景索引

- `AnnotationMysqlTest::viewPermissionNeverGrantsTagWritesOrBreaksEditableReads`：查看不赋予标签写权限；只读资格查询不破坏事务。
- `AnnotationMysqlTest::recentJournalTagsFollowTheSameEditWindowAsContent`：今天、昨天、前天允许；窗口外、未来日志拒绝。
- `AnnotationMysqlTest::subordinateJournalTagsAreBatchedAndFailuresRemainVisible`：仅对当前授权页批量查一次，空标签保留空数组，空页不查询，真实批量失败继续报错。
- `journal_api_test.dart` 下级日志用例：有/无标签同页只请求一次列表，不请求逐条标签接口。

## 最近验证

旧 CI 的条件 MySQL 测试确曾跳过；该历史绿灯不作为本轮数据库证据。本轮在本地隔离测试库显式启用 `PANDORA_MYSQL_TEST=true`，执行最终代码的集成测试；CI backend 同样已启用开关及隔离库配置。

- 当前主 spec SHA256：`1d7d45eee68077afa270b8438643b036ad3e21fa88243040f20d379da5ba1de2`。
- 本轮执行结果见 `openspec/verification/2026-10-23-pr37-review-followup.md`；先前运行记录仅代表对应历史版本。
