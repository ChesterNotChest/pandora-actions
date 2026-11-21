# Proposal

## Why

人员组织位置、负责人任命或在职状态发生实际变化后，既有修正编排只覆盖 `task_user`/`user_team` 等关系失效与查看资格重算；通知—人员收件关系没有对应修正入口——收件关系是发布时刻的快照，事后既不随权限变化失效也不恢复，待处理入口与处理授权因此依赖读时兜底，与「修正应幂等、按当前组织事实重算」的编排目标不一致。

## What Changes

- 新增通知收件关系的统一修正入口：在既有修正编排（关系失效、查看资格重算）之后同事务刷新收件有效标记，幂等、不新建/不删除关系、不改写读态与共享处理状态。
- 收件人判定固化为两步交集：先做目标资源权限判断（请求类另须审核资格），再按事件类型候选集合细筛，最终收件人 = 候选 ∩ 权限。
- 任务/日志收件刷新：目标不可用、收件人离职、失权或失去审核资格时收件置无效；权限恢复且重新满足交集时置回有效；不补发、不结案请求。
- 读取与处理授权：无效收件保留在列表、未读统计与详情（脱敏不变），待处理筛选与详情处理入口排除无效收件；实际处理仍经目标任务既有接口。
- 数据模型：`notification_user` 新增 `delivery_active` 布尔列（V51 迁移，既有行默认有效），刷新只翻转该列，历史读态/删除态/投递时间保留。

## Capabilities

### New Capabilities

（无）

### Modified Capabilities

- `backend--notification`：新增「收件关系修正由统一入口在修正编排末位刷新」「收件人判定为资源权限与事件候选的交集」「事实变化后按当前事实刷新任务与日志收件」「无效收件保留可读但排除待处理」四条 requirement。
- `standard--backend-data-model-common`：新增「通知收件关系保留历史并维护收件有效标记」requirement（V51 迁移、delivery_active、历史状态保留）。

## Impact

- 后端：`pandora_server` 的通知实体/仓储（`NotificationUser`、`NotificationUserRepository`、`NotificationRepository`、`NotificationRepository.filteredInbox`）、新服务 `NotificationDeliveryCorrectionService`、触发接入（`RelationLifecycleService`、`UserDepartureRelationsAdapter`）、若干团队/部门与用户仓储只读方法。
- 数据库：迁移 `V51__notification_delivery_active.sql`。
- 不改变通知 API 形状、事件类型集合与既有脱敏/已读语义；不实现任务负责人顺延与「任务负责人」候选（属另一变更范围，见 QUESTIONS.md）。
