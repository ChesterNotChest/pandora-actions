# Proposal

> **范围收敛（2026-11-21）**：本变更的规格侧（`backend--notification` 与 `standard--backend-data-model-common` 的通知部分 delta）已由 `align-task-department-organization-permissions`（PR #87）承载并合入 dev；按其《分工建议》本变更为 **C：通知与权限关联修正** 的纯实现变更，原 delta 目录已移除，归档时不再重复合并 delta。规格依据以 PR #87 变更目录为准。

## Why

人员组织位置、负责人任命或在职状态变化后，既有通知—人员收件关系仍按「发布时快照 + 失权脱敏放行」读取：失权者还能看到脱敏历史，新合格者看不到本应有的事件。修正编排需要一个统一入口在编排末位补齐并派生收件资格，读取与处理授权需要分离。

## What Changes

- 通知收件资格改为按「纯资源查看权限判断 ∩ 事件类型细筛 ∧ 本人未删除收件关系」派生，不新增资格标记列或加列迁移；覆盖任务与日志。
- 统一列表、total、未读、详情与标读资格：资格不符的历史通知不再脱敏放行，而是从列表、未读与详情中剔除；读取授权与处理授权（待处理筛选、处理入口）分离。
- 新增修正编排末位的统一收件刷新入口：幂等，为新合格者补齐缺失关系，不复活个人删除，不改写已读与共享处理历史，跳过归档目标，不产生新事件；负责人顺延与审核资格重算不在通知模块实现。
- 归档边界：归档任务不进入自动处理、不刷新收件关系、不产生通知、不补投历史；通知查询只用普通资源权限。
- BREAKING（对既有规格语义）：移除「历史通知不补发且按当前目标权限脱敏」「查看型通知沿用原子发布和当前目标脱敏」中的失权脱敏放行与不补发回退，改由派生资格与修正补齐承接。

## Capabilities

### New Capabilities

（无）

### Modified Capabilities

- `backend--notification`: 读取授权统一为派生资格并清除脱敏/历史放行回退；新增修正编排末位的统一收件刷新入口与派生资格规则；未读统计与组合筛选口径随之调整。
- `standard--backend-data-model-common`: 通知收件关系保留个人历史、资格派生不落列、修正补齐不复活个人删除。

## Impact

- `pandora_server`：TaskNotificationService（读路径统一与脱敏清除）、新增派生资格组件与修正刷新服务、NotificationRepository/NotificationUserRepository 查询、RelationLifecycleService 与离职级联的触发接入、CommentRepository/TaskRepository/JournalRepository 少量只读查询。
- 存量测试：失权脱敏断言改为资格拒绝断言；未读统计口径用例调整。
- 数据库：无迁移。
