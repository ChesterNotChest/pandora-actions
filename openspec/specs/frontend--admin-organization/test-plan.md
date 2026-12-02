# frontend--admin-organization Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 组织架构以树形结构呈现

#### Scenario: 部门下展示团队

- Test/check:
  - [x] pandora_actions/test/admin/organization/organization_direct_drag_test.dart::直接拖动组织树
- Assertion scope: 断言部门包含其团队且子节点向右缩进；负责人槽、普通成员栈分别可见；右侧用户池与创始人/管理员独立只读区可见。
- Coverage note: 前端 Widget 断言已实现；服务端角色派生、事务和权限副作用保留真实联调缺口。

#### Scenario: 嵌套组织槽栈与标题投放

- Test/check:
  - [x] pandora_actions/test/admin/organization/organization_direct_drag_test.dart::直接拖动组织树
- Assertion scope: 断言组织标题投放产生普通成员归属命令；负责人槽投放产生任命命令；固定空槽与普通成员栈分开且子团队嵌套于部门。
- Coverage note: 前端 Widget 断言已实现；服务端角色派生、事务和权限副作用保留真实联调缺口。

#### Scenario: 目录树展开与层级

- Test/check:
  - [x] pandora_actions/test/admin/organization/organization_dense_tabs_test.dart::组织目录树局部搜索与密集布局
- Assertion scope: 断言所有部门目录行可浏览、左侧展开箭头状态与内容可见性一致；默认展开首部门及首团队、深链展开对应部门和团队；团队行在父部门分支内，团队内容再缩进且各分支有竖线与短横连接；分别收起部门和团队不写入；跨部门标题拖放只产生普通成员命令，刷新后新归属可读；已展开部门删除后展开有效部门。
- Coverage note: 服务端命令权限与副作用保留真实联调缺口。

#### Scenario: 分层搜索与密集人员显示

- Test/check:
  - [x] pandora_actions/test/admin/organization/organization_dense_tabs_test.dart::组织目录树局部搜索与密集布局
- Assertion scope: 以 207 人 fixture 断言部门、团队、池按姓名和账号局部筛选、互不干扰；收起再展开节点后查询保留；无结果提示及清除恢复；非匹配的真实负责人仍可见，显示总人数和筛选命中数；实际人员卡片密集换行，在桌面、窄屏及大字体下无布局异常；搜索不发写命令。
- Coverage note: 截图为测试数据和真实 Widget 渲染，未证明浏览器端拖动与真实服务端副作用。

### Requirement: 组织维护按横向组织范围限制

#### Scenario: 前端不能绕过后端资格

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::源和目标范围共同限制，团队成员维护不能释放负责人槽
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::防重复提交和后端字段拒绝均不伪装成功
- Assertion scope: 前端请求、响应呈现及失败保留：后端仍按相同范围与矩阵拒绝，不以拖拽可用性或按钮可见性作为唯一权限控制
- Coverage note: 本前端用例仅证明请求/响应和界面行为；真实服务端授权、数据库原子性、密码及任务通知副作用仍须 A/B/C 后端集成验收，保留此外部覆盖缺口，不以注入响应宣称服务器已实现。

#### Scenario: 部门老总维护本部门团队及负责人

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::源和目标范围共同限制，团队成员维护不能释放负责人槽
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::防重复提交和后端字段拒绝均不伪装成功
- Assertion scope: 在职位权限和源/目标范围允许时提供并执行操作，其他部门不提供

#### Scenario: 部门老总维护本部门普通成员

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::源和目标范围共同限制，团队成员维护不能释放负责人槽
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::防重复提交和后端字段拒绝均不伪装成功
- Assertion scope: 前端请求、响应呈现及失败保留：在职位权限允许时写入该用户部门归属，不匹配团队与领导槽同事务释放
- Coverage note: 本前端用例仅证明请求/响应和界面行为；真实服务端授权、数据库原子性、密码及任务通知副作用仍须 A/B/C 后端集成验收，保留此外部覆盖缺口，不以注入响应宣称服务器已实现。

#### Scenario: 部门老总维护本部门团队成员

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::源和目标范围共同限制，团队成员维护不能释放负责人槽
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::防重复提交和后端字段拒绝均不伪装成功
- Assertion scope: 在职位权限允许时写入团队与部门归属，不因团队另有负责人而被额外拒绝

