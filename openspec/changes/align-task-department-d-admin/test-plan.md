# Test Plan

## frontend--admin-organization

### Requirement: 组织架构以树形结构呈现

#### Scenario: 部门下展示团队

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
- Assertion scope: 计划断言：团队位于其所属部门节点下，部门与团队分别展示负责人槽、普通成员栈与真实当前成员；候选池与顶层只读区可见

### Requirement: 组织维护按横向组织范围限制

#### Scenario: 前端不能绕过后端资格

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::组织事实与负责人调任
- Assertion scope: 计划断言：后端仍按相同范围与矩阵拒绝，不以拖拽可用性或按钮可见性作为唯一权限控制

#### Scenario: 部门老总维护本部门团队及负责人

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::组织事实与负责人调任
- Assertion scope: 计划断言：在职位权限和源/目标范围允许时提供并执行操作，其他部门不提供

#### Scenario: 部门老总维护本部门普通成员

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::组织事实与负责人调任
- Assertion scope: 计划断言：在职位权限允许时写入该用户部门归属，不匹配团队与领导槽同事务释放

#### Scenario: 部门老总维护本部门团队成员

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::组织事实与负责人调任
- Assertion scope: 计划断言：在职位权限允许时写入团队与部门归属，不因团队另有负责人而被额外拒绝

#### Scenario: 部门老总越出本部门被拒绝

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::组织事实与负责人调任
- Assertion scope: 计划断言：不提供对应入口，操作不能成功

#### Scenario: 团队长维护本团队成员

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::组织事实与负责人调任
- Assertion scope: 计划断言：可把用户拖入或移出团队成员栈，不能创建团队、任命团队负责人或改变团队所属部门

#### Scenario: 团队长修改本人负责团队名称

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::组织事实与负责人调任
- Assertion scope: 计划断言：提供独立名称修改入口并保存名称，不能同时创建团队、任命负责人或改变所属部门

#### Scenario: 团队长不能修改其他团队名称

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::组织事实与负责人调任
- Assertion scope: 计划断言：不提供入口，操作不能成功

#### Scenario: 查看范围大于维护范围

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::组织事实与负责人调任
- Assertion scope: 计划断言：组织树仍按查看权限呈现这些节点，只限制拖拽与编辑动作，不因任命区仅服务本部门而隐藏其他可见节点

### Requirement: 负责人字段可暂不指定

#### Scenario: 创建或修改组织时留空负责人

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_policy_test.dart::负责人槽与合法调任
- Assertion scope: 计划断言：请求不携带负责人并保存成功，负责人显示未任命；随后可经独立负责人命令任命或保持为空

#### Scenario: 指定负责人仍严格校验

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_policy_test.dart::负责人槽与合法调任
- Assertion scope: 计划断言：拒绝命令或给出对应字段失败，不写入负责人或归属；合法现任负责人可经调任释放原槽后成功

#### Scenario: 旧负责人载荷拒绝

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_policy_test.dart::负责人槽与合法调任
- Assertion scope: 计划断言：页面不组装该字段，直接提交也返回 400 `VALIDATION_FAILED(leaderId)`，不静默忽略
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 负责人任命与成员维护遵循部门归属一致性

#### Scenario: 负责人或成员缺少部门归属

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_policy_test.dart::负责人槽与合法调任
- Assertion scope: 计划断言：系统在同一事务把部门设为团队所属部门并更新团队、释放旧槽，不显示“缺少部门”阻断合法操作

### Requirement: 组织成员与负责人遵循合法层级

#### Scenario: 部门成员候选只含合法层级

- Test/check:
  - [ ] pandora_actions/test/admin/organization/org_position_admission_test.dart::负责人候选与合法调任
- Assertion scope: 计划断言：管理员、创始人与未知层级不出现，部门老总、团队长与员工按条件展示

#### Scenario: 部门负责人候选只含部门老总

- Test/check:
  - [ ] pandora_actions/test/admin/organization/org_position_admission_test.dart::负责人候选与合法调任
- Assertion scope: 计划断言：合法在职普通人与现任其他负责人可出现并可经任命派生部门老总、释放原槽；管理员、创始人、已离职、未知层级不出现

#### Scenario: 团队成员候选只含合法层级

- Test/check:
  - [ ] pandora_actions/test/admin/organization/org_position_admission_test.dart::负责人候选与合法调任
- Assertion scope: 计划断言：管理员、创始人、已离职与未知层级不出现；现任部门老总可在具备源/目标授权时出现，提示卸任部门槽并派生员工；团队长与员工按条件展示，普通成员槽不保留领导角色

