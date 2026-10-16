# Tasks

## 1. 数据与公共前置

- [ ] 1.1 `pom.xml` 增加 `spring-security-crypto`（只取 BCrypt）
- [ ] 1.2 迁移 `V2__business_schema.sql`：`app_user`、`role_permission`、`ai_report` 三张表
- [ ] 1.3 迁移 `V3__seed_role_permissions.sql`：按权威矩阵逐行转写 70 行
- [ ] 1.4 `LogicalRepository`：只读写、不继承 `CrudRepository`
- [ ] 1.5 `AccountStatus` 与 `Position` 枚举（含层级与 JPA 转换器）

## 2. 权限判定前置（见 design.md D1）

- [ ] 2.1 `PermissionEntity` 三段式值对象与解析
- [ ] 2.2 `RolePermission` 实体与 `RolePermissionRepository`
- [ ] 2.3 `AccessTarget` 资源事实
- [ ] 2.4 `PermissionService`：`mng/hie/slf/crt/stp` 求值、无下级退化、查不到即拒绝
- [ ] 2.5 配置唯一性与冲突检测（同一职位资源操作只对应一个准则）

## 3. 用户模块（`backend--user`）

- [ ] 3.1 `User` 实体与 `UserRepository`（含口令散列的唯一入口）
- [ ] 3.2 `UserDtos` / `AuthDtos` / `PageResult` 接口形状
- [ ] 3.3 `SessionRegistry`：签发、解析、撤销、绝对到期
- [ ] 3.4 `LoginAttemptGuard`：账号与来源两维计数、防护有效期与上限
- [ ] 3.5 `AuthMetrics`：认证与防护计数 + 不含凭据的安全日志
- [ ] 3.6 `AuthService`：登录（统一失败）、管理端登录（准入）、退出、本人改密、管理员重置
- [ ] 3.7 `UserService`：新增（初始口令一次性交付）、变更、离职、在岗计数、列表与详情
- [ ] 3.8 `BootstrapRunner`：首个管理员由部署配置引导，幂等
- [ ] 3.9 控制器：`AuthController`、`ProfileController`、`AdminUserController`
- [ ] 3.10 `AuthInterceptor` 与 `WebConfig`：身份校验、管理端通道与准入重校验

## 4. AI 分析报告模块（`backend--ai-report`）

- [ ] 4.1 `AiReport` 实体与 `AiReportRepository`
- [ ] 4.2 `AiDtos`：报告读取形状（含缺席与失败的区分）
- [ ] 4.3 `AiSchemas`：固定键集合、类型、非空、要点结构与长度上界
- [ ] 4.4 `AiClient`：OpenAI 兼容调用、只取 `content`、未配置或失败即抛错
- [ ] 4.5 `JournalContentSavedEvent`：日志模块发布、报告模块接收的跨模块合同
- [ ] 4.6 `ReportAttemptLog`：最近一次生成尝试的结果
- [ ] 4.7 `InsightService`：事件触发、上下文组装、输出校验、人日唯一写入、过时结果不覆盖
- [ ] 4.8 `AiController`：按 `airp` 查看准则读取报告

## 5. 配置与契约

- [ ] 5.1 `application.yml` 增加 `pandora.session` / `pandora.login-guard` / `pandora.bootstrap-admin` / `pandora.ai`
- [ ] 5.2 `.env.example` 补齐对应键
- [ ] 5.3 刷新 `pandora_server/openapi.json` 与 `pandora_actions/openapi/openapi.json`
- [ ] 5.4 重生成 Dart 客户端

## 6. 回归与收口

- [ ] 6.1 用户模块测试：口令入口、统一失败、频控与防护、会话撤销、人员生命周期、在岗计数
- [ ] 6.2 权限判定测试：五种准则、无下级退化、查不到即拒绝、冲突检测
- [ ] 6.3 报告模块测试：固定键校验、不降级、人日唯一、过时结果不覆盖、缺席与失败可区分
- [ ] 6.4 `./mvnw verify` 通过
- [ ] 6.5 `QUESTIONS.md` 登记 H 组缺口
- [ ] 6.6 归档本变更
