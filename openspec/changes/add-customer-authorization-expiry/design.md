# Design

## Context

`customer_user`（`pandora_server/src/com/pandora/server/schema/CustomerUser.java`）现仅有 `created_at/updated_at/disabled_at`：撤销是逻辑失效（`disable()` 写 `disabled_at`），重授复用原行（`regrant()` 清空 `disabled_at`），pair 唯一键 `uk_customer_user_pair` 保证每客户每用户一行。维护入口是 `PUT /api/customers/{id}/users/{userId}`（`CustomerUserService.set`，先 `requireManagement` 再锁客户行，锁后 `findByCustomerIdAndUserIdForUpdate` 决定 grant/regrant）。APP 侧唯一维护 UI 是 field 客户详情授权弹窗（`customer_user_access_section.dart` 的 `_AccessDialog`，新增走 `showPeoplePicker` 单选，已分配条目点按即编辑）。项目已有定时清理惯例（`EmployeeContractCleanupService`：`@Scheduled(fixedDelayString=配置项)` + 游标分批 + 每批独立事务）。时间输入统一走 `PaperDateTimeField`（`core/ui/paper_date_time_field.dart`）。

## Goals / Non-Goals

Goals：授权可预约收回并在到期后自动销毁；收回时间可编辑且不早于创建时间、允许过去时刻；选择器标示不可选区域；重复分配只能编辑的语义明确化。

Non-Goals：不改变四项查看开关、逻辑撤销、重授复用原行、受控名单与权限矩阵；不新增按用户列举授权的入口；不涉及管理端页面；不做销毁前的通知或宽限期。

## Decisions

### D1 字段与迁移

新增迁移 `V62__customer_user_revoke_at.sql`：`customer_user` 加 `revoke_at DATETIME(3) NULL`，存量行保持 NULL（未预约收回），不加索引（清理任务按时间条件小批量删除，量级不需要）。实体 `CustomerUser` 增加同名字段与 `scheduleRevokeAt()` 修改方法；`CustomerDtos.CustomerUserWrite` 增加可空 `revokeAt`（ISO-8601 或 null）。`CustomerUserView` 已含 `createdAt`（CustomerDtos.java:224-227），无需改动；前端 `customer_models.dart` 的 `CustomerUser` 模型需同步扩展 `createdAt` 与 `revokeAt` 字段。

### D2 校验语义

收回时间为"预约销毁时刻"，精度与 `created_at` 一致（毫秒）。校验放在 `CustomerUserService.set` 的既有校验区：`revokeAt != null && revokeAt < created_at` 时按既有非法请求路径拒绝（不写入、不计入审计成功）。允许早于当前时刻的值：保存即视为已到期，但不做保存时同步删除，统一由清理任务判定删除时机（单一删除路径，避免与客户行锁序纠缠）。可空与清空均允许：null 表示不预约收回，编辑可随时改回。鉴权沿用 `requireManagement`，无新增端点。

### D3 到期自动销毁

新增 `CustomerUserExpiryCleanupService`，仿照 `EmployeeContractCleanupService`：`@Scheduled(fixedDelayString = "${pandora.customer-user.cleanup-interval-ms:3600000}")`，单轮 `runOnce()` 游标分批（每批上限固定，如 200），每批独立事务；查询 `disabled_at IS NULL AND revoke_at <= now` 按 id 升序取一批，逐条条件删除 `DELETE ... WHERE id = ? AND disabled_at IS NULL AND revoke_at <= now`（原子复查，防止与创始人并发编辑互相覆盖：若创始人刚把 revoke_at 改到未来，条件不成立则跳过），删除成功逐行写审计事件（新增 `CUSTOMER_USER_EXPIRE`，与 `CUSTOMER_USER_SET/REMOVE` 同目标登记）。已逻辑撤销的行不参与查询，保留既有"撤销重授复用原行"语义。异常单批捕获记录日志继续下一批，不抛出。

### D4 前端弹窗与选择器

`_AccessDialog` 增加收回时间行：新增时该行可选填；编辑时回显当前 `revokeAt`，可修改或清空。`showPaperDateTimePicker`/`PaperDateTimeField` 已支持 `firstDate` 下界并禁用早于下界的日期（paper_date_time_field.dart:73、262-263），本 change 不新增参数，只补两件事：不可选日期的提示文案（说明下界为该行创建时间）与弹窗内静态校验 `revokeAt >= createdAt`，失败提示且不发请求；通过后随 PUT body 提交（null = 清空）。已分配用户不出现新增人员选择入口，点按条目即编辑——与现状一致，规格予以固化。

### D5 契约与生成客户端

后端完成后运行既有导出流程重新生成 `pandora_actions/openapi/openapi.json` 并再生成 Dart 客户端，`CustomerUserWrite/View` model 获得新字段；`customer_api_repository` 的授权读写封装透传 `revokeAt`。导出未完成前前端以手写请求体字段开发适配层会被生成客户端替换——直接等导出后再接 UI，避免出现上一分支的 JSON 端点补丁。

## Risks / Trade-offs

- 物理删除使到期行不可恢复：审计事件保留事实，重授将生成新 created_at 的行；规格已把"已撤销行豁免"写死，防止既有撤销历史被清理任务误删。
- 与创始人并发编辑的竞态：以条件删除原子复查兜底，不再额外持客户行锁，避免清理任务与维护路径死锁风险；极端交错下最多晚一轮删除，不产生错误删除。
- 过去时刻语义（保存即到期）：对用户是"填过去=立即收回"，与"不可早于创建时间"共同约束，规格场景已覆盖。
- 选择器下界依赖视图返回 createdAt：`CustomerUserView` 本已返回 `createdAt`，本 change 仅新增 `revokeAt` 字段，旧客户端忽略新字段不受影响。