#### Scenario: 团队负责人候选只含团队长

- Test/check:
  - [ ] pandora_actions/test/admin/organization/org_position_admission_test.dart::负责人候选与合法调任
- Assertion scope: 计划断言：合法在职员工、团队长及现任部门老总可出现并可经调任释放原槽后派生团队长；管理员、创始人、已离职、未知层级不出现

#### Scenario: 部门老总兼任团队负责人不构成例外

- Test/check:
  - [ ] pandora_actions/test/admin/organization/org_position_admission_test.dart::负责人候选与合法调任
- Assertion scope: 计划断言：页面提示将释放其部门负责人槽并经调任转为团队长；不得同时保留两个负责人槽，也不作为 400 拒绝

#### Scenario: 管理员不能绕过层级

- Test/check:
  - [ ] pandora_actions/test/admin/organization/org_position_admission_test.dart::负责人候选与合法调任
- Assertion scope: 计划断言：不提供该拖拽目标，提交也不能成功；合法在职普通人或现任负责人可以拖入/调任并派生角色

### Requirement: 组织页维护部门成员关系

#### Scenario: 管理员补全部门与团队闭环

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::组织事实与负责人调任
- Assertion scope: 计划断言：用户先有部门、后有团队，团队部门与用户部门一致，页面人数与领导槽刷新

#### Scenario: 管理员移除部门成员

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::组织事实与负责人调任
- Assertion scope: 计划断言：该用户部门与团队归属清空、领导槽释放，其它组织与用户资料不变

#### Scenario: 部门老总维护本部门普通成员

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::组织事实与负责人调任
- Assertion scope: 计划断言：在职位权限允许时提供对应入口并完成维护，不因目标是普通成员而额外拒绝

#### Scenario: 部门老总不能维护其他部门

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::组织事实与负责人调任
- Assertion scope: 计划断言：不提供对应拖拽目标，操作不能成功

#### Scenario: 团队长不出现部门关系写入口

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::组织事实与负责人调任
- Assertion scope: 计划断言：不提供部门拖拽或移除入口，仅保留本人负责团队的成员维护入口

### Requirement: 成员候选按身份与真实关系筛选

#### Scenario: 按身份选择团队成员

- Test/check:
  - [ ] pandora_actions/test/admin/organization/org_position_admission_test.dart::负责人候选与合法调任
- Assertion scope: 计划断言：列表只显示符合当前筛选、合法层级且满足部门与负责范围的人员；未知层级与不合法人员不出现

#### Scenario: 搜索与筛选仍先排除不合格职位

- Test/check:
  - [ ] pandora_actions/test/admin/organization/org_position_admission_test.dart::负责人候选与合法调任
- Assertion scope: 计划断言：结果仍不包含目标组织层级不允许的人员，管理员和创始人不出现在可拖入候选

#### Scenario: 管理员也不能扩大候选

- Test/check:
  - [ ] pandora_actions/test/admin/organization/org_position_admission_test.dart::负责人候选与合法调任
- Assertion scope: 计划断言：管理员与创始人同样不出现；现任其他负责人若层级可调任则显示并明确释放原槽

### Requirement: 部门成员关系移除遵循团队一致性

#### Scenario: 移除仍负责团队的用户部门关系

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::组织事实与负责人调任
- Assertion scope: 计划断言：系统清空其团队负责人槽与团队归属，写入新部门；页面展示成功、新归属与空领导槽

#### Scenario: 移除仍加入团队的用户部门关系

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::组织事实与负责人调任
- Assertion scope: 计划断言：系统同时清空团队归属并保留新部门，不显示为失败

### Requirement: 团队成员候选来自真实部门成员

#### Scenario: 只显示部门内合法候选人

- Test/check:
  - [ ] pandora_actions/test/admin/organization/org_position_admission_test.dart::负责人候选与合法调任
- Assertion scope: 计划断言：候选为目标合法且可维护人员，排除管理员、创始人、已离职与未知层级；现任部门老总仅在源/目标授权时显示并提示卸任派生员工；已在其他团队者标记为将替换原团队

#### Scenario: 缺少部门归属的指引

- Test/check:
  - [ ] pandora_actions/test/admin/organization/org_position_admission_test.dart::负责人候选与合法调任
- Assertion scope: 计划断言：系统在同一事务设置团队所属部门，页面不显示“先补部门”阻断；若层级不合法则拒绝并说明

### Requirement: 组织操作按职位权限共同判定

