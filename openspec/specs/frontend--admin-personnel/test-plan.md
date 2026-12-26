# frontend--admin-personnel Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 人员增删仅限管理员

#### Scenario: 管理员增删人员

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::角色只读与复职提示
  - [ ] pandora_actions/test/admin/personnel/personnel_detail_controller_test.dart::单值归属与负责人槽
- Assertion scope: 前端请求、响应呈现及失败保留：系统执行对应生命周期操作并保留记录，归属、任务与通知按服务端当前事实修正
- Coverage note: 本前端用例仅证明请求/响应和界面行为；真实服务端授权、数据库原子性、密码及任务通知副作用仍须 A/B/C 后端集成验收，保留此外部覆盖缺口，不以注入响应宣称服务器已实现。

#### Scenario: 非管理员增删人员

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::角色只读与复职提示
  - [ ] pandora_actions/test/admin/personnel/personnel_detail_controller_test.dart::单值归属与负责人槽
- Assertion scope: 系统拦截该操作，不提供对应入口

### Requirement: 完整的人员生命周期

#### Scenario: 覆盖完整生命周期

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::角色只读与复职提示
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::复职清池与生命周期
- Assertion scope: 覆盖录入、变更、离职与复职，不只是一个添加按钮

#### Scenario: 离职不删除记录

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::角色只读与复职提示
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::复职清池与生命周期
- Assertion scope: 其记录被标记为 `DISABLED` 并保留，归属字段保留但不再作为有效归属展示

### Requirement: 人员资料可选字段以留空表达清除

#### Scenario: 生日留空保留原生日

- Test/check:
  - [X] pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart
  - [X] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart
  - [X] pandora_actions/test/admin/personnel/personnel_validation_test.dart
- Assertion scope: 姓名只允许汉字与 `·`；拉丁字母、空格、连字符、撇号、数字、emoji 与控制字符按就近错误拒绝且不提交；其余字段规则与请求抑制仍由同一组表单测试覆盖。

#### Scenario: 原生日缺失时留空

- Test/check:
  - [X] pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart
  - [X] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart
  - [X] pandora_actions/test/admin/personnel/personnel_validation_test.dart
- Assertion scope: 姓名只允许汉字与 `·`；拉丁字母、空格、连字符、撇号、数字、emoji 与控制字符按就近错误拒绝且不提交；其余字段规则与请求抑制仍由同一组表单测试覆盖。

#### Scenario: 电话与 MBTI 留空清除

- Test/check:
  - [X] pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart
  - [X] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart
  - [X] pandora_actions/test/admin/personnel/personnel_validation_test.dart
- Assertion scope: 姓名只允许汉字与 `·`；拉丁字母、空格、连字符、撇号、数字、emoji 与控制字符按就近错误拒绝且不提交；其余字段规则与请求抑制仍由同一组表单测试覆盖。

#### Scenario: 生日由身份证推导

- Test/check:
  - [X] pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart
  - [X] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart
  - [X] pandora_actions/test/admin/personnel/personnel_validation_test.dart
- Assertion scope: 姓名只允许汉字与 `·`；拉丁字母、空格、连字符、撇号、数字、emoji 与控制字符按就近错误拒绝且不提交；其余字段规则与请求抑制仍由同一组表单测试覆盖。

#### Scenario: 必填与取值校验保持

- Test/check:
  - [X] pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart
  - [X] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart
  - [X] pandora_actions/test/admin/personnel/personnel_validation_test.dart
- Assertion scope: 姓名只允许汉字与 `·`；拉丁字母、空格、连字符、撇号、数字、emoji 与控制字符按就近错误拒绝且不提交；其余字段规则与请求抑制仍由同一组表单测试覆盖。

### Requirement: 人员资料文本字段按 Unicode 代码点限定边界

#### Scenario: 姓名 64 与 65 代码点

- Test/check:
  - [X] pandora_actions/test/admin/personnel/personnel_validation_test.dart
  - [X] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart
  - [X] pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart
- Assertion scope: 姓名只允许汉字与 `·`；拉丁字母、空格、连字符、撇号、数字、emoji 与控制字符按就近错误拒绝且不提交；其余字段规则与请求抑制仍由同一组表单测试覆盖。

#### Scenario: 姓名 32 与 33 代码点

- Test/check:
  - [X] pandora_actions/test/admin/personnel/personnel_validation_test.dart
  - [X] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart
  - [X] pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart
- Assertion scope: 姓名只允许汉字与 `·`；拉丁字母、空格、连字符、撇号、数字、emoji 与控制字符按就近错误拒绝且不提交；其余字段规则与请求抑制仍由同一组表单测试覆盖。

#### Scenario: 只允许汉字与间隔号

- Test/check:
  - [X] pandora_actions/test/admin/personnel/personnel_validation_test.dart
  - [X] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart
  - [X] pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart
- Assertion scope: 姓名只允许汉字与 `·`；拉丁字母、空格、连字符、撇号、数字、emoji 与控制字符按就近错误拒绝且不提交；其余字段规则与请求抑制仍由同一组表单测试覆盖。

#### Scenario: 拒绝字母、空格与连接符

- Test/check:
  - [X] pandora_actions/test/admin/personnel/personnel_validation_test.dart
  - [X] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart
  - [X] pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart
- Assertion scope: 姓名只允许汉字与 `·`；拉丁字母、空格、连字符、撇号、数字、emoji 与控制字符按就近错误拒绝且不提交；其余字段规则与请求抑制仍由同一组表单测试覆盖。



#### Scenario: 编辑存量姓名时省略 realName

- Test/check:
  - [X] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart
- Assertion scope: 编辑历史姓名不符合新规则的人员且未改写姓名时，`validate()` 通过、不产生姓名错误，提交的 draft.name 为空，更新请求省略 realName。

#### Scenario: 手机号格式与长度

- Test/check:
  - [X] pandora_actions/test/admin/personnel/personnel_validation_test.dart
  - [X] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart
  - [X] pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart
- Assertion scope: 姓名只允许汉字与 `·`；拉丁字母、空格、连字符、撇号、数字、emoji 与控制字符按就近错误拒绝且不提交；其余字段规则与请求抑制仍由同一组表单测试覆盖。

#### Scenario: 非空电话拒绝控制字符

- Test/check:
  - [X] pandora_actions/test/admin/personnel/personnel_validation_test.dart
  - [X] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart
  - [X] pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart
- Assertion scope: 姓名只允许汉字与 `·`；拉丁字母、空格、连字符、撇号、数字、emoji 与控制字符按就近错误拒绝且不提交；其余字段规则与请求抑制仍由同一组表单测试覆盖。

### Requirement: 重置他人密码是独立授权动作

#### Scenario: 独立重置入口

- Test/check:
  - [X] `pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::表单内没有新密码字段`
  - [X] `pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::管理员确认后重置并一次性交付新密码，详情此后不回显`
  - [X] `pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart::编辑表单：预填原值、无密码与独立生日控件`
- Assertion scope: 新建/编辑表单没有密码字段；重置是独立确认动作，与资料编辑分离。

#### Scenario: 一次性交付

- Test/check:
  - [X] `pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::新建人员默认员工与跳转`
  - [X] `pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::管理员确认后重置并一次性交付新密码，详情此后不回显`
  - [X] `pandora_actions/test/admin/personnel/personnel_models_test.dart::一次性凭据的字符串表示不回显密码`
  - [X] `pandora_actions/test/api_admin/personnel/backend_personnel_repository_test.dart::roleReadOnly`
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
  - [X] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::管理员以列表看到人员、职位、电话、MBTI 与在职/已离职
  - [X] pandora_actions/test/admin/personnel/personnel_inline_edit_test.dart::切人前可取消或放弃草稿，右栏原位编辑
- Assertion scope: 管理员进入人员管理时以左表右详情呈现，点击不同员工行替换右栏；MBTI 只在详情出现。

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

### Requirement: 人员归属按授权进入维护入口

#### Scenario: 管理员进入部门维护

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::部门团队维护入口与负责人调任
- Assertion scope: 组织页选中该部门并携带该人员上下文，返回后归属刷新

#### Scenario: 团队长进入本人团队

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::部门团队维护入口与负责人调任
- Assertion scope: 进入该团队成员栈上下文，不能进入部门维护

#### Scenario: 无权不提供写动作

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::部门团队维护入口与负责人调任
- Assertion scope: 只呈现真实归属，不提供部门或团队写入口

#### Scenario: 部门老总维护本部门普通成员

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::部门团队维护入口与负责人调任
- Assertion scope: 可进入该部门成员维护，不因目标是普通成员而额外拒绝

#### Scenario: 部门老总维护本部门团队成员

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::部门团队维护入口与负责人调任
- Assertion scope: 可进入该团队成员维护，不因团队另有负责人而额外拒绝

