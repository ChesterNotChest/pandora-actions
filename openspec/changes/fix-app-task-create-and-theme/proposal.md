# Proposal

## Why

APP 新建任务在普通员工没有有效部门时只显示“请先分配部门后再创建任务”并静默灰掉提交，和工作台实际返回的“当前不属于任何部门”语义不一致；同时创建页没有可选客户入口，无法把本人已授权客户随任务一次写入。另一个缺口是“我的”只有风格开关，明暗仍跟随系统，无法独立保存白天/夜间偏好，Web 端也没有可复用的共享亮度状态。

## What Changes

- 新建任务页保留可点击的创建按钮；普通员工没有有效部门时，点击创建/派发后提示原文“你现在不属于任何部门，不能创建任务”，不发请求、不要求其手选部门、不清草稿；部门读取中或提交中才禁用，读取失败提供重试且不当作无部门。创始人/管理员的显式部门选择和服务端最终授权保持不变。
- 新建任务增加可选客户多选，候选取当前操作者本人有效的 `customer_user` 关系（创始人/管理员也不使用全量客户）；新增创建前候选查询接口，创建请求增加可选 `customerIds`，任务、关联人、初始标签和客户关系在同一事务内写入，任一客户失效则整单回滚。A 只写 `customer_task`，与 B 最终的多对多当前会员/权益模型相互独立，B 未合入也不阻塞 A。
- “我的”页把单个主题行改为并排的两个 `PaperButton`：办公/卡通风格切换、白天/夜间切换；卡通风格下显式启用卡通外观，只有主题变化不等于按钮已卡通化；两组偏好分别保存、互不覆盖，切换只改变视觉，不重建路由或清业务状态。
- 提供两端共用的明暗偏好 controller/store（放在共享 `core/`，复用既有本机安全存储实现）；C 的 Web 管理端直接复用，不复制第二份。
- 不实现 B（客户权益重构）和 UUID 变更，不修改 `pubspec.lock`、主 specs、QUESTIONS 或其他 change。

## Capabilities

### New Capabilities

- 无。

### Modified Capabilities

- `frontend--field-task-detail`: 新建任务的无部门点击提示、读取中/失败区分和可选客户多选。
- `backend--task`: 创建任务请求可原子写入客户关联。
- `backend--customer-task`: 创建任务前只按本人客户授权取候选。
- `frontend--field-profile`: “我的”页并排风格与明暗控制。
- `standard--frontend-visual-style`: 员工端主题切换控件形态、两端共享明暗偏好。

## Impact

- Flutter：`field/pages/field_task_create_page.dart`、`field/features/task_detail/*`、`field/features/customer/*`、`field/features/profile/*`、`field/style/*`、`core/theme/*`、`core/ui/paper_fields.dart` 及生成客户端。
- 服务端：`TaskCreateRequest`、`TaskOperations.create`、`CustomerTaskController`/`CustomerTaskOperations`、`CustomerRepository`/`CustomerUserRepository`、OpenAPI 快照。
- 测试：任务创建页、客户候选/原子回滚、主题偏好、Web 复用亮度的既有与新增测试。
- 不涉及薪资、通知、部署、CI 或源码实现。
