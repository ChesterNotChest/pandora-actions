## Why

三处用户可感知的缺口：

1. 首页问候头像只在重新挂载时读取会话缓存。本人换头像发生在「我的」页，首页保持挂载时收不到任何通知，返回首页仍是旧图。
2. 日历月视图只在进入、切换、下拉或可见性变化时读取，团队任务变化后需要用户手动刷新才能看到。
3. 创建任务时关联人可留空，产生没有责任人的任务，也绕过了「任务必须有归属」的业务约定。

## What Changes

- 首页问候头像订阅共享头像端口的变更通知：本人上传成功后立即重读会话缓存，无需重建页面。
- 头像端口新增 `updates` 通知源；写入（`put`）与命中缓存的失效（`invalidate`）时广播，所有已挂载的 `UserAvatar` 同步刷新。
- 日历月视图在「页面可见 + App 前台 + 月层级」时每 15 秒静默刷新一次；切到周/日、页面不可见或退到后台立即停止。
- **BREAKING**：创建任务必须至少一个关联人。创建页提交前拦截并提示；`TaskCreateRequest.assigneeUserIds` 声明为必填且至少一项（`@NotNull` + `@Size(min = 1)`），缺省、`null` 与空数组均返回 400 `VALIDATION_FAILED` 与 `fields.assigneeUserIds`。
- 同步 `openapi.json` 两份快照与生成客户端：`assigneeUserIds` 进入 `required`，并带 `minItems: 1`；此前可省略关联人的旧客户端在服务升级后会被拒绝，需升级到同步后的客户端。
- 编辑与驳回后重提不受影响（编辑请求体本来不带关联人字段）。

## Capabilities

### New Capabilities

无。

### Modified Capabilities

- `frontend--field-home`：问候头像在本人换头像后自动刷新。
- `frontend--field-calendar`：月视图 15 秒轮询刷新及停止条件。
- `frontend--field-task-detail`：创建任务必须至少一个关联人。
- `backend--task`：创建任务请求体必填非空关联人，契约同步表达。

## Impact

影响员工端首页问候、头像共享端口与「我的」页上传链路、日历月视图页面计时器、创建任务页校验，以及后端 `TaskCreateRequest` 校验、`openapi.json` 两份快照与生成客户端。

请求体契约发生一次对外收紧：`assigneeUserIds` 由可选变为必填且至少一项。响应形状、头像存储、HTTP 头像接口、任务表结构与权限矩阵不变；不涉及部署或 APK 构建。

视觉上没有改版：首页头像与月视图只改变刷新时机，创建页新增一条必填错误文案。
