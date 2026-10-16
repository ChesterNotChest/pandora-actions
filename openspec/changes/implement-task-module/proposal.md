# Proposal

## Why

`backend--task` 的 15 条 Requirement 已经确认，但整个任务模块**尚无一行业务代码**：V1 基线迁移刻意不建业务表，服务端只有统一响应体与集中异常处理两块骨架，员工端与管理端也没有任何任务页面。

任务同时是审核、任务—用户关联、日志引用与完成率的共同依赖。先不把它落地，后续模块只能各自造一份临时实现 —— 而 `backend--role-permission` 明确禁止「把权限规则散落在各资源的代码中」。

## What Changes

**后端（本次主要交付）**

- 新增 V2 迁移脚本建立任务表：名称、创建者、开始时间、结束时间、完成时间、状态、创建时间与逻辑删除标记。**不建「来源」列**（由创建者与当前用户派生）、**不建「进度」列**、**不建优先级列**（优先级概念与字段已废除）。
- 新增 `schema/` 下的 `Task` 实体与 `TaskStatus` 枚举（待审核／已驳回／进行中／已关闭）。
- 新增 `repositories/TaskRepository`：不提供物理删除；集合读取分页取摘要，单对象读取取详情。
- 新增 `services/TaskService` 作为门面并持有事务边界：创建时按审核起始层进入待审核或进行中、审核接受与驳回、驳回后修改并重新提交、关键内容变更后重新判定、创建者终止、自然月完成率、先过滤后排序。
- 新增职位事实与审核资格的服务层接缝：本次以已确认的职位层级（管理员 = 创始人 > 部门老总 > 团队长 > 员工）与权威矩阵的任务两列实现；待 `backend--user`、`backend--role-permission` 落地后改调其实现，任务模块对外行为不变。
- 新增 `requests/` 下的任务请求与响应形状（创建、审核、终止、分页摘要、详情）。持久化实体不出现在任何接口响应中。
- 新增 `controller/TaskController`：只做请求接入与响应组装，自身不含权限分支。
- 任务失败映射到统一错误族：`VALIDATION_FAILED` / `NOT_FOUND` / `FORBIDDEN` / `STATE_CONFLICT` / `INTERNAL_ERROR`。
- 新增任务模块测试：状态转换矩阵、待审核不可直接完成、驳回后重新提交、无可用上级、并发审核只有一个成功、排序三项比较键与 id 兜底、完成率分子分母口径。

**范围边界：前端不在此变更内**

管理端任务页与公司十大任务配置、个人十大任务列表与任务详情、员工端日历三级视图、主页公司任务区域（`frontend--admin-task`、`frontend--field-personal-top-tasks`、`frontend--field-task-detail`、`frontend--field-calendar`、`frontend--field-home`）另开变更 `implement-task-frontend` 承载。

拆开的理由不是工作量，而是**依赖**：这些页面依赖从本变更导出的契约重新生成客户端，而客户端生成要走 Dart 工具链；其中两处还依赖尚未实现的模块 —— 公司十大任务的独立有序配置没有后端规格承接（见 `QUESTIONS.md` Q-83），任务详情页的关联人属 `backend--task-user`（见 Q-86）。把它们留在本变更里，会让一份已经验证完成的后端交付无法归档。

## Capabilities

### New Capabilities

（无。本次不引入新的 capability。）

### Modified Capabilities

（无。`backend--task` 等既有 capability 的 **Requirement 本次不发生改变** —— 本变更是把已确认的合同落成代码，不是修改合同本身。因此本变更在 `.openspec.yaml` 中标记 `skip_specs: true`。

实现过程中发现的合同歧义不在此处就地改写规格，而是按 `procedure--prototype-workflow` 登记到根目录 `QUESTIONS.md`，待需求方定案后以独立变更改写规格。)

## Impact

- **代码**：`pandora_server/src/com/pandora/server/` 下的 `schema`、`repositories`、`services`、`requests`、`controller`、`tests` 六层；`pandora_server/src/resources/db/migration/`。
- **接口**：新增六个任务端点，`pandora_server/openapi.json` 已随之更新并提交。两端客户端**尚未**重新生成 —— 那一步属 `implement-task-frontend`（客户端是契约的派生物，不手写第二份）。
- **数据库**：新增一张任务表；不引入其它表，不改动既有表。
- **文档**：根目录 `QUESTIONS.md` 追加 11 条实现期歧义；`openspec/README.md` 的规格索引与 `backend--task` 的 Scope「实现状态」一并同步。
- **分支**：全部提交只落在 `feat-task`，不提交 `master`。
