# Proposal

## Why

`pandora_server` 目前只有基础设施骨架（分层目录、统一响应体、全局异常处理、健康检查、Flyway 链路），**没有一张业务表、没有一个业务接口**。本分支负责的两个后端部分 —— 用户模块与 AI 分析报告模块 —— 在规格库中已定案（`backend--user`、`backend--ai-report`），排期把它们放在 W1–2 与 W3–4，现在是让这两份规格落到代码上的时点。

## What Changes

**用户模块（`backend--user`）**

- 新增 `app_user` 表与 `User` 实体：登录名、口令散列、姓名、年龄、职位名、电话号码、MBTI，加逻辑删除标记与生命周期时间列。
- 新增职位集合与层级（管理员 = 创始人 > 部门老总 > 团队长 > 员工），管理员与创始人保持两个独立取值。
- 新增口令写入的唯一仓储入口：散列转换与持久化收在一处，人员建立、引导创建、本人改密、管理员重置四条路径都经它。
- 新增认证链路：登录（登录失败对外只呈现统一结果）、会话凭据（服务端可撤销、有绝对有效期）、退出、本人改密、管理员重置。
- 新增登录失败频控与防护：按账号与来源两个维度计数，阈值/窗口/延迟由部署配置，防护有有效期与恢复上限，不改账号状态。
- 新增认证可观测计数与安全日志（不含凭据）。
- 新增人员生命周期：管理员新增（初始口令由系统生成、一次性交付）、变更、离职（`DISABLED`，不物理删除）、在岗人数计数。
- 新增人员列表与详情的分页读取，按 `user` 资源的查看与增改准则放行。

**AI 分析报告模块（`backend--ai-report`）**

- 新增 `ai_report` 表与 `AiReport` 实体：持有者、报告日期、固定键 JSON 内容，加逻辑删除标记与生命周期时间列。
- 新增外部大模型客户端：OpenAI 兼容端点、只取 `content` 不取思维链、未配置或失败一律抛错。
- 新增固定键集合与输出校验：`portrait` / `recentAdvice` / `careerAdvice` 三键，非空、要点结构与长度上界，集合外的键一律拒绝，不部分写入。
- 新增报告生成链路：由日志变动后的事件触发、组装上下文、校验输出、按「持有者 + 日期」唯一写入；过时的生成结果不覆盖新原文对应的报告。
- 新增报告读取：按 `airp` 的查看准则判定，显式区分缺席、拦截与生成失败。
- **明确不降级、不建旁路**：不提供「关闭 AI」或「使用模拟数据」一类的开关。

**跨模块前置（为让上述两个模块可运行而落地，归属见 design.md 决策 D1）**

- 新增 `role_permission` 表与判定服务：按「职位名 — 权限实体名」的对应关系判定，准则 `mng/hie/slf/crt/stp` 收敛在一处，无下级时 `hie` 退化为 `slf`，下级依职位层级判定。
- 新增只读基类 `LogicalRepository`：不继承 `CrudRepository`，数据访问层因此没有物理删除可调。

**不属于本分支**

- 部门、团队、用户—部门、用户—团队、任务、任务—用户、日志、日志—任务、目标各表及其模块（他人负责）。故用户资料**不返回**部门与团队归属，日志模块未接入时报告生成没有发布者 —— 两者均已在 `QUESTIONS.md` 登记。

## Capabilities

### New Capabilities

无。

### Modified Capabilities

无。

两份主规格（`backend--user`、`backend--ai-report`）的**要求本身不变**：本变更把已有要求实现成代码，不新增、不放宽、不删改任何一条要求，故 `.openspec.yaml` 置 `skip_specs: true`。实现中暴露的规格缺口一律登记到仓库根 `QUESTIONS.md`，不在本变更里自行补规则。

## Impact

- **代码**：`pandora_server/src/com/pandora/server/{schema,repositories,services,requests,controller,tests}` 六个目录新增文件；`pom.xml` 增加 `spring-security-crypto`（只取 BCrypt，不引整套 starter-security）。
- **数据库**：新增迁移 `V2__business_schema.sql`（`app_user`、`role_permission`、`ai_report` 三张表）与 `V3__seed_role_permissions.sql`（权限矩阵 70 行）。`V1__baseline.sql` 不动。
- **接口**：新增 `/api/auth/**`、`/api/profile/**`、`/api/admin/users/**`、`/api/ai/report` 下的接口，`pandora_server/openapi.json` 与 `pandora_actions/openapi/openapi.json` 两份契约快照随之刷新，生成的 Dart 客户端同步重生成。
- **配置**：`application.yml` 新增 `pandora.session`、`pandora.login-guard`、`pandora.bootstrap-admin`、`pandora.ai` 四组配置；`.env.example` 补上对应键。
- **部署**：外部大模型端点、模型名与密钥仍走部署期环境变量，不进镜像、不落版本库。
