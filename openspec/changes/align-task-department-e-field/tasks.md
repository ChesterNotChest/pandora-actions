# Tasks

## 1. 前置与跨分工契约

- [ ] 1.1 等待 B/C 提供 `departmentId`、`responsibleUserId`、`archived`、`creatorId` / `responsibleUserId` 查询参数，A 提供用户单值部门/团队字段；缺失项见 `QUESTIONS.md` 的 `-1` 至 `-4`。
- [ ] 1.2 契约落地后重新生成 `pandora_server/openapi.json`、`pandora_actions/openapi/openapi.json` 与 `lib/core/api/generated/openapi.swagger*.dart`。

## 2. frontend--field-task-detail

- [x] 2.1 移除任务详情、控制器、仓储与接口的独立删除入口；已完成任务只读（`task_detail_models.dart`、`task_detail_body.dart`、`task_detail_controller.dart`、`task_detail_repository.dart`、`task_detail_api_repository.dart`）。
- [x] 2.2 运行 `test/field/task_detail` 171 通过，`test/field/notifications` + `test/api_field/task_detail_api_test.dart` 53 通过。
- [ ] 2.3 创建/派发时选择固定所属部门，创始人/管理员显式选择，部门老总/团队长按负责组织预置（阻塞：`departmentId` 契约）。
- [ ] 2.4 详情展示只读所属部门、创建人、当前负责人（阻塞：响应字段）。
- [ ] 2.5 维护/关联/标签/重提/申请验收只给当前负责人；审核/验收按唯一审核人投影（阻塞：`responsibleUserId`、审核资格投影）。
- [ ] 2.6 归档任务详情只读（阻塞：`archived` 与归档专用读取入口）。

## 3. frontend--field-task-overview

- [ ] 3.1 「我的任务」按当前负责人或有效关联收敛（阻塞：`responsibleUserId`）。
- [ ] 3.2 创建人与当前负责人独立/组合筛选，与状态、分页、total 同源（阻塞：查询参数）。
- [ ] 3.3 归档任务不进入普通总表、日历与首页（阻塞：`archived`）。
- [ ] 3.4 置顶排序保持本人偏好（可先行，无契约依赖）。

## 4. frontend--field-notification

- [ ] 4.1 只展示服务端当前有效收件集合，旧审核人移出（阻塞：C 的后端收件刷新）。
- [ ] 4.2 失权/目标不可用沿用当前资源权限，不另造脱敏访问（部分可先行）。
- [ ] 4.3 已读、个人删除与共享处理结果在刷新后保持（可先行，需现有接口支持）。
- [ ] 4.4 归档不触发通知，旧通知不绕过资源权限访问归档任务（阻塞：`archived`）。

## 5. frontend--people-lookup

- [ ] 5.1 改用用户单值部门/团队与组织列表，删除旧关系接口回退（阻塞：A 的字段）。
- [ ] 5.2 候选池只含在职人员，离职与逻辑删除不进入（阻塞：候选池接口）。
- [ ] 5.3 同页去重、路径定位、向 Web 提供共享组件（部分可先行）。

## 本轮交付记录

- 已完成 2.1、2.2；其余任务因后端契约未落地保持在 `[ ]`。
- `test/field/task_detail` 171 通过；通知与任务接口 53 通过；`flutter analyze` 相关目录无问题。
- 未归档：change 尚未完成，等契约与其余规格落地。
