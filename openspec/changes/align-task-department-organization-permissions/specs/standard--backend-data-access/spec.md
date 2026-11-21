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