#### Scenario: 部门老总越出本部门被拒绝

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::源和目标范围共同限制，团队成员维护不能释放负责人槽
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::防重复提交和后端字段拒绝均不伪装成功
- Assertion scope: 不提供对应入口，操作不能成功

#### Scenario: 团队长维护本团队成员

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::源和目标范围共同限制，团队成员维护不能释放负责人槽
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::防重复提交和后端字段拒绝均不伪装成功
- Assertion scope: 可把用户拖入或移出团队成员栈，不能创建团队、任命团队负责人或改变团队所属部门

#### Scenario: 团队长修改本人负责团队名称

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::团队长改名仅限本人团队且保持任命
- Assertion scope: 提供独立名称修改入口并保存名称，不能同时创建团队、任命负责人或改变所属部门
- Coverage note: 该明确命名用例验证本人团队成功改名、其他团队拒绝、任命与部门不变及写入次数；覆盖控制器资格与命令结果，团队长身份下实际菜单入口的 widget 覆盖仍为缺口。

#### Scenario: 团队长不能修改其他团队名称

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::团队长改名仅限本人团队且保持任命
- Assertion scope: 不提供入口，操作不能成功
- Coverage note: 该明确命名用例验证本人团队成功改名、其他团队拒绝、任命与部门不变及写入次数；覆盖控制器资格与命令结果，团队长身份下实际菜单入口的 widget 覆盖仍为缺口。

#### Scenario: 查看范围大于维护范围

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::源和目标范围共同限制，团队成员维护不能释放负责人槽
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::防重复提交和后端字段拒绝均不伪装成功
- Assertion scope: 组织树仍按查看权限呈现这些节点，只限制拖拽与编辑动作，不因任命区仅服务本部门而隐藏其他可见节点

### Requirement: 组织操作按职位权限共同判定

#### Scenario: 修改名称不改变负责人

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_policy_test.dart::组织范围与职位权限共同判定
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::负责人合法调任释放原槽
- Assertion scope: 团队负责人与所属部门保持不变，且不因此取得任命负责人或创建团队的资格

#### Scenario: 部门老总修改本人负责部门

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_policy_test.dart::组织范围与职位权限共同判定
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::负责人合法调任释放原槽
- Assertion scope: 在职位权限允许时提供并执行该修改，负责人任命按槽位与层级规则；其他部门不提供

#### Scenario: 部门老总不能创建或删除部门

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_policy_test.dart::组织范围与职位权限共同判定
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::负责人合法调任释放原槽
- Assertion scope: 不提供创建或物理删除入口；逻辑删除即归档仅由符合资格的管理员/创始人执行

#### Scenario: 组织范围与职位权限共同判定

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_policy_test.dart::组织范围与职位权限共同判定
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::负责人合法调任释放原槽
- Assertion scope: 该操作不可用，两项条件必须同时满足

#### Scenario: 组织范围不改写其他资源权限

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_policy_test.dart::组织范围与职位权限共同判定
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::负责人合法调任释放原槽
- Assertion scope: 任务、日志等资源仍按各自既有权限判定，不因组织归属获得或失去跨部门权限

### Requirement: 负责人字段可暂不指定

#### Scenario: 创建或修改组织时留空负责人

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_policy_test.dart::负责人槽与合法调任
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::源和目标范围共同限制，团队成员维护不能释放负责人槽
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::防重复提交和后端字段拒绝均不伪装成功
  - [ ] pandora_actions/test/api_admin/organization/backend_organization_repository_test.dart::组织名称写入无负责人字段且字段错误不降级
- Assertion scope: 请求不携带负责人并保存成功，负责人显示未任命；随后可经独立负责人命令任命或保持为空

#### Scenario: 指定负责人仍严格校验

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_policy_test.dart::负责人槽与合法调任
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::源和目标范围共同限制，团队成员维护不能释放负责人槽
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::防重复提交和后端字段拒绝均不伪装成功
  - [ ] pandora_actions/test/api_admin/organization/backend_organization_repository_test.dart::组织名称写入无负责人字段且字段错误不降级
- Assertion scope: 拒绝命令或给出对应字段失败，不写入负责人或归属；合法现任负责人可经调任释放原槽后成功

#### Scenario: 旧负责人载荷拒绝

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_policy_test.dart::负责人槽与合法调任
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::源和目标范围共同限制，团队成员维护不能释放负责人槽
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::防重复提交和后端字段拒绝均不伪装成功
  - [ ] pandora_actions/test/api_admin/organization/backend_organization_repository_test.dart::组织名称写入无负责人字段且字段错误不降级
