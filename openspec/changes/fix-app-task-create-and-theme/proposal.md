# Proposal

## Why

APP 新建任务在普通员工没有有效部门时仍可进入创建页，并只在点击提交时才提示，和工作台实际返回的“当前不属于任何部门”语义不一致；任务详情还显示“所属部门”字段或裸部门 ID，暴露内部字段。同时创建页没有可选客户入口，无法把本人已授权客户随任务一次写入。另一个缺口是“我的”只有风格开关，明暗仍跟随系统，无法独立保存白天/夜间偏好，Web 端也没有可复用的共享亮度状态。

## What Changes

- 普通员工没有有效部门时，点击任何实际“新建任务”入口即提示原文“当前不属于任何部门”，不导航到 `/task/new`、不进入创建/详情页、不发送创建请求；直接访问创建路由按同一资格判断显示该提示而不渲染表单。部门读取中不判为无部门，读取失败提示失败并允许重试、不当作无部门。创始人/管理员仍须在创建页显式选择部门，普通有部门员工按本人当前部门正常创建；服务端最终授权保持不变。
- 已有任务详情不再显示“所属部门”字段或裸部门 ID；任务可见性仍由服务端锚点判定，前端不自行推断。
- 新建任务增加可选客户多选，候选取当前操作者本人有效的 `customer_user` 关系（创始人/管理员也不使用全量客户）；新增创建前候选查询接口，创建请求增加可选 `customerIds`，任务、关联人、初始标签和客户关系在同一事务内写入，任一客户失效则整单回滚。A 只写 `customer_task`，与 B 最终的多对多当前会员/权益模型相互独立，B 未合入也不阻塞 A。
- “我的”页把单个主题行改为并排的两个 `PaperButton`：办公/卡通风格切换、白天/夜间切换；卡通风格下显式启用卡通外观，只有主题变化不等于按钮已卡通化；两组偏好分别保存、互不覆盖，切换只改变视觉，不重建路由或清业务状态。
- 提供两端共用的明暗偏好 controller/store（放在共享 `core/`，复用既有本机安全存储实现）；C 的 Web 管理端直接复用，不复制第二份。
- 不实现 B（客户权益重构）和 UUID 变更，不修改 `pubspec.lock`、`QUESTIONS` 或其他 change；主规格只在实施通过后定向同步本 delta 的受影响 Requirement。

## Capabilities

### New Capabilities

- 无。

### Modified Capabilities

- `frontend--field-task-detail`: 新建任务入口与直接路由的统一资格提示、创建页部门选择保留，以及详情移除所属部门显示。
- `backend--task`: 创建任务请求可原子写入客户关联。
- `backend--customer-task`: 创建任务前只按本人客户授权取候选。
- `frontend--field-profile`: “我的”页并排风格与明暗控制。
- `standard--frontend-visual-style`: 员工端主题切换控件形态、两端共享明暗偏好。

## Impact

- Flutter：`field/field_app.dart`、`field/navigation/field_shell.dart`、`field/pages/field_calendar_page.dart` 的入口动作、`field/pages/field_task_create_page.dart`、新增创建资格解析与直接路由门、`field/features/task_detail/task_detail_body.dart`、`field/features/customer/*`、`field/features/profile/*`、`field/style/*`、`core/theme/*`、`core/ui/paper_fields.dart` 及生成客户端。
- 服务端：`TaskCreateRequest`、`TaskOperations.create`、`CustomerTaskController`/`CustomerTaskOperations`、`CustomerRepository`/`CustomerUserRepository`、OpenAPI 快照。
- 测试：任务新建入口与直接路由资格、任务详情部门隐藏、创建页、客户候选/原子回滚、主题偏好、Web 复用亮度的既有与新增测试。
- 不涉及薪资、通知、部署、CI、容器或 APK。
