# frontend--admin-personnel Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 人员增删仅限管理员

#### Scenario: 管理员增删人员

- Test/check:
  - [X] `pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::提交成功后一次性交付初始密码，关闭后不再显示`
  - [X] `pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::确认后标记为已离职并保留记录，界面同步状态`
- Assertion scope: 管理员可创建人员并刷新列表；离职动作把状态改为 DISABLED 且记录保留。
- Coverage note: 当前没有硬删除人员的页面或测试；“离职”按规格以 DISABLED 表达，删除语义的真实缺口仍在。

#### Scenario: 非管理员增删人员

- Test/check:
  - [X] `pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::非管理员看不到任何写入口，详情只读`
  - [X] `pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::非管理员提交被拦截，不调用 repository`
- Assertion scope: 部门老总看不到新建、编辑、离职、重置入口；表单控制器对非管理员提交返回 forbidden 且不调用仓库。
- Coverage note: 同样没有硬删除动作可供验证；现有覆盖是新增/编辑/离职/重置均被拦截。

### Requirement: 职位变更控件仅管理员提供

#### Scenario: 管理员看到职位变更控件

- Test/check:
  - [X] `pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart::新建表单：只对必要的结构检查给出错误文字且不调用数据层`
  - [X] `pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::提交成功后一次性交付初始密码，关闭后不再显示`
  - [X] `pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::编辑模式预填原值，提交走变更而不是新增`
- Assertion scope: 新建表单在空提交时提示“请选择职位”，创建流程实际选择团队长并提交；编辑控制器预填并提交既有职位枚举。

#### Scenario: 非管理员不提供职位变更

- Test/check:
  - [X] `pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::非管理员看不到任何写入口，详情只读`
  - [X] `pandora_actions/test/admin/personnel/personnel_models_test.dart::部门老总可查看他人但不可写、不可重置`
- Assertion scope: 非管理员详情没有姓名/身份证输入框、编辑资料或保存入口；访问模型 canManageOthers 为 false。
- Coverage note: 没有直接断言“本人资料入口中职位字段只读”；现有用例证明非管理员无法进入编辑表单。

#### Scenario: 不新增解释性文案

- Test/check:
  - [X] `pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart::职位字段周边不新增授权差异解释文案`
- Assertion scope: 新建与编辑表单的职位字段仅显示既有字段标签“职位”和提示“请选择职位”；可见文本中不出现“仅管理员/管理员可/权限/授权/职位变更”等授权差异解释。
- Coverage note: 这是负向文案守卫，只覆盖当前表单可见文本与列出的措辞；不会阻止未来以其他措辞新增解释性文案。

### Requirement: 完整的人员生命周期

#### Scenario: 覆盖完整生命周期

- Test/check:
  - [X] `pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::提交成功后一次性交付初始密码，关闭后不再显示`
  - [X] `pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::管理员变更资料走独立表单，不含密码字段`
  - [X] `pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::确认后标记为已离职并保留记录，界面同步状态`
  - [X] `pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::管理员确认后重置并一次性交付新密码，详情此后不回显`
- Assertion scope: 录入、资料变更、离职与密码重置均通过真实页面流程执行，不只是单一添加按钮。

#### Scenario: 离职不删除记录

- Test/check:
  - [X] `pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::确认后标记为已离职并保留记录，界面同步状态`
  - [X] `pandora_actions/test/admin/personnel/personnel_detail_controller_test.dart::管理员离职成功后记录仍在且状态为已离职`
- Assertion scope: 离职后仓储记录仍为 1 条、状态为 disabled；详情控制器同步状态且不删除记录。

### Requirement: 人员资料可选字段以留空表达清除

#### Scenario: 生日留空保留原生日

- Test/check:
  - [X] pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart
  - [X] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart
  - [X] pandora_actions/test/admin/personnel/personnel_validation_test.dart
- Assertion scope: 现有字段规则、推导生日、无独立生日控件、就近错误与请求抑制断言覆盖该录入场景；实际请求 JSON 不含 birthday 另由 BackendAdminPersonnelRepository 测试验证。

#### Scenario: 原生日缺失时留空

- Test/check:
  - [X] pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart
  - [X] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart
  - [X] pandora_actions/test/admin/personnel/personnel_validation_test.dart