- Assertion scope: 页面不组装该字段，直接提交也返回 400 `VALIDATION_FAILED(leaderId)`，不静默忽略
- Coverage note: 映射确认与执行结果分离，未核对完整 Assertion scope 的行仍保留 [ ]。服务端拒绝、数据库原子性与角色派生使用注入响应/快照，真实 A/B/C 集成验收另行完成。

### Requirement: 负责人任命与成员维护遵循部门归属一致性

#### Scenario: 负责人或成员缺少部门归属

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_policy_test.dart::负责人槽与合法调任
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::源和目标范围共同限制，团队成员维护不能释放负责人槽
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::防重复提交和后端字段拒绝均不伪装成功
  - [ ] pandora_actions/test/api_admin/organization/backend_organization_repository_test.dart::组织名称写入无负责人字段且字段错误不降级
- Assertion scope: 系统在同一事务把部门设为团队所属部门并更新团队、释放旧槽，不显示“缺少部门”阻断合法操作

### Requirement: 组织成员与负责人遵循合法层级

#### Scenario: 部门成员候选只含合法层级

- Test/check:
  - [ ] pandora_actions/test/admin/organization/org_position_admission_test.dart::负责人候选与合法调任
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::源和目标范围共同限制，团队成员维护不能释放负责人槽
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::防重复提交和后端字段拒绝均不伪装成功
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
- Assertion scope: 管理员、创始人与未知层级不出现，部门老总、团队长与员工按条件展示

#### Scenario: 部门负责人候选只含部门老总

- Test/check:
  - [ ] pandora_actions/test/admin/organization/org_position_admission_test.dart::负责人候选与合法调任
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::源和目标范围共同限制，团队成员维护不能释放负责人槽
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::防重复提交和后端字段拒绝均不伪装成功
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
- Assertion scope: 合法在职普通人与现任其他负责人可出现并可经任命派生部门老总、释放原槽；管理员、创始人、已离职、未知层级不出现

#### Scenario: 团队成员候选只含合法层级

- Test/check:
  - [ ] pandora_actions/test/admin/organization/org_position_admission_test.dart::负责人候选与合法调任
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::源和目标范围共同限制，团队成员维护不能释放负责人槽
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::防重复提交和后端字段拒绝均不伪装成功
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
- Assertion scope: 管理员、创始人、已离职与未知层级不出现；现任部门老总可在具备源/目标授权时出现，提示卸任部门槽并派生员工；团队长与员工按条件展示，普通成员槽不保留领导角色

#### Scenario: 团队负责人候选只含团队长

- Test/check:
  - [ ] pandora_actions/test/admin/organization/org_position_admission_test.dart::负责人候选与合法调任
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::源和目标范围共同限制，团队成员维护不能释放负责人槽
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::防重复提交和后端字段拒绝均不伪装成功
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
- Assertion scope: 合法在职员工、团队长及现任部门老总可出现并可经调任释放原槽后派生团队长；管理员、创始人、已离职、未知层级不出现

#### Scenario: 部门老总兼任团队负责人不构成例外

- Test/check:
  - [ ] pandora_actions/test/admin/organization/org_position_admission_test.dart::负责人候选与合法调任
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::源和目标范围共同限制，团队成员维护不能释放负责人槽
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::防重复提交和后端字段拒绝均不伪装成功
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
- Assertion scope: 页面提示将释放其部门负责人槽并经调任转为团队长；不得同时保留两个负责人槽，也不作为 400 拒绝

#### Scenario: 管理员不能绕过层级

- Test/check:
  - [ ] pandora_actions/test/admin/organization/org_position_admission_test.dart::负责人候选与合法调任
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::源和目标范围共同限制，团队成员维护不能释放负责人槽
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::防重复提交和后端字段拒绝均不伪装成功
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
- Assertion scope: 不提供该拖拽目标，提交也不能成功；合法在职普通人或现任负责人可以拖入/调任并派生角色

### Requirement: 组织树与当前节点操作采用清晰主从布局

#### Scenario: 选择团队并任命负责人

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_responsive_test.dart::组织树详情与用户池主从布局
- Assertion scope: 当前团队明确，详情与任命表单保持连贯，字段、校验反馈及确认和取消动作可访问，不挤入额外窄栏或覆盖其他内容

