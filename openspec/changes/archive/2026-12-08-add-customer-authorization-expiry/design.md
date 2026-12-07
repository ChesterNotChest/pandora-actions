# Design

## Context

用户已确认人工收回也直接删除关系，人工与定时均为一般收回授权。此前人工撤销保留 `disabled_at`、三态维护名单及独立 regrant 的设计全部被本次决定替换。已有 APP 共用 `PaperDateTimeField` / `showPaperDateTimePicker` 提供中文日历与紧凑时分滚轮，应直接复用。

## Goals / Non-Goals

- 人工收回立即物理删除；定时收回到期即失权，由后台删除；名单只含有效关系。
- 仅保留创建、编辑、收回，重新授权为一次新建；不保留撤销状态、重授或历史入口。
- 共用客户、任务客户、创建任务候选、会员读取的有效授权谓词；查询无写入副作用。
- 不新增备份、旧库兼容、外部调度、历史表、通知或其它资源的删除能力。

## Decisions

### D-C1：关系与有效谓词

- `customer_user` 保留 id、customer_id、user_id、四项非空 bool、granted_by、created_at、updated_at，新增可空 `revoke_at DATETIME(3)`；移除 `disabled_at`、disable/regrant/isActive 旧状态能力。
- 关系存在且 `(revoke_at IS NULL OR :now < revoke_at)` 才有效；每 customer+user 仍唯一。UTC 毫秒；所有集合入口从注入 Clock 采一次 now，贯穿 count/page/批量投影。权限查询不执行删除。
- `CustomerUserView` 返回 id、userId、name、四项 bool、grantedBy、createdAt、updatedAt、revokeAt，不返回 disabledAt 或派生 active；只返回有效关系。姓名通过一次 LEFT JOIN 批量投影，停用用户保留真实姓名，缺失引用 name 为 NULL。
- 创建省略/NULL 均为长期有效；编辑省略保持、显式 NULL 清空、非空设置。非空时间 `>= created_at`，可为过去时刻（立即失权）；清空只对尚有效的现存关系执行。

### D-C2：接口和再次授权

| 方法 | 语义 |
| --- | --- |
| `POST /api/customers/{id}/users` | 创建。锁后同组合仍有效则 409；同组合旧行已到期则窄条件删除旧行再新建，同一事务完成，不等待清理任务。新行使用新 id、创建时刻及 grantedBy。 |
| `PUT /api/customers/{id}/users/{userId}` | 编辑有效现存行。缺失或已到期统一 404，不插入、不恢复；收回时刻三态，四项 bool 整单替换。 |
| `DELETE /api/customers/{id}/users/{userId}` | 人工收回，按客户+人员组合删除现存关系，包含已到期待清理行；缺失幂等成功。删除成功提交前沿用人工收回审计，审计失败整单回滚；重复删除不新增成功审计。 |
| `GET /api/customers/{id}/users` | 创始人只读当前有效名单，按 userId、id 稳定分页，total 与集合使用相同 now。 |

- 删除 `/regrant` 端点和 `includeInactive` 参数；不提供已撤销/已到期名单。清理删除后或人工收回后再次授权始终调用创建。
- 写命令先字段校验、权限判断，再锁 customer，随后对 customer_user 当前读加行锁。创建的过期旧行清理和新建在同一事务内；新建失败则回滚，唯一冲突按 409。更新等待锁后使用最新 now 复核有效性。
- 仓储只增加 `deleteByCustomerIdAndUserId` 的手工收回窄删除、`deleteExpiredById(id, now)` 的到期条件删除，不开放实体通用 delete、全表或批量删除。
- 人工审计沿用既有动作标识和记录通道，快照移除 disabled，携带 revokeAt。后台到期删除不伪造人工操作者，不增历史表。

### D-C3：自动清理和并发

