# Tasks

本变更的完成勾选仅代表 SPEC 整理与校验完成，不代表业务代码已实现。后续 apply 须另列实现任务。

## 1. 迁移记录与边界

- [x] 1.1 对照 10 月 9 日需求、既有规格及 QUESTIONS.md，编写 design.md 的条款映射与悬置项索引；核验八张表和用户确认的前端边界均有记录。
- [x] 1.2 编写八份新增表规格和六份既有规格 delta；执行 openspec validate migrate-odyssey-business-specs --strict --json 确认通过。

## 2. 主规格同步

- [x] 2.1 同步八份 backend-- 表规格；检查每张指定表各有一份主规格且不存在 ADDED 等 delta 标题。
- [x] 2.2 将后端按表、前端按页面及非业务排除规则同步到 code-style；核验原有要求与关系说明保留。
- [x] 2.3 移除 data-model、personnel-management、ai-insight 的已迁出条款并更新 Purpose；删除完全迁出的 access-control、job-title 主规格，核对条款映射及未迁出块的原文。

## 3. 整体检查

- [x] 3.1 核对权限矩阵各格与旧主规格一致，检查未分配表、非业务规格、历史归档、QUESTIONS.md 和业务代码均未改动。
- [x] 3.2 执行 OpenSpec 全库严格校验和 git diff --check，确认全部通过，并向用户报告迁移范围及涉及的悬置项。

## 4. 表模块详细设计与提交准备

- [x] 4.1 补齐八张表必要的模块职责、关联键、读写约束及报告生成合同；核对确认需求与悬置项，不重复已有充分表述。
- [x] 4.2 清退已被 backend-- 吸收的散落要求，更新对应 delta、proposal 与 design；检查未吸收要求保留及主规格与 delta 一致。
- [x] 4.3 修正 pre-commit 对旧 capability 的 delta 判据；验证新增无前缀被拒、既有规格 delta 放行等场景，保持钩子执行位与 LF。
- [x] 4.4 执行 OpenSpec 全库严格校验、范围与迁移完整性检查、暂存区空白检查，确认可正常提交。

## Workflow follow-up

- 使用仓库钩子正常提交本次 SPEC 变更，提交信息遵循 NEW / AMEND / FIX 中文条目格式。
- 后续业务实现使用单独的实现任务；本变更不执行 Java/Dart 业务实现或部署。