#### Scenario: 工作区变窄或文字放大

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_responsive_test.dart::组织树详情与用户池主从布局
- Assertion scope: 布局调整为可用的堆叠或独立编辑承载区，所选节点和浏览位置保留，不出现控件重叠或文字按钮被裁切

### Requirement: 组织页维护部门成员关系

#### Scenario: 管理员补全部门与团队闭环

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::源和目标范围共同限制，团队成员维护不能释放负责人槽
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::防重复提交和后端字段拒绝均不伪装成功
- Assertion scope: 用户先有部门、后有团队，团队部门与用户部门一致，页面人数与领导槽刷新

#### Scenario: 管理员移除部门成员

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::源和目标范围共同限制，团队成员维护不能释放负责人槽
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::防重复提交和后端字段拒绝均不伪装成功
- Assertion scope: 前端请求、响应呈现及失败保留：该用户部门与团队归属清空、领导槽释放，其它组织与用户资料不变
- Coverage note: 本前端用例仅证明请求/响应和界面行为；真实服务端授权、数据库原子性、密码及任务通知副作用仍须 A/B/C 后端集成验收，保留此外部覆盖缺口，不以注入响应宣称服务器已实现。

#### Scenario: 部门老总维护本部门普通成员

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::源和目标范围共同限制，团队成员维护不能释放负责人槽
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::防重复提交和后端字段拒绝均不伪装成功
- Assertion scope: 在职位权限允许时提供对应入口并完成维护，不因目标是普通成员而额外拒绝

#### Scenario: 部门老总不能维护其他部门

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::源和目标范围共同限制，团队成员维护不能释放负责人槽
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::防重复提交和后端字段拒绝均不伪装成功
- Assertion scope: 不提供对应拖拽目标，操作不能成功

#### Scenario: 团队长不出现部门关系写入口

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::源和目标范围共同限制，团队成员维护不能释放负责人槽
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::防重复提交和后端字段拒绝均不伪装成功
- Assertion scope: 不提供部门拖拽或移除入口，仅保留本人负责团队的成员维护入口

### Requirement: 成员候选按身份与真实关系筛选

#### Scenario: 按身份选择团队成员

- Test/check:
  - [ ] pandora_actions/test/admin/organization/org_position_admission_test.dart::负责人候选与合法调任
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::源和目标范围共同限制，团队成员维护不能释放负责人槽
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::防重复提交和后端字段拒绝均不伪装成功
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
- Assertion scope: 列表只显示符合当前筛选、合法层级且满足部门与负责范围的人员；未知层级与不合法人员不出现

#### Scenario: 搜索与筛选仍先排除不合格职位

- Test/check:
  - [ ] pandora_actions/test/admin/organization/org_position_admission_test.dart::负责人候选与合法调任
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::源和目标范围共同限制，团队成员维护不能释放负责人槽
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::防重复提交和后端字段拒绝均不伪装成功
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
- Assertion scope: 结果仍不包含目标组织层级不允许的人员，管理员和创始人不出现在可拖入候选

#### Scenario: 管理员也不能扩大候选

- Test/check:
  - [ ] pandora_actions/test/admin/organization/org_position_admission_test.dart::负责人候选与合法调任
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::源和目标范围共同限制，团队成员维护不能释放负责人槽
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::防重复提交和后端字段拒绝均不伪装成功
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
- Assertion scope: 管理员与创始人同样不出现；现任其他负责人若层级可调任则显示并明确释放原槽

### Requirement: 部门成员关系移除遵循团队一致性

#### Scenario: 移除仍负责团队的用户部门关系

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::源和目标范围共同限制，团队成员维护不能释放负责人槽
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::防重复提交和后端字段拒绝均不伪装成功
- Assertion scope: 系统清空其团队负责人槽与团队归属，写入新部门；页面展示成功、新归属与空领导槽

#### Scenario: 移除仍加入团队的用户部门关系

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::源和目标范围共同限制，团队成员维护不能释放负责人槽
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::防重复提交和后端字段拒绝均不伪装成功
- Assertion scope: 系统同时清空团队归属并保留新部门，不显示为失败

### Requirement: 团队成员候选来自真实部门成员

#### Scenario: 只显示部门内合法候选人