- Assertion scope: 现有字段规则、推导生日、无独立生日控件、就近错误与请求抑制断言覆盖该录入场景；实际请求 JSON 不含 birthday 另由 BackendAdminPersonnelRepository 测试验证。

#### Scenario: 电话与 MBTI 留空清除

- Test/check:
  - [X] pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart
  - [X] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart
  - [X] pandora_actions/test/admin/personnel/personnel_validation_test.dart
- Assertion scope: 现有字段规则、推导生日、无独立生日控件、就近错误与请求抑制断言覆盖该录入场景；实际请求 JSON 不含 birthday 另由 BackendAdminPersonnelRepository 测试验证。

#### Scenario: 生日由身份证推导

- Test/check:
  - [X] pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart
  - [X] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart
  - [X] pandora_actions/test/admin/personnel/personnel_validation_test.dart
- Assertion scope: 现有字段规则、推导生日、无独立生日控件、就近错误与请求抑制断言覆盖该录入场景；实际请求 JSON 不含 birthday 另由 BackendAdminPersonnelRepository 测试验证。

#### Scenario: 必填与取值校验保持

- Test/check:
  - [X] pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart
  - [X] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart
  - [X] pandora_actions/test/admin/personnel/personnel_validation_test.dart
- Assertion scope: 现有字段规则、推导生日、无独立生日控件、就近错误与请求抑制断言覆盖该录入场景；实际请求 JSON 不含 birthday 另由 BackendAdminPersonnelRepository 测试验证。

### Requirement: 人员资料文本字段按 Unicode 代码点限定边界

#### Scenario: 姓名 64 与 65 代码点

- Test/check:
  - [X] pandora_actions/test/admin/personnel/personnel_validation_test.dart
  - [X] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart
  - [X] pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart
- Assertion scope: 现有字段规则、推导生日、无独立生日控件、就近错误与请求抑制断言覆盖该录入场景；实际请求 JSON 不含 birthday 另由 BackendAdminPersonnelRepository 测试验证。

#### Scenario: 姓名 32 与 33 代码点

- Test/check:
  - [X] pandora_actions/test/admin/personnel/personnel_validation_test.dart
  - [X] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart
  - [X] pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart
- Assertion scope: 现有字段规则、推导生日、无独立生日控件、就近错误与请求抑制断言覆盖该录入场景；实际请求 JSON 不含 birthday 另由 BackendAdminPersonnelRepository 测试验证。

#### Scenario: 合法姓名组合

- Test/check:
  - [X] pandora_actions/test/admin/personnel/personnel_validation_test.dart
  - [X] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart
  - [X] pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart
- Assertion scope: 现有字段规则、推导生日、无独立生日控件、就近错误与请求抑制断言覆盖该录入场景；实际请求 JSON 不含 birthday 另由 BackendAdminPersonnelRepository 测试验证。

#### Scenario: 非法姓名字符

- Test/check:
  - [X] pandora_actions/test/admin/personnel/personnel_validation_test.dart
  - [X] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart
  - [X] pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart
- Assertion scope: 现有字段规则、推导生日、无独立生日控件、就近错误与请求抑制断言覆盖该录入场景；实际请求 JSON 不含 birthday 另由 BackendAdminPersonnelRepository 测试验证。

#### Scenario: 手机号格式与长度

- Test/check:
  - [X] pandora_actions/test/admin/personnel/personnel_validation_test.dart
  - [X] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart
  - [X] pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart
- Assertion scope: 现有字段规则、推导生日、无独立生日控件、就近错误与请求抑制断言覆盖该录入场景；实际请求 JSON 不含 birthday 另由 BackendAdminPersonnelRepository 测试验证。

#### Scenario: 非空电话拒绝控制字符

- Test/check:
  - [X] pandora_actions/test/admin/personnel/personnel_validation_test.dart
  - [X] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart
  - [X] pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart
- Assertion scope: 现有字段规则、推导生日、无独立生日控件、就近错误与请求抑制断言覆盖该录入场景；实际请求 JSON 不含 birthday 另由 BackendAdminPersonnelRepository 测试验证。

### Requirement: 重置他人密码是独立授权动作

#### Scenario: 独立重置入口

- Test/check:
  - [X] `pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::表单内没有新密码字段`
  - [X] `pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::管理员确认后重置并一次性交付新密码，详情此后不回显`
  - [X] `pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart::编辑表单：预填原值、无密码字段`
