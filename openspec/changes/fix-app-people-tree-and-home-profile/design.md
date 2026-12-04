# Design

## Context

`GET /api/departments` 当前返回 `DepartmentSummary(deptId, deptName, leaderId)`，由 `DepartmentRepository.findSummaries` 的 JPQL 构造器投影，服务层只做查看权限和分页。APP `PeopleLookupApiRepository` 把部门、团队、其他人员建成 `PeopleLookupRow.group`，组节点没有业务标志；人员层才逐人探测 `/api/tasks?associatedUserId=…` 与 `/api/journals?creatorId=…&start=…&end=…`，两者都非 403 才 `canViewBusiness=true`。组节点目前始终正常样式，人员行才灰显且不可点；用户要求把“部门下有超出本人业务范围的可见人员”的部门项灰显，但仍然允许进入。

首页 `HomeGreetingHeader` 在 84 高内画头像与“姓名，问候”，不显示 ID，也没有点击；右侧 `NotificationBell` 是 48×48 的 trailing。旧规格明确“不显示用户 ID”，旧设计写着“问候不是资料入口”；用户现在要求头像和本人 ID 都进入现有「我的」，同时保留姓名问候与独立铃铛。当前 `SessionUser.id` 是数字标识的字符串，UUID 迁移不在本变更。

## Goals / Non-Goals

**Goals:**

- 用服务端权威权限事实给部门目录增加一个小而具体的批量提示，使部门节点灰显但仍可进入。
- 客户端不逐部门、逐人发 HTTP，不按职位/目录可见性猜权限。
- 首页显示本人当前数字 ID，头像与 ID 均可进入现有「我的」；铃铛独立且不重叠。
- 保持人员灰显/员工视图/日历权限、部门读取权限和五栏导航不变。

**Non-Goals:**

- 不新增部门级权限表、缓存、接口或数据库迁移；不改 `backend--task`、`backend--journal`、`backend--user` 的合同。
- 不在客户端计算部门聚合，不为部门节点探测人员业务。
- 不把“部门全部人员”、团队或“其他人员”节点纳入本轮灰度；范围固定见 Fixed Scope。
- 不改 UUID、主键、登录会话或用户表；不新增第六栏/独立资料按钮。
- 不再按旧描述隐藏用户 ID；但「我的」页资料陈列仍按 `frontend--field-profile` 不展示 ID。

## Decisions

### D1 服务端：集合专用 `DepartmentListSummary`，一次快照批量计算

**API 形状**：`GET /api/departments` 返回新的 `DepartmentListSummary(deptId, deptName, leaderId, boolean restrictedBusiness)`；`restrictedBusiness` 是必填 primitive boolean，集合项必须始终包含它，不能为 null/缺失。true 表示该部门至少有一名“目录可见成员”当前不能同时查看人员级任务与日志；false 表示没有此类成员。非集合摘要（如用户详情的部门归属）继续使用原 `DepartmentSummary(deptId, deptName, leaderId)`，不携带也不读取该字段；两者使用不同的解析路径，不给集合读取留缺字段回退。字段是纯提示，不参与任何授权判定。

**可见成员口径**：与 `/api/users?departmentId=…` 的部门成员列表一致——`app_user.status=ENABLED`、`department_id=该部门`、`position_name` 不是管理员/创始人；停用、无部门、管理员/创始人排除。团队字段失效的人仍会出现在部门成员列表，因此仍纳入聚合；他们会因 `personAnchorHit=false` 被判为受限，这是有意的“目录可见但业务不可见”。

