# frontend--admin-organization Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 组织架构以树形结构呈现

#### Scenario: 部门下展示团队

- Test/check:
  - [X] `pandora_actions/test/admin/organization/admin_organization_page_test.dart::部门下展示团队、负责人与成员关系`
  - [X] `pandora_actions/test/admin/organization/admin_organization_page_test.dart::展开团队后给出负责人与成员摘要`
- Assertion scope: 部门与团队节点按树呈现，部门负责人、团队负责人和成员人数来自真实关系；展开团队后显示负责人与成员姓名。

### Requirement: 组织维护按横向组织范围限制

#### Scenario: 前端不能绕过后端资格

- Test/check:
  - [X] `pandora_actions/test/admin/organization/admin_organization_page_test.dart::后端拒绝维护时如实显示失败，不显示成功`
  - [X] `pandora_actions/test/api_admin/organization/backend_organization_repository_test.dart::服务端 403 原样成为 AppFailure.forbidden`
- Assertion scope: 页面收到服务端拒绝时保留表单并显示失败，不显示成功提示；适配器把 403 原样映射为 forbidden。
- Coverage note: 只覆盖代表性的新增团队成员与创建团队拒绝，未逐个枚举全部组织动作的后端拒绝。

#### Scenario: 部门老总维护本部门团队及负责人

- Test/check:
  - [X] `pandora_actions/test/admin/organization/admin_organization_page_test.dart::部门老总：维护本人部门记录、团队、负责人和成员`
  - [X] `pandora_actions/test/admin/organization/organization_policy_test.dart::维护本人负责部门内的部门记录、团队与成员`
- Assertion scope: 页面在本人负责部门提供创建团队、编辑部门和成员维护入口；策略允许本人部门创建团队、任命负责人、改名与成员维护。

#### Scenario: 部门老总维护本部门普通成员

- Test/check:
  - [X] `pandora_actions/test/admin/organization/admin_department_membership_test.dart::维护本人负责部门的团队负责人与普通成员`
  - [X] `pandora_actions/test/admin/organization/organization_department_membership_controller_test.dart::部门老总可维护本部门普通成员，管理员/创始人仍受职位上限拒绝`
- Assertion scope: 普通成员与团队负责人均出现在本人负责部门的可维护成员行；部门老总可成功新增普通成员，管理员/创始人目标仍被职位上限拒绝。

#### Scenario: 部门老总维护本部门团队成员

- Test/check:
  - [X] `pandora_actions/test/admin/organization/admin_department_membership_test.dart::部门老总可维护本部门团队成员，候选不含部门老总`
  - [X] `pandora_actions/test/admin/organization/organization_department_membership_controller_test.dart::部门老总可维护本人负责部门下的团队成员`
- Assertion scope: 部门老总在本人负责部门的团队看到成员维护入口，候选包含合法团队长并排除部门老总；控制器把成员写入对应团队。

#### Scenario: 部门老总越出本部门被拒绝

- Test/check:
  - [X] `pandora_actions/test/admin/organization/admin_organization_page_test.dart::部门老总：其他部门节点仍可见但没有维护入口`
  - [X] `pandora_actions/test/admin/organization/organization_policy_test.dart::只维护本人负责部门，不维护其他部门`
  - [X] `pandora_actions/test/admin/organization/organization_controller_test.dart::部门老总可编辑本人负责部门，但不能创建、删除或编辑其他部门`
- Assertion scope: 其他部门节点仍可见，但没有编辑、任命、成员维护入口；策略对 d2 的创建团队、任命负责人、改名、成员维护均为 false；控制器对创建/删除/编辑其他部门返回 forbidden。

#### Scenario: 团队长维护本团队成员

- Test/check:
  - [X] `pandora_actions/test/admin/organization/admin_department_membership_test.dart::团队长只维护自己负责团队的成员`
  - [X] `pandora_actions/test/admin/organization/admin_organization_page_test.dart::团队长：维护本人团队名称与成员，不创建团队/不任命负责人`
- Assertion scope: 团队长在本人负责团队看到新增/移除成员入口，在其他团队无入口；没有创建团队、任命负责人或删除团队入口。

#### Scenario: 团队长修改本人负责团队名称

- Test/check:
  - [X] `pandora_actions/test/admin/organization/admin_organization_page_test.dart::团队长修改本人负责团队名称并保留负责人`
  - [X] `pandora_actions/test/admin/organization/organization_controller_test.dart::团队长修改本人负责团队名称并保留负责人`
