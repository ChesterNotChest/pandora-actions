# Proposal

## Why

现有服务实现和辅助类大量平铺，未按领域目录落实既有 Service/Module 分层。本轮按用户明确的 `XxxModule/` 目录含义归位现有文件，并保持已合入业务行为。

## What Changes

- B：组织、人事与通用权限。
- UserDepartmentModule/ 对应 backend--user-department；UserTeamModule/ 对应 backend--user-team；RolePermissionModule/ 对应 backend--role-permission；跨领域窄事实放 shared/organization，启动判定放 shared/。
- 每个现有文件的源路径、唯一目标和保留职责见 design.md。优先整文件搬移，只提取必要门面，不新增汇总 Module 类或逐方法实现文件。
- 同步本分工全部仓储和测试的领域子目录，唯一源/目标及 SPEC 归属见 design.md 第4节；仓储/测试只移动，不提取门面；同步包引用、事务入口及真实业务测试接线；本轮只交付计划，review暂缓，实施检查保持未勾选。

## Capabilities

### New Capabilities

无。

### Modified Capabilities

无新增业务需求。直接遵照现行主规格及用户确认的目录含义，使用 `skip_specs: true`，不另写一份业务SPEC。权威基础规格已直接澄清 `XxxModule/` 指目录/Java包。

## Impact

- 生产文件范围：design.md 的逐文件最终去向表及明确列出的取数/门面增量。
- 共享边界：提供方负责本表文件及机械引用迁移，消费者负责领域调用接线，同批形成可编译提交；E串行收尾。
- API路由、JSON/DTO载荷、权限矩阵、业务状态、数据库和迁移保持；Java包/构造器及测试配置按新路径适配。
