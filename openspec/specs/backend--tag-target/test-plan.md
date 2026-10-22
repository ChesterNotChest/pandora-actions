# backend--tag-target 测试覆盖

规格：[spec.md](spec.md)

本台账为本分支增量：只记录 `feat-tag-n-comment` 新增的标签—目标关系场景；覆盖状态表示断言覆盖，运行结果单列。

## 当前场景映射

| Requirement | Scenario | 覆盖状态 | 测试位置与 nodeid/参数 | 验证范围或缺口 |
|---|---|---|---|---|
| 标记关系以类型区分目标并保持唯一 | 重复添加 | 已覆盖 | [AnnotationMysqlTest.java](../../../pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java)::selectionOrderSurvivesRetriesRemovalReadditionAndDefinitionChanges<br>[AnnotationMysqlTest.java](../../../pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java)::concurrentSelectionsHaveOneStableServerOrder | 同一用户重复添加同一标签不新增关系；并发添加两个不同标签后恰好两条不同 `selection_order`，关系表唯一约束也在迁移中建立。 |
| 标记写入遵循目标的完整编辑资格 | 查看不等于标记资格 | 部分覆盖 | [AnnotationMysqlTest.java](../../../pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java)::historicalAndClosedTargetsAllowCommentsButNotTags | 历史日志、已关闭任务写入均 409 且 `editable=false`；**未**单独测试“有查看权但无编辑权的普通用户”写接口，也未测试管理员在历史日志上的写拒绝。 |
| 第一个所选标签决定任务颜色 | 移除与重新添加 | 部分覆盖 | [AnnotationMysqlTest.java](../../../pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java)::selectionOrderSurvivesRetriesRemovalReadditionAndDefinitionChanges | 服务端顺序 B、A 在移除/重加后正确；首标签颜色在任务详情/首页/日历的映射由前端 `tag_color_test.dart`、`home_density_test.dart`、`calendar` 回归覆盖，未在 MySQL 测试中直接断言颜色值。 |
| 标记接口返回完整有序结果 | 重复移除不重排 | 已覆盖 | [AnnotationMysqlTest.java](../../../pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java)::selectionOrderSurvivesRetriesRemovalReadditionAndDefinitionChanges | 连续移除 A 两次返回 B；重新添加 A 后为 B、A；原文不变。 |
| 客户端读取真实标记编辑资格 | 只读目标不出现标记编辑 | 已覆盖 | [AnnotationMysqlTest.java](../../../pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java)::historicalAndClosedTargetsAllowCommentsButNotTags | 历史日志和已关闭任务的资格接口为 false，直接写仍返回 409；未覆盖“无查看权限时接口返回 403/404”的 HTTP 细节。 |

## 最近验证

- 时间：2026-10-23（Asia/Shanghai）。
- 主 spec SHA256：`82baad24fbbb831d96470ffb6a3b272fd1660d97b8c29b1f8a89e7c44a9073eb`。
- 初始远程 CI：`Regression` run [39786446084](https://github.com/ChesterNotChest/pandora-actions/actions/runs/39786446084)（`e697052`）的 backend job 成功；MySQL 环境包含并发添加、标签删除竞态、目标删除竞态测试。
- 本地未配置隔离 MySQL；最终精确 head 的 CI 以 PR 页面为准。并发/锁测试只证明真实 MySQL 下的行为，不把 mock 结果当数据库验证。