**计算位置**：`DepartmentService.readDepartments`（`@Transactional(readOnly=true)`）在分页查询后：
1. 只调用一次 `TaskOrganizationFacts.snapshot()`；该实现是 `TaskOrganizationJdbcAdapter`，固定 3 条 JDBC 查询（people/departments/teams），不是按部门或按人查询。
2. 用 `OrganizationHierarchy.fromSnapshot(snapshot)` 构造内存树。
3. 只取一次 `permissions.criterion(actor.role(), view, jrnl)`；`actor` 已在 `view()` 中解析。
4. 将快照中在职、非管理员/创始人、`departmentId` 非空的成员按部门分组；对当前页每个部门，`restrictedBusiness = 任一成员 !canViewBusiness`。
5. 将 `DepartmentSummary` 页映射为 `DepartmentListSummary`，只对本页部门计算；空页不构建快照。

**每人判定必须复用现有权限语义，且不发查询**：

```java
boolean taskVisible = member.id() == actor.id()
        ? member.active()
        : tree.personAnchorHit(member.id(), actor.id()); // 对应 TaskPermission.canViewPersonCalendar

boolean journalVisible = PermissionEvaluator.allows(
        actor, journalCriterion,
        PermissionEvaluator.ResourceFacts.ownedBy(
                new PermissionEvaluator.UserFact(member.id(), member.role())),
        // allows 的 BiPredicate 顺序是 (viewerId, anchorId)，
        // OrganizationHierarchy.personAnchorHit 的顺序是 (anchorId, viewerId)，必须反转。
        (viewerId, anchorId) -> tree.personAnchorHit(anchorId, viewerId));

boolean canViewBusiness = taskVisible && journalVisible;
```

- `ownedBy` 是静态工厂，调用 `PermissionEvaluator.ResourceFacts.ownedBy(...)`，不能写 `new ...ownedBy`。
- 不使用 `TaskPermission.canViewPersonCalendar` 或 `PermissionService.can` 逐人调用，因为前者会查 `TaskOrganizationFacts`、后者在 `hie` 时会查 `users.isAncestorOrSelf`，造成 N+1；这里用同一快照树做同样的谓词。
- 不查任务表或日志表：客户端现有探测只看“人员级任务/日志端点是否 403”，其授权来自人员/组织事实，不是具体任务/日志行；服务端提示与客户端探测保持同一判定语义。
- `restrictedBusiness` 固定采用“任一受限即 true”：混合部门也提示“含超出本人业务范围的可见人员”；不改为 allMatch，该语义在本轮固定。

**失败与事务**：`/api/departments` 仍是只读事务，不加锁、不写任何表。任一批量读取/权限准则读取失败时整次请求按现有读取错误失败，不返回 false 伪装“全部可看”。快照只存在于单次请求内，不缓存、不持久化、不跨请求复用。既有 `DepartmentRepository.findSummaries` 的三参 JPQL 投影不改；`DepartmentService` 将结果映射为集合专用 DTO，`DepartmentController.list` 返回 `PageResult<DepartmentListSummary>`。非集合摘要路径保持原 `DepartmentSummary`，不读取提示。

**替代方案**：把字段塞进共用 `DepartmentSummary` 会让用户详情等非集合摘要也被迫读取/传 false，正是本次要避免的；新增 `/api/people-lookup/departments/access` 会引入第二套目录合同和额外请求；客户端逐部门拉成员再逐人探测会产生部门×人员 HTTP；按职位/部门负责人前端猜权限会与服务端矩阵漂移。均不采用。

### D2 APP：部门组节点灰显但仍可进入，不做客户端聚合