#### Scenario: 修改名称不改变负责人

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_policy_test.dart::组织范围与职位权限共同判定
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::负责人合法调任释放原槽
- Assertion scope: 计划断言：团队负责人与所属部门保持不变，且不因此取得任命负责人或创建团队的资格

#### Scenario: 部门老总修改本人负责部门

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_policy_test.dart::组织范围与职位权限共同判定
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::负责人合法调任释放原槽
- Assertion scope: 计划断言：在职位权限允许时提供并执行该修改，负责人任命按槽位与层级规则；其他部门不提供

#### Scenario: 部门老总不能创建或删除部门

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_policy_test.dart::组织范围与职位权限共同判定
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::负责人合法调任释放原槽
- Assertion scope: 计划断言：不提供创建或物理删除入口；逻辑删除即归档仅由符合资格的管理员/创始人执行

#### Scenario: 组织范围与职位权限共同判定

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_policy_test.dart::组织范围与职位权限共同判定
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::负责人合法调任释放原槽
- Assertion scope: 计划断言：该操作不可用，两项条件必须同时满足

#### Scenario: 组织范围不改写其他资源权限

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_policy_test.dart::组织范围与职位权限共同判定
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::负责人合法调任释放原槽
- Assertion scope: 计划断言：任务、日志等资源仍按各自既有权限判定，不因组织归属获得或失去跨部门权限

### Requirement: 组织树与当前节点操作采用清晰主从布局

#### Scenario: 选择团队并任命负责人

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_responsive_test.dart::组织树详情与用户池主从布局
- Assertion scope: 计划断言：当前团队明确，详情与任命表单保持连贯，字段、校验反馈及确认和取消动作可访问，不挤入额外窄栏或覆盖其他内容

#### Scenario: 工作区变窄或文字放大

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_responsive_test.dart::组织树详情与用户池主从布局
- Assertion scope: 计划断言：布局调整为可用的堆叠或独立编辑承载区，所选节点和浏览位置保留，不出现控件重叠或文字按钮被裁切

### Requirement: 组织与人员上下文双向进入并刷新

#### Scenario: 人员详情进入部门成员维护

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_membership_router_flow_test.dart::组织人员上下文双向刷新
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::人员详情进入与返回
- Assertion scope: 计划断言：组织页直接选中该部门并提示当前用户，返回人员详情后归属重新读取

#### Scenario: 组织成员进入人员详情

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_membership_router_flow_test.dart::组织人员上下文双向刷新
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::人员详情进入与返回
- Assertion scope: 计划断言：人员页直接打开该用户详情，而非列表默认首位

#### Scenario: 切换会话或返回

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_membership_router_flow_test.dart::组织人员上下文双向刷新
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::人员详情进入与返回
- Assertion scope: 计划断言：旧响应不得覆盖新上下文，页面显示当前真实状态或明确说明

### Requirement: 负责人缺部门的可恢复错误

#### Scenario: 管理员修复负责人部门归属后再次提交

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人缺部门历史修复与合法移动
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::合法移动同步部门与槽释放
- Assertion scope: 计划断言：页面保留原表单并显示冲突，重新读取真实负责人槽后再次提交；不读取或修复旧关系行，也不自动重试原命令

#### Scenario: 无权限不提供恢复

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人缺部门历史修复与合法移动
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::合法移动同步部门与槽释放
- Assertion scope: 计划断言：只显示原校验失败与字段，不显示旧关系修正入口

#### Scenario: 层级不合法不提供恢复

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人缺部门历史修复与合法移动
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::合法移动同步部门与槽释放
- Assertion scope: 计划断言：不显示旧关系修正入口，管理员也不能通过恢复入口绕过授权；现任部门老总的合法调任按负责人命令槽释放流程处理

#### Scenario: 未指定或不存在目标

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人缺部门历史修复与合法移动
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::合法移动同步部门与槽释放
- Assertion scope: 计划断言：不生成人员/部门恢复项，不猜测目标

#### Scenario: 表单异步异常

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人缺部门历史修复与合法移动
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::合法移动同步部门与槽释放
- Assertion scope: 计划断言：页面接住异常并显示统一失败，保留字段与可重试动作，不显示无依据的旧关系修正

### Requirement: 部门成员读取的失败与空结果区分

#### Scenario: 空部门成员

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_department_membership_test.dart::空成员与读取失败区分
- Assertion scope: 计划断言：显示暂无成员，不显示失败或重试

#### Scenario: 部门成员读取失败

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_department_membership_test.dart::空成员与读取失败区分
- Assertion scope: 计划断言：显示真实失败与重试入口，不把空列表冒充成功，不回退旧关系接口

