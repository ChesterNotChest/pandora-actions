## 1. 迁移脚本

> 2026-10-17 范围收缩说明：以下保留归档时的历史记录，不代表当前实现。当前仅实现部门、团队、用户—部门关系三个模块；已撤下外部用户/用户—团队表迁移、实体、仓储及职位转换器，权限复用 dev，认证与外部事实通过窄接口取得，未接入时明确拒绝。组织自有建表迁移为 V7/V8/V9，V11 仅将组织表的外部用户引用扩为 BIGINT。


- [x] 1.1 `V2__app_user.sql`：`app_user` 表，含职位枚举与非空姓名，`status` 逻辑删除列，`uk_user_username`
- [x] 1.2 `V3__role_permission.sql`：`role_permission` 表 + 按需求文档表 3-14 插入 70 条矩阵数据，`uk(role_name, permission_entity)`
- [x] 1.3 `V4__department.sql`：`department` 表，`dept_name` 非空、`leader_id` 可空
- [x] 1.4 `V5__team.sql`：`team` 表，`dept_id` 非空（团队归属一个部门）、`leader_id` 可空、`idx_team_dept(dept_id)`
- [x] 1.5 `V6__user_department.sql`：`user_department` 表，`uk(user_id, dept_id)`
- [x] 1.6 `V7__user_team.sql`：`user_team` 表，`uk(user_id, team_id)`
- [x] 1.7 三张本表统一 `status`/`created_at`/`updated_at`，字符集随库（utf8mb4），不落物理外键约束
- [x] 1.8 离线核对：由实体生成 DDL 与迁移脚本的列类型一致（标识列为 `integer`、受控取值回显为 `ENUM`、时间列为 `datetime`、六张表的主键均为自增）
- [ ] 1.9 在有数据库凭据的环境验证：空库启动后脚本按序执行、`flyway_schema_history` 全部 success、`ddl-auto: validate` 通过
      —— 本机 MySQL 不接受现有凭据，此项未执行；1.8 的离线核对覆盖了类型一致性，覆盖不到脚本可执行性

## 2. 部门模块

- [x] 2.1 `schema/`：`Department` 实体与 `RecordStatus` 枚举
- [x] 2.2 `repositories/`：`DepartmentRepository`，只声明查询与保存，不声明物理删除
- [x] 2.3 `requests/`：部门摘要、详情、创建请求、修改请求、分页结果形状
- [x] 2.4 `services/`：`DepartmentService` 门面 —— 创建（限管理员/创始人）、修改（负责人判定）、逻辑删除并级联逻辑删除下属团队、集合读取、详情读取、计数
- [x] 2.5 `controller/`：`DepartmentController` 暴露六个端点，只做接入与组装
- [x] 2.6 字段校验：部门名缺失/非法、负责人标识格式非法 → `VALIDATION_FAILED` 并指明字段
- [x] 2.7 负责人不存在 → `NOT_FOUND`，不写入、不改动已有记录
- [x] 2.8 集合读取：按名称过滤、稳定排序、分页含 `hasNext`、空集合为成功
- [x] 2.9 计数：只计未逻辑删除记录，与集合分页总数一致

## 3. 团队模块

- [x] 3.1 `schema/`：`Team` 实体（含显式 `dept_id`）
- [x] 3.2 `repositories/`：`TeamRepository`，含按部门查询有效团队
- [x] 3.3 `requests/`：团队摘要、详情、创建请求、修改请求
- [x] 3.4 `services/`：`TeamService` 门面 —— 创建（管理员/创始人全局；部门老总限本人负责部门）、修改、逻辑删除、集合读取、详情读取、计数
- [x] 3.5 修改请求携带部门标识 → `FORBIDDEN`（改属一律拒绝，不静默忽略）
- [x] 3.6 创建缺少部门 → `VALIDATION_FAILED`；部门不存在 → `NOT_FOUND`；负责人不存在 → `NOT_FOUND`
- [x] 3.7 负责人不具备团队所属部门的用户—部门关系 → `VALIDATION_FAILED`
- [x] 3.8 越出本人负责部门维护 → `FORBIDDEN`；团队长与员工创建 → `FORBIDDEN`
- [x] 3.9 `controller/`：`TeamController` 暴露六个端点
- [x] 3.10 计数：按团队记录计数，成员关系不重复计数