- `PeopleLookupRow.group` 增加 `bool restrictedBusiness`（对象默认 false 只用于团队/其他/部门全部人员等内部构造）；根层部门组行必须由 `PeopleLookupApiRepository` 用 `_requiredBool(row, 'restrictedBusiness')` 解析集合响应：字段缺失、null 或非 bool 一律抛格式错误，绝不补 false。非集合归属摘要走独立模型/解析路径，不经过 `_requiredBool`。
- `PeopleLookupPage` 对根层部门组行（`row.person == null && row.restrictedBusiness && !selectionMode`）使用现有人员灰显同一色值的背景/文字：浅色背景 `#F0F0F0`、文字 `#757575`，深色背景 `#343434`、文字 `#B0B0B0`；**保留 `ListTile.onTap` 的 `_go(destination)`**，不设置 `enabled:false`，不加锁图标，不加“无权限”文字。点击后仍进入部门；组行的 chevron 和命中范围不变。
- 人员行继续使用现有 `canViewBusiness` 灰显、不可点；搜索/刷新/层级切换逻辑不变。`selectionMode`（选人）固定沿用原有规则：不因业务权限禁用/过滤候选或组行，部门灰度只在浏览模式呈现；选择候选仍由服务端写入时授权。
- 仅根层部门行受本字段影响；团队、其他人员及部门内「部门全部人员」行保持原规则，不由部门布尔推断。根层加载只调用 `/api/departments`，不因 `restrictedBusiness` 触发 `/api/tasks` 或 `/api/journals`；只有进入人员层才按现有一人两探测逻辑复核。进入灰部门不会给任何人员行 `onTap`，也不会打开员工视图/日历。
- 测试用 fake repository 返回 `restrictedBusiness=true` 的组行，断言：背景/文字灰、`onTap` 非空、点击触发 `load(department)`、根层无 tasks/journals 调用；另用缺少/非 bool 的部门响应断言格式错误，不出现正常列表。现有 `deniedPeopleAreGrayAndDisabledWithoutDialog` 继续覆盖人员行不可点。

### D3 首页：头像与本人 ID 两个入口，铃铛独立

- `HomeGreetingHeader` 新增 `VoidCallback? onOpenProfile`；`FieldHomePage` 新增可选同名回调，缺省实现 `context.go(FieldRoutes.profile)`（切换到底部现有「我的」栏根，不新增路由）。测试注入回调，不依赖 GoRouter。
- 身份布局保持 84 高：
  - 头像仍为 left0/top16、直径 46（页面绝对 x16、圆心 39,39）。
  - 姓名仍 left61、基线 46、23/600；不把姓名变成点击目标，保留“姓名，问候”。
  - 在头像下方新增 `Text('ID ${user.id}')`，left0/top64、宽 60、单行、12/400、`palette.inkMuted`、超出省略；`Key('home-greeting-id')`。ID 取 `SessionUser.id` 原值，当前为数字 ID；不拼 UUID、不截断 UUID、不改库。
  - 头像与 ID 共同放在 `Positioned(left:0, top:0, width:60*scale, height:84*scale)` 的 `Semantics(button:true, label:'我的，ID ${id}')` + `InkWell(onTap: onOpenProfile)` 内；头像和 ID 都能点，且只触发一次。姓名在右侧，不在该命中区。
  - 铃铛仍是 `trailing` 的 48×48，位于 right0/top15；身份命中区宽 60，铃铛从 right0 起，390 宽下两者不重叠；`Semantics` 不把铃铛包含进「我的」。
- 无会话/无姓名/ID 为空时不渲染头像/ID/身份入口，只显示「你好」。切换用户时 `ValueKey(user.id)` 与 ID 文本一起更新，不保留上一用户。
- ID 文本视觉上可能被 60 宽截断（长数字/UUID）；点击与无障碍语义始终携带完整 ID。UUID 生效时由后续 UUID 变更统一“完整定位/短前缀”约定，本变更不预置截断规则、不改主键。

### D4 文件与测试边界（最小改动）