### Requirement: 组织维护人员字段统一使用职工树

#### Scenario: 团队成员候选仍受限制

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_people_lookup_repository_test.dart::槽栈池候选与共享lookup隔离
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
- Assertion scope: 计划断言：只能拖入目标合法且具备源/目标授权的真实候选；管理员、创始人、已离职/未知层级不出现，现任部门老总显示为可调任并提示卸任派生员工，不能因从其他部门树节点拖入而绕过授权

#### Scenario: 清空可选负责人

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_people_lookup_repository_test.dart::槽栈池候选与共享lookup隔离
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
- Assertion scope: 计划断言：草稿负责人为空，取消则保留原值，最终提交沿用负责人可空与角色释放合同

#### Scenario: 管理端按账号搜索

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_people_lookup_repository_test.dart::槽栈池候选与共享lookup隔离
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
- Assertion scope: 计划断言：仍可找到该候选，确认前后仍遵守原人员范围与草稿规则

#### Scenario: 空候选不能进入选择

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_people_lookup_repository_test.dart::槽栈池候选与共享lookup隔离
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
- Assertion scope: 计划断言：显示空候选说明且拖拽不可用，不打开只剩部门的树，已有可移除标签仍可清空

### Requirement: 组织页只读单值归属与命令写入

#### Scenario: 组织树由单值字段构建

- Test/check:
  - [ ] pandora_actions/test/api_admin/organization/backend_organization_repository_test.dart::loadsSingleAffiliationAndCallsCommands
  - [ ] pandora_actions/test/api_admin/organization/backend_organization_repository_test.dart::leaderToMemberStackSingleCommand
  - [ ] pandora_actions/test/organization_contract_test.dart::noLegacyAffiliationRepositoryCalls
- Assertion scope: 计划断言：部门/团队负责人来自详情，成员来自用户列表 `departmentId/teamId`，不请求旧关系接口；同一用户只出现在其当前单值节点
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 部门成员拖拽调用归属命令

- Test/check:
  - [ ] pandora_actions/test/api_admin/organization/backend_organization_repository_test.dart::loadsSingleAffiliationAndCallsCommands
  - [ ] pandora_actions/test/api_admin/organization/backend_organization_repository_test.dart::leaderToMemberStackSingleCommand
  - [ ] pandora_actions/test/organization_contract_test.dart::noLegacyAffiliationRepositoryCalls
- Assertion scope: 计划断言：页面调用部门归属命令，成功后重新读取单值事实；失败保留原树并显示错误，不写旧关系
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 团队成员拖拽调用团队命令

- Test/check:
  - [ ] pandora_actions/test/api_admin/organization/backend_organization_repository_test.dart::loadsSingleAffiliationAndCallsCommands
  - [ ] pandora_actions/test/api_admin/organization/backend_organization_repository_test.dart::leaderToMemberStackSingleCommand
  - [ ] pandora_actions/test/organization_contract_test.dart::noLegacyAffiliationRepositoryCalls
- Assertion scope: 计划断言：页面调用团队归属命令，服务端同时派生部门；成功后刷新成员与负责人槽，失败不本地伪造归属
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 负责人拖入同组织普通栈

- Test/check:
  - [ ] pandora_actions/test/api_admin/organization/backend_organization_repository_test.dart::loadsSingleAffiliationAndCallsCommands
  - [ ] pandora_actions/test/api_admin/organization/backend_organization_repository_test.dart::leaderToMemberStackSingleCommand
  - [ ] pandora_actions/test/organization_contract_test.dart::noLegacyAffiliationRepositoryCalls
- Assertion scope: 计划断言：页面只发送一条 `PUT /api/users/{userId}/department` 或 `PUT /api/users/{userId}/team`；该命令释放原负责人槽、写直属/团队普通栈、角色员工，页面不先 DELETE leader 再 PUT，也不显示半移动中间态
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 负责人槽调用负责人命令

- Test/check:
  - [ ] pandora_actions/test/api_admin/organization/backend_organization_repository_test.dart::loadsSingleAffiliationAndCallsCommands
  - [ ] pandora_actions/test/api_admin/organization/backend_organization_repository_test.dart::leaderToMemberStackSingleCommand
  - [ ] pandora_actions/test/organization_contract_test.dart::noLegacyAffiliationRepositoryCalls
- Assertion scope: 计划断言：页面调用 `PUT/DELETE .../leader`，不修改创建/名称表单的负责人字段；成功后刷新角色与槽位
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 降任失败单命令回滚

