## Why

> 2026-10-17 范围收缩说明：以下保留归档时的历史记录，不代表当前实现。当前仅实现部门、团队、用户—部门关系三个模块；已撤下外部用户/用户—团队表迁移、实体、仓储及职位转换器，权限复用 dev，认证与外部事实通过窄接口取得，未接入时明确拒绝。组织自有建表迁移为 V7/V8/V9，V11 仅将组织表的外部用户引用扩为 BIGINT。


部门、团队、用户—部门三张表的业务合同已在 `openspec/specs/backend--department`、`backend--team`、`backend--user-department` 中确认，但服务端 `pandora_server/` 目前只有基础设施骨架 —— 零业务表、零业务接口（见 `pandora_server/README.md` 的「当前状态」）。合同与代码之间的这段距离，是本轮要消除的对象。

这三个模块共用同一条组织脉络，这也是它们必须一起落地、而不是各落一张的原因：部门是团队的显式归属；团队负责人与团队成员的部门归属又反过来约束用户—部门关系（`backend--team` 与 `backend--user-department` 的一致性要求）。只落其中一张，另外两张的约束会退化成无人执行的注释。

## What Changes

**数据库迁移（`pandora_server/src/resources/db/migration/`）**

- 新增 `V2__app_user.sql`、`V3__role_permission.sql`、`V4__department.sql`、`V5__team.sql`、`V6__user_department.sql`、`V7__user_team.sql`
- 其中 `department`、`team`、`user_department` 是本变更三份主规格的表；`app_user`、`role_permission`、`user_team` 分别属 `backend--user`、`backend--role-permission`、`backend--user-team`
- 建立另外三张表，是因为本模块的合同**没有这些事实就不能成立**：负责人必须引用有效用户（`NOT_FOUND`）、放行与否必须来自「职位—权限实体」配置（`FORBIDDEN`）、团队成员与部门的一致性必须可校验（`VALIDATION_FAILED`）。这不是接管那三个模块的业务，取舍与遗留已登记于 `QUESTIONS.md`
- `role_permission` 按需求文档表 3-14 初始化 70 条矩阵数据（5 职位 × 7 资源 × 2 操作）；权限判定只读该配置，不在代码里写死准则分支

**服务端三模块（`pandora_server/src/com/pandora/server/`）**

- `schema/`：`Department`、`Team`、`UserDepartment` 各一实体文件，配套 `RecordStatus` 逻辑删除枚举；每张表一个文件，关联表不并入两侧
- `repositories/`：`DepartmentRepository`、`TeamRepository`、`UserDepartmentRepository`；只提供逻辑删除，不暴露物理删除方法
- `services/`：`DepartmentService`、`TeamService`、`UserDepartmentService` 三个门面持有事务边界与权限判定，按业务复杂度拆分 `XxxModule`
- `requests/`：请求与响应形状（分页摘要、单对象详情、创建与修改请求），实体不泄露到接口层
- `controller/`：`DepartmentController`、`TeamController`、`UserDepartmentController`，只做请求接入与响应组装
- 三模块各自的**集合读取与计数**：部门数、团队数按 `frontend--admin-home` 的口径取自各自表的真实计数，不另建统计表

**跨模块事实的最小提供者**

- 编辑者身份、职位事实、权限准则解析、团队成员事实分别由窄接口提供；本变更只实现本模块三张表所需的那部分能力
- 这些提供者的归属与最终落点登记于 `QUESTIONS.md`，不视为本变更的既有成果

**契约与测试**

- 重新导出 `pandora_server/openapi.json`，使两端客户端的唯一真相来源包含本轮接口
- 三模块的测试与既有测试同风格：不依赖真实数据库，覆盖成功、权限拒绝、不存在、字段校验与幂等五类关键路径

### 明确的非目标

本次**不做**：登录、会话与认证链路（属 `backend--user`）；`user_team`、`task_user`、`journal_task` 的关系维护接口（分属 `backend--user-team`、`backend--task-user`、`backend--journal`）；人员资料、任务、日志、目标与 AI 报告的读写；管理端页面实现；多公司隔离与切换入口；职称与晋升通道（本轮后端不保留职称）。

## Capabilities

### New Capabilities

无。本变更落地的是已确认能力的实现，并在实现中补齐三份主规格尚未固定的接口面。

### Modified Capabilities

- `backend--department`：补齐部门接口面（端点、请求与响应形状、分页与计数判据）
- `backend--team`：补齐团队接口面，并固定「改属请求一律拒绝」在接口层的表达
- `backend--user-department`：补齐用户—部门关系接口面，并固定幂等语义在接口层的表达

## Impact

- **数据库**：新增 6 张表；`department`、`team`、`user_department` 属本模块，另三张的归属存在与其他模块的迁移编号竞争（见 `QUESTIONS.md`）
- **既有规格**：三份 `backend--` 主规格新增接口面要求；`openapi.json` 由空契约变为含真实接口，两端契约校验链路随之生效
- **前端**：`frontend--admin-organization`、`frontend--admin-home` 的现有要求不改，但两者引用的计数与关系读取自此有后端可供
- **部署**：无需新增环境变量；新表沿用既有 utf8mb4 与逻辑删除约定
- **合并**：本轮为独立分支 `feat-dept-team`，合并回 `dev` 时需处理迁移编号与跨模块提供者的重叠

## 风险

- **迁移编号竞争**：三张跨模块表在他人分支上可能以不同编号出现。若不做一次性分配，合并时会出现「同一张表两条建表脚本」。已登记于 `QUESTIONS.md`，建议由团队为 12 个模块一次性分配版本号段
- **身份来源未经认证**：本变更的接口需要「当前操作者」，而认证链路尚未实现。若为此绕道（例如默认放行），权限判定的证据会说谎；故以显式接缝读取操作者标识，并把它标为待替换，而不是把 `FORBIDDEN` 分支写成永不触发
- **`user_team` 前置依赖**：用户—部门关系的一致性校验需要成员关系事实。缺少它时，「移除关系不破坏团队归属」只能校验负责人一侧 —— 这一点若被忽略，规格会被静默削弱
- **覆盖面**：三模块的接口面是本轮新固定的契约，前端页面尚未实现，接口能否覆盖真实页面需要等管理端接上才能证伪
