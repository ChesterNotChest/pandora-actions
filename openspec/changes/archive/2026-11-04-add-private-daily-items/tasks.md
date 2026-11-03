# Tasks

## 1. 数据模型与迁移

- [x] 1.1 新增 V42 `daily_item` 迁移与 `DailyItem` 实体，固定最小列、逻辑删除和 owner 范围索引，不含 `end_time`/状态；通过 `DailyItemMigrationMysqlTest::v42CreatesMinimalTableAndOwnerRangeIndex`、`DailyItemMigrationMysqlTest::v42LeavesExistingRowsUntouchedAndDoesNotBackfill`、`DailyItemSchemaContractTest::tableAndEntityHaveNoEndTimeOrStatus` 验证。覆盖 `backend--daily-item` / 每日事项表保持最小形状 / V42 建立最小表、迁移不修改历史数据。
- [x] 1.2 实现创建与更新的服务端 UTC 毫秒审计时间及逻辑删除时间刷新；通过 `DailyItemMysqlTest::createAndPatchPersistUtcMillisAndAuditColumns`、`DailyItemServiceTest::deleteMarksDisabledAndRefreshesUpdatedAt` 验证。覆盖 `backend--daily-item` / 每日事项表保持最小形状 / 审计字段由服务端写入、`backend--daily-item` / 部分更新 / 更新时间刷新而创建时间不变、`backend--daily-item` / 逻辑删除 / 删除后不再出现在范围读取。

## 2. 请求契约与 Web 校验

- [x] 2.1 新增 `DailyItemCreateRequest`、`DailyItemEditRequest`、`DailyItemView` 与严格 JSON 配置，固定 snake_case、DTO compact constructor strip 后 Bean Validation 和 `@AssertTrue` 空更新；通过 `DailyItemApiTest::createValidatesContentLengthBoundaries`、`DailyItemApiTest::createRejectsTimeWithoutOffsetOrExcessPrecision`、`DailyItemApiTest::patchRequiresAtLeastOneField` 验证。覆盖 `backend--daily-item` / 创建与时间输入 / 内容为空或超长被拒绝、时间缺少偏移或超过毫秒被拒绝、`backend--daily-item` / 部分更新 / 空更新被拒绝。
- [x] 2.2 实现请求体 owner 拒绝、查询 owner 忽略、路径 owner 无路由，以及四个显式 `@Operation` operationId；通过 `DailyItemApiTest::createRejectsOwnerAndUnknownFields`、`DailyItemApiTest::patchRejectsOwnerAndUnknownFields`、`DailyItemApiTest::queryOwnerParameterIsIgnored`、`DailyItemApiTest::ownerPathSegmentHasNoRoute`、`DailyItemApiTest::controllerForwardsOnlyActorId` 验证。覆盖 `backend--daily-item` / 每日事项仅由本人读写 / 请求体 owner 被拒绝、查询与路径 owner 不形成接口、管理员也不绕过。
- [x] 2.3 新增每日事项不存在错误工厂与统一错误响应，接入 Bearer 身份解析；通过 `DailyItemApiTest::errorsUseUnifiedResponseShape`、`DailyItemApiTest::allEndpointsRequireAuthorization`、`DailyItemApiTest::deleteMissingReturnsNotFound`、`DailyItemApiTest::nonOwnerPatchAndDeleteReturnForbidden` 验证。覆盖 `backend--daily-item` / 每日事项仅由本人读写 / 未认证请求被拒绝、非本人不能修改或删除、`backend--daily-item` / 逻辑删除 / 重复删除返回不存在、`backend--daily-item` / 统一错误与契约同步 / 错误体结构一致。

## 3. 数据访问与业务服务

