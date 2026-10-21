# Proposal

## Why

`pandora_server` 目前只有基础设施骨架（分层目录、统一响应体、全局异常处理、健康检查、Flyway 链路），**没有一张业务表、没有一个业务接口**。本分支负责的两个后端部分 —— 用户模块与 AI 分析报告模块 —— 在规格库中已定案（`backend--user`、`backend--ai-report`），排期把它们放在 W1–2 与 W3–4，现在是让这两份规格落到代码上的时点。

## What Changes

**用户模块（`backend--user`）**

- 新增 `app_user` 表与 `User` 实体：登录名、口令散列、姓名、年龄、职位名、电话号码、MBTI，加逻辑删除标记与生命周期时间列。
- 新增职位集合与层级（管理员 = 创始人 > 部门老总 > 团队长 > 员工），管理员与创始人保持两个独立取值。
- 新增口令写入的唯一仓储入口：散列转换与持久化收在一处，人员建立、本人改密、管理员重置三条路径都经它。
- 新增人员生命周期：新增（初始口令由系统生成、一次性交付）、变更、离职（`DISABLED`，不物理删除）、在岗人数计数。
- 新增人员列表与详情的分页读取，以及本人资料的读取与修改。
- 新增本人改密（核验当前口令）与管理员重置他人口令（独立端点、新口令一次性交付）。

**AI 分析报告模块（`backend--ai-report`）**

- 新增 `ai_report` 表与 `AiReport` 实体：持有者、报告日期、固定键 JSON 内容，加逻辑删除标记与生命周期时间列。
- 新增外部大模型客户端：OpenAI 兼容端点、只取 `content` 不取思维链、未配置或失败一律抛错。
- 新增固定键集合与输出校验：`portrait` / `recentAdvice` / `careerAdvice` 三键，非空、要点结构与长度上界，集合外的键一律拒绝，不部分写入。
- 新增报告生成链路：由日志模块经 `JournalReportPort` 触发、组装上下文、校验输出、按「持有者 + 日期」唯一写入；提交前核验输入仍是当前原文，过时结果不覆盖新原文对应的报告。
- 新增报告读取：按 `airp` 的查看准则判定，显式区分缺席、拦截与生成失败。
- **明确不降级、不建旁路**：不提供「关闭 AI」或「使用模拟数据」一类的开关。

**跨模块接缝（按 dev 已就位的实现接线，见 design.md 决策 D1）**

- 权限判定直接使用 `backend--role-permission` 的 `PermissionService` 与 `role_permission` 矩阵；控制器从 `Authorization` 取凭据交给它，本分支不设拦截器、不提供开发期身份开关。
- 用户模块反向提供 `UserFactsPort` 的真实实现（`UserFactsAdapter`）：把用户表的中文职位名对应到矩阵行名，供「自己或下级」判定使用。
- 新增只读基类 `LogicalRepository`：不继承 `CrudRepository`，数据访问层因此没有物理删除可调。

**明确移出本分支**

- 认证：登录、退出、管理端准入、会话凭据、登录失败频控、引导管理员。
- 权限矩阵：`role_permission` 建表、种子数据与判定服务（由 `backend--role-permission` 提供，本分支只消费）。

**不属于本分支**

- 部门、团队、用户—部门、用户—团队、任务、任务—用户、日志、日志—任务、目标各表及其模块（他人负责）。故用户资料**不返回**部门与团队归属 —— 已登记 `QUESTIONS.md`。日志与报告的接缝已在 dev 的 `JournalReportPort` 上接通。

## Capabilities

### New Capabilities

无。

### Modified Capabilities

无。

两份主规格（`backend--user`、`backend--ai-report`）的**要求本身不变**：本变更把已有要求实现成代码，不新增、不放宽、不删改任何一条要求，故 `.openspec.yaml` 置 `skip_specs: true`。实现中暴露的规格缺口一律登记到仓库根 `QUESTIONS.md`，不在本变更里自行补规则。

## Impact

- **代码**：`pandora_server/src/com/pandora/server/{schema,repositories,services,requests,controller,tests}` 六个目录新增文件；`pom.xml` 增加 `spring-security-crypto`（只取 BCrypt，不引整套 starter-security）。
- **数据库**：新增迁移 `V7__business_schema.sql`（`app_user` 与 `ai_report` 两张表）。dev 已占用 V2（权限矩阵）、V4–V6（目标与日志），两份 V2 会让 Flyway 启动即失败，故本脚本排到 V7。`V1__baseline.sql` 不动。
- **接口**：新增 `/api/users/**`、`/api/profile/**`、`/api/ai/reports` 下的接口，`pandora_server/openapi.json` 与客户端快照随全量导出一起刷新（含 dev 已就位的路径），Dart 客户端同步重生成。
- **配置**：`application.yml` 只新增 `pandora.ai` 一组配置（身份与权限不再需要开发期开关）；`.env.example` 补上对应键。
- **部署**：外部大模型端点、模型名与密钥仍走部署期环境变量，不进镜像、不落版本库。
