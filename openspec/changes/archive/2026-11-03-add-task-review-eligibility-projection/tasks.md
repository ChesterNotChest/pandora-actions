# Tasks

## 1. 后端投影

- [x] 1.1 在 `TaskDetailResponse` 增加 `reviewEligible`，保留既有构造器并提供带投影的规范构造器；`TagProjection` 保留该字段。验证：编译通过，既有构造器调用不破坏。
- [x] 1.2 在 `TaskService.toDetail` 按“待审核/待关闭 + 非本人 + `TaskPermission.canReview`”实时计算投影，本人与不可审核状态短路 false。验证：`TaskServiceTest` 新增用例通过；对应 `backend--task / 任务详情提供审核资格投影` 各场景。
- [x] 1.3 增加 `TaskServiceTest`：合格待审核/待关闭 true、本人 false、进行中/已驳回/已关闭 false、组织外关联 false、同级/更高创建者 false、不绕过审核、职位变化后重算。验证：`./mvnw.cmd -B -ntp -Dtest=TaskServiceTest test`。
- [x] 1.4 增加 `TaskApiTest` 详情 JSON 序列化断言，确认字段实际输出。验证：`./mvnw.cmd -B -ntp -Dtest=TaskApiTest test`。

## 2. 前端消费投影

- [x] 2.1 删除 `_withinSuperiorScope`、`_querySuperiorScope`、`_strictlyHigher` 及部门/团队/成员/用户关系扫描；仅用 `raw.reviewEligible ?? false` 决定 strictSuperior。验证：代码检索无组织扫描调用；`task_detail_api_test.dart` 通过。
- [x] 2.2 改写/新增 API 测试：有权显示审核且不请求 `/api/departments`、`/api/teams`、`/api/user-departments`、团队成员或 `/api/users` 集合；false/缺失仍可读；本人与不可审核状态隐藏动作。验证：`flutter test --no-pub test/api_field/task_detail_api_test.dart`。
- [x] 2.3 增加页面用例：投影不可审核仍展示详情、不显示“无权限”提示、状态保持待审核。验证：`flutter test --no-pub test/field/task_detail/task_detail_page_test.dart`。

## 3. 契约与静态检查

- [x] 3.1 启动隔离 MySQL，运行 `python scripts/ci/check_contract.py --refresh` 更新 OpenAPI 快照与生成客户端。验证：命令退出 0，生成文件只含预期字段变化。
- [x] 3.2 运行 `python scripts/ci/check_contract.py`（非 refresh）确认无漂移。验证：退出 0。
- [x] 3.3 运行 `dart format --set-exit-if-changed lib test tool`、`flutter analyze --no-pub` 与全量 `flutter test --no-pub`。验证：格式 0 变更、分析无问题、全量测试通过。

## 4. 规格与测试映射

- [x] 4.1 运行 `openspec validate add-task-review-eligibility-projection --strict` 与全量 strict。验证：通过。
- [x] 4.2 实现完成后核对 `test-plan.md` 的定位器存在且断言一致；仅对已存在/已新增且断言核对过的行标记 `[X]`，不写运行/通过状态。验证：逐条对照测试源码。

## Workflow follow-up

- 归档本 Anvil change，并运行 `anvil-test-plan` 更新 `backend--task`、`frontend--field-task-detail` 主规格 sidecar。
- 修复 `frontend--people-lookup` 主规格 sidecar 的日志探测映射与错误分类，移除跨能力/自由格式的失效段落。
- 不推送；父审计后决定远端操作。