## 4. 用户—部门关系模块

- [x] 4.1 `schema/`：`UserDepartment` 实体
- [x] 4.2 `repositories/`：`UserDepartmentRepository`，按任一端查询
- [x] 4.3 `requests/`：关系条目、新增请求、新增/移除结果形状
- [x] 4.4 `services/`：`UserDepartmentService` 门面 —— 新增（幂等）、移除（幂等）、按任一端查询
- [x] 4.5 权限：管理员/创始人维护任意部门；部门老总只维护本人负责部门下团队负责人的部门关系；团队长与员工 → `FORBIDDEN`
- [x] 4.6 两端存在性：用户或部门任一不存在 → `NOT_FOUND`
- [x] 4.7 移除破坏团队一致性（仍为该部门下属团队负责人或成员）→ `VALIDATION_FAILED`，关系不变
- [x] 4.8 重复新增、重复移除、移除不存在关系均为成功
- [x] 4.9 `controller/`：`UserDepartmentController` 暴露端点；查询缺两端标识或两端都给 → `VALIDATION_FAILED`

## 5. 跨模块事实的最小提供者

- [x] 5.1 用户事实窄接口：用户是否存在、用户职位名
- [x] 5.2 权限判定窄接口：按「职位 + 资源 + 操作」从 `role_permission` 解析放行准则，并按 `mng`/`hie`/`slf`/`crt`/`stp` 判定
- [x] 5.3 团队成员事实窄接口：某用户在指定部门下属团队中是否仍为负责人或成员
- [x] 5.4 当前操作者接缝：解析操作者用户标识与职位，标注为待认证链路替换
- [x] 5.5 `schema/`/`repositories/`：`AppUser`、`RolePermission`、`UserTeam` 各自一个实体文件与一个仓储文件（依赖投影，只映射需要的列、只读）
- [x] 5.6 归属与替换点写入 `QUESTIONS.md`（Q-78、Q-79）

## 6. 测试

- [x] 6.1 部门：创建成功、非管理员/创始人创建被拒、修改本部门放行、修改他部门被拒、负责人不存在、字段校验、逻辑删除级联团队、计数与分页判据
- [x] 6.2 团队：创建成功、缺少部门、部门不存在、负责人不存在、负责人缺部门关系、改属被拒、越权维护被拒、团队长被拒、停用而非删除
- [x] 6.3 用户—部门关系：新增成功、重复新增幂等、移除成功、重复移除幂等、关系不存在、缺标识校验、越权被拒、破坏团队一致性被拒
- [x] 6.4 权限判定单测：五个前缀准则在部门与团队资源上的放行与拦截、配置缺失与重复准则的报错、形态不可解析行被跳过
- [x] 6.5 验证：`mvnw verify` 在无数据库环境下通过（81 项测试；本机因用户目录含中文需跳过 JaCoCo agent，CI 不受影响）

## 7. 契约与收尾

- [x] 7.1 导出 `pandora_server/openapi.json`：本变更 7 条路径、15 个操作全部出现，`servers` 已剔除
- [x] 7.2 `openspec validate implement-organization-backend --strict` 通过
- [x] 7.3 `openspec validate --all --strict` 仍为 48 项主规格全通过，无回归
- [x] 7.4 `QUESTIONS.md` 登记：迁移编号与跨模块表归属（Q-78）、当前操作者接缝（Q-79）、团队长修改范围（Q-80）、移除关系时部门不存在（Q-81）、显式 null 部门标识（Q-82）
- [x] 7.5 提交信息按条目式格式，关键字取自 `NEW`/`AMEND`/`FIX`，并用入库的 `commit-msg` 钩子校验通过
- [x] 7.6 归档本变更，主规格接收三份 delta（合计新增 10 条要求）