- 复用 Spring `@Scheduled`，默认间隔 60000ms、每批100、每轮最多10批，沿用现有三个 expiry-cleanup 配置项。
- 扫描 `revoke_at IS NOT NULL AND revoke_at <= now`，按 `(revoke_at,id)` keyset 推进；游标进程内保存，单行成功/失败/锁后不满足均前进，末页或空页绕回；单行失败不中断后续。
- 每行 `TransactionTemplate(PROPAGATION_REQUIRES_NEW)` 内锁行、按同一 now 复核后条件删除。人工收回只走组合窄删除；查询不触发清理。
- 延期先获得锁且在尚有效时提交，清理看到未来值后跳过；清理或人工收回先删，迟到编辑返回404，不重建。
- 再次创建与清理并发时，旧行按 id 条件删除，旧清理回调不能删除新建行。人工收回与清理重复处理时均可幂等结束；不得删除客户、任务关联、会员或通知。

### D-C4：共用日期时间选择器和紧凑表单

- 授权表单只保留人员姓名、四项范围开关、收回时刻、清空动作和取消/保存；无历史分组、重授按钮或已收回记录。名单按钮统一文案“收回”。
- 使用 `showPaperDateTimePicker` 的同一个中文日历和小时/分钟滚轮；不再使用独立 `showDatePicker` 加两只 DropdownButton。
- 收回时间为空时显示“长期有效”；非空时以紧凑只读框完整显示 `yyyy.MM.dd HH:mm`，不因附加星期或旁边按钮挤截。点击统一打开 `showPaperDateTimePicker`；清空 icon 放在字段标题右侧（tooltip“长期有效”）。使用现有字段装饰和 APP 按钮抽象，保持小尺寸，不另建日期时间选择器。
- 已有非空值按本地日期和时分完整初始化；只改时分保持当前收回日期，只改日期保持时分；取消、遮罩、返回不改变草稿，确认后一次写回。提交转 UTC，不修改用户未触碰的原始精确时刻。
- `createdAt` 向上取整到分钟为最早可选时刻：整分钟保持，秒/毫秒非零进到下一分钟。复用选择器增加可选 `minimumDateTime`，默认 NULL，不影响其他调用方；最早日禁用早于下界的小时/分钟，日期或小时变动时将无效草稿调至最早合法分钟，禁止确认非法值，不能整体禁用该日。
- 选择合法过去时刻提示“保存后立即收回”；保存后刷新有效名单，该行消失。后端仍按精确 createdAt 校验；创建时客户端时间仅作输入提示，最终创建时刻由服务端判定。
- 404 提示“授权已收回，请重新添加”，关闭失效编辑并刷新；409 提示“已有授权，请编辑现有记录”并刷新；400 保留草稿显示收回时间错误；本人失权按现有 handleFailure 清草稿并退出可操作内容。

### D-C5：迁移、生成契约与实施文件

- dev 已合入 `V63__customer_liaison.sql`，本分支实际采用下一个可用版本 `V64__customer_user_revoke_at.sql`：单向迁移增加 revoke_at、到期扫描索引并移除 disabled_at；删除该列前先物理删除 `disabled_at IS NOT NULL` 的已收回存量行，避免其升级后被 NULL 判定为长期有效；不保留旧撤销数据，不做兼容、备份或回退。
- `CustomerUser` / `CustomerUserRepository` / `CustomerUserService` / `CustomerController` / `CustomerDtos` / `AuditSnapshots` 移除撤销状态与重授；`CustomerUserExpiryCleanupService` 保留有界清理。
- `CustomerRepository`、`CustomerOperations`、`CustomerMembershipService`、`CustomerTaskOperations` 和任务创建锁后复核全部改用存在性与收回时间谓词，不残留 disabled 判断。
- 从实际后端导出 OpenAPI 并重新生成 Dart；移除 disabledAt/active、regrant、includeInactive。`CustomerUserWritePatch` 继续作为生成类型窄子类表达三态，仍调用生成 POST/PUT/DELETE，不增加 raw HTTP。
- APP `customer_models.dart` / repository / codec / `customer_user_access_section.dart` 去除三态和重授；只保留有效关系，接线共用日期时间选择器。共用选择器只增加下界能力，不另建相似组件。
- 对应测试与 test-plan 同步到新合同；旧断言不得继续要求“人工撤销保留”“重授原行”“三态名单”。本次计划变更使旧计划 APPROVE 失效，后续按新计划重新审查。