#### Scenario: 部门老总不能维护其他部门

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::部门团队维护入口与负责人调任
- Assertion scope: 不提供该部门归属写入口

#### Scenario: 人员层级不合法不提供入口

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::部门团队维护入口与负责人调任
- Assertion scope: 不提供对应部门或团队写入口，管理员操作时也不例外；现任部门老总进入团队入口时改为提示合法调任释放部门槽

#### Scenario: 组织归属预选排除不合法人员

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::部门团队维护入口与负责人调任
- Assertion scope: 目标组织层级不合法的人员不进入可选结果，管理员操作时也不例外；合法现任负责人显示释放原槽提示

### Requirement: 新增人员后可继续分配归属

#### Scenario: 创建后继续分配

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::新增人员继续分配上下文
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::新建人员默认员工与跳转
- Assertion scope: 组织页携带新人员标识进入可维护部门，返回后人员列表刷新

#### Scenario: 创建后稍后分配

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::新增人员继续分配上下文
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::新建人员默认员工与跳转
- Assertion scope: 人员创建结果保留，列表可看到该人员，稍后仍可从详情进入合法的归属维护

#### Scenario: 新建管理员或创始人后继续分配

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::新增人员继续分配上下文
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::新建人员默认员工与跳转
- Assertion scope: 不提供创建管理员/创始人的选项；新人员默认员工，顶层角色不可经创建流程产生

#### Scenario: 新建部门老总后继续分配

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::新增人员继续分配上下文
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::新建人员默认员工与跳转
- Assertion scope: 仅提供合法部门/团队目标；部门老总角色须后续经部门负责人任命取得，不在创建时选择

### Requirement: 人员页按用户上下文进入并刷新

#### Scenario: 从组织成员进入人员详情

- Test/check:
  - [X] pandora_actions/test/admin/organization/admin_membership_router_flow_test.dart::从组织成员进入人员页直接选中该成员
  - [X] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::singleAffiliationDetail
- Assertion scope: 组织页携带用户标识进入人员页时直接打开该用户详情，而不是默认选中列表首行。

#### Scenario: 返回刷新

- Test/check:
  - [X] pandora_actions/test/admin/organization/admin_membership_router_flow_test.dart::组织人员上下文双向刷新
  - [X] pandora_actions/test/admin/organization/admin_membership_router_flow_test.dart::非详情入口从组织返回仍刷新当前人员
  - [X] pandora_actions/test/admin/organization/admin_membership_router_flow_test.dart::组织返回后可再次选择同人和不同人：侧栏
  - [X] pandora_actions/test/admin/organization/admin_membership_router_flow_test.dart::组织返回后可再次选择同人和不同人：系统返回
- Assertion scope: 从人员详情进入组织页维护后返回时，左表与右栏重新读取最新事实，保留当前所选员工、筛选与排序；此后仍能点击任意员工切换详情，不存在旧弹窗打开锁。

### Requirement: 人员资料字段校验与错误反馈

#### Scenario: 身份证位数不足

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_validation_test.dart::身份证与字段错误
  - [ ] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::更新本人身份证不冲突
- Assertion scope: 该字段旁呈现位数提示，不发起请求

#### Scenario: 创建或原非空时身份证号不可留空

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_validation_test.dart::身份证与字段错误
  - [ ] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::更新本人身份证不冲突
- Assertion scope: 创建人员或编辑原有非空身份证时留空，在字段旁提示并阻止请求。

#### Scenario: 身份证日期或校验位无效

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_validation_test.dart::身份证与字段错误
  - [ ] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::更新本人身份证不冲突
- Assertion scope: 该字段旁呈现对应错误，不发起请求

#### Scenario: 邮箱缺少域名点号

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_validation_test.dart::身份证与字段错误
  - [ ] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::更新本人身份证不冲突
- Assertion scope: 该字段旁呈现格式提示，不发起请求

#### Scenario: 生日选择未来日期

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_validation_test.dart::身份证与字段错误
  - [ ] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::更新本人身份证不冲突
- Assertion scope: 身份证号字段旁呈现日期无效提示，不发起请求

#### Scenario: 合法证件号推导生日

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_validation_test.dart::身份证与字段错误
  - [ ] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::更新本人身份证不冲突
- Assertion scope: 表单实时显示该证件号的出生日期，且没有可编辑的日期控件

#### Scenario: 字段错误就近显示且保留草稿

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_validation_test.dart::身份证与字段错误
  - [ ] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::更新本人身份证不冲突
- Assertion scope: 前端请求、响应呈现及失败保留：对应输入项旁显示服务端文案，其余已填内容保留；创建冲突按在岗/离职给出不同下一步
- Coverage note: 本前端用例仅证明请求/响应和界面行为；真实服务端授权、数据库原子性、密码及任务通知副作用仍须 A/B/C 后端集成验收，保留此外部覆盖缺口，不以注入响应宣称服务器已实现。

#### Scenario: 更新本人原身份证号不冲突

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_validation_test.dart::身份证与字段错误
  - [ ] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::更新本人身份证不冲突
- Assertion scope: 表单不显示重复提示、不发起冲突跳转，允许保存其它字段；查重排除当前人员

#### Scenario: 空身份证账号仅改普通资料

- Test/check:
  - [X] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::原身份证为空的管理员仅改邮箱/电话/MBTI 成功且草稿保留空证件
  - [X] pandora_actions/test/api_admin/personnel/backend_personnel_repository_test.dart::编辑空身份证账号保持原值，显式填重复仍由后端返回 409
- Assertion scope: 原空身份证账号可更新其他资料，生成接口的 idCard 为 null 并保持原值。

#### Scenario: 原身份证号不可清空

- Test/check:
  - [X] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::原有身份证号不可清空；空证件主动填非法同样本地拦截
- Assertion scope: 原非空证件清空和主动填写非法证件均在本地拦截，不调用更新接口。

#### Scenario: 空身份证账号主动填入重复号码

- Test/check:
  - [X] pandora_actions/test/api_admin/personnel/backend_personnel_repository_test.dart::编辑空身份证账号保持原值，显式填重复仍由后端返回 409
- Assertion scope: 主动填写合法号码时原样提交，服务端重复号码409被映射为保存失败。

### Requirement: 人员表单登记身份证号邮箱与生日

#### Scenario: 只读推导生日

- Test/check:
  - [X] pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart::合法身份证号实时推导生日，编辑表单没有独立日期控件
  - [X] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::留空电话/MBTI 清除，生日以身份证推导展示且不单独提交
  - [X] pandora_actions/test/api_admin/personnel/backend_personnel_repository_test.dart::roleReadOnly
- Assertion scope: 管理员新建或编辑人员并填写合法身份证号时，表单显示推导生日，提交 payload 不包含 `birthday`，且没有独立日期控件。

#### Scenario: 留空提交

- Test/check:
  - [X] pandora_actions/test/api_admin/personnel/backend_personnel_repository_test.dart::新建时邮箱留空并省略生日、角色和归属
- Assertion scope: 邮箱留空、身份证号合法并提交时请求成功，邮箱为空，请求不包含 `birthday` 或角色/归属，也没有可独立留空或清除的生日输入项。

#### Scenario: 不提交生日

- Test/check:
  - [X] pandora_actions/test/api_admin/personnel/backend_personnel_repository_test.dart::affiliationReadOnlyAndOrgCommandEntry
  - [X] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::留空电话/MBTI 清除，生日以身份证推导展示且不单独提交
- Assertion scope: 管理员保存人员资料时请求不携带 `birthday`，旧后端生日字段即使存在也不作为写入或展示依据。

#### Scenario: 列表不出现身份证号

- Test/check:
  - [X] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::管理员以列表看到人员、职位、电话、MBTI 与在职/已离职
- Assertion scope: 列表行只有登录名、姓名、职位、电话与状态；MBTI 只在详情出现，不含身份证号；职位只读。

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

### Requirement: 复职入口与重复身份证提示

#### Scenario: 离职人员复职

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::角色只读与复职提示
- Assertion scope: 前端请求、响应呈现及失败保留：用户恢复在职、归属清空、角色为员工，列表与详情刷新；密码不重置，旧任务负责人不恢复
- Coverage note: 本前端用例仅证明请求/响应和界面行为；真实服务端授权、数据库原子性、密码及任务通知副作用仍须 A/B/C 后端集成验收，保留此外部覆盖缺口，不以注入响应宣称服务器已实现。

#### Scenario: 新增命中在岗身份证

- Test/check:
  - [X] pandora_actions/test/api_admin/personnel/backend_personnel_repository_test.dart::重复身份证仅信任明确标识及详情精确核对
  - [X] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::角色只读与复职提示 在岗重复不提供复职且顶层独立只读
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserControllerTest.java::duplicateIdentityReturnsOriginalUserIdWithoutCreatingAccount
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::角色只读与复职提示
- Assertion scope: 表单提示“已有此人（仍然在岗）”，不创建重复人员，不跳转复职

