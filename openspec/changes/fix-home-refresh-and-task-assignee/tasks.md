# Tasks

## 1. 首页头像随本人换头像即时刷新

- [x] 1.1 写确认测试：头像端口写入新字节后，已挂载的首页问候头像从姓名首字切换为图片，无需重建页面；组件销毁后不再响应广播
- [x] 1.2 实现：`AvatarRepository.updates` 通知源；`AvatarApiRepository` 写入/失效后广播；`UserAvatar` 订阅、换绑并重读会话缓存，`dispose` 退订
- [x] 1.3 同步测试替身（`FakeAvatarRepository`、门控仓库）并保持既有头像用例通过

## 2. 月视图 15 秒轮询刷新

- [x] 2.1 写确认测试：可见月视图满 15 秒触发一次静默读取；切周视图、页面不可见时不读取；详情遮挡后切后台再恢复不重启；卸载无残留计时器
- [x] 2.2 实现：`FieldCalendarPage` 计时器只在「可见 + 前台 + 月层级」存在，tick 复用 `CalendarController.refresh()`，并防重入
- [x] 2.3 修复 `FieldPageFrame` 可见性拆分：`_appForeground` 与 `_routeVisible` 分开维护、取交集，恢复前台不解除路由遮挡
- [x] 2.4 分页读取可取消：`_readRange` 带本轮 key，发页前与每页返回后用 `LoadCoordinator.isCancelled` 自检；取消范围覆盖可见月份
- [x] 2.5 首帧可见性同步：`_frameVisible` 未回调前用 `lifecycleState` + `TickerMode` 计算，后台首帧不发起读取
- [x] 2.6 补回归用例：第一页在途时切周/退后台不再请求下一页；后台首帧读取次数为 0

## 3. 创建任务必须至少一个关联人

- [x] 3.1 写确认测试：创建页未选关联人提交被拦并显示「请至少选择一个关联人」；后端缺省与空数组均 400 且不进入服务层
- [x] 3.2 实现：`TaskCreateRequest.assigneeUserIds` 声明 `@NotNull` + `@Size(min = 1)`，由 `@Valid` 在服务层前拒绝；创建页 `validate(requireAssignees: true)` 与错误文案渲染
- [x] 3.3 更新既有创建成功用例，补选关联人；编辑/重提校验保持不变
- [x] 3.4 同步契约：两份 `openapi.json` 把 `assigneeUserIds` 标为 required + `minItems: 1`，运行 `build_runner` 重新生成客户端，并新增 `TaskOpenApiContractTest` 守卫

## 4. 验证

- [x] 4.1 后端：`TaskApiTest`、`TaskOpenApiContractTest`、`TaskWriteValidationHttpTest`、`TaskTextLimitHttpTest` 通过
- [x] 4.2 前端：创建页、标签创建、头像组件、首页问候、月视图轮询、分页取消、页面框架可见性测试通过
- [x] 4.3 `dart format` 与 `flutter analyze` 无新增问题