- Test/check:
  - [ ] pandora_actions/test/api_admin/organization/backend_organization_repository_test.dart::loadsSingleAffiliationAndCallsCommands
  - [ ] pandora_actions/test/api_admin/organization/backend_organization_repository_test.dart::leaderToMemberStackSingleCommand
  - [ ] pandora_actions/test/organization_contract_test.dart::noLegacyAffiliationRepositoryCalls
- Assertion scope: 计划断言：页面恢复原节点、负责人槽与人数，不重试第二次命令、不在客户端拼装 DELETE+PUT，原归属保持不变
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 旧接口失败不回退

- Test/check:
  - [ ] pandora_actions/test/api_admin/organization/backend_organization_repository_test.dart::loadsSingleAffiliationAndCallsCommands
  - [ ] pandora_actions/test/api_admin/organization/backend_organization_repository_test.dart::leaderToMemberStackSingleCommand
  - [ ] pandora_actions/test/organization_contract_test.dart::noLegacyAffiliationRepositoryCalls
- Assertion scope: 计划断言：显示明确失败并停止操作，不使用缓存、旧关系表或双写补偿恢复组织树
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 用户池拖拽分配

#### Scenario: 拖入部门与团队

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::组织事实与负责人调任
- Assertion scope: 计划断言：第一次写入部门，第二次写入团队并保持部门一致，页面显示真实新归属与领导槽

#### Scenario: 拖回用户池

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::组织事实与负责人调任
- Assertion scope: 计划断言：该用户部门、团队与负责人槽按规则清空，任务按组织事实修正，其它组织不受影响

#### Scenario: 拖拽失败回滚

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::组织事实与负责人调任
- Assertion scope: 计划断言：本地显示恢复原节点与人数，不把失败显示为已移动或已释放槽位

#### Scenario: 拖拽不扩大权限

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::组织事实与负责人调任
- Assertion scope: 计划断言：不提供可投放目标，直接调用接口仍被服务端拒绝

### Requirement: 创始人管理员只读区

#### Scenario: 顶层只读展示

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::顶层只读区
- Assertion scope: 计划断言：显示创始人、管理员及真实姓名/账号，不显示拖拽或编辑入口

#### Scenario: 顶层不能被拖拽

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::顶层只读区
- Assertion scope: 计划断言：不提供投放目标，提交也被服务端拒绝

#### Scenario: 区域不授予额外权限

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::顶层只读区
- Assertion scope: 计划断言：不新增任务查看、维护、审核或角色变更授权，任务仍按当前负责人/审核人规则判定

### Requirement: 部门归档树

#### Scenario: 管理员查看归档部门

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::归档树只读任务
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::归档区禁止写与顺延
- Assertion scope: 计划断言：按原组织树显示已删除的部门与组织，并在部门节点列出归档任务及原状态、历史负责人和历史，不在团队节点挂任务

#### Scenario: 归档任务只读

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::归档树只读任务
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::归档区禁止写与顺延
- Assertion scope: 计划断言：只调用归档只读查询并提供阅读，不提供编辑、审核、验收、关联、标签、置顶、排序或转交负责人入口

#### Scenario: 非管理员不可见

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::归档树只读任务
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::归档区禁止写与顺延
- Assertion scope: 计划断言：不显示归档树或任务；服务端凭据校验拒绝查询，不能靠前端显示控制或自报管理员身份放行

#### Scenario: 归档读取不触发自动工作

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::归档树只读任务
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::归档区禁止写与顺延
- Assertion scope: 计划断言：不写任务或关联，不执行负责人顺延、审核重算或通知刷新，不新增通知或补投历史

#### Scenario: 归档清空成员归属

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::归档树只读任务
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::归档区禁止写与顺延
- Assertion scope: 计划断言：该部门及下属团队不再显示当前成员或负责人，包含原离职人员；页面不缓存旧归属

## frontend--admin-personnel

### Requirement: 人员增删仅限管理员

#### Scenario: 管理员增删人员

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::角色只读与复职提示
  - [ ] pandora_actions/test/admin/personnel/personnel_detail_controller_test.dart::单值归属与负责人槽
- Assertion scope: 计划断言：系统执行对应生命周期操作并保留记录，归属、任务与通知按服务端当前事实修正

#### Scenario: 非管理员增删人员

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::角色只读与复职提示
  - [ ] pandora_actions/test/admin/personnel/personnel_detail_controller_test.dart::单值归属与负责人槽
- Assertion scope: 计划断言：系统拦截该操作，不提供对应入口

### Requirement: 人员归属按授权进入维护入口