- Assertion scope: 新建/编辑表单没有密码字段；重置是独立确认动作，与资料编辑分离。

#### Scenario: 一次性交付

- Test/check:
  - [X] `pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::提交成功后一次性交付初始密码，关闭后不再显示`
  - [X] `pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::管理员确认后重置并一次性交付新密码，详情此后不回显`
  - [X] `pandora_actions/test/admin/personnel/personnel_models_test.dart::一次性凭据的字符串表示不回显密码`
  - [X] `pandora_actions/test/api_admin/personnel/backend_personnel_repository_test.dart::录入提交登录名且只在本结果中交付一次性初始密码`
- Assertion scope: 创建/重置后密码只在当次交付浮层出现，关闭后列表与详情不再显示；凭据 toString 不包含明文；适配器只从响应读取 initialPassword。

#### Scenario: 非管理员不可重置

- Test/check:
  - [X] `pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::非管理员看不到任何写入口，详情只读`
  - [X] `pandora_actions/test/admin/personnel/personnel_detail_controller_test.dart::非管理员既不获得入口也不获得凭据`
  - [X] `pandora_actions/test/admin/personnel/personnel_models_test.dart::部门老总可查看他人但不可写、不可重置`
- Assertion scope: 非管理员没有重置入口；控制器 canResetOthersPassword 为 false、resetPassword 返回 null 且不调用仓库；访问模型不授予重置能力。

### Requirement: 人员管理以列表形式呈现

#### Scenario: 列表形态

- Test/check:
  - [X] `pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::管理员以列表看到人员、职位、电话、MBTI 与在职/已离职`
  - [X] `pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::窄屏使用同字段的卡片列表`
- Assertion scope: 桌面以 PersonnelListView 表格/列表呈现人员、职位、电话、MBTI 与状态；窄屏改用同字段卡片列表。

### Requirement: 人员列表关键词搜索由服务端执行

#### Scenario: 关键词一次请求并由服务端匹配

- Test/check:
  - [X] `pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::搜索与状态筛选作为查询条件交给数据层，可清除`
  - [X] `pandora_actions/test/admin/personnel/personnel_list_controller_test.dart::变更查询条件按新条件重建并保留总数`
  - [X] `pandora_actions/test/api_admin/personnel/backend_personnel_repository_test.dart::关键词只 trim 后一次透传，服务端返回页不再做客户端过滤`
- Assertion scope: 页面把关键词作为查询条件交给数据层；控制器 trim 后按新条件重建并保留服务端总数；适配器只发一次请求并信任服务端返回页，不再做客户端过滤。

#### Scenario: 关键词与状态按 AND 生效

- Test/check:
  - [X] `pandora_actions/test/api_admin/personnel/backend_personnel_repository_test.dart::关键词只 trim 后一次透传，服务端返回页不再做客户端过滤`
  - [X] `pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::搜索与状态筛选作为查询条件交给数据层，可清除`
- Assertion scope: 适配器请求同时携带 keyword 与 status=DISABLED，并从同一响应取条目与 total；页面搜索作为查询条件交给数据层。
- Coverage note: 页面用例只操作关键词，没有同时选择状态；AND 的请求级断言来自适配器用例。

#### Scenario: 空关键词不限制内容

- Test/check:
  - [X] `pandora_actions/test/api_admin/personnel/backend_personnel_repository_test.dart::按在职状态读取分页，并映射用户名/职位/状态`
  - [X] `pandora_actions/test/api_admin/personnel/backend_personnel_repository_test.dart::“全部”只发一次 status=ALL，不分组读取或拼接`
  - [X] `pandora_actions/test/admin/personnel/personnel_models_test.dart::关键字首尾空白不改变指纹`
- Assertion scope: 空关键词不发送 keyword 参数，状态条件照常生效；仅空白的关键词归一化后不施加内容限制。

#### Scenario: 特殊字符按字面提交

- Test/check:
  - [X] `pandora_actions/test/api_admin/personnel/backend_personnel_repository_test.dart::特殊字符关键词只 trim 后按字面提交`
  - [X] `pandora_actions/test/admin/personnel/personnel_models_test.dart::只裁剪首尾空白，特殊字符原样保留`
