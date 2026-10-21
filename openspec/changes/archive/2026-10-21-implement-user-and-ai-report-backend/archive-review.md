# implement-user-and-ai-report-backend 归档复核（2026-10-21）

## 结论

归档。schema 为 `spec-driven`，`.openspec.yaml` 声明 `skip_specs: true`，没有 delta spec；本变更把既有 `backend--user`、`backend--ai-report` 合同落成实现，不修改主规格。归档只整理记录，不代替新的产品验收或逐场景测试审计。

基线：worktree `21f1877`（dev，包含 `3158b61`）。后端既有证据：3158b61 工作树完整后端 771 项，失败 0、错误 0、跳过 0；真实模型 opt-in 验收记录在同批证据中，`sameReportId=true`。本轮只读引用，没有重跑大套测试。文中 `.cache/...` 证据路径相对主仓库 `E:/AI/pandora-actions`，不是本 worktree 根。

## 旧合同与当前真源

本变更没有 delta 文件。以下“旧合同”指 proposal/design 起草时的边界；当前主规格是较新真源。

| 旧提案/设计中的边界 | 当前合同 | 处理 |
|---|---|---|
| 认证（登录、退出、管理端准入、会话、频控、引导管理员）移出本分支 | `backend--user` 现承载登录失败统一结果、账号/来源频控、会话撤销、首次登录与准入边界；`backend--role-permission` 承载管理端职位准入 | 3.6 按移交收口；不计作本分支代码，但当前合同与测试已交付 |
| 报告只有首次生成与固定三字段 | `backend--ai-report` 现已加入既有报告单一修订工具、合并后全字段校验、尝试持久化、中断租约恢复、日志引用上下文与修订核验 | 以当前主规格为准；旧的“只做首次生成”描述是历史边界，不覆盖新合同 |
| 权限矩阵建表/种子/判定不在本分支 | 本分支只消费 `backend--role-permission` 的 `PermissionService` 与 `role_permission` | 保持；对应 `PermissionMatrixSeedTest`、`RolePermissionMysqlTest` 等在全量中通过 |
| `./mvnw test` 含 MySQL 档 110 项 | 3158b61 的完整后端 771 项，真实 MySQL、零跳过 | 6.5 的历史数字保留；以 771 项为当前收口证据 |

受影响的当前主规格：`openspec/specs/backend--user/spec.md`、`backend--ai-report/spec.md`，并消费 `backend--role-permission/spec.md`。`backend--ai-report/test-plan.md` 属父任务维护范围，本轮未改；`backend--user` 没有现存主 test-plan，本轮未新建整份台账，避免把任务勾选冒充逐场景覆盖。

## 逐项收口

### 3.6 认证移交

`AuthController`（`/api/auth/login`、`/api/admin/auth/login`、`/api/auth/logout`）、`AuthService`、`AuthSessionService`、`BootstrapAdminRunner`、`LoginAttemptGuard` 已存在；对应 `AuthControllerTest`、`AuthServiceTest`、`AuthSessionServiceTest`、`BootstrapAdminRunnerTest`、`LoginAttemptGuardTest` 在 771 项全量中通过。`backend--user` 主规格已包含这些合同。任务清单把 3.6 标为移交完成，而不是把认证代码算作本分支实现。

### 6.7 归档

2026-10-21 执行 `openspec archive implement-user-and-ai-report-backend --skip-specs --yes`，目标 `openspec/changes/archive/2026-10-21-implement-user-and-ai-report-backend/`。

### 其余已勾任务的总体验证

| 范围 | 证据 |
|---|---|
| 用户模块 | `UserServiceTest` 50、`UserControllerTest` 8、`UserActiveCountTest`/`UserActiveCountHttpTest`、`PasswordContractTest` 8、`PasswordPolicyBoundaryTest` 2、`UserSearchSqliteTest` 7、`UserAgeHttpBoundaryTest` 7、`UserAffiliationSqliteTest` 2 |
| 权限矩阵接线 | `PermissionEvaluatorTest` 6、`PermissionMatrixSeedTest` 1、`RolePermissionMysqlTest` 4、`UserTaskActorFactsTest` 7 |
| 报告模块 | `AIReportControllerTest` 3、`AiSchemasTest` 24、`InsightServiceTest` 51、`ExternalModelClientTest` 7、`ExternalModelClientTraceTest` 2、`ReportAttemptLogTest` 8、`ReportReadRecoveryMysqlTest` 1、`ReportJournalContextTest` 5、`ReportWriteMysqlTest` 8、`ReportRevisionRealModelTest` 1 |
| 全量 | `.cache/report-revision-evidence/full-backend-summary.json`：771 tests / 0 failures / 0 errors / 0 skipped，exitCode 0；`full-suite-real-model-result.json` 与 `final-observed-model-result.json` 证明真实模型 opt-in 修订返回同一报告标识 |
| 契约 | 当前 `pandora_server/openapi.json` 与 `pandora_actions/openapi/openapi.json` SHA256 同为 `3C41595033DEA82322CC0127653832C90096A21AA408BE01DB4827353948D413`；生成客户端由 `a341eda` 同步 |

## 未覆盖与边界

- 771 项全量通过是回归证据，不等于每条 Scenario 都有独立断言；本复核只对未勾项和主要测试类做映射，没有重写主 test-plan。
- 真实模型证据只证明本机显式 opt-in 的那次修订被接受并保持同一报告标识，不证明生产模型可用性、线上配置或部署。
- 未执行发布构建、部署、Jenkins 或外部 CI 追踪；未读取密钥。
- 未修改 `backend--ai-report` 主规格或主 test-plan，未修改 `frontend--field-ai` 主规格或台账。

## 归档动作

目标：`openspec/changes/archive/2026-10-21-implement-user-and-ai-report-backend/`。本目录没有需要改写的相对链接；作者原文、历史证据和 `.openspec.yaml` 原样保留。
