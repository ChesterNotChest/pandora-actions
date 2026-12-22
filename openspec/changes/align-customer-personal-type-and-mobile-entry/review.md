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
  - 迁移与旧值拒绝：`V69__customer_personal_type.sql` 同步更新列注释为 `ENTERPRISE / PERSONAL`；新增 `CustomerPersonalTypeMigrationMysqlTest.java`（`migratesOrdinaryToPersonalAndEnforcesConstraint`、`rejectsLegacyOrdinaryAtDatabaseAndApi`）；补齐 `CustomerPermissionMysqlTest.rejectsOrdinaryCustomerType`、`CustomerDirectoryMysqlTest.filtersSectionsAndPagesByCustomerType`、`CustomerHttpTest.filtersDirectoryByTypeWithinVisibleScope`、`CustomerHttpTest.rejectsDirectoryWithoutViewPermission`、`CustomerImportHttpTest.rejectsOrdinaryAtExistingDtoBinding`，并在 `strictShapeAndUnknownFields`/`fieldBoundariesRejectWholeRequest` 增加 `ORDINARY` 拒绝断言。
  - 契约与主规格：`backend--customer`、`frontend--admin-customer-import`、`frontend--field-customer-list` 主规格残留的客户类型“普通/ORDINARY”文案已与新实现统一；两份 OpenAPI 保持 `PERSONAL`。
  - 服务端目录原生聚合参数改为按字符串绑定 `customer_type`，避免枚举原生查询绑定歧义。
- 验证证据：
  - 前端：`flutter test --no-pub test/field/customers test/admin/customers test/field/task_detail/task_customer_picker_test.dart test/field/task_detail/task_customer_section_test.dart` 通过（157 通过，2 个既有跳过）；`flutter analyze --no-pub` 覆盖改动目录无问题。
  - 后端：`./mvnw.cmd -o -q test-compile -DskipTests` 通过。
  - 环境限制：本机无 MySQL 服务且未配置 `PANDORA_MYSQL_TEST`，MySQL/HTTP/迁移用例仅完成编译与静态核对，未在本机执行；需在具备隔离 MySQL 的环境运行对应测试类验证。
