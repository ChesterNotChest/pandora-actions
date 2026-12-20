# Tasks

## 1. 客户类型枚举、数据库单向迁移与主规格同步

- [ ] 1.1 按 design D1/D2 更新 `CustomerType.java`、客户实体/DTO/服务层错误文案、审计投影及测试夹具为 `ENTERPRISE`/`PERSONAL`；新增 `pandora_server/src/resources/db/migration/V69__customer_personal_type.sql`，硬改旧 `ORDINARY` 为 `PERSONAL`、替换 `ck_customer_type` 并显式保留 `updated_at`，不创建备份/兼容/双写/回退路径。更新并运行 `pandora_server/src/com/pandora/server/tests/CustomerTest/` 的 `CustomerPermissionMysqlTest.java`、`CustomerFoundationMysqlTest.java`、`CustomerHttpTest.java`、`CustomerPersonalTypeMigrationMysqlTest.java` 及 `CustomerImportTest/CustomerImportHttpTest.java` 旧值请求体拒绝用例；验证普通写返回 `VALIDATION_FAILED` 定位 `customerType`、导入按现有 DTO/Jackson 整单 `VALIDATION_FAILED` 定位 `body`（不新增逐行解析/行级字段）。映射 test-plan：`backend--customer` / 客户基础字段与类型 / 客户类型往返、字段边界与整单拒绝；`backend--customer` / 客户类型旧值单向硬迁移 / 存量旧值硬迁移与约束、旧字面量写入拒绝。
- [ ] 1.2 更新主规格 Purpose 与主 sidecar 客户类型术语：`openspec/specs/backend--customer/spec.md` Purpose 的“企业或普通类型，普通客户接口由创始人全量维护”改为“企业或个人类型，个人客户接口由创始人全量维护”；`openspec/specs/backend--customer/test-plan.md` 中客户类型“普通”文案改为“个人/PERSONAL”，保留“普通人员/普通关联/普通创建/普通列表”等非客户类型用语。验证：人工 diff/文本核对，不新增检查脚本。

## 2. 客户导入默认类型与既有请求体错误边界

- [ ] 2.1 按 design D1/D5 更新 `CustomerImportService.java` 新客户默认类型为 `PERSONAL`，同步导入测试夹具与期望；保持 `CustomerImportDtos` 的枚举字段及现有 DTO/Jackson 请求体绑定错误映射，不实现逐行字符串解析或 `rows.<行号>.customerType` 承诺。更新并运行 `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java`、`CustomerImportHttpTest.java`；映射 test-plan：`backend--customer-import` / 客户名称与字段写入边界 / 新客户默认与既有资料保留、同名歧义与精确比较、既有类型与备注主动编辑、旧类型字面量沿用现有请求体拒绝。
- [ ] 2.2 更新 `openspec/specs/backend--customer-import/test-plan.md` 中“类型普通”等客户类型文案为“类型个人（PERSONAL）”，保留“普通新建/普通接口/普通权限矩阵”等非客户类型用语；验证：人工文本核对。

## 3. 客户目录类型筛选与服务端同源查询

- [ ] 3.1 按 design D3 更新 `CustomerController.java`、`CustomerOperations.java`、`CustomerRepository.java`：`GET /api/customers/directory` 增加可选 `customerType=PERSONAL|ENTERPRISE`，同一谓词下推到 `countSearch`、`searchDirectoryPage`、`aggregateDirectorySections`，缺省全部、非法类型返回 `VALIDATION_FAILED`，保持原查看权限、关键词、名称分组/排序、分页与 `total` 同源。更新并运行 `CustomerHttpTest.java`（含 `rejectsDirectoryWithoutViewPermission`）、`CustomerDirectoryMysqlTest.java`、`CustomerPermissionMysqlTest.java`；映射 test-plan：`backend--customer` / 可见目录分页与分组位置 / 可见范围与名称匹配、全局位置与分页边界、客户类型筛选与权限关键词同源。

## 4. OpenAPI 与生成客户端同步

- [ ] 4.1 按 design D3/D6 重新导出 `pandora_server/openapi.json`、同步 `pandora_actions/openapi/openapi.json`，执行 `scripts/generate-clients.sh` 更新生成 DTO/删除所有客户类型 `ORDINARY` 枚举并改为 `PERSONAL`；运行现有生成/契约检查，验证两份契约与生成物一致（不新增检查器）。