- 后端新增一个 `DepartmentListSummary.java`（集合专用、primitive boolean），改 `DepartmentService.java` 的集合返回类型与映射，`DepartmentController.list` 改为返回该类型；`DepartmentSummary.java` 保持非集合摘要形状不变，`DepartmentRepository.findSummaries` 的 JPQL 不改。测试改 `DepartmentServiceTest.java`、`DepartmentControllerTest.java`，`OrganizationSummaryQueryTest` 因仓储类型未变而不改。不新建 Service/表/迁移。
- 前端修改 `people_lookup_repository.dart`、`people_lookup_api_repository.dart`、`people_lookup_page.dart`、`home_greeting_header.dart`、`field_home_page.dart`；OpenAPI 生成客户端随 `/api/departments` 新 required boolean 更新。管理端 `admin/features/organization/api/backend_organization_repository.dart` 仅把 `PageResultDepartmentSummary`/`DepartmentSummary` 适配为 `PageResultDepartmentListSummary`/`DepartmentListSummary`，仍只读 deptId/deptName/leaderId，不读取提示、不改变 UI。非集合部门摘要模型不读取该字段。
- 测试集中在 `test/shared/people_lookup_page_test.dart`、`test/shared/people_lookup_api_repository_test.dart`、`test/field/home/home_greeting_test.dart`、`test/field/home/home_notification_badge_test.dart`、`test/api_admin/organization/backend_organization_repository_test.dart`；不新增截图/PNG/备份。

## Interface / Error Contract (IEC)

| 层 | 合同 |
|---|---|
| `GET /api/departments` | `items[].restrictedBusiness: boolean`，必填；true=有至少一名目录可见成员超出当前操作者人员级任务+日志查看；false=无。字段不改变 HTTP 状态、分页、排序、权限。 |
| 非集合部门摘要 | 继续用 `DepartmentSummary(deptId, deptName, leaderId)`，不含提示；走不同模型/解析路径，不读取也不要求 `restrictedBusiness`。 |
| `PeopleLookupRow.group` | 新增 `bool restrictedBusiness`；根层部门行由 `_requiredBool` 解析集合响应，缺失/null/非 bool 即 malformed；团队/其他/部门全部人员保持原规则。 |
| `PeopleLookupPage` | true 仅改变根层部门组行颜色，`onTap` 仍为 `_go`；不显示锁/无权限文字；不发起额外业务请求；选人模式不因业务权限禁用。 |
| `HomeGreetingHeader` | 新增 `onOpenProfile`；ID 文本 `ID {SessionUser.id}`；身份命中区只含头像+ID，不含姓名/铃铛；无会话不渲染。 |
| `FieldHomePage` | 新增可选 `onOpenProfile`；缺省 `context.go(FieldRoutes.profile)`，不新增第六栏。 |

**失败边界**：部门快照/权限准则读取失败使 `/api/departments` 按现有读取错误失败，客户端显示原有加载失败与重试；不把失败当 false 或空部门。APP 解析集合 `restrictedBusiness` 缺失、null 或非 bool 时按 malformed response 失败，不补 false、不显示正常列表；非集合摘要不经过该解析。首页回调缺失时测试可不注入，但生产必须由 `FieldHomePage` 提供缺省导航；无会话不渲染可点击假入口。

**事务边界**：`readDepartments` 仍是 `@Transactional(readOnly=true)`；无写入、无锁、无迁移。快照是单请求内存值，不是跨请求授权缓存。

## Fixed Scope

- 仅根层部门行受影响；团队、其他人员及部门内「部门全部人员」行保持原规则。
- 任一目录可见普通成员受限即 `true`（混合部门也灰）；不改为 allMatch。
- 灰度仍可进入，不显示锁/无权限文字；人员行继续按逐人业务探测灰显/禁用。
- 选人模式沿用现有规则：不因业务权限禁用/过滤候选或组行；部门灰度只在浏览模式呈现。
- 以上为本轮固定范围，按此设计实现，不另行扩展节点或灰度语义。

## Directional Scenario Mapping

| 方向性用例 | 组织事实 | 期望 |
|---|---|---|
| 部门负责人看下属 | leader 是 member 的有效祖先 | `taskVisible=true`；journal `hie` 为 true；部门不因该下属灰显 |
| 下属看部门负责人 | 负责人是 viewer 的祖先，但 viewer 不是负责人的祖先 | `taskVisible=false`；journal `hie` 为 false；部门因该负责人受限而 true |
| 跨部门 | viewer 与 target 不在同一有效组织路径 | 两者均 false；部门灰显但仍可进入 |
| 负责人看本部门全部 | 本部门成员均由 leader 命中 | `restrictedBusiness=false`；同部门集合仍可读 |
| 普通成员看含他人部门 | 仅能命中本人 | `true`；人员行仍按逐人结果灰显或可点 |

