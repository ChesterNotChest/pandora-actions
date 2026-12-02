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

#### Scenario: 身份证号必填

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_validation_test.dart::身份证与字段错误
  - [ ] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::更新本人身份证不冲突
- Assertion scope: 该字段旁呈现必填提示，不发起请求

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
