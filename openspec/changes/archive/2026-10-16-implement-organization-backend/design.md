# Design

> 2026-10-17 范围收缩说明：以下保留归档时的历史记录，不代表当前实现。当前仅实现部门、团队、用户—部门关系三个模块；已撤下外部用户/用户—团队表迁移、实体、仓储及职位转换器，权限复用 dev，认证与外部事实通过窄接口取得，未接入时明确拒绝。组织自有建表迁移为 V7/V8/V9，V11 仅将组织表的外部用户引用扩为 BIGINT。


## Context

见 `proposal.md` 的 Why：三张组织表的合同已确认，服务端只有骨架。

影响做法的事实：

- 服务端是 Spring Boot 4.1.1 / Java 17，非标准源码布局（`src/com/pandora/server/{controller,services,repositories,schema,requests,tests}` 平级），表结构只由 Flyway 迁移演进，`ddl-auto: validate` 会在实体与表不一致时让启动失败
- 现有代码只有基础设施：`ApiResponse`、`GlobalExceptionHandler`、`OpenApiConfig`、`AdminWebConfig`，零实体、零业务表、零业务接口
- 既有测试是 `@WebMvcTest` 风格，不连数据库；CI 的 `backend` 检查是 `mvn verify`，测试必须能在无 MySQL 的机器上通过
- 岗位权限的权威矩阵已经以「职位名 — 权限实体名」的配置形式确认（`backend--role-permission`，需求文档表 3-14 给出 70 条初始化数据）
- 本规格消费的三类外部事实 —— 用户存在与职位、权限配置、团队成员关系 —— 分别属 `backend--user`、`backend--role-permission`、`backend--user-team`，这三个模块当前都没有代码

## Goals / Non-Goals

**Goals:**

- 三张本表的表结构、实体、仓储、服务与接口到位，规格中每条 `NOT_FOUND` / `FORBIDDEN` / `VALIDATION_FAILED` / 幂等场景都有可执行的分支
- 部门数与团队数从各自表真实计数取得，供 `frontend--admin-home` 直接使用
- 每张表一个实体文件与一个仓储文件；仓储层不暴露物理删除
- 三模块的接口面进入 `openapi.json`，成为两端客户端的唯一真相来源

**Non-Goals:**

- 不改 `standard--*` 与 `procedure--*` 的任何要求，不引入新框架
- 不实现登录、会话、认证；不实现 `user_team`、`task_user`、`journal_task` 的关系维护接口
- 不实现管理端页面，不为页面做推测性字段
- 不新建统计表、缓存快照或汇总实体

## Decisions

### D1 三张跨模块表本轮建表，并登记归属歧义

`department.leader_id`、`team.leader_id` 与团队成员关系分别要求校验用户存在、判定职位权限、校验部门一致性；这三件事没有对方事实就无法成立。三类处理方式被考虑过：

1. **只建本表，外部事实留空** —— 结果是 `NOT_FOUND`、`FORBIDDEN`、`VALIDATION_FAILED` 三条分支永不触发，规格被静默削弱，且 `FORBIDDEN` 的缺失会让任何调用者都能改组织关系
2. **用桩数据或绕过判定** —— 与项目「宁可不打通，也不以假数据或旁路方式绕开」的原则直接冲突
3. **建表并只实现本模块所需的读取能力**（选中）

选中项的范围被刻意压到最小：建 `app_user`、`role_permission`、`user_team` 三张表，并只提供「用户是否存在与职位」「按配置解析放行准则」「某用户是否仍是某部门下属团队的负责人或成员」这三种查询。三个模块的写入、登录、关系维护接口都不在本变更内。

代价是迁移编号与他人分支存在竞争（`V2`～`V7` 中三张属别人），这一点已在 `QUESTIONS.md` 登记，不靠约定掩盖。

### D2 跨模块事实走窄接口，不直接读对方的表

三模块调用外部事实一律经 `services/` 下的窄接口（用户事实、权限判定、团队成员事实），实现类是本变更的最小提供者。这样做的理由不是「以后可能换实现」，而是当前这条边界确实存在：对方模块落地后，替换点是三个类，而不是散在各服务里的 SQL。跨域调用落在实现层，符合 `standard--backend-server-foundation` 的「跨领域调用走实现层」。

