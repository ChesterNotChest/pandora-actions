# Tasks

> **2026-10-17 范围收缩**：认证（登录、凭据、会话、频控、引导管理员）与权限矩阵
> （`role_permission` 建表 + 种子 + 判定服务）不属于本分支，已整体移出；两个模块
> 对它们只接空壳接口。见 design.md D1 与 `QUESTIONS.md` 的 Q-78。

## 1. 数据与公共前置

- [x] 1.1 `pom.xml` 增加 `spring-security-crypto`（只取 BCrypt）
- [x] 1.2 迁移 `V2__business_schema.sql`：`app_user` 与 `ai_report` 两张表（不含 `role_permission`）
- [x] 1.3 `LogicalRepository`：只读写、不继承 `CrudRepository`
- [x] 1.4 `AccountStatus` 与 `Position` 枚举（含层级与 JPA 转换器）

## 2. 空壳接缝（替代原「权限判定前置」，见 design.md D1）

- [x] 2.1 `PrincipalResolver`：把一次请求换成服务端用户
- [x] 2.2 `DevPrincipalResolver`：请求头 `X-Dev-Username`，缺省读配置，解析不到即 401，不自动建账号
- [x] 2.3 `AccessPolicy`：查看 / 增改 / 管理员三个判定点
- [x] 2.4 `DevAccessPolicy`：一律放行，权限模块就位后替换
- [x] 2.5 `AuthInterceptor` 只做换身份与塞属性
- [ ] 2.6 由 `backend--role-permission` 提供 `AccessPolicy` 实现（不在本分支）

## 3. 用户模块（`backend--user`）

- [x] 3.1 `User` 实体与 `UserRepository`（含口令散列的唯一入口）
- [x] 3.2 `UserDtos` / `AuthDtos`（只剩本人改密形状）/ `PageResult`
- [x] 3.3 `UserService`：录入（初始口令一次性交付）、变更、离职、在岗计数、列表与详情
- [x] 3.4 `UserService`：本人改密（核验当前口令）与管理员重置口令
- [x] 3.5 控制器：`UserController`、`ProfileController`
- [ ] 3.6 登录 / 退出 / 管理端准入（移出本分支，认证模块负责）

## 4. AI 分析报告模块（`backend--ai-report`）

- [x] 4.1 `AIReport` 实体与 `AIReportRepository`
- [x] 4.2 `AIReportDtos`：报告读取形状（含缺席与失败的区分）
- [x] 4.3 `AiSchemas`：固定键集合、类型、非空、要点结构与长度上界
- [x] 4.4 `ExternalModelClient`：OpenAI 兼容调用、只取 `content`、未配置或失败即抛错
- [x] 4.5 `JournalContentSavedEvent`：日志模块发布、报告模块接收的跨模块合同
- [x] 4.6 `ReportAttemptLog`：最近一次生成尝试的结果
- [x] 4.7 `InsightService`：事件触发、上下文组装、输出校验、人日唯一写入、过时结果不覆盖
- [x] 4.8 `AIReportController`：报告读取

## 5. 配置与契约

- [x] 5.1 `application.yml`：`pandora.dev-principal` 与 `pandora.ai`
- [x] 5.2 `.env.example` 补齐对应键
- [x] 5.3 刷新 `pandora_server/openapi.json`
- [ ] 5.4 刷新 `pandora_actions/openapi/openapi.json` 与重生成 Dart 客户端（需 Flutter 3.47.5）

## 6. 回归与收口

- [x] 6.1 用户模块测试：口令入口、人员生命周期、在岗计数、改密与重置
- [x] 6.2 空壳接线测试：判定拒绝时服务层如实抛出（`DenyingAccessPolicy`）
- [x] 6.3 报告模块测试：固定键校验、不降级、人日唯一、过时结果不覆盖、缺席与失败可区分
- [x] 6.4 `./mvnw test` 通过（67 项）；端到端冒烟 33 项通过
- [x] 6.5 `QUESTIONS.md` 登记 H 组缺口
- [ ] 6.6 归档本变更
