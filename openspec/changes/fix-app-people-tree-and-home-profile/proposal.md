# Proposal

## Why

员工树缺少权威的部门级业务可见性提示：部门节点被灰显却仍可进入，用户无法判断这是目录不可见还是员工视图/日历无权；首页问候头部也没有进入现有「我的」的路径，旧规格还明确禁止展示用户 ID。本轮在不扩大业务权限、不逐部门逐人发请求、不改数据库的前提下，补上服务端部门级提示与首页身份入口。

## What Changes

- 在现有 `GET /api/departments` 的部门摘要中增加 `restrictedBusiness`：由服务端使用与人员级任务/日志查看相同的权限矩阵和组织事实，在一次有界快照内批量计算；为 true 表示该部门至少有一名目录可见、非管理员/创始人的在职成员，当前操作者不能同时查看其人员级任务与日志。客户端不得按职位或目录可见性猜测。
- 员工树读取该字段：根层部门节点为 true 时显示灰色背景/文字但仍保留原点击动作，可正常进入；不显示锁图标或“无权限”文字，也不因进入部门扩大员工视图或日历权限。为 false 时正常显示；字段缺失、null 或非布尔按契约错误处理，不补 false。该字段只覆盖根层部门节点；团队、其他人员及部门全部人员行本轮不改变，选人模式沿用原规则。
- 不在客户端逐部门、逐人补发 HTTP，也不新增部门级授权表或缓存；服务端一次快照复用现有 `TaskOrganizationFacts`、`OrganizationHierarchy`、`PermissionService` 事实，批量得到部门提示。
- 首页问候头部显示头像、姓名问候和本人当前数字 ID；头像与 ID 均可点击进入现有「我的」栏根，姓名问候保留。铃铛仍是独立至少 48×48 命中区，与身份入口不重叠，不新增第六个底部栏目或独立按钮。
- 修改 `frontend--field-home` 中“问候不显示用户 ID”的旧合同及相应场景；头像/ID 入口不改变 84 高问候、头像几何和姓名基线。当前按现行数字 ID 显示，UUID 切换由后续变更统一完整定位/短前缀约定，本轮不改库。
- 不修改 `backend--task`、`backend--journal`、`backend--user`、权限矩阵、部门 CRUD 合同或任何 liaison/客户授权表。

## Capabilities

### New Capabilities

无。

### Modified Capabilities

- `backend--department`: 部门集合新增当前操作者的必填布尔 `restrictedBusiness` 提示，并规定其批量计算、可见成员范围、缺字段契约错误与非集合摘要不读取该字段。
- `frontend--people-lookup`: 部门节点按服务端提示灰度但保持可进入；人员行灰显与逐人复核合同不变，客户端不做部门聚合。
- `frontend--field-home`: 问候显示本人数字 ID，头像与 ID 均可进入「我的」；撤销“不显示用户 ID”和“问候不是资料入口”的旧描述，铃铛保持独立。

## Impact

- 后端：新增集合专用 `DepartmentListSummary.java`，改 `DepartmentService.java`、`DepartmentController.java`、`DepartmentServiceTest.java`、`DepartmentControllerTest.java`；`DepartmentSummary.java` 与非集合归属路径、`DepartmentRepository.findSummaries` 的 JPQL 保持不变。无新表、无迁移、无新端点；`/api/departments` 新增必填 boolean 字段。
- APP：`people_lookup_repository.dart`、`people_lookup_api_repository.dart`、`people_lookup_page.dart`、`home_greeting_header.dart`、`field_home_page.dart`；生成客户端随 OpenAPI 字段更新。管理端 `backend_organization_repository.dart` 仅把 `/api/departments` 的生成类型适配为新集合 DTO，不读取 `restrictedBusiness`、不改变组织页面行为。
- 测试：扩展 `test/shared/people_lookup_page_test.dart`、`test/shared/people_lookup_api_repository_test.dart`、`test/field/home/home_greeting_test.dart`、`test/field/home/home_notification_badge_test.dart`、`test/api_admin/organization/backend_organization_repository_test.dart`。
- 不新增路由或底部栏目；不改变 `/api/departments` 的读取权限、分页和排序。