备选是让 `DepartmentService` 直接注入对方的 `Repository`。否决：那会让「谁拥有这张表」在代码里消失，本变更的边界也随之消失。

**三张本表之间不走窄接口。** 部门、团队、用户—部门是本变更的同一个交付单元，`TeamService` 因此直接调用 `DepartmentService` 与 `UserDepartmentService`（对方没有 `Module` 时调其 `Service`，服务端基础规范允许），`DepartmentService` 与 `UserDepartmentService` 之间不存在环：团队成员事实被抽成 `TeamMemberFacts` 端口，由只依赖仓储的实现提供，环由此断开。

### D3 当前操作者经显式接缝取得，并标为待替换

接口需要「当前操作者」，而认证链路属 `backend--user` 且尚未实现。考虑了三种处理：

1. 默认放行 —— 权限判定变成永远成立，等于没有权限
2. 不做接口层 —— 模块无法被调用，`openapi.json` 仍是空契约
3. **经一个显式的当前操作者接缝读取身份**（选中），接缝默认实现从请求头读取用户标识，并解析该用户的职位

选中项不假装已认证：接缝的名字、文档与 `QUESTIONS.md` 条目都写明它只是身份来源的占位。它取不到身份时返回 `UNAUTHENTICATED`，与「已认证但无权」的 `FORBIDDEN` 保持可区分；凭据校验、会话与令牌仍属 `backend--user`，本变更不实现它们。这是这一处取舍的代价：接口在认证落地前不可对外暴露。

### D4 权限判定读配置，不在代码里写分支

放行准则从 `role_permission` 取「职位 + 资源 + 操作 → 前缀」的记录，再按 `mng` / `hie` / `slf` / `crt` / `stp` 的语义与调用方提供的资源事实判定。部门与团队的 `crt` 判据取负责人 id（`backend--role-permission` 明确「部门与团队比较负责人」）。

另外两条同时成立的操作边界写在本模块，不退化成配置：部门创建只放行管理员与创始人（`edit:dept` 合并了增改，故必须在服务层另加创建边界）；团队改属一律拒绝。

### D5 门面与模块的拆分

`DepartmentService`、`TeamService`、`UserDepartmentService` 是门面，也是 `controller` 的唯一入口，事务与权限判定标注在门面公开方法上。只有 `DepartmentService` 的删除需要同时改两张表（部门 + 下属团队），逻辑复杂度不足以再拆 `Module`，故三处均以 `Service` 兼作实现。这样与 `standard--backend-server-foundation` 的「不复杂时可以不拆」一致，避免为对称而造空的 `Module`。

### D6 接口前缀、分页形状与错误码

统一前缀 `/api/<资源复数>`（`/api/departments`、`/api/teams`、`/api/user-departments`）。分页形状固定为 `items` / `page` / `size` / `total` / `hasNext`，`page` 从 1 起，默认 `size` 为 20；`hasNext` 是分页结束判据，客户端不需要猜条数。排序以「名称升序 + 主键升序」兜底，保证跨页不重不漏。

错误码只使用错误族中已有的 `VALIDATION_FAILED`(400)、`FORBIDDEN`(403)、`NOT_FOUND`(404)、`INTERNAL_ERROR`(500)；重复组织名不映射为 `STATE_CONFLICT`（三张表都没有名称唯一键）。

**失败的产生与呈现分开。** 服务层抛 `BusinessException`（错误码 + 文案 + 字段），由 `GlobalExceptionHandler` 一处映射到 HTTP 与 `ApiResponse`；服务层不构造响应体。错误码枚举与业务异常放在 `requests/` 而不是 `services/`：它们描述的是对外响应的形状，不是一条业务规则。请求形状问题（参数类型不合法、缺参数、请求体不可解析）也归入 `VALIDATION_FAILED`，不落到兜底的 500 —— 那是把「客户端发错了」报成「服务端坏了」。

**字段校验先于授权。** 缺少必填字段是「请求不成立」，与身份无关；带着完整请求的无权者一定拿到 `FORBIDDEN`。这样同一份请求不会因调用者身份而得到两种不同的错误类别。

### D7 逻辑删除贯穿到仓储层

