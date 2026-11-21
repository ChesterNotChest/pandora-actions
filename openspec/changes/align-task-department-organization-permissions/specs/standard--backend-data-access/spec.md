# Spec Delta

## MODIFIED Requirements

### Requirement: 一个表一个文件

`repositories/` 与 `schema/` 中，每张**当前存在**的表 SHALL 各自对应一个仓储文件与一个实体文件，SHALL NOT 把多张当前表的访问或实体合并到一个文件里。

关联表 SHALL 同样各自成文件，例如仍作为业务关系的 `task_user` 不因「只是关联」而降格。`user_department`、`user_team` 已在目标模型退役，不得继续作为当前关联表示例、实体或仓储文件；其历史迁移按「表结构由版本化迁移脚本演进」保留不可变，最终由 V52 前向迁移删除。`journal_task` 等已不存在于目标 schema 的名称也不得作为当前表示例。

文件名 SHALL 用领域的 PascalCase 名，而不是表名（`UserRepository` 对应 `app_user`）：表名是存储侧的事，代码里认的是领域概念。

> 为什么不合并且：一一对应让「改一张表要动哪些代码」有一个机械的答案 —— 恰好一个仓储文件加一个实体文件。这条能被核对，而「按需合并」不能。

#### Scenario: 一一对应
- **WHEN** 列出目标 schema 的全部当前表，与 `repositories/`、`schema/` 中的文件对照
- **THEN** 每张当前表都有且仅有一个对应的仓储文件与实体文件；已退役的 `user_department`/`user_team` 不在当前表清单，也不得要求实体/仓储文件

#### Scenario: 关联表不例外
- **WHEN** 检查仍存在的多对多中间表
- **THEN** 它们各自有独立的仓储与实体文件（如 `task_user`），未被并入两侧任何一方；已退役关联表不得作为当前反例保留文件

#### Scenario: 不承载单表访问的文件不是例外
- **WHEN** 检查 `repositories/` 中不对应任何当前表的文件
- **THEN** 只有基类（如 `LogicalRepository`）与 `package-info` 这类基础设施文件；旧 `UserDepartment*`/`UserTeam*` 仓储文件不存在

## ADDED Requirements

### Requirement: 任务普通与归档 getter 分离
任务 repo SHALL 在同一任务仓储文件内提供互不混用且结果范围互斥的普通 getter 与管理员归档只读 getter。普通 getter 的单项、集合、计数、批量及自动处理候选坚决不返回所属部门已逻辑删除而派生为归档的任务；归档 getter 坚决只返回所属部门已逻辑删除而派生为归档的任务，不返回普通任务，调用链 SHALL 先验证真实管理员身份，并只返回不可用于普通写流程的只读结果。MUST NOT 额外持久化任务归档字段，不得以无过滤 getter 或缓存对象绕开该边界。

#### Scenario: 普通仓储不能读到归档任务
- **WHEN** 普通业务或后台工作按 id、集合、批量或计数查询任务
- **THEN** 所有普通 getter 均排除所属部门已删除的任务，包含管理员使用普通查询的情况；团队删除或任务完成本身不构成归档

#### Scenario: 管理员归档查询身份校验
- **WHEN** 员工、团队长、部门负责人、创始人或未认证调用者尝试使用归档 getter
- **THEN** 在读取归档任务前拒绝；只有真实管理员身份可调用，不能由自报角色或普通任务权限代替

#### Scenario: 归档 getter 只返回派生归档任务
- **WHEN** 管理员使用归档 getter 查询同时包含有效部门与已删除部门任务的数据，或按 id 请求有效部门的普通任务
- **THEN** 集合及计数只包含所属部门已逻辑删除的归档任务，单项查询不返回普通任务；团队删除和任务完成均不使任务进入归档结果

#### Scenario: 归档只读结果不进入自动工作
- **WHEN** 管理员通过归档 getter 取得部门任务及关联历史
- **THEN** 不调用普通任务 getter 或返回可继续写入的任务实体，不触发顺延、审核、通知或其他自动写工作；自动工作调用链不能反向使用归档 getter
