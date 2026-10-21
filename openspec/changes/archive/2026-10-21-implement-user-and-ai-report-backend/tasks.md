# Tasks

**2026-10-21 归档复核**：本变更按 21f1877 基线与 3158b61 后端全量证据收口；未勾项逐项核对，证据与旧合同替代关系见 [archive-review.md](archive-review.md)。完整后端 771 项零失败零错误零跳过，真实模型 opt-in 验收记录在同批证据中；不把全量通过当作逐场景证明。

> **2026-10-17 范围收缩**：认证（登录、凭据、会话、频控、引导管理员）与权限矩阵的
> 建表/种子/判定服务不属于本分支；两者分别由认证模块与 `backend--role-permission`
> 负责，本分支只消费。
>
> **2026-10-17 dev 合并**：dev 已落地权限矩阵与日志/目标模块。本分支随之撤掉空壳
> 接口，改接 `PermissionService`，并把报告触发改为 `JournalReportPort`、写入判据改为
> 单条 SQL。见 design.md D1、D3。

## 1. 数据与公共前置

- [x] 1.1 `pom.xml` 增加 `spring-security-crypto`（只取 BCrypt）
- [x] 1.2 迁移 `V7__business_schema.sql`：`app_user` 与 `ai_report` 两张表（不含 `role_permission`；dev 已占用 V2、V4–V6）
- [x] 1.3 `LogicalRepository`：只读写、不继承 `CrudRepository`
- [x] 1.4 `AccountStatus` 与 `Position` 枚举（含层级与 JPA 转换器）

## 2. 权限矩阵接线（见 design.md D1）

- [x] 2.1 `UserFactsAdapter`：把用户表职位名对应到矩阵行名，提供 `UserFactsPort`
- [x] 2.2 控制器从 `Authorization` 取凭据，经 `PermissionService.currentActor` 换身份
- [x] 2.3 服务层按矩阵判定：`user` 的 `view`/`edit` 与 `airp` 的 `view`
- [x] 2.4 人员新增与离职保留本模块的管理员限制（不随矩阵放宽）
- [x] 2.5 删除空壳 `PrincipalResolver`/`AccessPolicy`/`AuthInterceptor` 与 `ApiException`

## 3. 用户模块（`backend--user`）

- [x] 3.1 `User` 实体与 `UserRepository`（含口令散列的唯一入口）
- [x] 3.2 `UserDtos` / `AuthDtos`（只剩本人改密形状）/ `PageResult`（与 dev 同形：`last`）
- [x] 3.3 `UserService`：录入（初始口令一次性交付）、变更、离职、在岗计数、列表与详情
- [x] 3.4 `UserService`：本人改密（核验当前口令）与管理员重置口令
- [x] 3.5 控制器：`UserController`、`ProfileController`
- [x] 3.6 登录 / 退出 / 管理端准入（移出本分支，认证模块负责）—— 已移交并交付：`AuthController`、`AuthService`、`AuthSessionService`、`BootstrapAdminRunner`、`LoginAttemptGuard` 及对应测试；`backend--user` 主规格现承载登录失败统一结果、频控、会话撤销与准入边界。本变更不重复实现，也不把移交项记为本分支代码。

## 4. AI 分析报告模块（`backend--ai-report`）

- [x] 4.1 `AIReport` 实体与 `AIReportRepository`
- [x] 4.2 `AIReportDtos`：报告读取形状（含缺席与失败的区分）
- [x] 4.3 `AiSchemas`：固定键集合、类型、非空、要点结构与长度上界
- [x] 4.4 `ExternalModelClient`：OpenAI 兼容调用、只取 `content`、未配置或失败即抛错
- [x] 4.5 `JournalReportPort`：由 `InsightService` 实现，日志模块提交后调用
- [x] 4.6 `ReportAttemptLog`：最近一次生成尝试的结果
- [x] 4.7 `InsightService`：上下文组装、输出校验、人日唯一写入
- [x] 4.8 `writeIfSourceCurrent`：核验与写入同一条 SQL，过时结果影响 0 行
- [x] 4.9 `AIReportController`：报告读取

## 5. 配置与契约

- [x] 5.1 `application.yml`：`pandora.ai`（不再有开发期身份配置）
- [x] 5.2 `.env.example` 补齐对应键
- [x] 5.3 刷新 `pandora_server/openapi.json`
- [x] 5.4 刷新 `pandora_actions/openapi/openapi.json` 并重生成 Dart 客户端

## 6. 回归与收口

- [x] 6.1 用户模块测试：口令入口、人员生命周期、在岗计数、改密与重置
- [x] 6.2 矩阵接线测试：`user`/`airp` 两列按种子取值判定（`MatrixRolePermissions`）
- [x] 6.3 报告模块测试：固定键校验、不降级、人日唯一、过时结果不覆盖、缺席与失败可区分
- [x] 6.4 真库测试：`writeIfSourceCurrent` 的过时判据与并发收敛（`ReportWriteMysqlTest`）
- [x] 6.5 `./mvnw test` 通过（含 MySQL 档 110 项，零跳过）
- [x] 6.6 `QUESTIONS.md` 登记 H 组缺口
- [x] 6.7 归档本变更—— 2026-10-21 执行 `openspec archive implement-user-and-ai-report-backend --skip-specs --yes`，移至 `openspec/changes/archive/2026-10-21-implement-user-and-ai-report-backend/`。