#### Scenario: 新增命中离职身份证

- Test/check:
  - [X] pandora_actions/test/api_admin/personnel/backend_personnel_repository_test.dart::真实身份证冲突合同接通表单复职且只恢复原账户
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserControllerTest.java::duplicateIdentityReturnsOriginalUserIdWithoutCreatingAccount
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::角色只读与复职提示
- Assertion scope: 表单提示“请为其办理复职（已离职）”，提供复职确认入口，不创建重复人员

### Requirement: 人员页归属只读且写入只走组织命令

#### Scenario: 人员表单无归属写字段

- Test/check:
  - [ ] pandora_actions/test/api_admin/personnel/backend_personnel_repository_test.dart::affiliationReadOnlyAndOrgCommandEntry
  - [ ] pandora_actions/test/organization_contract_test.dart::personnelProfileRejectsAffiliationFields
- Assertion scope: 部门/团队只读展示或仅提供组织页入口，不出现直接归属输入，提交载荷不含归属字段
- Coverage note: 映射确认与执行结果分离，未核对完整 Assertion scope 的行仍保留 [ ]。服务端拒绝、数据库原子性与角色派生使用注入响应/快照，真实 A/B/C 集成验收另行完成。

#### Scenario: 旧归属载荷被拒

- Test/check:
  - [ ] pandora_actions/test/api_admin/personnel/backend_personnel_repository_test.dart::affiliationReadOnlyAndOrgCommandEntry
  - [ ] pandora_actions/test/organization_contract_test.dart::personnelProfileRejectsAffiliationFields
- Assertion scope: 前端请求、响应呈现及失败保留：服务端返回 400 `VALIDATION_FAILED`，页面显示字段错误并保留草稿，不重试旧接口
- Coverage note: 映射确认与执行结果分离，未核对完整 Assertion scope 的行仍保留 [ ]。服务端拒绝、数据库原子性与角色派生使用注入响应/快照，真实 A/B/C 集成验收另行完成。 本前端用例仅证明请求/响应和界面行为；真实服务端授权、数据库原子性、密码及任务通知副作用仍须 A/B/C 后端集成验收，保留此外部覆盖缺口，不以注入响应宣称服务器已实现。

#### Scenario: 复职后回组织页分配

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::复职清池与生命周期
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::空归属显示成功空结果与分配入口，不提供失败重试
- Assertion scope: 人员页显示归属为空，提供进入组织页的路径；不自动恢复旧部门/团队或旧负责人槽
- Coverage note: 映射确认与执行结果分离，未核对完整 Assertion scope 的行仍保留 [ ]。服务端拒绝、数据库原子性与角色派生使用注入响应/快照，真实 A/B/C 集成验收另行完成。

### Requirement: 人员详情呈现单值部门与团队

#### Scenario: 展示单值部门与团队

- Test/check:
  - [ ] pandora_actions/test/api_admin/personnel/backend_personnel_repository_test.dart::singleAffiliationDetail
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::singleAffiliationDetail
- Assertion scope: 详情分别显示当前部门、当前团队与负责人槽，不展示多值数组、旧关系行或把负责人槽当成员归属
- Coverage note: 映射确认与执行结果分离，未核对完整 Assertion scope 的行仍保留 [ ]。服务端拒绝、数据库原子性与角色派生使用注入响应/快照，真实 A/B/C 集成验收另行完成。

#### Scenario: 空归属

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::空归属显示成功空结果与分配入口，不提供失败重试
- Assertion scope: 显示暂无归属，不提供失败重试
- Coverage note: 映射确认与执行结果分离，未核对完整 Assertion scope 的行仍保留 [ ]。服务端拒绝、数据库原子性与角色派生使用注入响应/快照，真实 A/B/C 集成验收另行完成。

#### Scenario: 归属读取失败

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::归属读取失败显示真实失败并可重试恢复
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::归属刷新失败不显示旧归属
  - [ ] pandora_actions/test/organization_contract_test.dart::noLegacyAffiliationRepositoryCalls
- Assertion scope: 人员资料仍可查看，归属区域显示真实失败并可重试，不回退旧关系接口或缓存
- Coverage note: `归属刷新失败不显示旧归属` 是显式刷新用例，断言失败清除旧归属、恢复后可重新读取；其余用例覆盖初次失败/重试及源代码无旧调用。 映射确认与执行结果分离，未核对完整 Assertion scope 的行仍保留 [ ]。服务端拒绝、数据库原子性与角色派生使用注入响应/快照，真实 A/B/C 集成验收另行完成。

### Requirement: 人员页角色只读且无变更控件

#### Scenario: 管理员看到只读角色

- Test/check:
  - [ ] pandora_actions/test/api_admin/personnel/backend_personnel_repository_test.dart::roleReadOnly
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::roleReadOnlyNoControl
- Assertion scope: 角色为只读文本，提供“前往组织页任命”的说明性入口，不提供角色下拉、权限组编辑或直接归属输入
- Coverage note: 映射确认与执行结果分离，未核对完整 Assertion scope 的行仍保留 [ ]。服务端拒绝、数据库原子性与角色派生使用注入响应/快照，真实 A/B/C 集成验收另行完成。

#### Scenario: 非管理员不提供职位变更

- Test/check:
  - [ ] pandora_actions/test/api_admin/personnel/backend_personnel_repository_test.dart::roleReadOnly
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::roleReadOnlyNoControl
- Assertion scope: 角色字段只读，无角色、职位、权限组或负责人槽编辑入口
- Coverage note: 映射确认与执行结果分离，未核对完整 Assertion scope 的行仍保留 [ ]。服务端拒绝、数据库原子性与角色派生使用注入响应/快照，真实 A/B/C 集成验收另行完成。

#### Scenario: 不新增解释性文案

- Test/check:
  - [ ] pandora_actions/test/api_admin/personnel/backend_personnel_repository_test.dart::roleReadOnly
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::roleReadOnlyNoControl
- Assertion scope: 保留既有字段标签与只读语义，只提示角色由组织任命决定，不堆叠权限规则说明
- Coverage note: 映射确认与执行结果分离，未核对完整 Assertion scope 的行仍保留 [ ]。服务端拒绝、数据库原子性与角色派生使用注入响应/快照，真实 A/B/C 集成验收另行完成。

### Requirement: 表头排序与多列筛选共同作用

#### Scenario: 多个筛选驻留

- Test/check:
  - [X] pandora_actions/test/admin/personnel/personnel_table_query_test.dart::多列筛选组合保留，超限输入不请求
- Assertion scope: 同时选择员工、在职、姓名包含顾，再切电话排序时三项过滤继续共同生效；表头保留激活标识和已选值，total 与结果一致。

#### Scenario: 筛选空结果失败和字面字符

- Test/check:
  - [X] pandora_actions/test/admin/personnel/personnel_table_query_test.dart::字面筛选空结果与失败分开，重试保留条件
  - [X] pandora_actions/test/api_admin/personnel/backend_personnel_repository_test.dart::特殊字符关键词只 trim 后按字面提交
- Assertion scope: 搜索或列筛选含百分号、下划线时按字面匹配；成功空结果与读取失败分开，失败可重试且条件保留，不以当前页冒充完整结果。

#### Scenario: 每列排序循环和组合过滤

- Test/check:
  - [X] pandora_actions/test/admin/personnel/personnel_table_query_test.dart::五列表头排序三态切换，其他条件驻留并回到首批
  - [X] pandora_actions/test/admin/personnel/personnel_table_query_test.dart::多列筛选组合保留，超限输入不请求
  - [X] pandora_actions/test/api_admin/personnel/backend_personnel_repository_test.dart::每个排序列和方向都准确传给服务端
- Assertion scope: 五列均有筛选及小三角，按 ASC→DESC→默认三态切换；请求准确对应各列参数，同列多选 OR、跨列及搜索 AND，切排序保留所有筛选，条件变化回第一页且 total 与服务端集合一致。

### Requirement: 上方动作与原字段编辑

#### Scenario: 资料原位切换与取消

- Test/check:
  - [X] pandora_actions/test/admin/personnel/personnel_inline_edit_test.dart::切人前可取消或放弃草稿，右栏原位编辑
  - [X] pandora_actions/test/admin/personnel/personnel_inline_edit_test.dart::原位保存提交资料并保留详情
  - [X] pandora_actions/test/api_admin/personnel/backend_personnel_repository_test.dart::affiliationReadOnlyAndOrgCommandEntry
- Assertion scope: 点击资料编辑、填写后取消再编辑保存时，仅合法可写字段在原位置变化；取消恢复服务器事实，保存仍不提交生日、角色、部门、团队或密码。

