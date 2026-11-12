# Design

## 1. 首页头像刷新

**现状**：`AvatarApiRepository` 按用户 id 缓存 `Future<Uint8List?>`，上传成功后 `put` 覆盖缓存，但已挂载的 `UserAvatar` 不会重读；「我的」页靠本地 `avatarRevision` 自刷新，首页没有对应令牌。

**方案**：让头像端口自己成为变更通知源。

- `AvatarRepository` 新增 `Listenable get updates`；`UnavailableAvatarRepository` 返回一个永不通知的常量 `ChangeNotifier`。
- `AvatarApiRepository extends ChangeNotifier`，`updates => this`；`put` 与命中缓存的 `invalidate` 后 `notifyListeners()`。
- `UserAvatar` 在绑定仓库时订阅 `updates`，收到通知只重读会话缓存（`refresh: false`），避免重复网络请求；`didUpdateWidget` 换仓库时重绑，`dispose` 退订，避免监听泄漏。
- 因为订阅点落在共享 `UserAvatar` 上，首页问候、「我的」页与人员页在同一个通知下一起刷新；上传路径沿用 `uploadOwn → put`，无需新增全局令牌或改动调用方。

**为什么不引入新状态管理**：项目刻意不用 Provider/Riverpod，端口自带 `ChangeNotifier` 与既有 `AvatarRepositoryScope` 接线方式一致，改动面最小。

## 2. 月视图轮询

- 在 `FieldCalendarPage` 状态内持有 `Timer.periodic(15s)`，只在 `_scopeVisible && _frameVisible && level == month` 时存在。
- 计时开关集中在 `_syncMonthRefreshTimer()`：可见性变化（`_syncVisibility`）、层级变化（`_onControllerChanged`）都会重新评估；页面 `dispose` 取消。
- tick 内调用既有 `CalendarController.refresh()`：月层级走 `_refreshContinuousMonths()`，保留旧内容与滚动位置；`_monthRefreshing` 防止上一轮未完成时叠加请求；失败不弹额外提示，由数据区自身状态呈现。
- 可见性来源拆分（修复「详情遮挡时切后台再恢复会误启动轮询」）：`FieldPageFrame` 分别维护 `_appForeground`（前后台）与 `_routeVisible`（`TickerMode` 遮挡），`_frameVisible = 两者交集`。`AppLifecycleState.resumed` 只恢复 `_appForeground`，不碰路由遮挡；只有 `didChangeDependencies` 读到 `TickerMode` 真正恢复时才解除遮挡。因此「打开详情 → 切后台 → 恢复前台 → 详情仍覆盖」保持不可见，轮询不会重启。
- 分页读取可取消：`LoadCoordinator.cancel` 只作废代次，不会中断底层请求。`_readRange` 接收本轮 key，在「发下一页前 / 每页返回后」用新增的 `LoadCoordinator.isCancelled(key)` 自检，已取消则抛 `LoadCancelled`，因此第一页在途时退后台、被遮挡或切周都不会继续后续分页。`setVisible(false)` 与 `_cancelContinuousLoads` 的取消范围扩展到「预取窗口 ∪ 当前可见月份」，覆盖轮询刷新使用的月份 key。
- 首帧可见性同步：页面的 `_frameVisible` 改为可空，未收到 `FieldPageFrame` 回调前用 `didChangeDependencies` 中同步取得的 `WidgetsBinding.instance.lifecycleState` 与 `TickerMode.valuesOf(context).enabled` 计算真实可见性。应用已在后台时首次构建不会先发一次随后被作废的读取。
- 页面不重复注册生命周期观察者，统一由 `FieldPageFrame` 回调。

## 3. 创建任务必填关联人

- 后端：`TaskCreateRequest.assigneeUserIds` 声明 `@NotNull` + `@Size(min = 1)`（`message = "请至少选择一个关联人"`）并补充 `@Schema` 描述；`@Valid` 在进入服务层前拒绝缺省、`null` 与空数组，经既有 `GlobalExceptionHandler` 汇总为 400 `VALIDATION_FAILED` + `fields.assigneeUserIds`。服务层保留「给出时校验用户存在」，直接调用服务层的既有测试语义不变。
- 契约：`@NotNull` 让 `assigneeUserIds` 进入 `TaskCreateRequest.required`；`@Size(min = 1)` 让 schema 带 `minItems: 1`（springdoc 同时写入 `maxItems: Integer.MAX_VALUE`，等价于无上限）。两份 `openapi.json` 快照同步更新，并运行 `build_runner` 重新生成客户端，`assigneeUserIds` 在生成模型中变为必填。
- 兼容：这是对外契约收紧。旧客户端省略或提交空数组会被 400 拒绝，需与客户端升级同步上线；这是「任务必须至少一个关联人」的产品决策，不是兼容性回退项。
- 前端：`TaskDetailDraft.validate({bool requireAssignees = false})` 增加可选参数；仅创建页传 `true`，编辑/重提沿用默认值。创建页在关联人区块渲染 `task-create-assignees-error` 文案，选择关联人时清除。
- 文案与后端 message 保持一致：「请至少选择一个关联人」。

## 4. 测试

- `calendar_month_polling_test.dart`：15 秒刷新、周视图停止、不可见不启动、详情遮挡后切后台再恢复不重启、后台首帧不读取、卸载无残留计时器。
- `calendar_inflight_cancel_test.dart`：第一页在途时切周或退后台，返回后不再请求下一页。
- `gesture_and_frame_test.dart`：路由仍被遮挡时恢复前台不报告可见，关闭详情后恢复可见。
- `home_greeting_test.dart`：端口 `put` 后首页头像立即从首字回退切换为图片。
- `user_avatar_test.dart`：同一端口广播时多个已挂载头像一起刷新；销毁后退订；未接线端口回退首字不报错。
- `task_create_page_test.dart`：未选关联人提交被拦并显示错误；既有成功用例补选关联人。
- `TaskApiTest`：缺省与空数组都 400 且不进入服务层；既有成功请求体补关联人。
- `TaskOpenApiContractTest`：两份快照的 `required` 与 `minItems` 与代码一致。
- `TaskWriteValidationHttpTest` / `TaskTextLimitHttpTest`：编辑、重提与文本上限请求体不含关联人字段时仍按原语义校验，不被关联人必填拦截。
