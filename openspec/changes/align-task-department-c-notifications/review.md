# Plan Review

## Review Record

- Change: `align-task-department-c-notifications`（A—E 分工拆分后本变更承载通知与权限关联修正的规格 delta）
- 拆分说明：原 `align-task-department-organization-permissions`（PR #87）已按 A—E 无损拆分为五个独立 change；与拆分前重复的本变更旧版实现工件（曾归档为 `2026-11-22-add-notify-delivery-correction`）已删除，实现层在拆分后的规格上重新走 Anvil 范式。

## 实现验证记录（2026-11-22，PR #89）

对照本变更 specs（backend--notification、standard--backend-data-model-common 通知部分）与实现静态走审 + CI 核实：

- **两步资格派生**：`NotificationDeliveryRules` 集中实现「资源查看 ∩ 事件候选 ∩ 在职 ∩ 本人未删除关系」，列表/total/未读/详情/标读/待处理共用同一谓词（D9），无通知层复制的角色名单。
- **脱敏回退完整退役**：`render` 无 FORBIDDEN 分支，存量失权脱敏断言全部改为资格拒绝断言（D9「完整删除」要求）；旧 `filteredInbox`、pending 的 JPQL 权限过滤、脱敏放行路径均已移除。
- **修正入口**：`NotificationDeliveryCorrectionService.refreshForUser(s)` 幂等补齐（MANDATORY、insert-if-absent、deliveredAt=刷新时刻、不复活个人删除、跳过归档目标），接入 `RelationLifecycleService` 末位、组织停用与离职级联（D8 末位、D13 有界重算）；负责人顺延与审核资格重算不在通知模块实现（D8，B 提供端口）。
- **归档边界**：派生谓词走普通资源权限，无归档 getter 调用；刷新跳过停用目标（D9 归档段）。
- **无加列**：`NotificationMigrationMysqlTest` 断言无 V5x 迁移与资格列（D13）。
- **测试映射**：test-plan.md 已按本变更 Requirement/Scenario 逐项映射到真实测试方法并随 CI（run 44980648042：backend/contract/contract-skeleton/specs/pr-format 全绿）核实勾选；依赖 A/B（responsible_user_id、负责人顺延、部门锚点）的场景仅保留 Coverage note（QUESTIONS Q5/Q6），实现以创建者代理保持谓词与规格语义等价。
- **范围复核**：无越界——统一修正端口（D8 端口面）、组织模型、归档树等均不在本变更实现；QUESTIONS Q7 记录 dev 基线前端失败为跨分工事项。

## VERDICT: APPROVE