#### Scenario: 管理员进入部门维护

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::部门团队维护入口与负责人调任
- Assertion scope: 计划断言：组织页选中该部门并携带该人员上下文，返回后归属刷新

#### Scenario: 团队长进入本人团队

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::部门团队维护入口与负责人调任
- Assertion scope: 计划断言：进入该团队成员栈上下文，不能进入部门维护

#### Scenario: 无权不提供写动作

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::部门团队维护入口与负责人调任
- Assertion scope: 计划断言：只呈现真实归属，不提供部门或团队写入口

#### Scenario: 部门老总维护本部门普通成员

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::部门团队维护入口与负责人调任
- Assertion scope: 计划断言：可进入该部门成员维护，不因目标是普通成员而额外拒绝

#### Scenario: 部门老总维护本部门团队成员

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::部门团队维护入口与负责人调任
- Assertion scope: 计划断言：可进入该团队成员维护，不因团队另有负责人而额外拒绝

#### Scenario: 部门老总不能维护其他部门

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::部门团队维护入口与负责人调任
- Assertion scope: 计划断言：不提供该部门归属写入口

#### Scenario: 人员层级不合法不提供入口

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::部门团队维护入口与负责人调任
- Assertion scope: 计划断言：不提供对应部门或团队写入口，管理员操作时也不例外；现任部门老总进入团队入口时改为提示合法调任释放部门槽

#### Scenario: 组织归属预选排除不合法人员

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::部门团队维护入口与负责人调任
- Assertion scope: 计划断言：目标组织层级不合法的人员不进入可选结果，管理员操作时也不例外；合法现任负责人显示释放原槽提示

### Requirement: 人员资料字段校验与错误反馈

#### Scenario: 身份证位数不足

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_validation_test.dart::身份证与字段错误
  - [ ] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::更新本人身份证不冲突
- Assertion scope: 计划断言：该字段旁呈现位数提示，不发起请求

#### Scenario: 身份证号必填

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_validation_test.dart::身份证与字段错误
  - [ ] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::更新本人身份证不冲突
- Assertion scope: 计划断言：该字段旁呈现必填提示，不发起请求

#### Scenario: 身份证日期或校验位无效

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_validation_test.dart::身份证与字段错误
  - [ ] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::更新本人身份证不冲突
- Assertion scope: 计划断言：该字段旁呈现对应错误，不发起请求

#### Scenario: 邮箱缺少域名点号

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_validation_test.dart::身份证与字段错误
  - [ ] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::更新本人身份证不冲突
- Assertion scope: 计划断言：该字段旁呈现格式提示，不发起请求

#### Scenario: 生日选择未来日期

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_validation_test.dart::身份证与字段错误
  - [ ] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::更新本人身份证不冲突
- Assertion scope: 计划断言：身份证号字段旁呈现日期无效提示，不发起请求

#### Scenario: 合法证件号推导生日

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_validation_test.dart::身份证与字段错误
  - [ ] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::更新本人身份证不冲突
- Assertion scope: 计划断言：表单实时显示该证件号的出生日期，且没有可编辑的日期控件

#### Scenario: 字段错误就近显示且保留草稿

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_validation_test.dart::身份证与字段错误
  - [ ] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::更新本人身份证不冲突
- Assertion scope: 计划断言：对应输入项旁显示服务端文案，其余已填内容保留；创建冲突按在岗/离职给出不同下一步

#### Scenario: 更新本人原身份证号不冲突

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_validation_test.dart::身份证与字段错误
  - [ ] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::更新本人身份证不冲突
- Assertion scope: 计划断言：表单不显示重复提示、不发起冲突跳转，允许保存其它字段；查重排除当前人员

### Requirement: 人员表单登记身份证号邮箱与生日

#### Scenario: 只读推导生日

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::只读生日与只读角色
- Assertion scope: 计划断言：表单显示推导生日，提交 payload 不包含 `birthday`，且没有独立日期控件

#### Scenario: 留空提交

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::只读生日与只读角色
- Assertion scope: 计划断言：请求成功，邮箱为空，请求不包含 `birthday` 或角色/归属，也没有可独立留空或清除的生日输入项

#### Scenario: 不提交生日

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::只读生日与只读角色
- Assertion scope: 计划断言：请求不携带 `birthday`，旧后端生日字段即使存在也不作为写入或展示依据

#### Scenario: 列表不出现身份证号

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::只读生日与只读角色
- Assertion scope: 计划断言：列表行只有登录名、姓名、角色、电话、MBTI 与状态，不含身份证号；角色只读

### Requirement: 完整的人员生命周期