#### Scenario: 输入边界不请求且动作靠上

- Test/check:
  - [X] pandora_actions/test/admin/personnel/personnel_inline_edit_test.dart::原位编辑非法输入显示字段错误且不发送更新
  - [X] pandora_actions/test/admin/personnel/personnel_inline_edit_test.dart::切人前可取消或放弃草稿，右栏原位编辑
  - [X] pandora_actions/test/admin/personnel/personnel_inline_edit_test.dart::合同扩展入口仅在注入实现并获权限时出现，返回保留当前人员
- Assertion scope: 姓名 33 码点、非法手机号或 129 码点邮箱保存时就近提示并阻止请求；资料编辑、管理合同插槽、密码和人事动作位于右栏上方。

### Requirement: 详情选择与跳转生命周期分离

#### Scenario: 三种返回后继续选人

- Test/check:
  - [X] pandora_actions/test/admin/organization/admin_membership_router_flow_test.dart::组织人员上下文双向刷新
  - [X] pandora_actions/test/admin/organization/admin_membership_router_flow_test.dart::组织返回后可再次选择同人和不同人：侧栏
  - [X] pandora_actions/test/admin/organization/admin_membership_router_flow_test.dart::组织返回后可再次选择同人和不同人：系统返回
  - [X] pandora_actions/test/admin/organization/personnel_browser_history_test.py::native_history_returns
- Assertion scope: 从员工详情进入组织页后分别用返回按钮、侧栏或浏览器返回，再点原员工和另一员工均显示相应右栏；不遗留浮层、防重标记或旧响应。
- Coverage note: 原生浏览器脚本构建测试入口，注入合成仓储但使用 production bindings/GoRouter，以浏览器后退、前进及真实界面事件验证刷新、查询驻留与切人；该入口不被生产引用。

#### Scenario: 窄视口键盘与凭据保持

- Test/check:
  - [X] pandora_actions/test/admin/personnel/personnel_inline_edit_test.dart::键盘 Enter 与空格选择人员行
  - [X] pandora_actions/test/admin/personnel/personnel_inline_edit_test.dart::窄窗两倍字级可到达右栏并一次性交付密码
  - [X] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::管理员以列表看到人员、职位、电话、MBTI 与在职/已离职
- Assertion scope: 窄窗、两倍字级下可用键盘选行并到达两栏内容及上方动作；一次性凭据流程仍独立，列表不泄露身份证或密码。

### Requirement: 表顶常驻行与轻搜索布局

#### Scenario: 常驻同行和旧区块清退

- Test/check:
  - [X] pandora_actions/test/admin/personnel/personnel_inline_edit_test.dart::根人员在 1200.0 宽两倍字级下同一行
  - [X] pandora_actions/test/admin/personnel/personnel_inline_edit_test.dart::根人员在 960.0 宽两倍字级下同一行
  - [X] pandora_actions/test/admin/personnel/personnel_inline_edit_test.dart::根人员在 800.0 宽两倍字级下同一行
- Assertion scope: 1200、960、800 宽及两倍字级下根人员同一行且溢出可横滚；轻搜索/加号同行，无旧筛选区、MBTI 列或查看按钮。

#### Scenario: 查询输入上限不请求

- Test/check:
  - [X] pandora_actions/test/admin/personnel/personnel_inline_edit_test.dart::搜索超限时显示错误并保持已生效查询
  - [X] pandora_actions/test/admin/personnel/personnel_table_query_test.dart::多列筛选组合保留，超限输入不请求
- Assertion scope: 搜索 129、姓名 33、登录名 65、电话 33 码点时就近提示上限，查询 API 调用次数不增加，已生效其它列过滤不清除。

### Requirement: 人员面板留白与动作间距

#### Scenario: 根人员与双栏内容对齐

- Test/check:
  - [X] pandora_actions/test/admin/personnel/admin_personnel_responsive_test.dart::800×600、2 倍字号：搜索与筛选重排，不横向溢出
  - [X] pandora_actions/test/admin/personnel/personnel_inline_edit_test.dart::切人前可取消或放弃草稿，右栏原位编辑
- Assertion scope: 既有窄屏、放大字号和原位编辑交互回归覆盖可达性；不以这些断言宣称像素留白和色值已经用户认可。
- Coverage note: 人员白色标签、卡内边距及按钮间距等待用户查看本机页面确认。

### Requirement: 人员条目横向分隔

#### Scenario: 相邻人员条目分隔

- Test/check:
  - [X] pandora_actions/test/admin/personnel/personnel_inline_edit_test.dart::键盘 Enter 与空格选择人员行
- Assertion scope: 人员条目补分隔线后原键盘选择仍可用。
- Coverage note: 细横线的视觉效果由本机人员页截图及用户审核确认。


### Requirement: 劳动合同在员工右栏原位管理

#### Scenario: 合同与资料原位切换
- Test/check:
  - [X] pandora_actions/test/admin/personnel/employee_contract_pane_test.dart::详情视图展示选中合同与历史表，可切回资料
  - [X] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::命中提醒的员工行显示到期 chip；详情提供合同入口
  - [X] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::返回资料保存并离开：创建成功后重查该员工提醒
- Assertion scope: 输入：从选中员工资料进入管理合同，选择历史后返回资料。断言：左栏搜索排序筛选及所选员工不变；历史事实附件对应所选行，不产生写请求。
- Coverage note: 现有用例覆盖页面进入合同窗格、窗格展示/返回回调、历史选择及返回后排序入口仍在；左栏筛选值和所选员工的完整状态未单独断言。

#### Scenario: 权限与空失败分开
- Test/check:
  - [X] pandora_actions/test/admin/personnel/employee_contract_pane_test.dart::空历史显示暂无合同，提供新建入口
  - [X] pandora_actions/test/admin/personnel/employee_contract_pane_test.dart::列表失败显示错误与重试，不把失败当空表
  - [X] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::非管理员看不到任何写入口与合同入口，详情只读
  - [X] pandora_actions/test/admin/personnel/employee_contract_reminder_test.dart::非管理员零请求
- Assertion scope: 输入：非管理员看同页，或管理员员工无合同、读取失败。断言：非管理员无合同入口/请求；成功无记录显示空状态，失败有可重试提示且不伪装无合同。
- Coverage note: 窗格用例验证空态与失败态分开；页面非管理员用例验证人员写入口与“管理合同”入口均不可见，并断言合同列表与提醒 repository 零请求。

### Requirement: 完整表单与附件成功后提交

#### Scenario: 静态校验和上传门槛
- Test/check:
  - [X] pandora_actions/test/admin/personnel/employee_contract_pane_test.dart::新建表单：静态校验未过时提交不发请求，附件门槛独立
  - [X] pandora_actions/test/admin/personnel/employee_contract_controller_test.dart::非 PDF、空文件、超 20MiB、坏文件头都被前置拒绝
  - [X] pandora_actions/test/admin/personnel/employee_contract_controller_test.dart::静态校验覆盖 64 码点与 FIXED 结束日期
- Assertion scope: 输入：输入超限编号、缺必填、反向日期、无固定期限结束值或文件尚未上传成功。断言：字段旁就近提示且不调用创建；合法日期和成功凭据齐全后才可提交。

#### Scenario: 上传失败替换与迟到
- Test/check:
  - [X] pandora_actions/test/admin/personnel/employee_contract_controller_test.dart::上传失败后凭据不落地，提交保持关闭
  - [X] pandora_actions/test/admin/personnel/employee_contract_controller_test.dart::重新选择文件使旧上传响应失效
  - [X] pandora_actions/test/admin/personnel/employee_contract_controller_test.dart::切员工保留各自草稿，列表重新加载
  - [X] pandora_actions/test/admin/personnel/employee_contract_controller_test.dart::切员工后旧上传成功不得写入新员工
  - [X] pandora_actions/test/admin/personnel/employee_contract_controller_test.dart::选择合法文件即自动上传，成功后 canSubmit 才打开
- Assertion scope: 输入：上传失败后重试，期间换文件或切员工，再收到旧上传成功。断言：草稿可恢复，旧响应被丢弃，不提交错误员工/文件；有效成功才解锁提交。
- Coverage note: 换文件迟到由“重新选择文件”用例按文件代数覆盖；切员工后的旧上传成功由“切员工后旧上传成功不得写入新员工”用例覆盖，切员工草稿保留由“切员工保留各自草稿”用例覆盖。

#### Scenario: 并发冲突和凭据过期
- Test/check:
  - [X] pandora_actions/test/admin/personnel/employee_contract_controller_test.dart::服务器字段错误映射到对应输入
  - [X] pandora_actions/test/admin/personnel/employee_contract_controller_test.dart::凭据过期时提交被拦截并要求重传，其它输入保留
  - [X] pandora_actions/test/admin/personnel/employee_contract_controller_test.dart::服务端判定凭据过期时提交进入重传流程，不续用旧凭据
  - [X] pandora_actions/test/api_admin/personnel/backend_employee_contract_repository_test.dart::端到端：选人→上传→冲突重试→创建→下载→停用→提醒→切人草稿