- Assertion scope: 团队长只打开名称表单，没有负责人字段；提交后负责人仍为 u-lead1，成员行保留。

#### Scenario: 团队长不能修改其他团队名称

- Test/check:
  - [X] `pandora_actions/test/admin/organization/admin_organization_page_test.dart::团队长：其他团队（含同部门）没有改名或成员维护入口`
  - [X] `pandora_actions/test/admin/organization/organization_controller_test.dart::团队长不能改其他团队，也不能串带任命`
- Assertion scope: 其他团队（含同部门）没有改名/成员入口；控制器对改名其他团队和串带负责人变更均返回 forbidden。

#### Scenario: 查看范围大于维护范围

- Test/check:
  - [X] `pandora_actions/test/admin/organization/admin_organization_page_test.dart::部门老总：其他部门节点仍可见但没有维护入口`
- Assertion scope: 部门老总能看到其他部门节点，但编辑、删除、任命和成员维护入口被隐藏，仅限制维护动作。

### Requirement: 组织操作按职位权限共同判定

#### Scenario: 修改名称不改变负责人

- Test/check:
  - [X] `pandora_actions/test/admin/organization/admin_organization_page_test.dart::团队长修改本人负责团队名称并保留负责人`
  - [X] `pandora_actions/test/admin/organization/organization_controller_test.dart::团队长修改本人负责团队名称并保留负责人`
  - [X] `pandora_actions/test/admin/organization/organization_controller_test.dart::管理员与部门老总改名沿用当前负责人`
- Assertion scope: 仅改名时提交沿用当前负责人；成功后重新读取，负责人保持 u-lead1/u-lead3，不取得任命或创建资格。

#### Scenario: 部门老总修改本人负责部门

- Test/check:
  - [X] `pandora_actions/test/admin/organization/admin_organization_page_test.dart::部门老总修改本人负责部门名称与负责人`
  - [X] `pandora_actions/test/admin/organization/organization_controller_test.dart::部门老总可编辑本人负责部门，但不能创建、删除或编辑其他部门`
- Assertion scope: 部门老总可修改本人部门名称与负责人，负责人候选只含部门老总；其他部门编辑返回 forbidden；负责人变更后按新事实重新判定维护范围。

#### Scenario: 部门老总不能创建或删除部门

- Test/check:
  - [X] `pandora_actions/test/admin/organization/admin_organization_page_test.dart::部门老总：维护本人部门记录、团队、负责人和成员`
  - [X] `pandora_actions/test/admin/organization/organization_policy_test.dart::维护本人负责部门内的部门记录、团队与成员`
  - [X] `pandora_actions/test/admin/organization/organization_controller_test.dart::部门老总可编辑本人负责部门，但不能创建、删除或编辑其他部门`
- Assertion scope: 页面没有创建/删除部门入口；策略 canCreateDepartment/canDeleteDepartment 为 false；控制器对创建或删除部门返回 forbidden。

#### Scenario: 组织范围与职位权限共同判定

- Test/check:
  - [X] `pandora_actions/test/admin/organization/admin_organization_page_test.dart::部门老总：其他部门节点仍可见但没有维护入口`
  - [X] `pandora_actions/test/admin/organization/organization_controller_test.dart::部门老总不能被指定为团队负责人或团队成员`
  - [X] `pandora_actions/test/admin/organization/organization_policy_test.dart::只维护本人负责部门，不维护其他部门`
- Assertion scope: 组织范围外无入口且控制器拒绝；范围内仍受职位矩阵限制，部门老总不能被指定为团队负责人/成员，管理员也不能绕过职位上限。
- Coverage note: 横向组织范围与职位矩阵分别有断言，未对每个组织动作枚举两轴的全部组合。