- Test/check:
  - [ ] pandora_actions/test/admin/organization/org_position_admission_test.dart::负责人候选与合法调任
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::源和目标范围共同限制，团队成员维护不能释放负责人槽
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::防重复提交和后端字段拒绝均不伪装成功
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
- Assertion scope: 候选为目标合法且可维护人员，排除管理员、创始人、已离职与未知层级；现任部门老总仅在源/目标授权时显示并提示卸任派生员工；已在其他团队者标记为将替换原团队

#### Scenario: 缺少部门归属的指引

- Test/check:
  - [ ] pandora_actions/test/admin/organization/org_position_admission_test.dart::负责人候选与合法调任
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::源和目标范围共同限制，团队成员维护不能释放负责人槽
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::防重复提交和后端字段拒绝均不伪装成功
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
- Assertion scope: 系统在同一事务设置团队所属部门，页面不显示“先补部门”阻断；若层级不合法则拒绝并说明

### Requirement: 组织与人员上下文双向进入并刷新

#### Scenario: 人员详情进入部门成员维护

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_membership_router_flow_test.dart::组织人员上下文双向刷新
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::人员详情进入与返回
- Assertion scope: 组织页直接选中该部门并提示当前用户，返回人员详情后归属重新读取

#### Scenario: 组织成员进入人员详情

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_membership_router_flow_test.dart::组织人员上下文双向刷新
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::人员详情进入与返回
- Assertion scope: 人员页直接打开该用户详情，而非列表默认首位

#### Scenario: 切换会话或返回

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_membership_router_flow_test.dart::组织人员上下文双向刷新
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::人员详情进入与返回
- Assertion scope: 旧响应不得覆盖新上下文，页面显示当前真实状态或明确说明

### Requirement: 负责人缺部门的可恢复错误

#### Scenario: 管理员修复负责人部门归属后再次提交

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人缺部门历史修复与合法移动
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::合法移动同步部门与槽释放
- Assertion scope: 页面保留原表单并显示冲突，重新读取真实负责人槽后再次提交；不读取或修复旧关系行，也不自动重试原命令

#### Scenario: 无权限不提供恢复

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人缺部门历史修复与合法移动
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::合法移动同步部门与槽释放
- Assertion scope: 只显示原校验失败与字段，不显示旧关系修正入口

#### Scenario: 层级不合法不提供恢复

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人缺部门历史修复与合法移动
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::合法移动同步部门与槽释放
- Assertion scope: 前端请求、响应呈现及失败保留：不显示旧关系修正入口，管理员也不能通过恢复入口绕过授权；现任部门老总的合法调任按负责人命令槽释放流程处理
- Coverage note: 本前端用例仅证明请求/响应和界面行为；真实服务端授权、数据库原子性、密码及任务通知副作用仍须 A/B/C 后端集成验收，保留此外部覆盖缺口，不以注入响应宣称服务器已实现。

#### Scenario: 未指定或不存在目标

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人缺部门历史修复与合法移动
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::合法移动同步部门与槽释放
- Assertion scope: 不生成人员/部门恢复项，不猜测目标

#### Scenario: 表单异步异常

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人缺部门历史修复与合法移动
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::合法移动同步部门与槽释放
- Assertion scope: 页面接住异常并显示统一失败，保留字段与可重试动作，不显示无依据的旧关系修正

### Requirement: 部门成员读取的失败与空结果区分

#### Scenario: 空部门成员

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_department_membership_test.dart::空成员与读取失败区分
- Assertion scope: 显示暂无成员，不显示失败或重试

#### Scenario: 部门成员读取失败

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_department_membership_test.dart::空成员与读取失败区分
- Assertion scope: 显示真实失败与重试入口，不把空列表冒充成功，不回退旧关系接口

### Requirement: 组织维护人员字段统一使用职工树

#### Scenario: 团队成员候选仍受限制

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_people_lookup_repository_test.dart::槽栈池候选与共享lookup隔离
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
- Assertion scope: 只能拖入目标合法且具备源/目标授权的真实候选；管理员、创始人、已离职/未知层级不出现，现任部门老总显示为可调任并提示卸任派生员工，不能因从其他部门树节点拖入而绕过授权

#### Scenario: 清空可选负责人

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_people_lookup_repository_test.dart::槽栈池候选与共享lookup隔离
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
- Assertion scope: 草稿负责人为空，取消则保留原值，最终提交沿用负责人可空与角色释放合同

#### Scenario: 管理端按账号搜索

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_people_lookup_repository_test.dart::槽栈池候选与共享lookup隔离
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
- Assertion scope: 仍可找到该候选，确认前后仍遵守原人员范围与草稿规则