- Assertion scope: 输入：后端因合同重叠、过期凭据或网络结果不明拒绝创建。断言：显示实际原因，保留输入；重叠刷新历史，过期引导重传；未知结果先核对同一附件提交结果，不盲目重复创建。
- Coverage note: 端到端适配器用例覆盖 409 后保留同 receipt 重试并成功；服务器字段错误映射覆盖字段错误落到对应输入；本地/服务端过期分别覆盖清旧凭据并保留其它输入。

### Requirement: 停用下载和列表到期提示

#### Scenario: 到期边界与停用刷新
- Test/check:
  - [X] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::返回资料保存并离开：创建成功后重查该员工提醒
  - [X] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::切员工保存并离开：创建成功后共用写后提醒刷新
  - [X] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::路由离开保存并离开：创建成功后共用写后提醒刷新
  - [X] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::页面刷新自动核对服务端业务日并更新行提醒
  - [X] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::服务端返回 0 天时人员行显示合同 0 天后到期
  - [X] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::实际人员页停用先显示不可恢复确认，成功后行提醒消失
  - [X] pandora_actions/test/admin/personnel/employee_contract_reminder_test.dart::写成功 refreshUser 作废在途响应并单查该员工
  - [X] pandora_actions/test/admin/personnel/employee_contract_reminder_test.dart::refreshUser 补齐仍可见的在途员工，旧批晚返回不覆盖且不重查缓存
- Assertion scope: 输入：本页员工返回 30、1、0 或无提醒，停用该合同后刷新。断言：按返回显示准确文案，无提醒不占空提示位；停用后提示消失且历史可查，无恢复动作。
- Coverage note: 页面用例按服务端天数显示 30/5/3/1/29 与 0 天，并覆盖停用成功后的行提醒消失；31/负值的服务端排除由 A `reminderWindow`/`reminders` 覆盖。页面测试覆盖停用确认与调用，窗格测试覆盖历史选择与下载，不可恢复仅由确认文案断言。

#### Scenario: 下载按所选历史合同
- Test/check:
  - [X] pandora_actions/test/admin/personnel/employee_contract_pane_test.dart::选择历史合同改变上方展示；下载按所选执行
  - [X] pandora_actions/test/admin/personnel/employee_contract_controller_test.dart::下载按所选合同执行，返回受控附件
  - [X] pandora_actions/test/admin/personnel/employee_contract_controller_test.dart::下载结果与所选合同不一致时报失败而非成功
- Assertion scope: 输入：先选历史行再点击下载，或下载时资格已变化。断言：下载请求绑定所选合同，失败不导向公开 OSS；失权收束，不泄露附件地址。

#### Scenario: 批量提醒失败与分页更新
- Test/check:
  - [X] pandora_actions/test/admin/personnel/employee_contract_reminder_test.dart::去重、按上限截断并只查一次
  - [X] pandora_actions/test/admin/personnel/employee_contract_reminder_test.dart::批次未变化时不重复请求
  - [X] pandora_actions/test/admin/personnel/employee_contract_reminder_test.dart::超过 batchSize 时分批请求，每批不超过上限
  - [X] pandora_actions/test/admin/personnel/employee_contract_reminder_test.dart::失败独立可重试
  - [X] pandora_actions/test/admin/personnel/employee_contract_reminder_test.dart::分页增长只请求新增去重 id，结果按人员 id 保留
  - [X] pandora_actions/test/admin/personnel/employee_contract_reminder_test.dart::重复同步同一批在途请求只发一次
  - [X] pandora_actions/test/admin/personnel/employee_contract_reminder_test.dart::旧批迟到失败不覆盖新批成功状态
  - [X] pandora_actions/test/admin/personnel/employee_contract_reminder_test.dart::两个业务日响应倒序到达不回退日期与旧数据
  - [X] pandora_actions/test/admin/personnel/employee_contract_reminder_test.dart::翻页发现业务日变化后自动为仍显示员工补齐本日结果
  - [X] pandora_actions/test/admin/personnel/employee_contract_reminder_test.dart::被新批取代的旧批释放旧 id，后续同步可补查仍显示员工
  - [X] pandora_actions/test/admin/personnel/employee_contract_reminder_test.dart::释放旧批不能误删新批持有的同 id
  - [X] pandora_actions/test/admin/personnel/employee_contract_reminder_test.dart::多 chunk 首批失败释放后续 id，重试补齐所有员工
  - [X] pandora_actions/test/admin/personnel/employee_contract_reminder_test.dart::refreshUser 补齐仍可见的在途员工，旧批晚返回不覆盖且不重查缓存
  - [X] pandora_actions/test/admin/personnel/employee_contract_reminder_test.dart::refreshUser 新批失败后 retry 仍补齐原可见员工
  - [X] pandora_actions/test/admin/personnel/employee_contract_reminder_test.dart::非管理员零请求
  - [X] pandora_actions/test/admin/personnel/employee_contract_reminder_test.dart::提醒查询失权回调通知宿主清合同，幂等不循环
- Assertion scope: 输入：管理员翻页或改筛选后本批最多100名员工需要提醒，提醒请求失败再重试且旧页迟到；另以非管理员打开人员表。断言：每批只请求一次且仅携带本批去重id，失败独立显示可重试状态且不阻塞人员表；旧批响应不覆盖新批，非管理员提醒零请求；31天、负天数和无结果不提示，0、1、30使用服务端天数，停用或新增后失效对应提醒。
- Coverage note: 本组用例覆盖批量去重/上限、失败重试、多 chunk 释放、旧批迟到成功或失败不覆盖、业务日倒序、翻页补齐、旧批所有权释放、`refreshUser` 补齐仍可见员工且缓存去重、失权回调与零请求；31/负值的服务端排除由 A `reminderWindow`/`reminders` 覆盖，B 对服务端返回天数原样渲染，0 天由页面 0 天用例显式显示。停用后的提醒失效由实际人员页停用成功用例覆盖。

#### Scenario: 无合同与已到期行末状态

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::无合同与已到期行末显示明确文字
- Assertion scope: 拟建断言 NO_CONTRACT 行末显示“无合同”，EXPIRED 行末显示“合同已到期”；两者都不显示“X天后到期”、剩余天数或虚构入口。

#### Scenario: 未生效、仅停用历史、无固定期限和已离职

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::未生效仅停用无固定期限与已离职行末
- Assertion scope: 拟建断言仅有停用历史显示“无有效合同”，未来未生效、无固定期限、生效中但不在 0–30 天窗口和已离职不占位；0、1、30 天的生效中仍显示到期，不被“生效中不占位”覆盖；已离职或未知人员不显示“无合同”，页面不按客户端日期推断或伪造分类。

#### Scenario: 加载与失败不伪称无合同

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/employee_contract_reminder_test.dart::行末读取中与失败状态
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::加载和失败时行末不显示无合同
- Assertion scope: 拟建断言在途未查员工行末显示“合同信息读取中”，失败未查员工显示“合同信息读取失败”并可重试；两种状态都不出现“无合同”“无有效合同”“合同已到期”，人员表仍可用。
### Requirement: 管理员与创始人目标不展示合同状态与合同入口

#### Scenario: 顶层管理员与创始人无合同信息

- Test/check:
  - [X] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::管理员与创始人目标不显示合同状态与合同入口，资料编辑仍可用
- Assertion scope: 根人员不显示合同状态，提醒请求排除其人员ID。

#### Scenario: 管理员与创始人详情无合同入口

- Test/check:
  - [X] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::管理员与创始人目标不显示合同状态与合同入口，资料编辑仍可用
- Assertion scope: 根人员详情无合同入口，资料编辑和保存仍有效。

#### Scenario: 普通员工合同能力保持不变

- Test/check:
  - [X] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::命中提醒的员工行显示到期 chip；详情提供合同入口
- Assertion scope: 普通员工仍显示适用的合同提醒和管理合同入口。

### Requirement: 默认合同跨页及规范文件名

#### Scenario: 跨页默认与历史下载名
- Test/check:
  - [X] pandora_actions/test/admin/personnel/employee_contract_controller_test.dart::默认合同跨页时按 id 读取详情
  - [X] pandora_actions/test/admin/personnel/employee_contract_pane_test.dart::选择历史合同改变上方展示；下载按所选执行
  - [X] pandora_actions/test/api_admin/personnel/backend_employee_contract_repository_test.dart::列表请求携带员工 id 与分页参数，并映射领域模型与全局默认合同
  - [X] pandora_actions/test/api_admin/personnel/backend_employee_contract_repository_test.dart::下载读取服务端 downloadPath 的原始 PDF 字节；空内容报失败
  - [X] pandora_actions/test/api_admin/personnel/backend_employee_contract_repository_test.dart::端到端：选人→上传→冲突重试→创建→下载→停用→提醒→切人草稿