#### Scenario: 覆盖完整生命周期

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::角色只读与复职提示
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::复职清池与生命周期
- Assertion scope: 计划断言：覆盖录入、变更、离职与复职，不只是一个添加按钮

#### Scenario: 离职不删除记录

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::角色只读与复职提示
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::复职清池与生命周期
- Assertion scope: 计划断言：其记录被标记为 `DISABLED` 并保留，归属字段保留但不再作为有效归属展示

### Requirement: 新增人员后可继续分配归属

#### Scenario: 创建后继续分配

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::新增人员继续分配上下文
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::新建人员默认员工与跳转
- Assertion scope: 计划断言：组织页携带新人员标识进入可维护部门，返回后人员列表刷新

#### Scenario: 创建后稍后分配

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::新增人员继续分配上下文
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::新建人员默认员工与跳转
- Assertion scope: 计划断言：人员创建结果保留，列表可看到该人员，稍后仍可从详情进入合法的归属维护

#### Scenario: 新建管理员或创始人后继续分配

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::新增人员继续分配上下文
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::新建人员默认员工与跳转
- Assertion scope: 计划断言：不提供创建管理员/创始人的选项；新人员默认员工，顶层角色不可经创建流程产生

#### Scenario: 新建部门老总后继续分配

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::新增人员继续分配上下文
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::新建人员默认员工与跳转
- Assertion scope: 计划断言：仅提供合法部门/团队目标；部门老总角色须后续经部门负责人任命取得，不在创建时选择

### Requirement: 复职入口与重复身份证提示

#### Scenario: 离职人员复职

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::角色只读与复职提示
- Assertion scope: 计划断言：用户恢复在职、归属清空、角色为员工，列表与详情刷新；密码不重置，旧任务负责人不恢复

#### Scenario: 新增命中在岗身份证

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::角色只读与复职提示
- Assertion scope: 计划断言：表单提示“已有此人（仍然在岗）”，不创建重复人员，不跳转复职

#### Scenario: 新增命中离职身份证

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::角色只读与复职提示
- Assertion scope: 计划断言：表单提示“请为其办理复职（已离职）”，提供复职确认入口，不创建重复人员

### Requirement: 人员页归属只读且写入只走组织命令

#### Scenario: 人员表单无归属写字段

- Test/check:
  - [ ] pandora_actions/test/api_admin/personnel/backend_personnel_repository_test.dart::affiliationReadOnlyAndOrgCommandEntry
  - [ ] pandora_actions/test/organization_contract_test.dart::personnelProfileRejectsAffiliationFields
- Assertion scope: 计划断言：部门/团队只读展示或仅提供组织页入口，不出现直接归属输入，提交载荷不含归属字段
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 旧归属载荷被拒

- Test/check:
  - [ ] pandora_actions/test/api_admin/personnel/backend_personnel_repository_test.dart::affiliationReadOnlyAndOrgCommandEntry
  - [ ] pandora_actions/test/organization_contract_test.dart::personnelProfileRejectsAffiliationFields
- Assertion scope: 计划断言：服务端返回 400 `VALIDATION_FAILED`，页面显示字段错误并保留草稿，不重试旧接口
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 复职后回组织页分配

- Test/check:
  - [ ] pandora_actions/test/api_admin/personnel/backend_personnel_repository_test.dart::affiliationReadOnlyAndOrgCommandEntry
  - [ ] pandora_actions/test/organization_contract_test.dart::personnelProfileRejectsAffiliationFields
- Assertion scope: 计划断言：人员页显示归属为空，提供进入组织页的路径；不自动恢复旧部门/团队或旧负责人槽
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 人员详情呈现单值部门与团队

#### Scenario: 展示单值部门与团队

- Test/check:
  - [ ] pandora_actions/test/api_admin/personnel/backend_personnel_repository_test.dart::singleAffiliationDetail
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::singleAffiliationDetail
- Assertion scope: 计划断言：详情分别显示当前部门、当前团队与负责人槽，不展示多值数组、旧关系行或把负责人槽当成员归属
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 空归属

- Test/check:
  - [ ] pandora_actions/test/api_admin/personnel/backend_personnel_repository_test.dart::singleAffiliationDetail
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::singleAffiliationDetail
- Assertion scope: 计划断言：显示暂无归属，不提供失败重试
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 归属读取失败

- Test/check:
  - [ ] pandora_actions/test/api_admin/personnel/backend_personnel_repository_test.dart::singleAffiliationDetail
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::singleAffiliationDetail
- Assertion scope: 计划断言：人员资料仍可查看，归属区域显示真实失败并可重试，不回退旧关系接口或缓存
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 人员页角色只读且无变更控件