#### Scenario: 空候选不能进入选择

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_people_lookup_repository_test.dart::槽栈池候选与共享lookup隔离
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
- Assertion scope: 显示空候选说明且拖拽不可用，不打开只剩部门的树，已有可移除标签仍可清空

### Requirement: 组织页只读单值归属与命令写入

#### Scenario: 组织树由单值字段构建

- Test/check:
  - [ ] pandora_actions/test/api_admin/organization/backend_organization_repository_test.dart::loadsSingleAffiliationAndCallsCommands
  - [ ] pandora_actions/test/api_admin/organization/backend_organization_repository_test.dart::leaderToMemberStackSingleCommand
  - [ ] pandora_actions/test/organization_contract_test.dart::noLegacyAffiliationRepositoryCalls
- Assertion scope: 部门/团队负责人来自详情，成员来自用户列表 `departmentId/teamId`，不请求旧关系接口；同一用户只出现在其当前单值节点
- Coverage note: 映射确认与执行结果分离，未核对完整 Assertion scope 的行仍保留 [ ]。服务端拒绝、数据库原子性与角色派生使用注入响应/快照，真实 A/B/C 集成验收另行完成。

#### Scenario: 部门成员拖拽调用归属命令

- Test/check:
  - [ ] pandora_actions/test/api_admin/organization/backend_organization_repository_test.dart::loadsSingleAffiliationAndCallsCommands
  - [ ] pandora_actions/test/api_admin/organization/backend_organization_repository_test.dart::leaderToMemberStackSingleCommand
  - [ ] pandora_actions/test/organization_contract_test.dart::noLegacyAffiliationRepositoryCalls
- Assertion scope: 页面调用部门归属命令，成功后重新读取单值事实；失败保留原树并显示错误，不写旧关系
- Coverage note: 映射确认与执行结果分离，未核对完整 Assertion scope 的行仍保留 [ ]。服务端拒绝、数据库原子性与角色派生使用注入响应/快照，真实 A/B/C 集成验收另行完成。

#### Scenario: 团队成员拖拽调用团队命令

- Test/check:
  - [ ] pandora_actions/test/api_admin/organization/backend_organization_repository_test.dart::loadsSingleAffiliationAndCallsCommands
  - [ ] pandora_actions/test/api_admin/organization/backend_organization_repository_test.dart::leaderToMemberStackSingleCommand
  - [ ] pandora_actions/test/organization_contract_test.dart::noLegacyAffiliationRepositoryCalls
- Assertion scope: 前端请求、响应呈现及失败保留：页面调用团队归属命令，服务端同时派生部门；成功后刷新成员与负责人槽，失败不本地伪造归属
- Coverage note: 映射确认与执行结果分离，未核对完整 Assertion scope 的行仍保留 [ ]。服务端拒绝、数据库原子性与角色派生使用注入响应/快照，真实 A/B/C 集成验收另行完成。 本前端用例仅证明请求/响应和界面行为；真实服务端授权、数据库原子性、密码及任务通知副作用仍须 A/B/C 后端集成验收，保留此外部覆盖缺口，不以注入响应宣称服务器已实现。

#### Scenario: 负责人拖入同组织普通栈

- Test/check:
  - [ ] pandora_actions/test/api_admin/organization/backend_organization_repository_test.dart::loadsSingleAffiliationAndCallsCommands
  - [ ] pandora_actions/test/api_admin/organization/backend_organization_repository_test.dart::leaderToMemberStackSingleCommand
  - [ ] pandora_actions/test/organization_contract_test.dart::noLegacyAffiliationRepositoryCalls
- Assertion scope: 页面只发送一条 `PUT /api/users/{userId}/department` 或 `PUT /api/users/{userId}/team`；该命令释放原负责人槽、写直属/团队普通栈、角色员工，页面不先 DELETE leader 再 PUT，也不显示半移动中间态
- Coverage note: 映射确认与执行结果分离，未核对完整 Assertion scope 的行仍保留 [ ]。服务端拒绝、数据库原子性与角色派生使用注入响应/快照，真实 A/B/C 集成验收另行完成。

#### Scenario: 负责人槽调用负责人命令

- Test/check:
  - [ ] pandora_actions/test/api_admin/organization/backend_organization_repository_test.dart::loadsSingleAffiliationAndCallsCommands
  - [ ] pandora_actions/test/api_admin/organization/backend_organization_repository_test.dart::leaderToMemberStackSingleCommand
  - [ ] pandora_actions/test/organization_contract_test.dart::noLegacyAffiliationRepositoryCalls