- Assertion scope: 输入：默认生效中合同在第二页以后，首次进入并再选另一历史合同下载。断言：先按defaultContractId读取正确详情；切历史后显示/下载绑定该id及其attachmentName，左表状态不变。适配器断言page/size及员工/合同id准确传给生成客户端，defaultContractId和attachmentName原样映射，下载失败保留错误且不拼公开地址。
- Coverage note: 控制器用例验证默认合同不在当前页时按 id 读取详情；窗格用例验证选择历史后的上方展示与下载绑定；适配器用例验证 page/size、defaultContractId/attachmentName 映射、原始 PDF 字节及空内容失败；端到端用例串联选人→上传→409 同 receipt 重试→创建→历史下载→停用→提醒→切人草稿。


### Requirement: 人员右栏字段与合同新建保持稳定网格

#### Scenario: 资料读态与编辑态同网格

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_inline_edit_test.dart::资料读态切编辑标签值同网格
- Assertion scope: 拟建断言点击“编辑资料”前后，姓名/身份证号/邮箱/电话标签的 x/y 或宽度不跳变，值列起点一致；输入态仍使用共享字段，保存/取消在上方；取消恢复服务器事实。

#### Scenario: 紧凑控件不压缩内容表

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_inline_edit_test.dart::右栏控件高度28且历史表不压缩
  - [ ] pandora_actions/test/admin/personnel/employee_contract_pane_test.dart::合同表单控件高度28且历史表不压缩
- Assertion scope: 拟建断言右栏按钮/输入/选择视觉高度不超过 28，标签值仍对齐；人员表/合同历史表行高、列宽、分页和长文本阅读保持原行为，不因控件上限压扁或裁切。

#### Scenario: 800宽与两倍字级业务输入

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_inline_edit_test.dart::800宽两倍字级资料输入错误只扩展当前行
- Assertion scope: 拟建断言 800 宽、2x 字级下编辑姓名、非法电话和超长邮箱，错误出现在对应值列下方；标签/值仍对齐，右栏可滚动到动作和错误，不出现整页重排、横向溢出或字段丢失；控件允许自然增高。

#### Scenario: 合同新建复用同一网格

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/employee_contract_pane_test.dart::合同新建标签值同网格且错误只扩展当前行
- Assertion scope: 拟建断言合同新建的编号、期限类型、日期标签和值使用与资料相同的标签列/值列；空编号、反向日期或无期限结束值的错误只扩展当前行，历史表仍可见，800 宽/2x 可滚动。

#### Scenario: 已提交合同只读且无编辑入口

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/employee_contract_pane_test.dart::已提交合同没有编辑入口与可写字段
- Assertion scope: 拟建断言 ready 合同详情无编辑按钮、无 `PaperTextField`/可写日期字段、无保存动作；只有新建草稿显示输入；下载/停用仍按原条件出现。

#### Scenario: 只读合同不产生写入请求

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/employee_contract_pane_test.dart::只读合同切换与窗口变化零写入
  - [ ] pandora_actions/test/api_admin/personnel/backend_employee_contract_repository_test.dart::端到端：读取、下载、停用与提醒不产生编辑请求
- Assertion scope: 拟建断言打开/切换已提交合同、调整宽度或字级不调用 create/update/客户绑定；只有明确停用或新建动作产生对应写入。

### Requirement: 合同附件同页弹窗预览

#### Scenario: 已保存合同附件同页预览

- Test/check:
  - [x] pandora_actions/test/admin/personnel/employee_contract_pane_test.dart::保存合同附件名称打开同页预览，不跳转或下载
  - [x] pandora_actions/test/admin/personnel/employee_contract_attachment_preview_test.dart::本地字节与延迟加载共用同一预览入口
  - [x] pandora_actions/test/admin/personnel/employee_contract_attachment_preview_test.dart::字节实际传入PDF显示组件
  - [X] pandora_actions/test/api_admin/personnel/backend_employee_contract_repository_test.dart::预览沿用受控附件路径与认证
  - [X] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::非管理员看不到任何写入口与合同入口，详情只读
  - [x] pandora_actions/test/chrome_ui_acceptance.dart::Browser: 合同附件同页预览显示并释放iframe
- Assertion scope: 点击已保存合同附件名称后出现同页弹窗，未新增路由/未调用 `saveAttachmentToBrowser` 或创建锚点下载；`loadBytes` 经现有管理员受控附件路径（`downloadPath` 或既有回退路径，带认证头）取得当前 `userId`/`contractId` 的真实 PDF 字节，弹窗标题使用服务端 `attachmentName`；调用时捕获 `userId`/`contractId`/会话信息作为 `isCurrent`；关闭按钮/遮罩/返回关闭后员工、合同选择和历史列表保持；非管理员在管理端看不到合同入口。VM 用例断言 stub 的 `EmployeeContractPdfView` 收到正确字节、弹窗加载/关闭生命周期；浏览器验收用例使用真实 Web 条件实现断言 iframe/`blob:` URL 出现、关闭后 iframe 移除且不跳页/不触发锚点下载，并观察浏览器 PDF 渲染。
- Coverage note: VM stub 覆盖字节与弹窗生命周期，真实 Web Blob/iframe 与 PDF 渲染由上述浏览器验收用例覆盖；服务端管理员专属读取/拒绝、私有 OSS 与 20 MiB 约束沿用既有 `backend--employee-contract` 实现及 `EmployeeContractHttpTest.java::roleMatrix`/`nonAdminRejected` 测试。

#### Scenario: 预览独立于下载

- Test/check:
  - [x] pandora_actions/test/admin/personnel/employee_contract_pane_test.dart::预览与下载按钮互不替代
  - [x] pandora_actions/test/admin/personnel/employee_contract_controller_test.dart::预览受控读取返回真实字节且不改变下载状态与提示
- Assertion scope: 点击附件名称只发起预览读取并打开弹窗，不调用 `saveAttachmentToBrowser`、不改变 `_isDownloading` / `downloadFailure` / `actionMessage`；点击下载按钮仍走原 `downloadSelected` + 原保存方式并使用服务端规范文件名，且不打开预览；两侧失败信息互不串用。

#### Scenario: 预览失败与权限隔离

- Test/check:
  - [x] pandora_actions/test/admin/personnel/employee_contract_controller_test.dart::预览受控读取失败与权限撤销隔离且不落地旧附件
  - [x] pandora_actions/test/admin/personnel/employee_contract_attachment_preview_test.dart::加载失败窗内提示且可关闭
  - [X] pandora_actions/test/admin/personnel/employee_contract_pane_test.dart::预览失败窗内提示且不泄露存储信息
- Assertion scope: `loadBytes` 抛出的读取/权限/既有校验错误在弹窗内显示可读错误且仍可关闭，不创建 PDF 视图，错误文本不含 OSS Key、Bucket、存储路径或公开地址；预览中权限撤销触发既有合同内容清空，后续 `closeSignal` 通知时 `isCurrent()` 因合同/员工已失效返回 false 而关闭预览，不保留旧附件数据。
- Coverage note: 非管理员及无权访问由既有 `EmployeeContractHttpTest.java::roleMatrix`/`nonAdminRejected` 覆盖；PDF 真实格式/20 MiB 准入沿用既有 `employee_contract_controller_test.dart::非 PDF、空文件、超 20MiB、坏文件头都被前置拒绝` 与服务端规则。

#### Scenario: 关闭与迟到响应释放资源

- Test/check:
  - [x] pandora_actions/test/admin/personnel/employee_contract_attachment_preview_test.dart::关闭预览后迟到加载被丢弃且不创建PDF视图
  - [x] pandora_actions/test/admin/personnel/employee_contract_attachment_preview_test.dart::closeSignal通知且isCurrent为假时关闭当前预览并丢弃迟到加载
  - [X] pandora_actions/test/admin/personnel/employee_contract_pane_test.dart::切换员工或合同关闭旧预览且不串附件
  - [x] pandora_actions/test/chrome_ui_acceptance.dart::Browser: 合同附件同页预览显示并释放iframe
- Assertion scope: 加载中关闭弹窗，或收到 `closeSignal` 通知且 `isCurrent()` 返回 false 后，只关闭当前预览路由并丢弃迟到 `loadBytes` 结果，不重建/显示视图，不写入已关闭窗或新目标；关闭已打开预览后视图移出组件树、弹窗局部字节引用释放且 `closeSignal` 监听移除；切换员工/合同、退出账号使 `isCurrent()` 为 false 后旧预览关闭，重新打开新目标时重新读取独立字节，不串内容；浏览器验收断言真实 Web iframe 在关闭后移除，控制器/全局不缓存预览字节。
- Coverage note: VM 用例以 stub 覆盖弹窗/监听/字段生命周期，真实 Web Blob URL 撤销与 iframe 移除由 `pandora_actions/test/chrome_ui_acceptance.dart::Browser: 合同附件同页预览显示并释放iframe` 在浏览器条件实现上验收。