#### Scenario: 组织范围不改写其他资源权限

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/OrganizationAccessEndToEndMysqlTest.java::taskReadsAndReviewsUseProductionOrganizationScope`
  - [X] `pandora_server/src/com/pandora/server/tests/OrganizationAccessEndToEndMysqlTest.java::journalReadsUseProductionOrganizationScope`
- Assertion scope: 真实 MySQL + 生产 UserFactsAdapter；任务列表、详情、审核与日志单条、列表、下级列表对创始人、部门老总、团队长按组织范围放行或拒绝，越界返回 403；任务与日志继续按各自规则判定。
- Coverage note: 后端 E2E 覆盖任务/日志读取与任务审核按组织范围判定，未执行“先做组织维护写、再读任务/日志”的完整时序；该 MySQL 用例本 worktree 未运行。前端组织页没有重复实现跨资源授权。

### Requirement: 负责人字段可暂不指定

#### Scenario: 创建或修改组织时留空负责人

- Test/check:
  - [X] `pandora_actions/test/admin/organization/admin_organization_page_test.dart::无负责人候选时仍可留空创建团队`
  - [X] `pandora_actions/test/admin/organization/admin_organization_page_test.dart::无部门负责人候选时仍可留空创建部门`
  - [X] `pandora_actions/test/admin/organization/organization_controller_test.dart::部门与团队负责人均可留空`
- Assertion scope: 无候选时负责人字段仍可留空并创建部门/团队，提交 leaderUserId 为空串；控制器创建与修改部门/团队时均接受空负责人。

#### Scenario: 指定负责人仍严格校验

- Test/check:
  - [X] `pandora_actions/test/admin/organization/organization_controller_test.dart::新建部门：指定的负责人必须存在`
  - [X] `pandora_actions/test/admin/organization/organization_controller_test.dart::指定不存在或超过团队层级的负责人仍拒绝创建`
  - [X] `pandora_actions/test/admin/organization/admin_organization_page_test.dart::任命负责人：部门一致性不满足时前端拒绝且不调用仓库`
- Assertion scope: 不存在负责人产生字段错误；不存在或超过团队层级的负责人拒绝创建；UI 对缺少部门归属显示“还未加入”且不调用仓库。

### Requirement: 负责人任命与成员维护遵循部门归属一致性

#### Scenario: 负责人或成员缺少部门归属

- Test/check:
  - [X] `pandora_actions/test/admin/organization/organization_controller_test.dart::新建团队：负责人缺少团队所属部门关系时拒绝`
  - [X] `pandora_actions/test/admin/organization/organization_controller_test.dart::成员新增：必填、重复成员与部门一致性`
  - [X] `pandora_actions/test/admin/organization/admin_organization_page_test.dart::任命负责人：部门一致性不满足时前端拒绝且不调用仓库`
- Assertion scope: 负责人或成员未加入团队所属部门时，控制器返回“还未加入”字段错误且不写入；UI 任命负责人时显示先加入部门的提示。
- Coverage note: 成员缺部门的写入路径由控制器断言；UI 直接覆盖的是负责人任命，不是成员新增。

### Requirement: 组织成员与负责人遵循合法层级

#### Scenario: 部门成员候选只含合法层级

- Test/check:
  - [X] `pandora_actions/test/admin/organization/organization_department_membership_controller_test.dart::候选先排除超出组织层级的人员，成员与负责人候选分开`
  - [X] `pandora_actions/test/admin/organization/organization_policy_test.dart::候选与新增仍受职位上限约束`
- Assertion scope: 部门成员候选包含合法员工/团队长/部门老总，排除管理员、创始人与未知职位；新增也受同一职位上限限制。

#### Scenario: 部门负责人候选只含部门老总

- Test/check:
  - [X] `pandora_actions/test/admin/organization/admin_department_membership_test.dart::部门负责人候选仅部门老总`
  - [X] `pandora_actions/test/admin/organization/admin_organization_page_test.dart::部门老总修改本人负责部门名称与负责人`
  - [X] `pandora_actions/test/admin/organization/organization_policy_test.dart::部门负责人仅部门老总`
- Assertion scope: 部门负责人候选仅出现部门老总，团队长、员工、管理员、创始人与未知职位均不出现；策略 canUseDepartmentLeader 只对部门老总为 true。

#### Scenario: 团队成员候选只含合法层级

- Test/check:
  - [X] `pandora_actions/test/admin/organization/admin_department_membership_test.dart::团队成员候选只来自部门成员，且排除高位人员`
  - [X] `pandora_actions/test/admin/organization/organization_controller_test.dart::成员候选排除现有成员与超过团队层级的人员`
  - [X] `pandora_actions/test/admin/organization/organization_policy_test.dart::普通成员上限独立于负责人资格`
- Assertion scope: 团队成员候选为部门成员减去现有成员，排除无部门、未知、部门老总、管理员和创始人；团队长与员工可加入。

#### Scenario: 团队负责人候选只含团队长

- Test/check:
  - [X] `pandora_actions/test/admin/organization/admin_department_membership_test.dart::团队负责人候选仅团队长`
  - [X] `pandora_actions/test/admin/organization/organization_policy_test.dart::团队负责人仅团队长`
- Assertion scope: 团队负责人候选只出现团队长，员工、部门老总、管理员、创始人和未知职位不出现；策略 canUseTeamLeader 只对团队长为 true。

#### Scenario: 部门老总兼任团队负责人不构成例外

- Test/check:
  - [X] `pandora_actions/test/admin/organization/organization_policy_test.dart::既有高位关系仍可展示，但新增与负责人候选不放行`
- Assertion scope: 非法遗留数据中部门老总担任团队负责人仍可展示，但 canUseTeamLeader 与 canAddTeamMember 对该人员为 false。

#### Scenario: 管理员不能绕过层级

- Test/check:
  - [X] `pandora_actions/test/admin/organization/organization_controller_test.dart::管理员与创始人不能被指定为部门负责人`
  - [X] `pandora_actions/test/admin/organization/organization_controller_test.dart::部门老总不能被指定为团队负责人或团队成员`
  - [X] `pandora_actions/test/admin/organization/organization_policy_test.dart::候选与新增仍受职位上限约束`
- Assertion scope: 管理员/创始人指定为部门负责人、部门老总指定为团队负责人/成员、管理员/创始人加入部门均被字段错误拒绝；管理员操作也不放行。

### Requirement: 组织树与当前节点操作采用清晰主从布局

#### Scenario: 选择团队并任命负责人

- Test/check:
  - [X] `pandora_actions/test/admin/organization/admin_organization_page_test.dart::管理员：部门与团队的维护入口齐备`
  - [X] `pandora_actions/test/admin/organization/admin_organization_page_test.dart::任命负责人：部门一致性不满足时前端拒绝且不调用仓库`
  - [X] `pandora_actions/test/admin/organization/admin_membership_visual_audit_test.dart::组织团队页 light：成员维护入口与布局`
- Assertion scope: 选中团队后详情显示当前团队与归属部门，任命负责人和成员维护入口可访问；任命表单目标团队正确，校验失败时保留表单；1493×722 渲染无布局异常。
- Coverage note: 未直接断言负责人任命对话框的取消动作；取消行为由通用对话框用例覆盖其他表单，本场景的布局证据来自视觉审计。

#### Scenario: 工作区变窄或文字放大

- Test/check:
  - [X] `pandora_actions/test/admin/organization/admin_organization_page_test.dart::窄屏改为上下堆叠且不出现溢出`
  - [X] `pandora_actions/test/admin/organization/admin_organization_page_test.dart::文字放大后改为上下堆叠且不裁切控件`
  - [X] `pandora_actions/test/admin/organization/admin_organization_responsive_test.dart::800×600、1.5 字号：身份与动作重排，整页滚动后详情动作可达`
  - [X] `pandora_actions/test/admin/organization/admin_organization_responsive_test.dart::1024×768：上下主从布局中详情动作与成员滚动可达`
- Assertion scope: 窄屏/文字放大时改为上下堆叠或整页滚动，详情动作与成员可滚动到达，无布局异常；所选节点和树保持可见。

### Requirement: 组织页维护部门成员关系

#### Scenario: 管理员补全部门与团队闭环

- Test/check:
  - [X] `pandora_actions/test/admin/organization/admin_department_membership_test.dart::管理员：部门加入 -> 团队加入 -> 团队移除 -> 部门移除`
- Assertion scope: 同一用户先加入部门、再加入团队、移除团队、最后移除部门关系；每一步调用对应仓库，成员行按真实关系出现/消失。

#### Scenario: 管理员移除部门成员

- Test/check:
  - [X] `pandora_actions/test/admin/organization/admin_department_membership_test.dart::管理员：部门加入 -> 团队加入 -> 团队移除 -> 部门移除`
  - [X] `pandora_actions/test/admin/organization/organization_department_membership_controller_test.dart::移除部门成员：成功刷新并不再出现在部门成员`
- Assertion scope: 确认对话框写明只影响该人员在该部门的归属；移除调用带部门与用户对；成功后重新读取且该成员行消失。
- Coverage note: 未直接断言该用户在其他部门或团队的归属保持不变；只断言了按对移除与当前部门成员消失。

#### Scenario: 部门老总维护本部门普通成员

- Test/check:
  - [X] `pandora_actions/test/admin/organization/admin_department_membership_test.dart::维护本人负责部门的团队负责人与普通成员`
  - [X] `pandora_actions/test/admin/organization/organization_department_membership_controller_test.dart::部门老总可维护本部门普通成员，管理员/创始人仍受职位上限拒绝`
- Assertion scope: 部门老总在本人负责部门看到新增与移除普通成员入口，可完成按对写入；管理员/创始人仍不能加入部门。

#### Scenario: 部门老总不能维护其他部门

- Test/check:
  - [X] `pandora_actions/test/admin/organization/admin_department_membership_test.dart::部门老总的部门成员行可维护普通成员，其他部门无入口`
  - [X] `pandora_actions/test/admin/organization/admin_organization_page_test.dart::部门老总：其他部门节点仍可见但没有维护入口`
- Assertion scope: 本人部门的普通成员与团队负责人有移除入口；切到其他部门后新增/移除部门成员入口均不存在。

#### Scenario: 团队长不出现部门关系写入口

- Test/check:
  - [X] `pandora_actions/test/admin/organization/admin_department_membership_test.dart::团队长与员工看不到部门关系写入口`
  - [X] `pandora_actions/test/admin/organization/organization_department_membership_controller_test.dart::团队长没有部门关系写资格`
- Assertion scope: 团队长与员工均没有新增/移除部门关系入口；控制器写入返回 forbidden 且不调用仓库。

### Requirement: 成员候选按身份与真实关系筛选

#### Scenario: 按身份选择团队成员

- Test/check:
  - [X] `pandora_actions/test/admin/organization/admin_department_membership_test.dart::团队成员可按身份筛选，未知身份不在候选`
- Assertion scope: 切换身份筛选为团队长后，候选只显示团队长；部门老总与未知职位不出现。
- Coverage note: 未断言切换筛选后，先前选中但已不可见的候选不会被误提交；现有用例只验证筛选后的可见候选集合。

#### Scenario: 搜索与筛选仍先排除不合格职位

- Test/check:
  - [X] `pandora_actions/test/admin/organization/organization_department_membership_controller_test.dart::候选先排除超出组织层级的人员，成员与负责人候选分开`
  - [X] `pandora_actions/test/admin/organization/organization_people_lookup_repository_test.dart::管理端按账号搜索，回填部门后仍保留账号并遵守候选交集`
- Assertion scope: 候选集合先按职位层级排除管理员、创始人与未知职位；账号搜索在候选交集内命中，交集外返回空。
- Coverage note: 职位排除与账号搜索分别断言，未在同一 UI 搜索/筛选路径中联合验证。

#### Scenario: 管理员也不能扩大候选

- Test/check:
  - [X] `pandora_actions/test/admin/organization/admin_department_membership_test.dart::团队成员候选只来自部门成员，且排除高位人员`
  - [X] `pandora_actions/test/admin/organization/organization_controller_test.dart::管理员与创始人不能被加入部门`
  - [X] `pandora_actions/test/admin/organization/organization_policy_test.dart::候选与新增仍受职位上限约束`
- Assertion scope: 管理员操作时团队成员候选仍排除部门老总、管理员、创始人、未知职位；管理员/创始人加入部门被拒绝。

### Requirement: 部门成员关系移除遵循团队一致性

#### Scenario: 移除仍负责团队的用户部门关系

- Test/check:
  - [X] `pandora_actions/test/admin/organization/admin_department_membership_test.dart::400 破坏团队一致性：保留表单并显示先移除团队关系/更换负责人指引`
  - [X] `pandora_actions/test/admin/organization/organization_department_membership_controller_test.dart::400 破坏团队一致性：保留关系并映射为先移除团队/更换负责人`
- Assertion scope: 移除仍负责团队的 u-lead1 返回校验失败，表单保留，错误区给出“请先退出这些团队/请先更换负责人”；控制器保留原关系且不调用仓库。

#### Scenario: 移除仍加入团队的用户部门关系

- Test/check:
  - [X] `pandora_actions/test/admin/organization/admin_department_membership_test.dart::移除仍加入团队的用户：确认时预提示，失败后仍保留`
- Assertion scope: 确认移除仍加入团队的 u-m1 时预提示其团队关系；失败后成员行仍在，错误区给出先退出团队的指引。

### Requirement: 团队成员候选来自真实部门成员

#### Scenario: 只显示部门内合法候选人

- Test/check:
  - [X] `pandora_actions/test/admin/organization/admin_department_membership_test.dart::团队成员候选只来自部门成员，且排除高位人员`
  - [X] `pandora_actions/test/admin/organization/organization_controller_test.dart::成员候选排除现有成员与超过团队层级的人员`
- Assertion scope: 团队成员候选为部门成员减去现有成员，排除无部门、未知、部门老总、管理员和创始人；部门外人员不出现。

#### Scenario: 缺少部门归属的指引

- Test/check:
  - [X] `pandora_actions/test/admin/organization/organization_department_membership_controller_test.dart::人员没有部门时回落到可维护部门并保留提示`
  - [X] `pandora_actions/test/admin/organization/admin_organization_page_test.dart::任命负责人：部门一致性不满足时前端拒绝且不调用仓库`
- Assertion scope: 无部门人员进入组织页时回落到可维护部门并提示“尚未加入本部门”；任命负责人失败时提示先将其加入部门，不自动补建关系。
- Coverage note: 没有直接覆盖团队成员候选为空时的 UI 指引；现有断言分别来自初始上下文和负责人任命表单。

### Requirement: 组织与人员上下文双向进入并刷新

#### Scenario: 人员详情进入部门成员维护

- Test/check:
  - [X] `pandora_actions/test/admin/organization/admin_membership_router_flow_test.dart::人员详情进入组织维护，返回按钮可取回并刷新原人员详情`
  - [X] `pandora_actions/test/admin/organization/admin_department_membership_test.dart::按部门上下文进入而非默认首节点`
- Assertion scope: 人员详情点击部门归属后进入组织页并选中目标部门，返回按钮可取回原人员详情；组织页按部门上下文进入而非默认首节点。

#### Scenario: 组织成员进入人员详情

- Test/check:
  - [X] `pandora_actions/test/admin/organization/admin_department_membership_test.dart::成员行打开人员详情，返回后刷新组织数据`
- Assertion scope: 成员行的人员入口以该用户 id 调用打开人员详情；返回后重新读取组织数据（loadCount 增加）。
- Coverage note: 只断言组织页把用户 id 交给人员页打开回调；人员页按 id 直接打开该用户详情由人员能力用例覆盖，没有单个端到端用例贯穿两页。

#### Scenario: 切换会话或返回

- Test/check:
  - [X] `pandora_actions/test/admin/organization/admin_department_membership_test.dart::会话标识变化时重建控制器并重新读取`
  - [X] `pandora_actions/test/admin/organization/admin_membership_router_flow_test.dart::同一用户职位变化会重建组织页并重新读取`
  - [X] `pandora_actions/test/admin/organization/organization_department_membership_controller_test.dart::控制器释放后迟到的读取不写回旧数据`
  - [X] `pandora_actions/test/admin/organization/admin_department_membership_test.dart::目标节点不存在时明确说明并回退`
- Assertion scope: 会话标识或职位变化会重建并重新读取；释放后迟到的读取不写回；目标节点不存在时明确说明并回退，不静默落到无关节点。

### Requirement: 负责人缺部门的可恢复错误

#### Scenario: 管理员修复负责人部门归属后再次提交

- Test/check:
  - [X] `pandora_actions/test/admin/organization/admin_department_membership_test.dart::管理员确认加入部门后可再次提交原任命`
  - [X] `pandora_actions/test/admin/organization/organization_department_membership_controller_test.dart::负责人缺部门时仅管理员/创始人获得明确恢复项`
- Assertion scope: 失败后显示“加入所属部门”入口，确认后只加入部门、不自动重试原任命；原表单与错误保留，再次提交原任命成功；创建团队、修改团队与任命负责人均能产生恢复项。

#### Scenario: 无权限不提供恢复

- Test/check:
  - [X] `pandora_actions/test/admin/organization/organization_policy_test.dart::没有任何维护资格`
  - [X] `pandora_actions/test/admin/organization/organization_department_membership_controller_test.dart::部门老总可为本人部门合法团队长恢复，但不能为高位人员恢复`
- Assertion scope: 员工与未知职位没有任何组织维护资格；部门老总只为本人部门合法团队长产生恢复项，对高位人员不产生。
- Coverage note: 没有直接断言“无部门成员写权限的身份在错误区看不到加入部门入口”；现有测试覆盖权限矩阵与高位人员恢复项为空。

#### Scenario: 层级不合法不提供恢复

- Test/check:
  - [X] `pandora_actions/test/admin/organization/organization_department_membership_controller_test.dart::部门老总可为本人部门合法团队长恢复，但不能为高位人员恢复`
- Assertion scope: 管理员目标不符合团队层级时返回职位字段错误且 departmentJoins 为空；合法团队长仍产生恢复项。

#### Scenario: 未指定或不存在目标

- Test/check:
  - [X] `pandora_actions/test/admin/organization/organization_department_membership_controller_test.dart::未指定/不存在团队不生成恢复项`
- Assertion scope: 团队不存在或人员未指定时返回失败但不生成任何人员/部门恢复项。

#### Scenario: 表单异步异常

- Test/check:
  - [X] `pandora_actions/test/admin/organization/admin_department_membership_test.dart::表单接住异步异常，保留输入与失败说明`
- Assertion scope: 提交抛出未预期异常时页面接住并显示统一失败，保留输入草稿，不显示加入部门恢复入口。

### Requirement: 部门成员读取的失败与空结果区分

#### Scenario: 空部门成员

- Test/check:
  - [X] `pandora_actions/test/admin/organization/admin_department_membership_test.dart::空部门成员显示空结果且不提供失败重试`
- Assertion scope: 部门成员为空时显示“该部门暂无成员。”，页面不显示失败文案或重试入口。

#### Scenario: 部门成员读取失败

- Test/check:
  - [X] `pandora_actions/test/admin/organization/admin_organization_page_test.dart::读取失败后可由数据区重试恢复`
  - [X] `pandora_actions/test/admin/organization/organization_controller_test.dart::空结果是成功的空集合（不是失败）`
- Assertion scope: 读取失败时显示失败和数据区重试，重试后恢复组织树；空组织是成功空态而不是失败。
- Coverage note: 部门成员随组织快照读取，没有独立的成员读取失败态；该用例只证明整页读取失败与重试，不单独证明成员读取失败与空成员的区分。

### Requirement: 组织维护人员字段统一使用职工树

#### Scenario: 团队成员候选仍受限制

- Test/check:
  - [X] `pandora_actions/test/admin/organization/admin_department_membership_test.dart::团队成员候选只来自部门成员，且排除高位人员`
  - [X] `pandora_actions/test/admin/organization/organization_people_lookup_repository_test.dart::管理端按账号搜索，回填部门后仍保留账号并遵守候选交集`
- Assertion scope: 组织表单排除无部门、未知身份及高位人员；目录端口账号查询受 allowedPersonIds 交集限制，不返回被排除员工。
- Coverage note: 表单首例未在职工树实际进入其他部门再尝试选入不合格人员；候选交集单测与跨部门 UI 组合覆盖有别。

#### Scenario: 清空可选负责人

- Test/check:
  - [X] `pandora_actions/test/admin/organization/organization_empty_picker_test.dart::空候选显示字段说明、禁用选择且可清空已有可选负责人`
- Assertion scope: 有初始负责人但无候选时，移除标签后不再有 InputChip，保存回调得到空 leader 字符串。
- Coverage note: 未直接覆盖树内确认空选择/改选后取消仍保留甲的返回合同；本用例仅覆盖表单草稿清空与提交回调。

#### Scenario: 管理端按账号搜索

- Test/check:
  - [X] `pandora_actions/test/admin/organization/organization_people_lookup_repository_test.dart::管理端按账号搜索，回填部门后仍保留账号并遵守候选交集`
- Assertion scope: 部门回填保留 engineer.alpha 账号，大小写/首尾空白搜索找到 id17 及原账号，候选交集排除后搜索为空。
- Coverage note: 未覆盖树界面确认前后的草稿回写与取消；仓库单测不证明 UI 提交流程。

#### Scenario: 空候选不能进入选择

- Test/check:
  - [X] `pandora_actions/test/admin/organization/organization_empty_picker_test.dart::空候选显示字段说明、禁用选择且可清空已有可选负责人`
- Assertion scope: 显示字段 emptyMessage、不显示更换筛选误导，选择按钮 onPressed 为 null、点击不打开 PeopleLookupPage；仍可移除旧标签且保存空负责人。