- Assertion scope: 请求 keyword 为字面 `A%_!`，不转义为通配符/正则；查询指纹也只裁剪首尾空白并保留特殊字符。

#### Scenario: 提示只列真实搜索字段

- Test/check:
  - [X] `pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::搜索与状态筛选作为查询条件交给数据层，可清除`
- Assertion scope: 搜索提示为“姓名、登录名或电话”，不出现“用户编号”或职位。

### Requirement: 人员列表状态筛选使用服务端统一查询

#### Scenario: 全部状态使用单次统一查询

- Test/check:
  - [X] `pandora_actions/test/api_admin/personnel/backend_personnel_repository_test.dart::“全部”只发一次 status=ALL，不分组读取或拼接`
- Assertion scope: 全部状态只发一次请求，status=ALL；条目、total 与 hasMore 均取自同一响应，不分组读取或拼接。

#### Scenario: 状态筛选直接透传

- Test/check:
  - [X] `pandora_actions/test/api_admin/personnel/backend_personnel_repository_test.dart::状态筛选映射为 ALL / ENABLED / DISABLED`
  - [X] `pandora_actions/test/api_admin/personnel/backend_personnel_repository_test.dart::“全部”只发一次 status=ALL，不分组读取或拼接`
- Assertion scope: 三种筛选分别映射为 ALL/ENABLED/DISABLED；total 与末页判据直接采用该次服务端响应。
- Coverage note: 未在页面控件上逐一选择三种状态并断言请求；请求映射由适配器测试覆盖。

### Requirement: 人员详情呈现部门与团队归属

#### Scenario: 展示多部门与多团队归属

- Test/check:
  - [X] `pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::展示多部门与多团队归属，不覆盖多对多关系`
- Assertion scope: 同一人员同时属于研发部/市场部并加入两个团队时，详情逐项显示两条部门归属和两条团队归属，不合并或覆盖。

#### Scenario: 空归属

- Test/check:
  - [X] `pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::空归属显示成功空结果与分配入口，不提供失败重试`
- Assertion scope: 没有部门/团队关系时显示“该人员暂无部门或团队归属。”，不显示失败重试，保留分配入口。

#### Scenario: 归属读取失败

- Test/check:
  - [X] `pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::归属读取失败显示真实失败并可重试恢复`
- Assertion scope: 组织关系读取失败时人员资料仍可查看，归属区显示真实失败与重试；重试后显示真实归属。

### Requirement: 人员归属按授权进入维护入口

#### Scenario: 管理员进入部门维护

- Test/check:
  - [X] `pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::展示真实多部门/团队角色，并可携带用户与节点进入维护`
  - [X] `pandora_actions/test/admin/organization/admin_membership_router_flow_test.dart::人员详情进入组织维护，返回按钮可取回并刷新原人员详情`
- Assertion scope: 管理员点击部门归属时携带 userId 与 departmentId 进入组织页；组织页显示返回入口，返回后重新读取人员详情与归属。

#### Scenario: 团队长进入本人团队

- Test/check:
  - [X] `pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::团队长对本人负责团队显示成员维护入口`
- Assertion scope: 团队长只看到本人负责团队的成员维护入口，不看到部门关系维护入口。

#### Scenario: 无权不提供写动作

- Test/check:
  - [X] `pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::无维护资格时只呈现归属文本，不提供部门或团队写入口`
  - [X] `pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::非管理员看不到任何写入口，详情只读`
- Assertion scope: 无维护资格的查看者仍能看到部门/团队归属文本，但没有部门、团队或分配写入口；非管理员没有编辑/重置/离职入口。

#### Scenario: 部门老总维护本部门普通成员

- Test/check:
  - [X] `pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::部门老总可维护本人负责部门的普通成员`
- Assertion scope: 部门老总查看本人负责部门的普通员工时，部门归属行提供进入成员维护的入口。

#### Scenario: 部门老总维护本部门团队成员

- Test/check:
  - [X] `pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::部门老总可维护本部门团队的普通成员`
- Assertion scope: 部门老总查看本人负责部门团队的普通成员时，同时看到部门成员维护入口和团队维护入口。

#### Scenario: 部门老总不能维护其他部门

- Test/check:
  - [X] `pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::部门老总对其他部门的归属不提供写入口`
- Assertion scope: 部门老总查看其他部门人员时只显示部门/团队归属文本，部门与团队写入口均不出现。