- Assertion scope: 页面调用 `PUT/DELETE .../leader`，不修改创建/名称表单的负责人字段；成功后刷新角色与槽位
- Coverage note: 映射确认与执行结果分离，未核对完整 Assertion scope 的行仍保留 [ ]。服务端拒绝、数据库原子性与角色派生使用注入响应/快照，真实 A/B/C 集成验收另行完成。

#### Scenario: 降任失败单命令回滚

- Test/check:
  - [ ] pandora_actions/test/api_admin/organization/backend_organization_repository_test.dart::loadsSingleAffiliationAndCallsCommands
  - [ ] pandora_actions/test/api_admin/organization/backend_organization_repository_test.dart::leaderToMemberStackSingleCommand
  - [ ] pandora_actions/test/organization_contract_test.dart::noLegacyAffiliationRepositoryCalls
- Assertion scope: 页面恢复原节点、负责人槽与人数，不重试第二次命令、不在客户端拼装 DELETE+PUT，原归属保持不变
- Coverage note: 映射确认与执行结果分离，未核对完整 Assertion scope 的行仍保留 [ ]。服务端拒绝、数据库原子性与角色派生使用注入响应/快照，真实 A/B/C 集成验收另行完成。

#### Scenario: 旧接口失败不回退

- Test/check:
  - [ ] pandora_actions/test/api_admin/organization/backend_organization_repository_test.dart::loadsSingleAffiliationAndCallsCommands
  - [ ] pandora_actions/test/api_admin/organization/backend_organization_repository_test.dart::leaderToMemberStackSingleCommand
  - [ ] pandora_actions/test/organization_contract_test.dart::noLegacyAffiliationRepositoryCalls
- Assertion scope: 显示明确失败并停止操作，不使用缓存、旧关系表或双写补偿恢复组织树
- Coverage note: 映射确认与执行结果分离，未核对完整 Assertion scope 的行仍保留 [ ]。服务端拒绝、数据库原子性与角色派生使用注入响应/快照，真实 A/B/C 集成验收另行完成。

### Requirement: 用户池拖拽分配

#### Scenario: 拖入部门与团队

- Test/check:
  - [x] pandora_actions/test/admin/organization/organization_direct_drag_test.dart::直接拖动组织树
- Assertion scope: 同一候选人先投放部门再投放团队，每次恰好一个命令；重读服务端快照后部门保持一致，团队归属及真实负责人槽展示与新快照一致。
- Coverage note: 前端 Widget 断言已实现；服务端角色派生、事务和权限副作用保留真实联调缺口。

#### Scenario: 拖回用户池

- Test/check:
  - [x] pandora_actions/test/admin/organization/organization_direct_drag_test.dart::直接拖动组织树
- Assertion scope: 将已分配人员拖回右侧池，断言单一回池命令、刷新后部门及团队为空、源负责人槽为空并出现在用户池。
- Coverage note: 前端 Widget 断言已实现；服务端角色派生、事务和权限副作用保留真实联调缺口。

#### Scenario: 拖拽失败回滚

- Test/check:
  - [x] pandora_actions/test/admin/organization/organization_direct_drag_test.dart::直接拖动组织树
- Assertion scope: 模拟写入被拒，断言原人员位置、原组织人数和负责人槽不变、错误可见，未发布成功快照。
- Coverage note: 前端 Widget 断言已实现；服务端角色派生、事务和权限副作用保留真实联调缺口。

#### Scenario: 拖拽不扩大权限

- Test/check:
  - [x] pandora_actions/test/admin/organization/organization_direct_drag_test.dart::直接拖动组织树
- Assertion scope: 断言无维护资格时没有可投放目标；创始人、管理员不可拖动；实际拖动无资格成员或负责人到受限目标不发命令。
- Coverage note: 前端 Widget 断言已实现；服务端角色派生、事务和权限副作用保留真实联调缺口。

#### Scenario: 直接拖放与回池

- Test/check:
  - [x] pandora_actions/test/admin/organization/organization_direct_drag_test.dart::直接拖动组织树
- Assertion scope: 实际拖放部门标题、团队标题、负责人槽和回池，每次有效投放立即产生且只产生一个命令，不出现确认对话框；刷新后按真实快照显示归属与负责人。
- Coverage note: 前端 Widget 断言已实现；服务端角色派生、事务和权限副作用保留真实联调缺口。

