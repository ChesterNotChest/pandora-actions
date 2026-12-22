# Plan Review

## Review Record

- Change: align-customer-personal-type-and-mobile-entry
- Reviewer: fresh-context reviewer（独立上下文复核）
- Access: read-only；唯一写入为 review.md
- Reviewed plan: proposal.md, specs/backend--customer/spec.md, specs/backend--customer-import/spec.md, specs/frontend--admin-customer-import/spec.md, specs/frontend--field-customer-detail/spec.md, specs/frontend--field-customer-list/spec.md, design.md, test-plan.md
- Invalidation scope: any semantic change to a requirement, scenario, design decision, scenario mapping, test/check locator, Assertion scope, or Coverage note. Recomputing a checkbox after checking unchanged assertions, or external run/log changes alone, does not invalidate this review.
- Scope limit: planning only. Implementation, task completion, test execution, and archive readiness are out of scope.

## Findings

### Blocking

- None.

### Non-blocking

- None.

## Verdict

VERDICT: APPROVE

## 实现走审修复记录（2026-12-22，PR #162）

- 审查基线：`5157074f` 已处置前端筛选链路、迁移夹具和契约/主规格用词；本轮补齐审查阻塞项中仍缺失的自动化覆盖与一致性。
- 阻塞项修复：
  - 前端筛选链路：`customer_directory_controller.dart` 在失权和会话清理时同时清空 `customerType`；`customer_directory_page_test.dart` 新增 `顶部筛选与默认全部`、`类型关键词分组分页同源`、`筛选权限失败隔离`；`customer_api_repository_test.dart` 补齐 `ORDINARY` 解码拒绝并统一用例名 `目录请求携带客户类型筛选`；`customer_list_page_test.dart`、`customer_forms_test.dart`、`customer_detail_page_test.dart`、`customer_import_test.dart` 更新“普通”断言为“个人/企业”，新增客户类型选项与导入载荷新字面量测试。
  - 迁移与旧值拒绝：`V70__customer_personal_type.sql` 同步更新列注释为 `ENTERPRISE / PERSONAL`；新增 `CustomerPersonalTypeMigrationMysqlTest.java`（`migratesOrdinaryToPersonalAndEnforcesConstraint`、`rejectsLegacyOrdinaryAtDatabaseAndApi`）；补齐 `CustomerPermissionMysqlTest.rejectsOrdinaryCustomerType`、`CustomerDirectoryMysqlTest.filtersSectionsAndPagesByCustomerType`、`CustomerHttpTest.filtersDirectoryByTypeWithinVisibleScope`、`CustomerHttpTest.rejectsDirectoryWithoutViewPermission`、`CustomerImportHttpTest.rejectsOrdinaryAtExistingDtoBinding`，并在 `strictShapeAndUnknownFields`/`fieldBoundariesRejectWholeRequest` 增加 `ORDINARY` 拒绝断言。
  - 契约与主规格：`backend--customer`、`frontend--admin-customer-import`、`frontend--field-customer-list` 主规格残留的客户类型“普通/ORDINARY”文案已与新实现统一；两份 OpenAPI 保持 `PERSONAL`。
  - 服务端目录原生聚合参数改为按字符串绑定 `customer_type`，避免枚举原生查询绑定歧义。
- 验证证据：
  - 前端：`flutter test --no-pub test/field/customers test/admin/customers test/field/task_detail/task_customer_picker_test.dart test/field/task_detail/task_customer_section_test.dart` 通过（157 通过，2 个既有跳过）；`flutter analyze --no-pub` 覆盖改动目录无问题。
  - 后端：`./mvnw.cmd -o -q test-compile -DskipTests` 通过。
  - 环境限制：本机无 MySQL 服务且未配置 `PANDORA_MYSQL_TEST`，MySQL/HTTP/迁移用例仅完成编译与静态核对，未在本机执行；需在具备隔离 MySQL 的环境运行对应测试类验证。

## dev 同步与复审记录（2026-12-22，PR #162）

- 同步基线：在隔离 worktree 合并最新 `origin/dev` `f9374241`（merge commit `0a4bd9d9`），无文本冲突；未合并到 dev。
- 语义冲突处理：最新 dev 已新增 `V69__employee_contract_salary.sql`，与本分支原 `V69__customer_personal_type.sql` 存在 Flyway 版本冲突；已将客户类型迁移重命名为 `V70__customer_personal_type.sql`，同步更新迁移测试中的版本断言（先迁移到 dev 的 V69，再执行 V70）、change design/tasks 引用；OpenAPI 与生成客户端自动合并保留 dev 新增接口及本分支客户类型枚举/筛选参数。
- 复审验证：
  - 前端：`flutter test --no-pub test/field/customers test/admin/customers test/api_field/customer_api_repository_test.dart test/field/task_detail/task_customer_picker_test.dart test/field/task_detail/task_customer_section_test.dart` 通过（174 通过，2 个既有跳过）；修改文件 `dart format --set-exit-if-changed` 无变更。
  - 后端：`./mvnw.cmd -o -q test-compile -DskipTests`（合并 dev 后）通过；MySQL 测试仍因本机无 MySQL 未执行。
  - OpenSpec 严格校验：`openspec validate align-customer-personal-type-and-mobile-entry --strict` 通过；`openspec validate --all --strict` 通过（86 passed, 0 failed）。

## 归档记录（2026-12-22，PR #162）

- 归档位置：`openspec/changes/archive/2026-12-22-align-customer-personal-type-and-mobile-entry/`。
- 任务状态：`tasks.md` 12/12 完成。
- 主规格同步：`backend--customer`（类型旧值拒绝、目录类型筛选、旧值单向硬迁移）、`backend--customer-import`（默认 PERSONAL、旧值请求体拒绝）、`frontend--admin-customer-import`（客户类型选项与线值）、`frontend--field-customer-detail`（类型展示/编辑统一企业个人）、`frontend--field-customer-list`（类型文案、无导入入口、客户总表类型筛选）已同步至 `openspec/specs/`。
- 校验：同步后 `openspec validate --specs --strict` 通过（79 passed, 0 failed）；归档后 `openspec validate --all --strict` 通过（85 passed, 0 failed）；`openspec validate --archived --strict` 中本归档 change 通过，另有 26 个既有归档项失败（与本 change 无关，未改动）。
