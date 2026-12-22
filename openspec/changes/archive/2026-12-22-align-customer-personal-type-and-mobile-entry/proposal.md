# Proposal

## Why

客户类型在接口、数据库、生成客户端与界面中仍混用 `ORDINARY`/“普通”，与产品统一的“个人客户”口径不一致；客户总表也缺少按客户类型收窄的视图。与此同时，当前 `origin/dev` 基线已移除移动端客户导入入口，本变更需要固化该边界，确保导入只保留在管理端 Web 且不改变管理员原有的仅导入写权限。

## What Changes

- **BREAKING**：前后端客户类型字面量由 `ORDINARY` 统一改为 `PERSONAL`，界面与导入草稿的“普通”改为“个人”；旧 `ORDINARY` 不再被接口、数据库约束或客户端解析接受。真实数据库通过一次性单向 Flyway 迁移硬改旧值并替换约束，不保留兼容映射、双写、回退或备份路径。
- 客户总表顶部新增“全部 / 个人 / 企业”筛选；服务端目录接口增加可选客户类型条件，筛选复用原查看权限、名称关键词、拼音字母分组、搜索、分页、非空组位置与 `total`。客户端切换筛选时重置页缓存/分组并保留关键词，迟到响应不得落地。
- 固化移动端无客户导入入口的行为；管理端 Web 客户导入入口、管理员仅导入写权限及其它 `cust` 权限矩阵保持不变。导入新客户默认类型改为个人（`PERSONAL`），既有导入字段边界与原子提交规则不变；导入请求携带旧 `ORDINARY` 沿用现有 DTO/Jackson 请求体绑定失败规则整单拒绝，不新增逐行解析。
- 重新导出 OpenAPI 契约并生成员工端/管理端共用的客户端代码，同步受影响的主规格与回归测试。
- 实现阶段同步更新主规格 Purpose 与受影响主规格 sidecar 文案：`openspec/specs/backend--customer/spec.md` Purpose 的“企业或普通类型，普通客户接口由创始人全量维护”改为“企业或个人类型，个人客户接口由创始人全量维护”；`openspec/specs/backend--customer/test-plan.md`、`openspec/specs/backend--customer-import/test-plan.md`、`openspec/specs/frontend--admin-customer-import/test-plan.md` 中客户类型“普通”改为“个人（PERSONAL）”，保留“普通人员/普通关联/普通创建/普通列表”等非客户类型用语。

## Capabilities

### New Capabilities

无。

### Modified Capabilities

- `backend--customer`: 客户类型改为 `ENTERPRISE`/`PERSONAL`，新增旧值单向硬迁移要求，目录查询增加可选客户类型筛选并保持权限/分组/分页同源。
- `backend--customer-import`: 导入新客户默认类型改为 `PERSONAL`，旧 `ORDINARY` 沿用现有 DTO/Jackson 请求体绑定失败整单拒绝（不新增逐行解析），保留管理员仅导入写权限。
- `frontend--admin-customer-import`: 导入草稿客户类型选项与默认值改为“个人”/`PERSONAL`，不再展示或提交 `ORDINARY`。
- `frontend--field-customer-list`: 客户列表类型标签统一为“个人/企业”；新增顶部“全部/个人/企业”筛选并复用服务端分组/搜索/分页/total/权限；固化无移动端导入入口。
- `frontend--field-customer-detail`: 客户详情及资料编辑的客户类型统一展示和维护为“个人/企业”。

## Impact

- 后端：客户实体/枚举、DTO 与错误文案、目录与列表查询、导入默认值、OpenAPI 契约；新增 Flyway 迁移（位于 V68 之后）与迁移测试；旧 `ORDINARY` 在普通客户接口走现有服务层枚举校验，在导入接口走现有 DTO/Jackson 请求体绑定失败映射（`VALIDATION_FAILED` / `body`），不新增行级解析。
- 主规格与 sidecar：实现阶段更新 `openspec/specs/backend--customer/spec.md` Purpose 及 `backend--customer`、`backend--customer-import`、`frontend--admin-customer-import` 主 sidecar 的客户类型文案（仅替换客户类型“普通”为“个人（PERSONAL）”，不改“普通人员/普通关联”等非类型用语）。
- 前端：员工端客户模型/编解码/仓储接口/目录页/详情页/表单/任务客户选择展示；管理端客户导入草稿；OpenAPI 生成客户端及枚举副本。
- 数据库：`customer.customer_type` 旧值与 `ck_customer_type` 约束；不改客户 ID、目录排序键、业务字段、授权关系或 `updated_at`。
- 权限：管理员 Web 导入的仅导入写权限与 `cust` 矩阵不变；客户列表/详情/搜索仍按原权限投影。
- 测试与契约：受影响后端 MySQL/HTTP/迁移测试、Flutter 目录/列表/表单/详情/导入测试及 OpenAPI 契约快照。