#### Scenario: 人员层级不合法不提供入口

- Test/check:
  - [X] `pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::管理员/创始人目标不提供部门或团队维护入口`
  - [X] `pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::部门老总目标只提供部门入口，不提供团队入口`
- Assertion scope: 目标为管理员/创始人时不提供部门、团队或分配入口；目标为部门老总时只提供部门入口，不提供团队入口。

#### Scenario: 组织归属预选排除不合法人员

- Test/check:
  - [X] `pandora_actions/test/admin/organization/organization_department_membership_controller_test.dart::候选先排除超出组织层级的人员，成员与负责人候选分开`
- Assertion scope: 组织归属候选按目标组织层级排除管理员、创始人、未知职位与不符合团队层级的人员。
- Coverage note: 该断言在组织能力侧覆盖共享候选策略；从人员详情发起的预选路径没有单独的端到端用例。

### Requirement: 新增人员后可继续分配归属

#### Scenario: 创建后继续分配

- Test/check:
  - [X] `pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::创建成功交付密码后可继续进入组织分配`
- Assertion scope: 创建并交付密码后显示继续分配提示，点击后携带新人员 id 进入组织页；人员创建只调用一次。

#### Scenario: 创建后稍后分配

- Test/check:
  - [X] `pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::选择稍后分配不影响人员创建结果`
- Assertion scope: 选择稍后分配后继续分配提示消失，仓储中的人员记录仍存在。
- Coverage note: 未直接断言该人员已出现在当前列表 UI；现有用例只验证记录保留与提示关闭。

#### Scenario: 新建管理员或创始人后继续分配

- Test/check:
  - [X] `pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::管理员创建后不提供继续分配入口`
  - [X] `pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::创始人创建后不提供继续分配入口`
- Assertion scope: 创建管理员或创始人后不显示继续分配入口，不调用组织导航，人员记录仍创建成功。

#### Scenario: 新建部门老总后继续分配

- Test/check:
  - [X] `pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::部门老总创建后只提供部门继续分配`
- Assertion scope: 创建部门老总后只显示“继续分配部门？”提示，不显示团队分配说明，点击携带新人员 id 进入组织页。

### Requirement: 人员页按用户上下文进入并刷新

#### Scenario: 从组织成员进入人员详情

- Test/check:
  - [X] `pandora_actions/test/admin/organization/admin_department_membership_test.dart::成员行打开人员详情，返回后刷新组织数据`
  - [X] `pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::展示真实多部门/团队角色，并可携带用户与节点进入维护`
- Assertion scope: 组织成员行以该用户 id 调用打开人员详情；人员页按 initialUserId 直接打开该用户详情，而不是列表首位。
- Coverage note: 两段分别由组织页和人员页测试覆盖，没有单个从组织成员行直达人员详情的端到端用例。

#### Scenario: 返回刷新

- Test/check:
  - [X] `pandora_actions/test/admin/organization/admin_membership_router_flow_test.dart::人员详情进入组织维护，返回按钮可取回并刷新原人员详情`
  - [X] `pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::展示真实多部门/团队角色，并可携带用户与节点进入维护`
- Assertion scope: 从人员详情进入组织维护后返回，人员详情重新读取；组织归属维护后人员列表也重新读取（listCallCount 增加）。

### Requirement: 人员资料字段校验与错误反馈

#### Scenario: 身份证位数不足

- Test/check:
  - [X] pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart
  - [X] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart
  - [X] pandora_actions/test/admin/personnel/personnel_validation_test.dart
- Assertion scope: 现有字段规则、推导生日、无独立生日控件、就近错误与请求抑制断言覆盖该录入场景；实际请求 JSON 不含 birthday 另由 BackendAdminPersonnelRepository 测试验证。

#### Scenario: 身份证号必填

- Test/check:
  - [X] pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart
  - [X] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart
  - [X] pandora_actions/test/admin/personnel/personnel_validation_test.dart
- Assertion scope: 现有字段规则、推导生日、无独立生日控件、就近错误与请求抑制断言覆盖该录入场景；实际请求 JSON 不含 birthday 另由 BackendAdminPersonnelRepository 测试验证。

#### Scenario: 身份证日期或校验位无效

- Test/check:
  - [X] pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart
  - [X] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart
  - [X] pandora_actions/test/admin/personnel/personnel_validation_test.dart