### Requirement: 上传后草稿附件预览与共享入口

#### Scenario: 上传成功后可预览本地草稿

- Test/check:
  - [x] pandora_actions/test/admin/personnel/employee_contract_pane_test.dart::上传成功后未提交草稿附件可预览且关闭不丢文件
  - [X] pandora_actions/test/admin/personnel/employee_contract_attachment_preview_test.dart::本地字节直接显示且不调用附件读取
  - [x] pandora_actions/test/admin/personnel/employee_contract_attachment_preview_test.dart::字节实际传入PDF显示组件
  - [x] pandora_actions/test/chrome_ui_acceptance.dart::Browser: 合同附件同页预览显示并释放iframe
- Assertion scope: 合法 PDF 上传成功且未提交时，草稿附件名称可点击并调用 `showEmployeeContractAttachmentPreview(context, attachmentName, bytes: ..., closeSignal: controller, isCurrent: ...)` 打开与已保存合同相同的预览窗，展示本地 `fileName` 与字节；`isCurrent` 捕获当前员工、表单模式、本地文件对象身份与上传阶段；不调用附件读取接口、不要求或生成 `userId`/`contractId`；未上传/上传失败/清除文件时无可用预览入口；提交成功后同一附件改走已保存合同受控读取路径。VM 断言 stub 视图收到本地字节；浏览器验收断言真实 Web iframe/PDF 显示。
- Coverage note: VM stub 覆盖本地字节与弹窗状态，真实 Web 的显示由上述浏览器验收用例覆盖。

#### Scenario: 草稿预览源切换与资源释放

- Test/check:
  - [x] pandora_actions/test/admin/personnel/employee_contract_attachment_preview_test.dart::closeSignal通知且isCurrent为假时关闭当前预览并丢弃迟到加载
  - [x] pandora_actions/test/admin/personnel/employee_contract_pane_test.dart::草稿清除替换经closeSignal关闭旧预览
  - [X] pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart::首份合同清除替换切换经closeSignal关闭旧预览
- Assertion scope: 现有合同窗格（`prefill-existing-employee-contracts` 复用）与新增人员表单（`require-contract-on-employee-create`）在草稿预览打开/加载中遇到关闭按钮、`selectFile`/`selectContractFile` 替换文件、`clearFile`/`clearContractFile`、上传失败重选、`discardDraft`/放弃、切换员工或退出账号时，controller 通知后由各自 `isCurrent` 捕获的员工/表单/本地文件对象身份判断返回 false，关闭当前预览并丢弃迟到结果；关闭预览不调用控制器清理方法、不清除未放弃的草稿字段与待提交文件；预览与上传/下载状态互不影响。
- Coverage note: 新增人员表单用例由 `require-contract-on-employee-create` 补充；两消费计划统一传 `closeSignal: controller` + 捕获目标身份的 `isCurrent`；真实 Web iframe/Blob 释放由浏览器验收用例覆盖。

#### Scenario: 普通状态通知保持当前预览

- Test/check:
  - [x] pandora_actions/test/admin/personnel/employee_contract_attachment_preview_test.dart::closeSignal通知但isCurrent为真时保持预览
  - [x] pandora_actions/test/admin/personnel/employee_contract_pane_test.dart::识别或字段普通通知不关闭草稿预览
  - [X] pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart::识别状态和字段普通变动不关闭首合同预览
- Assertion scope: 草稿预览打开且当前员工/合同或本地文件对象与会话状态未变时，分别触发控制器后台识别中/识别成功/识别失败、上传/加载状态展示、普通表单字段编辑等非目标失效通知；`closeSignal` 通知到达后 `isCurrent()` 返回 true，当前预览保持打开、不重建 PDF 视图、不丢失已显示字节；仅当文件对象身份、员工/合同标识、表单模式/所属表单或会话状态变化使 `isCurrent()` 返回 false 时才关闭并丢弃迟到结果。
- Coverage note: 新增人员表单用例由 `require-contract-on-employee-create` 补充；两消费计划均以捕获目标身份/文件对象/会话状态的 `isCurrent` 回调接入；VM stub 覆盖通知判断与生命周期，真实 Web 视图保持由浏览器验收覆盖。

#### Scenario: 共享入口不绑定用户标识

- Test/check:
  - [x] pandora_actions/test/admin/personnel/employee_contract_attachment_preview_test.dart::共享预览入口不要求userId且两类来源复用同一组件
  - [x] pandora_actions/test/chrome_ui_acceptance.dart::Browser: 合同附件同页预览显示并释放iframe
- Assertion scope: `showEmployeeContractAttachmentPreview(context, attachmentName, {bytes, loadBytes, closeSignal, isCurrent})` 不要求 `userId`/`contractId`；`bytes` 与 `loadBytes` 两条路径调用同一弹窗/PDF 视图/关闭释放逻辑，`closeSignal` 与 `isCurrent` 成对使用（仅两者均传入时监听，通知时仅 `isCurrent() == false` 关闭）；本地草稿（含模拟尚无 `userId` 的新员工首合同草稿）直接显示、不发任何附件请求、不构造假标识；已保存合同通过受控 `loadBytes` 进入同一入口，加载/权限失败按弹窗错误规则处理且不泄露存储信息；浏览器验收确认真实 Web 条件实现复用同一 iframe/Blob 预览。
- Coverage note: VM stub 覆盖字节传入与弹窗/关闭生命周期，真实 Web iframe/PDF 渲染由浏览器验收用例覆盖；新员工必传首合同页面流程由 `require-contract-on-employee-create` 按相同签名与 `closeSignal`/`isCurrent` 调用，已有员工流程由 `prefill-existing-employee-contracts` 复用合同窗格调用。

### Requirement: 新增人员表单必传合同并自动识别预填

#### Scenario: 上传成功预填人员身份与首份合同字段

- Test/check:
  - [X] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::上传识别后预填人员与首份合同且可修改
  - [X] pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart::新增表单显示首份合同区段并同步识别预填
- Assertion scope: 创建模式选择合法 PDF，断言先上传并自动调用待入职识别；识别返回姓名/身份证号/手机号/开始日期/结束日期/月薪非空值时对应输入预填且管理员可继续修改；合同编号保持建议值、签订日保持默认/可改、期限类型不被识别改写；对话框显示上传状态与首份合同区段并同步文本控制器。

#### Scenario: 识别失败或字段缺失保留并允许人工提交

- Test/check:
  - [X] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::识别失败保留附件凭据与表单并可重试或手填提交
  - [X] pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart::选择/替换 PDF 上传失败与识别失败状态可见
- Assertion scope: 识别失败/超时/服务不可用时断言已选 PDF、有效 receipt、已填人员与合同字段不变，失败原因与重试入口可见；合法响应六字段全 `null`（无可识别字段）时断言显示无可识别字段提示并提供同凭据重试与人工手填入口、不预填、不显示失败原因；部分 `null` 且存在可识别字段时为成功态、仅将非 `null` 字段预填、其余保持可手填且不显示失败提示；`null` 字段不被填值；重试识别使用同一 receipt 不重新上传；重试或人工补齐必填项并具备有效 PDF 时可提交成功，失败/全空本身不阻断提交。

#### Scenario: 未上传或非法 PDF 阻断提交

- Test/check:
  - [X] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::新增人员必须上传合法 PDF 才可提交
  - [X] pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart::字段错误就近显示且保留输入
- Assertion scope: 未选择 PDF、非 PDF/坏文件头/空文件/超过 20 MiB、上传未成功或失败时点击创建，断言附件字段旁就近提示错误、创建接口调用次数 0、其他人员与合同输入保留；识别失败本身不造成“未上传”提示或阻断有效表单。

#### Scenario: 人工字段、期限与编辑模式

- Test/check:
  - [X] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::提交载荷包含首份合同字段规范化月薪与待入职凭据
  - [X] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::首份合同固定期限日期校验与无固定期限清空
  - [X] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::编辑资料不要求合同
  - [X] pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart::编辑表单无首份合同区段
- Assertion scope: 断言表单可修改合同编号与默认业务当天签订日并提交；切换无固定期限清空/隐藏结束日期且请求 `endsOn=null`；固定期限缺结束日或结束早于开始显示字段错误且不请求；初始不填默认真实薪资；编辑模式不显示首份合同上传/合同字段、提交载荷不含 `contract`。

### Requirement: 新增人员原子提交与失败保留