#### Scenario: 管理员看到只读角色

- Test/check:
  - [ ] pandora_actions/test/api_admin/personnel/backend_personnel_repository_test.dart::roleReadOnly
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::roleReadOnlyNoControl
- Assertion scope: 计划断言：角色为只读文本，提供“前往组织页任命”的说明性入口，不提供角色下拉、权限组编辑或直接归属输入
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 非管理员不提供职位变更

- Test/check:
  - [ ] pandora_actions/test/api_admin/personnel/backend_personnel_repository_test.dart::roleReadOnly
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::roleReadOnlyNoControl
- Assertion scope: 计划断言：角色字段只读，无角色、职位、权限组或负责人槽编辑入口
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 不新增解释性文案

- Test/check:
  - [ ] pandora_actions/test/api_admin/personnel/backend_personnel_repository_test.dart::roleReadOnly
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::roleReadOnlyNoControl
- Assertion scope: 计划断言：保留既有字段标签与只读语义，只提示角色由组织任命决定，不堆叠权限规则说明
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

## frontend--admin-shell

### Requirement: 管理端导航提供目标管理入口

#### Scenario: 目标管理入口可达

- Test/check:
  - [ ] pandora_actions/test/admin/shell/admin_nav_test.dart::归档任务只读不恢复任务导航
- Assertion scope: 计划断言：存在可进入目标管理页的入口，目标管理页仍可打开

#### Scenario: 不保留任务管理导航

- Test/check:
  - [ ] pandora_actions/test/admin/shell/admin_nav_test.dart::归档任务只读不恢复任务导航
- Assertion scope: 计划断言：不存在「任务管理」条目、普通 `/tasks` 路径或继续暗示任务管理的分组文案，也不保留置灰占位项；组织归档树的任务只读查阅不生成导航项

#### Scenario: 不扩大操作权限

- Test/check:
  - [ ] pandora_actions/test/admin/shell/admin_nav_test.dart::归档任务只读不恢复任务导航
- Assertion scope: 计划断言：页面内各项操作仍按 `backend--goal` 与职位权限矩阵判定，不因入口可达而放行

### Requirement: 管理端不提供任务管理入口、路由或页面

#### Scenario: 导航与页面不再提供任务管理

- Test/check:
  - [ ] pandora_actions/test/admin/shell/admin_routes_test.dart::归档任务只读例外与普通tasks路由隔离
  - [ ] pandora_actions/test/admin/shell/admin_nav_test.dart::归档任务只读不恢复任务导航
- Assertion scope: 计划断言：没有普通任务管理入口、普通任务页面或 `/tasks` 工作区路由；管理员仅可经组织归档树打开只读任务，普通任务列表、表单与写详情仍不可从 Web 打开

#### Scenario: 直接访问任务管理地址

- Test/check:
  - [ ] pandora_actions/test/admin/shell/admin_routes_test.dart::归档任务只读例外与普通tasks路由隔离
  - [ ] pandora_actions/test/admin/shell/admin_nav_test.dart::归档任务只读不恢复任务导航
- Assertion scope: 计划断言：显示工作区内的页面不存在状态，不显示任务内容，也不跳回首页冒充成功

#### Scenario: 手机端任务能力保留

- Test/check:
  - [ ] pandora_actions/test/admin/shell/admin_routes_test.dart::归档任务只读例外与普通tasks路由隔离
  - [ ] pandora_actions/test/admin/shell/admin_nav_test.dart::归档任务只读不恢复任务导航
- Assertion scope: 计划断言：这些能力及其权限判定继续存在，不因 Web 任务管理移除而改变

#### Scenario: 管理员归档树只读查阅任务

- Test/check:
  - [ ] pandora_actions/test/admin/shell/admin_routes_test.dart::归档任务只读例外与普通tasks路由隔离
  - [ ] pandora_actions/test/admin/shell/admin_nav_test.dart::归档任务只读不恢复任务导航
- Assertion scope: 计划断言：只读显示任务及其历史，不出现编辑、审核、验收、删除、关联、标签或负责人转交入口；该入口不是普通任务管理页面

#### Scenario: 非管理员不获得归档例外

- Test/check:
  - [ ] pandora_actions/test/admin/shell/admin_routes_test.dart::归档任务只读例外与普通tasks路由隔离
  - [ ] pandora_actions/test/admin/shell/admin_nav_test.dart::归档任务只读不恢复任务导航
- Assertion scope: 计划断言：返回无权/归档只读说明，不显示任务正文或普通任务页面；归档任务例外仅适用于管理员