三张表都带 `status` 枚举，删除一律置 `DISABLED`。仓储层只声明查询与 `save`，不声明 `delete*` 方法；部门删除的级联在服务层以「查出下属团队 → 逐个 `save` 为 `DISABLED`」表达，一次事务提交。

### D8 测试不连数据库

沿用既有 `@WebMvcTest` 与新增的纯单元测试（Mockito 模拟仓储与外部事实接口），覆盖：成功路径、权限拒绝、对象不存在、字段校验、幂等。CI 的 `mvn verify` 因此在无 MySQL 环境下也能通过。数据库行为（迁移可重放、`validate` 通过）以迁移脚本本身与本地手工启动验证，不由单元测试冒充。

### D9 一致性校验放在写入路径

- 创建/修改团队：校验 `deptId` 对应部门存在、`leaderId` 对应用户存在，且负责人已有该部门的用户—部门关系（不一致返回 `VALIDATION_FAILED`）
- 维护用户—部门关系：移除前检查该用户是否仍是该部门下属任一团队的负责人（读本模块表）或成员（读团队成员事实），命中则返回 `VALIDATION_FAILED`
- 校验失败不预写、不回滚已写内容：判定全部在写入之前完成

### D10 实体映射与列形状保持一致

`ddl-auto: validate` 会在启动时比对实体与真实表，类型不一致不是警告而是启动失败。故：

- 主键与外键列在库里是 `INT UNSIGNED`，实体一侧用 `Integer`：MySQL 驱动把 `INT UNSIGNED` 上报为 JDBC 的 `INTEGER`，用 `Long` 会期望 `BIGINT` 而校验不过
- 落在库里的受控取值为 MySQL `ENUM`，实体一侧声明等价的 `columnDefinition`：驱动把 `ENUM` 上报为 `CHAR`，不声明就会与期望的 `VARCHAR` 不符
- 职位名落库是中文（管理员、创始人…），枚举名是 ASCII，两者由自带转换器对应；权限准则与操作则解析权限实体串得到，不单独落列，免得同一事实有两个来源

### D11 依赖投影只映射需要的列

`AppUser`、`RolePermission`、`UserTeam` 是依赖投影，只映射组织模块真正会读的列。少映射一列，就少一处与他人表结构演进的耦合；多映射的列不会让代码更完整，只会让替换点更大。三个投影都不提供写入入口 —— 组织模块不改别人的表。

### D12 权限判定失败时拒绝并显式报错

配置缺失、权限实体串形态不可解析、或同一「职位 × 资源 × 操作」出现两个准则时，判定抛 `INTERNAL_ERROR` 并写错误日志。不默认放行（那等于没有权限），也不静默拒绝（那会让人以为权限被正确校验过）。两个准则并存时尤其不能按记录顺序取第一个 —— 顺序决定权限等于没有权限。

## Risks / Trade-offs

- **迁移编号竞争** → 已登记 `QUESTIONS.md`；建议由团队一次性给 12 个模块分配版本号段，本变更的 6 个脚本可整体改名
- **身份来源未认证** → 接缝集中在一处并在文档与 `QUESTIONS.md` 标注；替换点单一，代价是当前接口不可直接对外暴露
- **`user_team` 的成员一侧依赖** → 若对方表不可用，一致性校验会退化为只查负责人；已登记，不静默削弱
- **接口面为新固定契约** → 前端页面尚未实现，字段可能在页面接入时调整；已把形状写在主规格的新增要求里，改动会留下可见差异
- **`@WebMvcTest` 无法覆盖真实 SQL** → 单元测试通过不等于数据库行为正确；数据库侧以手工启动 + `validate` 验证，并在 tasks 中单列，避免把两者混为一谈

## Migration Plan

1. 迁移脚本按 `V2`～`V7` 顺序新增，不改动 `V1__baseline.sql`
2. 在空库上启动服务，确认脚本全部执行、`flyway_schema_history` 记录成功、`ddl-auto: validate` 通过
3. 回滚策略：本变更为纯新增（新表 + 新接口），旧行为未改动；回退即切回上一提交，遗留的新表不影响既有端点
4. 合并回 `dev` 前先解决迁移编号与跨模块提供者的重叠

## Open Questions

无。设计层未决事项已在 `QUESTIONS.md` 登记为待团队确认的所有权与编号问题，它们不改变本变更的做法与任务分解。
