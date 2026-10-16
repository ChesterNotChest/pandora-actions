## Why

`backend--` 同时包含业务表模块与技术规范，难以直接按目录分工。用户要求后端技术规范采用 `standard--backend-...`，使业务模块和公共技术职责能从名称区分。

## What Changes

- 将认证安全整合至 `backend--user`，密码散列仓储唯一入口从数据访问规范移入用户模块；归并重复密码与会话要求并保留验收要点。
- 其余 7 份后端技术主规格迁至 `standard--backend-<名称>`；日志保存与报告失败的衔接由日志模块定义，报告模块引用。
- `backend--` 专用于业务实体表与关联表模块；更新命名规则、钩子提示、规格索引和 CodeArts 本地来源登记。
- 前端公共规格本次保留原名；历史归档和固定提交上的历史链接保持原样。

## Capabilities

### New Capabilities

以下标识承接既有技术合同，不新增系统能力：

- `standard--backend-admin-web-hosting`：由原技术规格迁入；逐条映射见 design.md、migration-map.json。
- `standard--backend-api-contract`：由原技术规格迁入；逐条映射见 design.md、migration-map.json。
- `standard--backend-containerized-deployment`：由原技术规格迁入；逐条映射见 design.md、migration-map.json。
- `standard--backend-data-access`：由原技术规格迁入；逐条映射见 design.md、migration-map.json。
- `standard--backend-data-model-common`：由原技术规格迁入；逐条映射见 design.md、migration-map.json。
- `standard--backend-server-foundation`：由原技术规格迁入；逐条映射见 design.md、migration-map.json。
- `standard--backend-transport-security`：由原技术规格迁入；逐条映射见 design.md、migration-map.json。

### Modified Capabilities

- `backend--admin-web-hosting`：条款全部迁出后退役。
- `backend--ai-report`：按职责归并或同步现行技术引用。
- `backend--api-contract`：条款全部迁出后退役。
- `backend--containerized-deployment`：条款全部迁出后退役。
- `backend--data-access`：条款全部迁出后退役。
- `backend--data-model-common`：条款全部迁出后退役。
- `backend--department`：按职责归并或同步现行技术引用。
- `backend--goal`：按职责归并或同步现行技术引用。
- `backend--journal`：按职责归并或同步现行技术引用。
- `backend--role-permission`：按职责归并或同步现行技术引用。
- `backend--security`：条款全部迁出后退役。
- `backend--server-foundation`：条款全部迁出后退役。
- `backend--task`：按职责归并或同步现行技术引用。
- `backend--task-user`：按职责归并或同步现行技术引用。
- `backend--team`：按职责归并或同步现行技术引用。
- `backend--transport-security`：条款全部迁出后退役。
- `backend--user`：按职责归并或同步现行技术引用。
- `backend--user-department`：按职责归并或同步现行技术引用。
- `backend--user-team`：按职责归并或同步现行技术引用。
- `frontend--field-profile`：按职责归并或同步现行技术引用。
- `procedure--prototype-workflow`：按职责归并或同步现行技术引用。
- `procedure--spec-naming`：按职责归并或同步现行技术引用。
- `standard--api-read-pattern`：按职责归并或同步现行技术引用。
- `standard--client-certificate-trust`：按职责归并或同步现行技术引用。
- `standard--codearts-traceability`：按职责归并或同步现行技术引用。

## Impact

修改规格标识、文档引用、钩子说明及本地 CodeArts 清单和审计登记；不改变 Java/Dart 运行逻辑、数据库、业务要求或远端 CodeArts 工作项。按存量迁移规则，完成验证后归档本次变更。
