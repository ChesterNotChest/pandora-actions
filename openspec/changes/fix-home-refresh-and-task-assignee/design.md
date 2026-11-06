# Design

## 1. 首页头像刷新

**现状**：`AvatarApiRepository` 按用户 id 缓存 `Future<Uint8List?>`，上传成功后 `put` 覆盖缓存，但已挂载的 `UserAvatar` 不会重读；「我的」页靠本地 `avatarRevision` 自刷新，首页没有对应令牌。

**方案**：让头像端口自己成为变更通知源。

- `AvatarRepository` 新增 `Listenable get updates`；`UnavailableAvatarRepository` 返回一个永不通知的常量 `ChangeNotifier`。
- `AvatarApiRepository extends ChangeNotifier`，`updates => this`；`put` 与命中缓存的 `invalidate` 后 `notifyListeners()`。
- `UserAvatar` 在绑定仓库时订阅 `updates`，收到通知只重读会话缓存（`refresh: false`），避免重复网络请求；`dispose` 退订。
- 上传路径沿用现有 `uploadOwn → put`，因此「我的」页、首页、人员页同时受益，无需新增全局令牌或改动调用方。

**为什么不引入新状态管理**：项目刻意不用 Provider/Riverpod，端口自带 `ChangeNotifier` 与既有 `AvatarRepositoryScope` 接线方式一致，改动面最小。

## 2. 月视图轮询

- 在 `FieldCalendarPage` 状态内持有 `Timer.periodic(15s)`，只在 `_scopeVisible && _frameVisible && level == month` 时存在。
- 计时开关集中在 `_syncMonthRefreshTimer()`：可见性变化（`_syncVisibility`）、层级变化（`_onControllerChanged`）都会重新评估；页面 `dispose` 取消。
- tick 内调用既有 `CalendarController.refresh()`：月层级走 `_refreshContinuousMonths()`，保留旧内容与滚动位置；`_monthRefreshing` 防止上一轮未完成时叠加请求。
- App 前后台由 `FieldPageFrame` 统一转成可见性回调，页面不重复注册生命周期观察者。

## 3. 创建任务必填关联人

- 后端：在 `TaskController.create` 的 HTTP 边界校验 `assigneeUserIds` 非空，抛 `ApiException.validation("assigneeUserIds", "请至少选择一个关联人")`，由既有异常映射产出 400 + `fields`。不改 `TaskCreateRequest` 的 Bean Validation 与 `@Schema`，避免 `openapi.json` 快照与生成客户端漂移；服务层保留「给出时校验存在性」，直接调用服务层的既有测试语义不变。
- 前端：`TaskDetailDraft.validate({bool requireAssignees = false})` 增加可选参数；仅创建页传 `true`，编辑/重提沿用默认值。创建页在关联人区块渲染 `task-create-assignees-error` 文案，选择关联人时清除。
- 文案与后端 message 保持一致：「请至少选择一个关联人」。

## 4. 测试

- `calendar_month_polling_test.dart`：15 秒刷新、周视图停止、不可见不启动、卸载无残留计时器。
- `home_greeting_test.dart`：端口 `put` 后首页头像立即从首字回退切换为图片。
- `task_create_page_test.dart`：未选关联人提交被拦并显示错误；既有成功用例补选关联人。
- `TaskApiTest`：缺省与空数组都 400 且不进入服务层；既有成功请求体补关联人。