- Assertion scope: 现有字段规则、推导生日、无独立生日控件、就近错误与请求抑制断言覆盖该录入场景；实际请求 JSON 不含 birthday 另由 BackendAdminPersonnelRepository 测试验证。

#### Scenario: 邮箱缺少域名点号

- Test/check:
  - [X] pandora_actions/test/admin/personnel/personnel_validation_test.dart
  - [X] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart
  - [X] pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart
- Assertion scope: 现有字段规则、推导生日、无独立生日控件、就近错误与请求抑制断言覆盖该录入场景；实际请求 JSON 不含 birthday 另由 BackendAdminPersonnelRepository 测试验证。

#### Scenario: 生日选择未来日期

- Test/check:
  - [X] pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart
  - [X] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart
  - [X] pandora_actions/test/admin/personnel/personnel_validation_test.dart
- Assertion scope: 现有字段规则、推导生日、无独立生日控件、就近错误与请求抑制断言覆盖该录入场景；实际请求 JSON 不含 birthday 另由 BackendAdminPersonnelRepository 测试验证。

#### Scenario: 合法证件号推导生日

- Test/check:
  - [X] pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart
  - [X] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart
  - [X] pandora_actions/test/admin/personnel/personnel_validation_test.dart
- Assertion scope: 现有字段规则、推导生日、无独立生日控件、就近错误与请求抑制断言覆盖该录入场景；实际请求 JSON 不含 birthday 另由 BackendAdminPersonnelRepository 测试验证。

#### Scenario: 字段错误就近显示且保留草稿

- Test/check:
  - [X] pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart
  - [X] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart
  - [X] pandora_actions/test/admin/personnel/personnel_validation_test.dart
- Assertion scope: 现有字段规则、推导生日、无独立生日控件、就近错误与请求抑制断言覆盖该录入场景；实际请求 JSON 不含 birthday 另由 BackendAdminPersonnelRepository 测试验证。

### Requirement: 人员表单登记身份证号邮箱与生日

#### Scenario: 只读推导生日

- Test/check:
  - [X] pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart
  - [X] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart
  - [X] pandora_actions/test/admin/personnel/personnel_validation_test.dart
- Assertion scope: 现有字段规则、推导生日、无独立生日控件、就近错误与请求抑制断言覆盖该录入场景；实际请求 JSON 不含 birthday 另由 BackendAdminPersonnelRepository 测试验证。

#### Scenario: 留空提交

- Test/check:
  - [X] pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart
  - [X] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart
  - [X] pandora_actions/test/admin/personnel/personnel_validation_test.dart
- Assertion scope: 现有字段规则、推导生日、无独立生日控件、就近错误与请求抑制断言覆盖该录入场景；实际请求 JSON 不含 birthday 另由 BackendAdminPersonnelRepository 测试验证。

#### Scenario: 不提交生日

- Test/check:
  - [X] pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart
  - [X] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart
  - [X] pandora_actions/test/admin/personnel/personnel_validation_test.dart
- Assertion scope: 现有字段规则、推导生日、无独立生日控件、就近错误与请求抑制断言覆盖该录入场景；实际请求 JSON 不含 birthday 另由 BackendAdminPersonnelRepository 测试验证。

#### Scenario: 列表不出现身份证号

- Test/check:
  - [X] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart
- Assertion scope: 现有字段规则、推导生日、无独立生日控件、就近错误与请求抑制断言覆盖该录入场景；实际请求 JSON 不含 birthday 另由 BackendAdminPersonnelRepository 测试验证。

### Requirement: 身份字段对非管理员只读

#### Scenario: 非管理员看到只读姓名

- Test/check:
  - [X] `pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::非管理员看不到任何写入口，详情只读`
  - [X] `pandora_actions/test/admin/personnel/personnel_models_test.dart::身份未知按只读处理`
- Assertion scope: 非管理员详情显示姓名与身份证号，但没有身份字段输入框或保存入口；未知身份不授予写权限。

#### Scenario: 管理员可编辑

- Test/check:
  - [X] `pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::管理员变更资料走独立表单，不含密码字段`
- Assertion scope: 管理员修改姓名与身份证号后提交，仓储收到两个新值；表单不含密码字段。
- Coverage note: 使用测试替身仓储。