## 5. 管理端 Web 客户导入前端

- [ ] 5.1 按 design D1/D5 更新 `pandora_actions/lib/admin/features/customer_import/customer_import_page.dart`、`customer_import.dart` 及测试夹具：新客户默认“个人”/`PERSONAL`、类型下拉仅“个人/企业”、预览/提交不发送 `ORDINARY`；保持草稿只使用 preview 投影、无下单时间列、原地编辑与行级隔离。更新并运行 `pandora_actions/test/admin/customers/customer_import_test.dart`、`customer_import_page_test.dart`、`import_test_support.dart`；映射 test-plan：`frontend--admin-customer-import` / 紧凑草稿与客户匹配状态 / 单元格编辑与默认值、会员备注不落入客户备注列、草稿只使用预览投影、草稿不展示下单时间、X 图标与客户匹配行色、客户类型选项与线值。
- [ ] 5.2 更新 `openspec/specs/frontend--admin-customer-import/test-plan.md` 中“默认类型普通/备注空”等客户类型文案为“默认类型个人/备注空”，保留非客户类型“普通”用语；验证：人工文本核对。

## 6. 员工端客户类型、列表、详情与移动端无导入边界

- [ ] 6.1 按 design D1/D4 更新 `customer_models.dart`、`customer_projection_codec.dart`（只接受 `ENTERPRISE`/`PERSONAL`，`ORDINARY`/未知抛格式错误）、`customer_api_repository.dart`、客户表单/详情/遗留列表/目录类型标签与任务客户展示为“个人/企业”，并保持移动端无客户导入入口。更新并运行 `pandora_actions/test/api_field/customer_api_repository_test.dart`、`test/field/customers/customer_list_page_test.dart`、`customer_forms_test.dart`、`customer_detail_page_test.dart`、`test/field/task_detail/task_customer_picker_test.dart`、`task_customer_section_test.dart`；映射 test-plan：`frontend--field-customer-list` / 客户列表与创始人动作 / 创始人与管理员看到不同集合、列表失败分页与搜索；`frontend--field-customer-list` / 客户资料手工维护 / 边界输入与草稿保留；`frontend--field-customer-detail` / 客户详情原位编辑且非创始人只读 / 原位编辑和只读身份、失权和切换不串数据。
- [ ] 6.2 同步核对并更新 `openspec/specs/frontend--field-customer-list/test-plan.md`、`openspec/specs/frontend--field-customer-detail/test-plan.md` 如存在的客户类型“普通”文案（保留“普通人员/普通关联/普通列表”等非类型用语）；验证：人工文本核对。

## 7. 客户总表顶部类型筛选

- [ ] 7.1 按 design D3/D4 更新 `customer_repository.dart`、`customer_api_repository.dart`、`customer_directory_controller.dart` 及全部测试假实现：目录接口传可选 `customerType`（选择个人/企业发送 `PERSONAL|ENTERPRISE`，全部/清空筛选不发送该参数）；切换筛选保留关键词、清空 `_pages/_pageRequests/_pageFailures` 与 sections/total、递增代数并丢弃迟到响应。更新并运行 `pandora_actions/test/api_field/customer_api_repository_test.dart`；映射 test-plan：`frontend--field-customer-list` / 客户总表客户类型筛选 / 顶部筛选与默认全部、类型关键词分组分页同源、筛选权限失败隔离。
- [ ] 7.2 按 design D4 更新 `pandora_actions/lib/field/pages/field_customer_directory_page.dart` 顶部“全部/个人/企业”筛选与加载/空态/失败/失权交互，保留原新建/只读权限及无导入入口；更新并运行 `pandora_actions/test/field/customers/customer_directory_page_test.dart`、`customer_navigation_test.dart` 及预览/导航夹具；映射 test-plan：`frontend--field-customer-list` / 客户总表客户类型筛选 / 顶部筛选与默认全部、类型关键词分组分页同源、筛选权限失败隔离（服务端可见范围/拒绝由任务 3.1 用例保障）。
