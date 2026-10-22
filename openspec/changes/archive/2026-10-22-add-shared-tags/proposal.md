## Why

任务与日志需要共用可选择的标签，以统一分类并由标签决定任务颜色。现有任务配色绑定状态，需要同步调整显示合同，避免标签色被误解为任务状态。

## What Changes

- 新增 `tag` 表（`tag_id`、`content`、`color_tag_HEX` 等）与 `tag_target` 表（`tag_id`、`target_type`、`target_id` 等）；对应需求中的 tag-target，数据库使用下划线命名。
- 标签在当前公司全局共用，仅创始人可创建、编辑、删除；管理员、部门老总、团队长和员工只能为自己有编辑资格的任务、日志增删标记。
- App 增加创始人标签管理页、颜色选择器；任务与日志支持多个标签。
- 任务始终使用第一个所选且仍有效标签的颜色，不增加主标签选择或排序功能；移除首个后顺延，无标签时用中性色。
- 标签改名、改色影响全部引用；删除标签解除关联，保留任务与日志。
- **BREAKING**：任务主体配色不再编码状态，统一改为标签色；真实状态保留独立文字或图标与无障碍信息。

## Capabilities

### New Capabilities
- `backend--tag`: 标签定义、创始人管理、HEX 校验与删除传播。
- `backend--tag-target`: 多态标记关系、目标编辑资格、持久顺序与首标签取色。
- `frontend--field-tag-management`: App 标签管理页及颜色编辑。

### Modified Capabilities
- `backend--role-permission`: 标签定义仅创始人管理、标记按目标编辑资格判定。
- `frontend--field-task-detail`: 多标签选择、独立保存与状态表达。
- `frontend--field-journal`: 已保存日志的多标签展示和独立标记操作。
- `frontend--field-profile`: 创始人可见的标签管理次级入口。
- `frontend--field-home`: 任务底色改取首标签，并以紧凑图标表达状态。
- `frontend--design-language`: 区分标签配色与任务状态，维持统一可读性。
- `standard--frontend-visual-style`: 替换状态底色映射的强制规则，规定统一标签色渲染。

## Impact

涉及新迁移、标签和关系模块、权限集成、任务摘要/详情及日志响应的批量标签投影、派生 OpenAPI 与客户端。前端复用统一颜色解析器，检查首页、日历月周日、详情和个人任务名单中的任务配色调用点；不新增标签搜索、筛选、统计、后台管理或租户字段。与主页展开变更共同实施时需整合二者对首页的增量。