**BiPredicate 方向检查**：`PermissionEvaluator.allows` 传入 `(viewerId, anchorId)`；适配层必须写成 `(viewerId, anchorId) -> tree.personAnchorHit(anchorId, viewerId)`，不能同序传参。

## Scenario Mapping

| Spec scenario | Design | Planned test |
|---|---|---|
| 部门负责人与普通成员看到不同提示 | D1 + Directional | `DepartmentServiceTest` 负责人/下属/跨部门方向用例 |
| 空部门与批量边界 | D1 | `DepartmentServiceTest` 空部门/单次快照用例 |
| 提示为 true 不扩大业务权限 | D1, D2 | `DepartmentServiceTest` + `people_lookup_page_test` |
| 快照失败不伪装全可见 | D1 | `DepartmentServiceTest` 异常传播用例 |
| 集合响应缺少或类型错误 | D1, IEC | `people_lookup_api_repository_test` malformed 用例 |
| 非集合摘要不读取提示 | D1, IEC | `UserServiceTest`/生成模型解析用例 |
| 受限部门灰度但仍可进入 | D2 | `people_lookup_page_test` 组行灰显可点 |
| 缺少或类型错误不猜测 | D2, IEC | `people_lookup_api_repository_test` malformed 用例 |
| 灰度不扩大人员或日历权限 | D2 | 现有人员灰显 + 新增部门进入用例 |
| 点击头像进入我的 | D3 | `home_greeting_test` 回调 + 壳导航 |
| 点击本人 ID 进入我的 | D3 | `home_greeting_test` ID 点击 |
| 铃铛与身份命中区分离 | D3 | `home_notification_badge_test`/`home_greeting_test` |
| 无会话不伪造入口 | D3 | `home_greeting_test` |
| 身份入口不改变问候几何 | D3 | `home_greeting_test` 几何断言 |

## Risks / Trade-offs

- **服务端提示是派生值**：它与客户端逐人探测共用权限语义，但实现路径不同；若未来 `TaskPermission`/`JournalAccess` 改变，必须同步本聚合，否则会出现部门灰显与人员灰显不一致。用同一 `OrganizationHierarchy`/`PermissionEvaluator` 原语降低风险，但仍需测试锁定。
- **部门成员口径**：聚合排除管理员/创始人以匹配部门成员列表；若未来部门列表包含/排除规则改变，需要同步。
- **读放大**：每次部门分页会多一次 3 查询快照；页大小上限 100，且不逐人查询。若目录规模导致延迟，后续可做服务端一次性聚合查询，不在本轮加缓存/表。
- **集合 DTO 类型切换**：`readDepartments`/`DepartmentController.list` 改为返回 `DepartmentListSummary`，现有 `DepartmentServiceTest`/`DepartmentControllerTest` 的返回类型与期望必须同步更新；`DepartmentSummary` 和仓储投影不变，`OrganizationSummaryQueryTest` 不受影响。生成客户端会新增 required boolean 字段，旧服务端不会被兼容为 false。
- **范围边界**：本轮固定只影响根层部门行；团队、其他人员及部门全部人员保持原规则。若未来扩大节点范围，必须新增同源字段与测试，不能由部门布尔推断。
- **ID 截断**：60 宽下长数字/UUID 视觉省略，完整值在语义与点击目标中；UUID 的正式展示规则留给 UUID 变更，避免本修复提前改库或猜格式。
- **导航测试**：`HomeGreetingHeader` 通过注入回调测试，`FieldHomePage` 缺省 `context.go` 由壳集成测试覆盖；若测试只测回调，不能宣称真实路由已覆盖。