#### Scenario: 无目标取消与移出团队

- Test/check:
  - [x] pandora_actions/test/admin/organization/organization_direct_drag_test.dart::直接拖动组织树
- Assertion scope: 拖到无落点空白处不发命令且原位置不变；团队长将普通成员拖到所属部门栈产生移出团队命令，刷新后部门保留且团队为空；无任免资格将源团队负责人拖出不发命令且槽位不变。
- Coverage note: 前端 Widget 断言已实现；服务端角色派生、事务和权限副作用保留真实联调缺口。

### Requirement: 创始人管理员只读区

#### Scenario: 顶层只读展示

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::顶层只读区
- Assertion scope: 显示创始人、管理员及真实姓名/账号，不显示拖拽或编辑入口

#### Scenario: 顶层不能被拖拽

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::顶层只读区
- Assertion scope: 前端请求、响应呈现及失败保留：不提供投放目标，提交也被服务端拒绝
- Coverage note: 本前端用例仅证明请求/响应和界面行为；真实服务端授权、数据库原子性、密码及任务通知副作用仍须 A/B/C 后端集成验收，保留此外部覆盖缺口，不以注入响应宣称服务器已实现。

#### Scenario: 区域不授予额外权限

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::顶层只读区
- Assertion scope: 不新增任务查看、维护、审核或角色变更授权，任务仍按当前负责人/审核人规则判定

### Requirement: 部门归档树

#### Scenario: 管理员查看归档部门

- Test/check:
  - [X] pandora_actions/test/admin/organization/admin_membership_visual_audit_test.dart::组织拖拽工作区截图
  - [X] pandora_actions/test/admin/organization/admin_organization_page_test.dart::归档树只读任务 没有有效部门仍保留归档入口和历史失败重试
  - [X] pandora_actions/test/api_admin/organization/backend_organization_repository_test.dart::归档专用查询分页历史隔离且只允许真实管理员会话
  - [X] pandora_actions/test/api_admin/organization/backend_organization_repository_test.dart::归档版本读取失败后按同一真实接口重试恢复且不接受旧字段
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::归档树只读任务
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::归档区禁止写与顺延
- Assertion scope: 按原组织树显示已删除的部门与组织，并在部门节点列出归档任务及原状态、历史负责人和历史，不在团队节点挂任务

#### Scenario: 归档任务只读

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::归档树只读任务
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::归档区禁止写与顺延
- Assertion scope: 只调用归档只读查询并提供阅读，不提供编辑、审核、验收、关联、标签、置顶、排序或转交负责人入口

#### Scenario: 非管理员不可见

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::归档树只读任务
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::归档区禁止写与顺延
- Assertion scope: 前端请求、响应呈现及失败保留：不显示归档树或任务；服务端凭据校验拒绝查询，不能靠前端显示控制或自报管理员身份放行
- Coverage note: 本前端用例仅证明请求/响应和界面行为；真实服务端授权、数据库原子性、密码及任务通知副作用仍须 A/B/C 后端集成验收，保留此外部覆盖缺口，不以注入响应宣称服务器已实现。

#### Scenario: 归档读取不触发自动工作

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::归档树只读任务
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::归档区禁止写与顺延
- Assertion scope: 前端请求、响应呈现及失败保留：不写任务或关联，不执行负责人顺延、审核重算或通知刷新，不新增通知或补投历史
- Coverage note: 本前端用例仅证明请求/响应和界面行为；真实服务端授权、数据库原子性、密码及任务通知副作用仍须 A/B/C 后端集成验收，保留此外部覆盖缺口，不以注入响应宣称服务器已实现。

#### Scenario: 归档清空成员归属

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::归档树只读任务
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::归档区禁止写与顺延
- Assertion scope: 该部门及下属团队不再显示当前成员或负责人，包含原离职人员；页面不缓存旧归属

### Requirement: 组织分区底色标识

#### Scenario: 组织各分区可辨识

- Test/check:
  - [X] pandora_actions/test/admin/organization/organization_dense_tabs_test.dart::收起的部门目录接收普通成员并刷新真实快照
- Assertion scope: 收起组织仍可拖入成员并刷新，底色修改不改变该交互。
- Coverage note: 根人员、收起组织与用户池底色层次等待用户本机审核。