- [x] 3.1 实现 `DailyItemRepository`（save、按 id 锁归属事实、按 id+owner 锁有效行、按 owner 范围读取，无物理删除）与 `DailyItemService` 的创建、范围读取、部分更新和逻辑删除；通过 `DailyItemServiceTest` 全类、`DailyItemMysqlTest::rangeExcludesOtherOwnersAndDeletedItems`、`DailyItemMysqlTest::rangeIsLeftClosedRightOpenAndSorted`、`DailyItemMysqlTest::crossOwnerMutationsAreForbiddenAndLeaveAllRowsUnchanged`、`DailyItemMysqlTest::privilegedRolesDoNotBypassOwnership`、`DailyItemMysqlTest::deleteKeepsPhysicalRowAndHidesFromRange` 验证。覆盖 `backend--daily-item` / 每日事项仅由本人读写 / 本人读取只得到自己的事项、非本人不能修改或删除、管理员也不绕过、`backend--daily-item` / 时间范围读取 / 左闭右开边界、稳定排序、不返回他人或已删除事项、`backend--daily-item` / 部分更新 / 只改内容保留时间、只改时间保留内容、`backend--daily-item` / 逻辑删除 / 删除保留数据行且无物理删除接口。
- [x] 3.2 实现 `DailyItemController` 四个端点和仅接收 Bearer 的当前 actor id；通过 `DailyItemApiTest::createReturnsMinimalShape`、`DailyItemApiTest::emptyRangeReturnsEmptyArray`、`DailyItemApiTest::patchAndDeleteReturnUnifiedResponses` 验证。覆盖 `backend--daily-item` / 创建与时间输入 / 创建成功返回最小形状、服务端不按业务日取整、`backend--daily-item` / 时间范围读取 / 空范围成功返回空数组、`backend--daily-item` / 逻辑删除 / 删除后不再出现在范围读取。

## 4. 契约与共享客户端

- [x] 4.1 用隔离测试库和实际服务端执行 `python scripts/ci/check_contract.py --refresh`，更新两份 OpenAPI 快照与 shared Dart 客户端，不手写契约或 DTO；通过 `DailyItemOpenApiContractTest::snapshotsContainDailyItemEndpoints` 和不带 `--refresh` 的 `python scripts/ci/check_contract.py` 验证。覆盖 `backend--daily-item` / 统一错误与契约同步 / OpenAPI 与生成客户端同步。

## 5. 回归与交付

- [x] 5.1 运行六个 `DailyItem*Test` 定向测试，并运行 `GlobalExceptionHandlerTest`、`TimeZoneProtocolTest`、`UserRequestJsonContractTest` 等相关既有回归；记录命令、环境与结果。覆盖 `backend--daily-item` / 统一错误与契约同步 / 错误体结构一致及既有错误/时刻契约不回退。
- [x] 5.2 更新本轮 `QUESTIONS.md` 条目计数，执行 `openspec validate add-private-daily-items --strict`，核对 OpenAPI/客户端生成物与 diff 后按仓库提交格式分类 commit；不 push、不建 PR、不合并 dev、不归档。报告提交 SHA、测试证据与生成客户端的每日事项 API 名。

## Workflow follow-up

- 归档、同步主规格、`anvil-test-plan` sidecar、推送与 PR 由父代理统一处理。

## Validation evidence

- 纯 API、服务、结构与既有错误/时刻回归：Windows JDK 17 执行 `./mvnw -B -Dtest=DailyItemApiTest,DailyItemServiceTest,DailyItemSchemaContractTest,DailyItemOpenApiContractTest,GlobalExceptionHandlerTest,TimeZoneProtocolTest,UserRequestJsonContractTest test`，50 项通过，0 失败、0 错误、0 跳过。
- 补强后的真实数据库验证：WSL Ubuntu、Java 21、MySQL 8.0.46，使用隔离的 `pandora_test_daily_items_20261104` 与迁移测试库；运行 `./mvnw -B -Dmaven.repo.local=/mnt/c/Users/chest/.m2/repository -Dtest=DailyItemMysqlTest,DailyItemMigrationMysqlTest surefire:test`，8 项通过，0 失败、0 错误、0 跳过。执行的是 Windows JDK 17 已编译的本次类文件，未跳过任何数据库断言。
- 本机 Windows Java 到 WSL 的早期数据库连接失败属于环境失败，不能当作测试通过；上述 WSL 内直连重跑已覆盖全部 8 项数据库测试。
- 契约由实际服务端导出，客户端由仓库生成器生成。首次 `--refresh` 在 Flutter 插件软链接阶段遇到本机 Developer Mode 限制；完成生成后重新运行 `python scripts/ci/check_contract.py`，实际契约导出、客户端生成、静态分析和生成物漂移检查均通过。
- 映射复选框仅表达独立映射复核结论；运行结果以本节及命令日志为准。
