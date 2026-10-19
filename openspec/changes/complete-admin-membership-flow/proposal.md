# Proposal

## Why

管理端组织页当前只呈现部门与团队，却没有接入已可用的用户—部门关系接口：部门节点没有成员列表，也无法把人员加入部门，因此团队「添加成员」要求成员先具备部门归属，却没有可操作的入口形成闭环。人员详情同样看不到部门/团队归属，新增人员后也无法继续分配。运营者只能面对断裂的流程与空候选。

## What Changes

- 在组织页部门节点补齐**部门成员**的读取、加入与移除；使用现有 `/api/user-departments`（GET/POST/DELETE），保持多对多与按「用户 + 部门」对删除。
- 按真实资格提供入口：管理员/创始人维护任意部门；部门老总只维护本人负责部门下团队负责人的部门关系，不维护普通成员；团队长不出现部门关系写入口。后端仍是最终授权方。
- 团队候选人改为**真实部门成员**，排除现有成员；缺少部门归属时给出「先维护部门成员」的可操作路径，不静默失败、不自动补建。
- 部门成员移除若会破坏团队负责人/成员一致性，阻止把 400 伪装成成功，并把「先移除团队关系或更换负责人」的指引显示在原表单中。
- 人员详情增加部门/团队归属读取与授权维护入口；组织页与人员页互相携带用户/节点上下文进入，返回后刷新真实数据，避免落到无关默认节点。
- 新增人员成功后提供「继续分配部门/团队」的明确路径。
- 保持既有资料、密码、离职规则；无权限不提供写动作；失败保留表单；成功刷新列表、人数与相关详情；空结果不提供假重试；切换上下文或会话变化不采用旧响应。

## Capabilities

### New Capabilities

无。本次是既有管理端组织页与人员页的闭环补全。

### Modified Capabilities

- `frontend--admin-organization`: 增加部门成员关系维护、团队候选人来源与授权/失败规则、跨页上下文入口。
- `frontend--admin-personnel`: 增加人员部门/团队归属呈现、授权维护入口与新增后继续分配路径。

## Impact

- 前端：`lib/admin/features/organization/**`、`lib/admin/features/personnel/**`、`lib/admin/pages/admin_organization_page.dart`、`admin_personnel_page.dart`、`lib/admin/shell/admin_page_bindings.dart`（仅组织/人员路由参数与注入）。
- 测试：`test/admin/organization/**`、`test/admin/personnel/**`、`test/api_admin/**`、组织/人员相关的 Widget 渲染审计。
- 后端与契约：不新增端点、不改后端、不改生成的 OpenAPI 客户端；复用既有 `/api/user-departments` 与团队/用户接口。
- 权限：不扩大任何角色资格，前端入口比服务端更窄，最终以服务端 403/400 为准。
