# Tasks

## 1. backend--department 集合提示

- [ ] 1.1 按 design D1/IEC 新增集合专用 `DepartmentListSummary`（primitive `boolean restrictedBusiness`），改 `DepartmentService.readDepartments` 的映射与 `DepartmentController.list` 返回类型；`DepartmentSummary` 和非集合归属路径保持不变。验证：`DepartmentControllerTest` 断言集合项含必填 boolean；`UserServiceTest` 断言用户详情归属摘要不读取该字段；覆盖 `backend--department / 部门集合读取与部门数计数 / 集合分页稳定`、`backend--department / 部门集合提示字段契约 / 集合响应缺少或类型错误`、`... / 非集合摘要不读取提示`。
- [ ] 1.2 按 design D1 在 `DepartmentService` 内用一次 `TaskOrganizationFacts.snapshot()`、`OrganizationHierarchy.fromSnapshot` 和一次日志权限准则批量计算本页部门；BiPredicate 必须写成 `(viewerId, anchorId) -> personAnchorHit(anchorId, viewerId)`，`ownedBy` 用静态工厂。验证：`DepartmentServiceTest` 覆盖负责人看下属、下属看负责人、跨部门、空部门、单次快照、快照失败不伪装 false、提示不扩权；覆盖 `backend--department / 部门业务可见性提示批量计算 / 部门负责人与普通成员看到不同提示`、`... / 空部门与批量边界`、`... / 提示为 true 不扩大业务权限`、`... / 快照失败不伪装全可见`。
- [ ] 1.3 补新测试 `DepartmentServiceTest::归档部门不计入部门集合与提示`：逻辑删除部门不出现在集合、计数和提示计算中，且仍保留其成员关系事实。验证：在 `pandora_server` 运行 `.\mvnw.cmd -q -Dtest=DepartmentServiceTest test`；覆盖 `backend--department / 部门集合读取与部门数计数 / 逻辑删除不计`。
- [ ] 1.4 按 design D1/D4 执行 OpenAPI 契约导出与客户端生成：数据库可用时在 Git Bash/WSL 运行 `pandora_server/scripts/export-openapi.sh`，再运行 `scripts/generate-clients.sh`（同步 `pandora_actions/openapi/openapi.json` 并执行 `dart run build_runner build`）；确认生成的 `DepartmentListSummary.restrictedBusiness` 为 required boolean，非集合 `DepartmentSummary` 不增加该字段。验证：检查生成的客户端与契约 diff 只含预期变更；客户端生成、依赖锁更新和正常 sync 是允许的实施动作。覆盖 `backend--department / 部门集合提示字段契约 / 集合响应缺少或类型错误`。
- [ ] 1.5 按 design D4 适配管理端 `backend_organization_repository.dart` 的生成集合类型；只读 `deptId/deptName/leaderId`，不读取 `restrictedBusiness`，不改变组织页面行为。验证：`test/api_admin/organization/backend_organization_repository_test.dart` 断言新集合 DTO 可解析、原组织数据不变；覆盖 `backend--department / 部门集合读取与部门数计数 / 集合分页稳定`。
- [ ] 1.6 在 `pandora_server` 执行 `.\mvnw.cmd -q -Dtest=DepartmentServiceTest,DepartmentControllerTest,UserServiceTest test`，确认方向性、批量、失败、归档和契约测试通过；不新增表/迁移/接口。

## 2. frontend--people-lookup 部门灰度

- [ ] 2.1 按 design D2/IEC 在 `PeopleLookupApiRepository` 用严格 `_requiredBool` 解析集合 `restrictedBusiness`：缺失、null、非 bool 均为 malformed，不补 false；非集合归属摘要不经过该解析。验证：`people_lookup_api_repository_test` 断言成功 true/false 与 malformed 三态；覆盖 `frontend--people-lookup / 部门节点业务提示灰度但保持可进入 / 缺少或类型错误不猜测`。
- [ ] 2.2 按 design D2 给根层部门组行加灰色背景/文字但保留 `_go(destination)` 点击；不显示锁/无权限文字，选人模式不因业务权限禁用，团队/其他/部门全部人员保持原规则。验证：`people_lookup_page_test` 断言灰行 `onTap` 非空、点击进入部门、根层无 tasks/journals 探测，且人员行仍灰显不可点；覆盖 `frontend--people-lookup / 部门节点业务提示灰度但保持可进入 / 受限部门灰度但仍可进入`、`... / 灰度不扩大人员或日历权限`。
- [ ] 2.3 在 `pandora_actions` 执行 `flutter test test/shared/people_lookup_page_test.dart test/shared/people_lookup_api_repository_test.dart`，确认原有人员灰显/选择/分页行为未回归；对应 `frontend--people-lookup` 的三个场景均有断言。

## 3. frontend--field-home 头像与 ID 入口

- [ ] 3.1 按 design D3 在 `HomeGreetingHeader` 增加 `ID {user.id}` 文本、头像+ID 同一 `InkWell` 命中区和 `onOpenProfile`；`FieldHomePage` 缺省 `context.go(FieldRoutes.profile)`，保留姓名问候和独立 48×48 铃铛，不新增第六栏。验证：widget test 断言点击头像/ID 各触发一次回调、铃铛不触发、无会话无假入口；覆盖 `frontend--field-home / 首页头像与本人 ID 进入我的 / 点击头像进入我的`、`... / 点击本人 ID 进入我的`、`... / 铃铛与身份命中区分离`、`... / 无会话不伪造入口`、`... / 身份入口不改变问候几何`。
- [ ] 3.2 按 design D3 更新旧「不显示用户 ID」相关断言和 A→B 切换用例：ID 随会话切换、迟到头像不影响，保留姓名/头像/时段行为；验证：`home_greeting_test` 断言 84 高、头像/姓名几何、ID 位置和真实值，`home_notification_badge_test` 断言铃铛仍 48×48；覆盖 `frontend--field-home / 首页问候使用真实会话与业务时段 / 真实姓名与头像或首字降级`、`... / 切换用户不显示上一用户头像`、`... / 无会话不伪造姓名或头像`、`... / 业务时段边界`、`... / 生命周期与时段边界刷新`。
- [ ] 3.3 补真实壳导航执行步骤：在 `field_shell_integration_test.dart` 用真实 `FieldShell`/`FieldHomePage` 分别点击首页头像与本人 ID，断言 `activeBranch == FieldBranch.profile`、仍只有五个底部入口、返回首页保留姓名问候；在 `pandora_actions` 执行 `flutter test test/field/navigation/field_shell_integration_test.dart`。覆盖 `frontend--field-home / 首页头像与本人 ID 进入我的 / 点击头像进入我的`、`... / 点击本人 ID 进入我的`。
- [ ] 3.4 在 `pandora_actions` 执行 `flutter test test/field/home/home_greeting_test.dart test/field/home/home_notification_badge_test.dart test/field/home/home_page_test.dart`，确认首页既有摘要/每日事项链路与铃铛未回归；对应 `frontend--field-home` 三个需求的场景均有断言。

## 4. 跨层回归与交付验证

- [ ] 4.1 执行后端与前端目标测试，并分别运行 `openspec validate "fix-app-people-tree-and-home-profile" --type change --strict --no-interactive`：确认集合必填 boolean、方向性权限、非集合摘要独立路径、部门灰度可进入、首页头像/ID 与铃铛均覆盖。范围控制：不新增其他路由、权限或数据写入；不扩大到 liaison/客户授权表。客户端生成、依赖锁更新和正常 sync 是允许的实施动作。若实现需要改已审 test-plan 的 locator/断言，停止并请求新 review。