#### Scenario: 完整表单提交原子创建成功

- Test/check:
  - [X] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::提交载荷包含首份合同字段规范化月薪与待入职凭据
  - [X] pandora_actions/test/api_admin/personnel/backend_personnel_repository_test.dart::新增人员请求嵌套首份合同与待入职凭据
  - [X] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::新增成功后交付初始密码并保留继续分配
- Assertion scope: 断言控制器/适配器提交的 `POST /api/users` 请求同时含人员字段与 `contract`（编号、期限、日期、规范两位小数 `salary`、待入职 `uploadReceipt`）；页面测试断言成功响应后一次性初始密码对话框展示一次、继续分配归属入口保留、列表刷新且新员工与合同可见，不出现成功假象或半创建提示；既有 `PersonnelDraft`/模型/仓库默认实现相关测试同步 `firstContract` 后断言保持。

#### Scenario: 合同或人员字段错误就近回填并保留

- Test/check:
  - [X] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::合同字段与凭据错误回填并保留草稿
  - [X] pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart::字段错误就近显示且保留输入
  - [X] pandora_actions/test/api_admin/personnel/backend_personnel_repository_test.dart::contract 字段错误映射到合同错误表
- Assertion scope: 服务端返回 `VALIDATION_FAILED`（`contract.salary`、`contract.uploadReceipt` 或人员字段）及网络/服务失败时，断言对应人员或合同字段旁显示错误、表单不关闭、已填内容/PDF/receipt 保留、不产生成功结果；适配器断言 `contract.*` 映射到 `contractFieldErrors` 而不丢失既有人员字段错误。

#### Scenario: 重复身份证冲突保留并走复职提示

- Test/check:
  - [X] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::重复身份证冲突保留表单与附件并展示复职入口
  - [X] pandora_actions/test/api_admin/personnel/backend_personnel_repository_test.dart::新增人员重复身份证映射在岗离职提示与复职入口
- Assertion scope: 服务端返回在岗/离职冲突及 `existingUserId` 时，断言适配器/控制器显示对应“已有此人（仍然在岗）”或“请为其办理复职（已离职）”与复职入口，不产生创建成功结果，人员与合同输入、已上传 PDF/receipt 保留且合同未创建。

### Requirement: 新员工首份合同附件复用共享预览入口

#### Scenario: 上传成功可预览首份合同本地 PDF

- Test/check:
  - [X] pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart::上传成功首份合同附件名可打开共享预览且不发附件请求
  - [X] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::首份合同本地预览不要求userId且关闭不丢草稿
- Assertion scope: 上传成功后（识别中/识别失败/识别完成未提交）首份合同附件文件名可点击，断言调用 `showEmployeeContractAttachmentPreview(context, attachmentName, {bytes: ..., closeSignal: controller, isCurrent: ...})` 的共享入口替身并传入本地文件名、字节与表单控制器关闭信号；不要求 `userId`/`contractId`、不调用合同附件 OSS 读取、不创建第二套渲染器；关闭预览后表单、已选文件、receipt 与识别状态保持；识别中/失败不阻断预览入口。

#### Scenario: 替换失败与提交后预览状态

- Test/check:
  - [X] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::替换或失败后关闭旧预览并清空入口
  - [X] pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart::首份合同提交成功后附件预览切到已保存共享路径
- Assertion scope: 上传成功后替换 PDF、上传失败、清除/放弃或成功提交，断言通过共享入口 `closeSignal` + `isCurrent` 契约关闭旧预览/丢弃迟到资源、替换/失败后入口对应新状态或不可用、不显示旧字节；提交成功后首份合同按已保存合同的同一共享入口路径工作；已保存合同窗格预览/独立下载断言由 `preview-employee-contract-inline` 覆盖，本变更不重复修改其测试。

### Requirement: 已有员工合同上传后识别预填与差异警告

#### Scenario: 上传成功后自动预填合同字段

- Test/check:
  - [X] pandora_actions/test/admin/personnel/employee_contract_controller_test.dart::上传成功后自动识别并仅预填非空合同日期与月薪
  - [X] pandora_actions/test/admin/personnel/employee_contract_controller_test.dart::当前无固定期限时不写入识别结束日期
- Assertion scope: 用 fake repository 记录上传与识别调用，断言合法 PDF 上传成功后自动以同一凭据调用识别；识别返回非空 `startsOn`、`endsOn`、`salary` 与部分身份字段时，仅将非 `null` 值分别写入草稿且后续可编辑，`contractNo`/`signedOn`/`termType` 不变；`startsOn`/`endsOn` 按严格 `yyyy-MM-dd` 解析为本地 `DateTime(year,month,day)`，不发生时区漂移；当前期限为无固定期限时忽略识别 `endsOn` 且草稿结束日期保持为空；识别返回 `null`（含单字段无效被服务端归一为 `null`）的字段不覆盖既有值、不填入默认数值，部分 `null` 仍为成功态、不显示失败提示且其余字段可手填。

#### Scenario: 识别失败保留附件与表单并可重试或手填

- Test/check:
  - [X] pandora_actions/test/admin/personnel/employee_contract_controller_test.dart::识别失败保留已上传 PDF 凭据与表单并可重试同一凭据
  - [X] pandora_actions/test/admin/personnel/employee_contract_controller_test.dart::全空识别显示无可识别字段提示并允许重试或手填
  - [X] pandora_actions/test/admin/personnel/employee_contract_controller_test.dart::识别失败或缺失仍可人工补齐后提交
  - [X] pandora_actions/test/admin/personnel/employee_contract_pane_test.dart::识别失败或无可识别字段显示提示与重新识别入口且保留附件状态
- Assertion scope: 识别返回模型/上游失败、超时、畸形响应或非 `AppFailure` 异常时，断言 `attachmentPhase` 仍为上传成功、receipt 与选中 PDF、当前合同表单值不变，失败原因与重新识别入口可见；合法响应六字段全 `null` 时断言显示“未识别到可识别字段”提示并提供同凭据重试与人工手填入口、不预填、不显示失败原因；重试使用保留的同一 receipt 再次调用识别且不再次调用上传；管理员补齐必填日期/月薪后 `canSubmit` 成立并可创建合同，失败/全空本身不阻断提交；权限撤销/凭据过期沿用既有清空/重传流程；部分 `null` 不属于本场景失败集合，已在上方成功场景断言为成功仅预填非 `null`。

#### Scenario: 三个身份字段分别显示差异警告且不阻断提交

- Test/check:
  - [X] pandora_actions/test/admin/personnel/employee_contract_pane_test.dart::附件后按字段显示身份证号姓名手机号差异警告并同时显示识别值与员工值
  - [X] pandora_actions/test/admin/personnel/employee_contract_pane_test.dart::身份差异警告不阻断人工提交且不修改员工资料
  - [X] pandora_actions/test/admin/personnel/employee_contract_pane_test.dart::识别匹配或 null 字段不显示警告
  - [X] pandora_actions/test/admin/personnel/employee_contract_pane_test.dart::无 employee 快照或识别未成功时不显示警告
- Assertion scope: 输入识别值中身份证号/姓名/手机号分别与当前员工不等，断言附件区之后按不符字段逐一显示包含字段名、识别值与员工值（员工空值显示“未填写”）的警告文字；比较按 trim 后精确/身份证号大写归一，匹配或 null 字段不显示警告；存在警告时仍可点击提交并成功调用合同创建，提交请求不含识别身份字段、不调用人员更新接口、窗口内员工对象不变；识别未成功或未提供员工快照时不显示警告。

#### Scenario: 手改保护、提交清理与迟到结果丢弃

- Test/check:
  - [X] pandora_actions/test/admin/personnel/employee_contract_controller_test.dart::管理员手改字段不被迟到识别覆盖
  - [X] pandora_actions/test/admin/personnel/employee_contract_controller_test.dart::提交成功后清空识别警告与人工修改并隔离下一草稿
  - [X] pandora_actions/test/admin/personnel/employee_contract_controller_test.dart::切换员工保留各自手改保护且不串用迟到识别
  - [X] pandora_actions/test/admin/personnel/employee_contract_controller_test.dart::替换文件或切换员工丢弃迟到识别
  - [X] pandora_actions/test/admin/personnel/employee_contract_pane_test.dart::切换员工或替换文件后旧警告消失
- Assertion scope: 管理员在识别返回前手工修改合同字段，断言迟到识别仅填充未手改字段、手改值保持；提交成功后断言当前员工识别结果、识别错误、差异警告及人工修改集合全部清空并递增识别代数，下一份草稿不残留旧警告/旧手改保护且可再次被识别预填；切换员工时断言各自手改集合分别保存/恢复、不把一名员工的手改状态带入另一员工；替换文件/切换员工/迟到响应丢弃旧识别与旧警告，不在新表单显示。
