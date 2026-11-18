# Tasks

## 4. Authorized CI Follow-up

- [x] 4.1 复现TaskHistoryMysqlTest空关键词全局计数失败，按已审计划增加显式无关夹具、全局基数断言并保留边界拒绝；核对C单行预期及链接。
- [x] 4.2 使用隔离MySQL执行受影响类及后端clean verify，另存CI修复记录与结果，保留原D证据；严格校验与差异检查后推送test-D并更新PR79。

## 1. 组织与成员测试及用例

- [x] 1.1 按test-plan补部门、团队与成员双向读取的五点分页及越界断言，保留既有fixture和权限用例；对应JUnit与报告CORE-095～CORE-117定位可核对。
- [x] 1.2 按test-plan补真实SQLite负目标ID不误更新的2个关系生命周期用例，执行RelationLifecycleSqliteTest并记录结果。
- [x] 1.3 核对部门、团队、用户部门及用户团队既有业务断言，按C范本完成CORE-095～CORE-117五列表格，去除组合不明与占位。

## 2. 评论与审计测试及用例

- [x] 2.1 按test-plan补评论长度/分页五点及缺失size=0拒绝，在隔离MySQL执行AnnotationMysqlTest；完成CORE-118～CORE-119。
- [x] 2.2 按test-plan补审计分页/日期跨度五点和越界，增强未来99/99清零断言，执行AuditLogPagingBoundaryTest与AuthenticationPermissionAuditBoundaryTest；完成CORE-120～CORE-121。

## 3. 映射与本轮证据

- [x] 3.1 对照6个既有主规格，按源码修正D范围的Scenario侧车映射和Coverage note；spec.md和其他分工正文不改，定位逐一存在。
- [x] 3.2 实现并运行check_d_report.py，证明27方法、VEC/IEC、参数tuple、链接、编号与顶部汇总一致，A/B/C/E正文未变。
- [x] 3.3 执行test-plan负责范围的完整定向Maven命令，启用本地隔离MySQL，保存本轮源指纹与结果；失败不冒充通过，不重新跑无关全量。
- [x] 3.4 保存范围执行说明与可能发现的问题，核对diff仅为D报告、测试、映射和OpenSpec资料，运行严格静态校验；执行结果与映射勾选分开。

## Workflow follow-up

- 不提交、推送或归档。可用技能中没有official openspec-verify-change，未声称已运行该工作流。
