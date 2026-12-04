# Plan Review

## Review Record

- Change: fix-app-people-tree-and-home-profile
- Reviewer: Codex 父代理，独立审查 DSH 编制的计划。
- Access: read-only；仅写本 review.md。
- Reviewed plan: proposal.md、三个规格增量、design.md、test-plan.md；对照 DepartmentSummary、TaskPermission、PermissionEvaluator、OrganizationHierarchy、人员查找及首页现有实现。
- Invalidation scope: 规格、设计或测试映射的语义变化需重审。
- Scope limit: 计划审查。

## Findings

### Blocking

无。

### 修订核对

- 权限回调已按 viewer/anchor 转换为组织树的 anchor/viewer 顺序，新增上下级与跨部门方向测试映射。
- 集合使用 DepartmentListSummary 的必填 boolean；缺失/错误按格式错误处理，非集合摘要保持独立解析路径。管理端生成模型适配同步列出。
- 根层部门包含受限可见成员时灰显，保留进入动作；现有人员及业务授权不扩张，选人规则不被业务灰度取代。
- 首页真实头像与本人 ID 进入现有“我的”栏，铃铛独立；原问候与新身份入口的规格、文件落点和测试映射齐全。
- 上述具体设计不再列为待用户决策问题。

## Verdict

VERDICT: APPROVE
