# frontend--field-profile Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 创始人的标签管理入口

#### Scenario: 创始人管理标签

- Test/check:
  - [X] pandora_actions/test/field/annotations/tag_management_test.dart::根 Navigator 打开标签管理仍保留创始人依赖，不误报无权限
  - [X] pandora_actions/test/field/annotations/tag_management_test.dart::根 Navigator 打开标签管理不扩大权限：管理员仍被拒绝
  - [ ] 覆盖缺口：无测试从真实 `ProfileOverviewSection` 点击「标签管理」入口，断言创始人可见、非创始人（含管理员）不显示，以及返回后仍保留「我的」当前上下文。
- Assertion scope: 通过共享 `openTagManagement` 在根 Navigator 打开标签管理时仍保留创始人依赖；管理员进入同一入口仍被标签管理页拒绝。真实概览入口的可见性、点击与返回上下文没有被自动化断言。
- Coverage note: 源码在 `profile_overview.dart` 中按 `isTagFounder` 显示入口，但现有测试只覆盖共享打开函数和标签管理页权限，不覆盖「我的」页面的入口显示与返回行为。

### Requirement: 概览使用紧凑顶部留白

#### Scenario: 概览与编辑子页

- Test/check:
  - [X] pandora_actions/test/field/profile/field_profile_page_test.dart::概览 SafeArea 保留：紧凑留白从安全区下方开始，子页返回栏恢复
  - [X] pandora_actions/test/field/profile/field_profile_page_test.dart::概览不保留完整空页眉：24px 紧凑留白，无栏目名/返回/刷新
  - [X] pandora_actions/test/field/profile/field_profile_page_test.dart::深色主题 + 1.3 字号仍完整呈现真实数据，无溢出异常
  - [X] pandora_actions/test/field/profile/field_profile_page_test.dart::360x720 小屏：内容不溢出，滚动后退出入口仍可达
  - [X] pandora_actions/test/field/profile/field_profile_page_test.dart::改密页不接刷新手势，返回回到概览
  - [X] pandora_actions/test/field/profile/field_profile_section_return_test.dart::页眉返回一次从编辑路由回到概览并同步路径
  - [X] pandora_actions/test/field/profile/field_profile_section_return_test.dart::系统返回一次从编辑路由回到概览并同步路径
  - [X] pandora_actions/test/field/profile/field_profile_section_return_test.dart::页眉返回一次从密码路由回到概览并同步路径
  - [X] pandora_actions/test/field/profile/field_profile_section_return_test.dart::系统返回一次从密码路由回到概览并同步路径
  - [X] pandora_actions/test/field/profile/field_profile_section_return_test.dart::从概览进入编辑后页眉返回一次即回概览
  - [X] pandora_actions/test/field/profile/field_profile_section_return_test.dart::从概览进入编辑后系统返回一次即回概览
  - [X] pandora_actions/test/field/profile/field_profile_section_return_test.dart::从概览进入改密后页眉返回一次即回概览
  - [X] pandora_actions/test/field/profile/field_profile_section_return_test.dart::从概览进入改密后系统返回一次即回概览
  - [X] pandora_actions/test/field/profile/field_profile_page_test.dart::下拉手势触发重新读取，且与刷新入口复用同一协调
  - [X] pandora_actions/test/field/profile/field_profile_page_test.dart::页面不可见时不发请求，重新可见后读取
  - [ ] 覆盖缺口：未在「窄屏 + 放大字号」同一组合下断言内容无遮挡/溢出；现有用例分别覆盖 390×844 且 1.3 字号下的留白与页眉、900×1600 且 1.3 字号下的无异常、360×720 且 1.0 字号下的滚动可达。
- Assertion scope: 概览在系统 SafeArea 之后只保留 24px，无 `PageHeader`/栏名/返回/刷新；修改资料和改密子页保留标准页眉与返回。从概览进入分区或直接打开分区路由后，页眉/系统返回一次即显示概览，位置同步为 `/profile`。下拉手势会重新读取资料与统计；可见性恢复用例只断言重新读取资料（`readProfileCalls`），未断言统计。页眉/字号组合的遮挡仍缺直接断言。
- Coverage note: `[ ]` 行是窄屏与放大字号组合的覆盖缺口，不是把分别通过的用例外推为组合通过。

### Requirement: 陈列个人信息

#### Scenario: 进入我的

- Test/check:
  - [X] pandora_actions/test/field/navigation/field_page_router_test.dart::五个入口逐个点开都渲染各自真实页面
  - [X] pandora_actions/test/field/profile/field_profile_page_test.dart::呈现头像姓名，陈列区只有职位与在职天数
  - [ ] 覆盖缺口：职位实际值（如「团队长」）未断言，测试只找到「职位」标签。
- Assertion scope: 从底部「我的」入口进入真实 `FieldProfilePage`；概览显示姓名首字头像与姓名「在职 88 天」，信息区只有「职位」与「在职天数」两行，不出现身份证号、邮箱、生日、电话、MBTI 陈列行，也没有年龄项或用户标识。

#### Scenario: 身份类字段只读

- Test/check:
  - [X] pandora_actions/test/field/profile/field_profile_page_test.dart::呈现头像姓名，陈列区只有职位与在职天数
- Assertion scope: 概览没有任何 `PaperTextField`；职位行只读并带「由管理员维护」的说明与语义 hint；姓名只作文本展示；用户标识不出现在可见文本与语义树中。

#### Scenario: 未登记字段

- Test/check:
  - [X] pandora_actions/test/field/profile/field_profile_page_test.dart::在职天数缺失时如实显示未记录，不伪造数值
  - [X] pandora_actions/test/field/profile/profile_models_test.dart::在职天数直接消费后端派生值，缺失时如实说明
- Assertion scope: 派生值缺失时在职天数行显示「未记录」；模型层 0 天显示「在职 0 天」、缺失显示「未记录」，不用空串、`0` 之外的哨兵值或客户端换算伪造。

#### Scenario: 在职天数来自派生字段

- Test/check:
  - [ ] pandora_actions/test/field/profile/profile_personal_preferences_test.dart::在职天数来自派生字段
- Assertion scope: 页面直接显示「n年m月k天」，与后端派生值一致；不读取 `createdAt` 自行计算，也不缓存过期天数

### Requirement: 修改个人信息

#### Scenario: 修改入口存在

- Test/check:
  - [X] pandora_actions/test/field/profile/field_profile_page_test.dart::入口进入表单：三个可写字段 + 身份字段与职位只读 + 子页页眉为本人上下文
  - [X] pandora_actions/test/field/profile/field_profile_page_test.dart::入口与底部退出按钮不因数据源缺失而消失
- Assertion scope: 概览存在可点击的「修改个人信息」入口；数据源不可用时入口仍存在；点击后进入资料编辑子页。

### Requirement: 本人资料表单仅三个可写字段

#### Scenario: 表单仅三个可写字段

- Test/check:
  - [X] pandora_actions/test/field/profile/field_profile_page_test.dart::入口进入表单：三个可写字段 + 身份字段与职位只读 + 子页页眉为本人上下文
  - [X] pandora_actions/test/field/profile/profile_models_test.dart::toDraft 只带本人可写字段：姓名、身份证号与生日不进草稿
  - [X] pandora_actions/test/field/profile/profile_models_test.dart::字段闭集不含职称、姓名、身份证号与生日（只读字段）
- Assertion scope: 编辑表单只有电话号码、邮箱与 MBTI 三个可写项，没有生日控件或生日只读行；姓名、身份证号与职位只读呈现、没有输入控件，用户标识不展示；`ProfileField` 闭集不含身份字段、生日、职称或年龄。职位值本身未断言。
- Coverage note: 职位只验证「由管理员维护」tooltip/语义与无输入控件，未断言 `团队长` 等实际值。

#### Scenario: 提交不携带身份或职位

- Test/check:
  - [X] pandora_actions/test/api_field/profile_api_test.dart::profile 本人资料读取/字段修改/改密/当月统计来自真实响应
  - [X] pandora_actions/test/api_field/profile_api_test.dart::profile 留空电话/邮箱/MBTI 提交空串清除，生日不在请求形状内
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserRequestJsonContractTest.java::unknownFieldsOnSelfUpdateAreRejected
- Assertion scope: 真实 PUT `/api/profile` 的请求体只包含电话、邮箱与 MBTI 三个字段值，并显式断言不含 `realName`、`idCard` 与 `birthday`；服务端契约测试显式拒绝携带 `realName`/`idCard`/`position`/`birthday` 的 JSON，并断言 `SelfUpdateRequest` 记录组件不含这些字段。`userId` 未逐键断言。
- Coverage note: `realName`/`idCard`/`position` 有显式缺席断言；`userId` 仍只靠请求类型形状排除，未被 HTTP 请求体或契约测试逐键断言。

#### Scenario: 管理员本人资料入口同样受限

- Test/check:
  - [ ] 覆盖缺口：没有以管理员会话进入同一本人资料入口的测试；现有表单与字段闭集测试使用通用本人用户，未按管理员角色参数化。
- Assertion scope: 无自动化断言覆盖「管理员经本人资料入口编辑自己仍只有三个可写项」。
- Coverage note: 管理端人员维护入口不在本场景的测试范围内；本场景特指同一本人资料入口。

#### Scenario: 保存不改变归属与密码

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::profileUpdatesCarryNoAffiliationFields
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserRequestJsonContractTest.java::unknownFieldsOnSelfUpdateAreRejected
  - [ ] 覆盖缺口：未断言保存后密码保持不变，也未断言请求形状排除密码字段；团队值没有直接回读。
- Assertion scope: `profileUpdatesCarryNoAffiliationFields` 断言本人资料更新后部门列表保持原值，且三个用户写入请求记录组件不含 department/team；`unknownFieldsOnSelfUpdateAreRejected` 断言携带 position/realName/idCard 的 JSON 被整单拒绝，`SelfUpdateRequest` 组件不含这些字段。密码与团队值未断言。
- Coverage note: 归属字段已被部分覆盖（部门回读、记录形状不含 department/team、position 拒绝）；团队值没有直接回读，密码字段是否排除/密码是否保持原值仍无断言。

### Requirement: 提供修改本人密码入口

#### Scenario: 入口存在

- Test/check:
  - [X] pandora_actions/test/field/profile/field_profile_page_test.dart::入口存在：三个遮蔽字段、无账号选择、显示当前账号
- Assertion scope: 概览存在修改本人密码入口；改密表单只有当前密码、新密码、确认新密码三个遮蔽字段，显示当前账号，不出现账号选择下拉框。

#### Scenario: 修改需核验当前密码

- Test/check:
  - [X] pandora_actions/test/field/profile/field_profile_page_test.dart::成功后提示已修改、请求带当前密码核验、界面不回显并清空输入
  - [X] pandora_actions/test/field/profile/field_profile_page_test.dart::当前密码核验失败：如实失败、原密码未变更、可修正重试
  - [X] pandora_actions/test/field/profile/profile_controller_test.dart::成功：请求带当前密码核验，控制器不保留密码内容
  - [X] pandora_actions/test/field/profile/profile_controller_test.dart::当前密码核验失败：如实失败，不宣称已修改并保持会话
  - [X] pandora_actions/test/api_field/profile_api_test.dart::profile 重置密码错误映射为领域失败，不把 401 当成功
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::failedPasswordChangeChangesNothing
- Assertion scope: 提交请求携带当前密码；成功提示已修改，界面清空且可见文本不回显密码；当前密码错误时失败提示、不宣称成功、不清理本机会话，服务端测试确认旧密码仍匹配且不撤销会话。控制器测试只断言请求与成功状态，未直接证明其内部不保留密码。
- Coverage note: `控制器不保留密码内容` 是测试名称，不是已断言的控制器内存事实；现有断言覆盖请求载荷、成功状态、UI 清空/不回显和失败路径。

#### Scenario: 新密码边界

- Test/check:
  - [X] pandora_actions/test/field/profile/field_profile_page_test.dart::新密码不足 8 个字符或超过 72 字节时给出字段错误
  - [X] pandora_actions/test/field/profile/profile_controller_test.dart::新密码不足 8 个字符不发请求；8 个字符可提交
  - [X] pandora_actions/test/field/profile/profile_controller_test.dart::新密码超过 72 UTF-8 字节不发请求
  - [X] pandora_actions/test/field/profile/profile_models_test.dart::当前密码非空；新密码至少 8 个字符（后端 String.length 口径）
  - [X] pandora_actions/test/field/profile/profile_models_test.dart::新密码按 UTF-8 不超过 72 字节
- Assertion scope: 7 个 ASCII 字符被拒绝；8 个 ASCII 字符可提交；4 个 emoji（8 个 UTF-16 代码单元）在模型校验中可接受；73 个 ASCII 字节与 25 个中文字符（75 字节）被拒绝；页面级用例断言超限时给出字段错误且 `passwordCalls` 为 0。
- Coverage note: 4 个 emoji 的接受只在 `ProfilePasswordDraft` 模型层断言，没有页面/请求路径用 4 个 emoji 实际提交。

#### Scenario: 成功后旧密码失效

- Test/check:
  - [X] pandora_actions/test/field/profile/field_profile_page_test.dart::成功后提示已修改、请求带当前密码核验、界面不回显并清空输入
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::changeOwnPasswordRevokesAllSessions
- Assertion scope: 页面成功后提示「密码已修改」、清空三个输入，且可见文本不含密码；请求带当前密码核验值。服务端确认新口令可匹配、旧口令不再匹配并撤销该用户全部会话。
- Coverage note: 服务端测试断言新/旧口令散列匹配与撤销，不包含「再次登录使用新密码」的 HTTP 登录往返；页面/控制器不断言内部保留密码值。

### Requirement: 页面底部提供红色退出登录按钮

#### Scenario: 查看退出入口

- Test/check:
  - [X] pandora_actions/test/field/profile/field_profile_page_test.dart::底部危险按钮文案明确，位置在内容底部
  - [X] pandora_actions/test/field/profile/field_profile_page_test.dart::入口与底部退出按钮不因数据源缺失而消失
  - [X] pandora_actions/test/field/profile/field_profile_page_test.dart::360x720 小屏：内容不溢出，滚动后退出入口仍可达
- Assertion scope: 按钮文案为「退出登录」，使用 `PaperButtonVariant.danger`，位于工作量内容下方；数据源不可用时仍存在；360×720 小屏滚动后仍可达。

### Requirement: 退出前确认

#### Scenario: 取消退出

- Test/check:
  - [X] pandora_actions/test/field/profile/field_profile_page_test.dart::点击后弹确认；取消不动凭据、仍保持登录
  - [X] pandora_actions/test/field/profile/profile_controller_test.dart::未确认时不产生任何会话调用，也不进入退出完成
- Assertion scope: 点击退出弹出「退出登录？」确认，含取消与确认退出；取消后提示关闭，`revoke`/`clear` 调用为空，资料仍显示。确认前控制器也不产生任何会话调用。
- Coverage note: 未单独构造「个人数据缓存」对象；「资料仍显示」和未调用清理是现有断言能证明的范围。

#### Scenario: 确认退出

- Test/check:
  - [X] pandora_actions/test/field/profile/field_profile_page_test.dart::确认退出：先服务端撤销、后本机清理、返回登录页，返回导航不回到已登出页面
- Assertion scope: 确认前不调用会话端口；确认后调用顺序为 `revoke` 再 `clear`，导航到登录页，`router.canPop()` 为 false，上一用户姓名不再显示。

### Requirement: 退出后不能恢复原登录状态

#### Scenario: 服务端凭据失效

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthControllerTest.java::loginFailuresLogoutAndDisabledSessions
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::logoutRevokesAndRepeatedLogoutDoesNotRestore
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/FrontendCredentialFlowMysqlTest.java::realSessionsConnectBusinessFlowsAndAreRevokedAfterPasswordResetAndLogout
- Assertion scope: 退出后使用同一 Bearer 访问 `/api/auth/me` 得到 401；服务端 `currentActorId` 与 `resolve` 不再接受该凭据；真实 MySQL 流程中退出后访问需认证资源同样得到 401。
- Coverage note: 这些是服务端契约测试；前端页面侧只验证调用了 `revoke`，不直接向真实服务端重放旧凭据。

#### Scenario: 撤销未成功

- Test/check:
  - [X] pandora_actions/test/field/profile/field_profile_page_test.dart::撤销失败：如实提示、保留登录状态、可重试且重试后完成
  - [X] pandora_actions/test/field/profile/profile_controller_test.dart::撤销失败：如实失败、保留当前状态、可重试
- Assertion scope: `revoke` 失败时显示「退出未完成」，不调用 `clear`，保留用户资料与登录状态，提供重试入口；重试成功后调用 `revoke` 再 `clear`。
- Coverage note: 现有用例使用 `BackendUnavailable` 表示撤销失败；未单独构造「网络结果无法确认」的不确定分支断言。

#### Scenario: 清理并返回登录

- Test/check:
  - [X] pandora_actions/test/field/profile/field_profile_page_test.dart::确认退出：先服务端撤销、后本机清理、返回登录页，返回导航不回到已登出页面
  - [X] pandora_actions/test/field/profile/profile_controller_test.dart::成功：先服务端撤销、后本机清理，并清空上一用户的资料/统计/草稿
  - [X] pandora_actions/test/core/auth/auth_session_controller_test.dart::撤销成功后清除本机会话
- Assertion scope: 确认退出后按 `revoke` → `clear` 顺序执行；控制器清空用户、统计与草稿；认证会话控制器的本机存储被清空；页面显示登录页。
- Coverage note: 资料页测试使用 `FakeProfileSession` 断言清理调用，真实本机存储清空由认证会话控制器测试补充。

#### Scenario: 返回或重新打开

- Test/check:
  - [X] pandora_actions/test/field/profile/field_profile_page_test.dart::确认退出：先服务端撤销、后本机清理、返回登录页，返回导航不回到已登出页面
  - [X] pandora_actions/test/field/profile/profile_controller_test.dart::退出后迟到响应不回写上一用户数据；已退出后不再读取
  - [X] pandora_actions/test/core/auth/auth_session_controller_test.dart::撤销成功后清除本机会话
  - [ ] 覆盖缺口：没有测试在退出后重新打开应用/重建控制器并断言恢复流程仍为未登录；现有证据是返回导航不可回退、迟到响应不回写、本机存储已清空。
- Assertion scope: 退出后返回导航不能回到已登出页面，迟到的资料响应不会把上一用户数据写回，认证控制器的本机存储为 null。
- Coverage note: 「重新打开应用」没有直接用例，不能用存储已清空推断进程重启路径已被执行覆盖。

#### Scenario: 业务数据保留

- Test/check:
  - [ ] 覆盖缺口：没有测试在退出后重新登录并读取原账号、任务、日志或其他业务记录，断言它们未被删除。
- Assertion scope: 无自动化断言覆盖退出操作不删除业务数据。
- Coverage note: 现有退出测试只检查会话撤销、本机状态清理与页面跳转，不检查业务数据留存。

### Requirement: 展示活跃度与工作量

#### Scenario: 展示活跃度和工作量

- Test/check:
  - [X] pandora_actions/test/field/profile/field_profile_page_test.dart::活跃度按日二值（越界与重复被收敛），工作量按去重任务数
  - [X] pandora_actions/test/field/profile/profile_models_test.dart::有日志记 1、无日志记 0；同一天重复只算一次
  - [X] pandora_actions/test/field/profile/profile_models_test.dart::越界日期被丢弃，不进入热图
  - [X] pandora_actions/test/field/profile/profile_models_test.dart::工作量按不同任务去重，空任务 id 不计
  - [X] pandora_actions/test/field/profile/profile_models_test.dart::无日志无引用是真实零值，不是失败或空态
  - [X] pandora_actions/test/field/profile/field_profile_page_test.dart::真实零值显示 0 且不冒充读取失败或解释性空态
  - [X] pandora_actions/test/field/profile/field_profile_page_test.dart::统计读取失败时不显示任何数字（失败与零值可区分）
  - [X] pandora_actions/test/field/profile/profile_models_test.dart::UTC+8 跨日边界决定月份（UTC 15:59:59 仍是上月最后一天）
  - [X] pandora_actions/test/field/profile/profile_models_test.dart::业务日期按固定偏移换算，不使用本机时区
  - [X] pandora_actions/test/field/profile/profile_controller_test.dart::不可见时不发请求；可见后按东八区当前月读取一次
  - [X] pandora_actions/test/field/profile/profile_controller_test.dart::跨月自动切换窗口，并重新读取新月份的统计
  - [X] pandora_actions/test/api_field/profile_api_test.dart::profile 本人资料读取/字段修改/改密/当月统计来自真实响应
- Assertion scope: 热图按日 0/1，重复日期只算一次，越界日期丢弃；工作量按不同任务 id 去重（页面与模型测试）；无数据是真实零值；统计窗口按 UTC+8 当前自然月，跨月切换后读取新月份；API 根据本人关联任务的截止月份与 CLOSED 状态计算工作量 1，日志引用不参与计算。
- Coverage note: 页面与 `ProfileMonthlyStats` 模型测试覆盖任务 ID 去重；API 夹具未覆盖重复任务 ID，不能外推为 API 去重覆盖。

### Requirement: 统计随数据变化

#### Scenario: 统计数据更新

- Test/check:
  - [X] pandora_actions/test/field/profile/field_profile_page_test.dart::数据变化后刷新呈现当前值，不保留过期数值
- Assertion scope: 数据源变更后下拉刷新会重新读取并显示新的活跃天数与工作量，不保留旧数值。
- Coverage note: 未测试从其他底部栏「回到我的」的导航返回后重新读取；`页面不可见时不发请求，重新可见后读取` 重新可见后只断言 `readProfileCalls`；不可见时断言 `readStatsCalls == 0`，重新可见后未断言统计读取，不作为本场景的统计重读证据（该用例仍归入概览的可见性合同）。

### Requirement: 本人资料字段校验边界

#### Scenario: 邮箱边界

- Test/check:
  - [X] pandora_actions/test/field/profile/field_profile_page_test.dart::边界：邮箱超 128、电话 33 给出字段错误且不发请求
  - [X] pandora_actions/test/field/profile/profile_models_test.dart::邮箱可留空；非空时须符合单个 @ 的地址形状
  - [X] pandora_actions/test/field/profile/profile_controller_test.dart::边界值本身允许保存：邮箱 128、电话 32、MBTI 合法
- Assertion scope: 128 个 Unicode 代码点的合法地址可保存；129 个代码点的地址和缺少域名点号的 `abc@def` 给出字段错误且不发送保存请求；留空合法。

#### Scenario: 生日边界

- Test/check:
  - [X] pandora_actions/test/field/profile/profile_models_test.dart::生日退出本人可写形状：草稿没有生日，校验也不产生生日错误
  - [X] pandora_actions/test/api_field/profile_api_test.dart::profile 留空电话/邮箱/MBTI 提交空串清除，生日不在请求形状内
- Assertion scope: 草稿没有生日字段、校验不产生生日字段错误；请求形状不含 `birthday`；生日不可由本人提交，也不因本人保存而改变。

#### Scenario: 电话边界与控制字符

- Test/check:
  - [ ] pandora_actions/test/field/profile/profile_personal_preferences_test.dart::电话边界与控制字符
- Assertion scope: 框内只保留最多11位数字；空值仍清除，合法手机号可保存，非法非空号码给出字段错误且不发送请求；其他草稿保留

#### Scenario: MBTI 边界

- Test/check:
  - [X] pandora_actions/test/field/profile/field_profile_page_test.dart::MBTI 非 16 型：给出文字且不发请求
  - [X] pandora_actions/test/field/profile/profile_controller_test.dart::MBTI 非 16 型（IIII）不发请求并给出文字
  - [X] pandora_actions/test/field/profile/profile_models_test.dart::MBTI 必须是真实 16 型之一（拒绝 IIII 这类不存在的组合）
  - [X] pandora_actions/test/field/profile/field_profile_page_test.dart::留空电话/邮箱/MBTI 清除，生日不在本人可写形状
- Assertion scope: 空值按清除处理；`IIII` 在页面和控制器中给出字段错误且不发送请求；`XXXX`/`INT`/`INTX` 只在模型校验中被拒绝，未断言不发送请求；16 型大小写归一化后合法。
- Coverage note: 除 `IIII` 外的非法组合只有模型层断言，不能外推为请求/页面路径也覆盖。

#### Scenario: 字段错误就近显示且保留草稿

- Test/check:
  - [X] pandora_actions/test/field/profile/field_profile_page_test.dart::服务端失败：显示字段错误、保留输入、不伪装成功
  - [X] pandora_actions/test/field/profile/field_profile_page_test.dart::服务端字段错误与服务端文案同样按用户语言呈现
  - [X] pandora_actions/test/field/profile/profile_controller_test.dart::服务端失败保留输入、回填字段错误、不伪装成功
  - [X] pandora_actions/test/api_field/profile_api_test.dart::profile 服务端字段错误映射到应用层字段，不丢掉邮箱/电话/MBTI
- Assertion scope: 服务端 `VALIDATION_FAILED` 的字段错误按字段名回填，页面显示服务端文案并保留已输入的出错电话值；控制器用例另保留邮箱草稿；API 层断言邮箱/生日/电话/MBTI 四个字段错误均映射。测试未同时覆盖四个字段的内容保留，也未做几何位置断言。
- Coverage note: 本场景列出的用例中，仅电话输入（页面）与邮箱草稿（控制器）有内容保留断言；控件使用 `errorText` 挂在对应字段上，但未做几何位置/遮挡断言。

### Requirement: 可选资料字段的清除与保留

#### Scenario: 电话、MBTI 与邮箱留空清除

- Test/check:
  - [X] pandora_actions/test/field/profile/field_profile_page_test.dart::留空电话/邮箱/MBTI 清除，生日不在本人可写形状
  - [X] pandora_actions/test/field/profile/profile_controller_test.dart::留空电话/邮箱/MBTI 清除，生日不被本人请求改写
  - [X] pandora_actions/test/api_field/profile_api_test.dart::profile 留空电话/邮箱/MBTI 提交空串清除，生日不在请求形状内
- Assertion scope: 三个字段留空时请求提交空文本，服务端响应清除为 null，保存后表单回读为空文本；表单没有额外的「清空」/`null` 选项，生日不提供清除控件。

#### Scenario: 生日留空保留原生日

- Test/check:
  - [X] pandora_actions/test/field/profile/profile_controller_test.dart::留空电话/邮箱/MBTI 清除，生日不被本人请求改写
  - [X] pandora_actions/test/api_field/profile_api_test.dart::profile 留空电话/邮箱/MBTI 提交空串清除，生日不在请求形状内
  - [X] pandora_actions/test/field/profile/field_profile_page_test.dart::留空电话/邮箱/MBTI 清除，生日不在本人可写形状
- Assertion scope: 本人保存请求不含生日字段（无 `birthday` 键、无清除/保留控件），既有生日由服务端原值保留，页面不提供改变或清除生日的任何控件。

#### Scenario: 原生日缺失时留空

- Test/check:
  - [X] pandora_actions/test/field/profile/field_profile_page_test.dart::入口进入表单：三个可写字段 + 身份字段与职位只读 + 子页页眉为本人上下文
  - [X] pandora_actions/test/field/profile/profile_models_test.dart::生日退出本人可写形状：草稿没有生日，校验也不产生生日错误
- Assertion scope: 表单没有生日输入或 `1900-01-01` 等哨兵日期，草稿也不含生日字段；生日仍由管理员在管理端维护。

#### Scenario: 允许留空不放宽取值校验

- Test/check:
  - [X] pandora_actions/test/field/profile/field_profile_page_test.dart::邮箱非法时给出文字且不影响其它字段输入
  - [X] pandora_actions/test/field/profile/field_profile_page_test.dart::MBTI 非 16 型：给出文字且不发请求
  - [X] pandora_actions/test/field/profile/profile_controller_test.dart::MBTI 非 16 型（IIII）不发请求并给出文字
  - [X] pandora_actions/test/field/profile/profile_models_test.dart::邮箱可留空；非空时须符合单个 @ 的地址形状
- Assertion scope: 允许留空的同时，形状非法邮箱与非 16 型 MBTI 仍被字段错误拒绝，不发送保存请求；其它字段草稿保留。

### Requirement: 点击「我的」现有头像即可更换

#### Scenario: 从头像直接进入选图

- Test/check:
  - [X] pandora_actions/test/field/profile/profile_avatar_test.dart::概览现有头像直接选图并立即生效，不经过资料编辑表单
  - [X] pandora_actions/test/field/profile/profile_avatar_test.dart::头像本身是唯一入口并打开选图
- Assertion scope: 概览显示可点击头像，点击后直接调用图片选择适配器，不构建 `ProfileEditSection`，无需进入资料编辑表单。

#### Scenario: 资料表单之外仍可更换

- Test/check:
  - [X] pandora_actions/test/field/profile/profile_avatar_test.dart::概览现有头像直接选图并立即生效，不经过资料编辑表单
- Assertion scope: 停留在概览时点击头像即完成选图并上传，页面始终没有资料编辑表单。

#### Scenario: 上传即生效且无审核

- Test/check:
  - [X] pandora_actions/test/field/profile/profile_avatar_test.dart::概览现有头像直接选图并立即生效，不经过资料编辑表单
  - [X] pandora_actions/test/field/profile/profile_avatar_controller_test.dart::合法头像上传成功：无审核态、预览清除、版本递增
- Assertion scope: 上传成功立即显示新图、出现「头像已更新」，控制器预览清除、版本递增、无审核状态；页面不出现资料编辑表单。
- Coverage note: 未显式搜索「等待审核」等文案；「无审核态」由控制器状态和立即显示新图证明。

### Requirement: 上传前预览、即时上传与失败保留

#### Scenario: 选择合法图片

- Test/check:
  - [X] pandora_actions/test/field/profile/profile_avatar_test.dart::上传中显示本地预览；失败后清预览并保留旧文字头像与重试
  - [X] pandora_actions/test/field/profile/profile_avatar_test.dart::概览现有头像直接选图并立即生效，不经过资料编辑表单
  - [X] pandora_actions/test/field/profile/profile_avatar_controller_test.dart::合法头像上传成功：无审核态、预览清除、版本递增
  - [X] pandora_actions/test/field/profile/profile_avatar_test.dart::取消选择不改变头像、不报错
  - [X] pandora_actions/test/shared/avatar_rules_test.dart::真实 PNG/JPEG 文件头通过；文本与超限文件被拒绝
- Assertion scope: 选择 PNG 后显示本地预览并立即上传，成功后头像变为新图；取消选择不上传、旧头像保持；PNG/JPEG 文件头规则通过。
- Coverage note: 页面/控制器实际用 PNG 夹具走上传路径；JPEG 只有文件头规则单测，没有页面级 JPEG 上传用例。

#### Scenario: 客户端格式或体积不合法

- Test/check:
  - [X] pandora_actions/test/field/profile/profile_avatar_test.dart::客户端预检：超限/伪格式不调用上传，旧头像与资料保留
  - [X] pandora_actions/test/field/profile/profile_avatar_controller_test.dart::客户端格式/体积预检失败不调用上传，旧资料与头像保持
  - [X] pandora_actions/test/shared/avatar_rules_test.dart::真实 PNG/JPEG 文件头通过；文本与超限文件被拒绝
- Assertion scope: 伪格式字节在发送前被拒绝，`uploadAvatarCalls` 为 0，旧头像与资料保留；`AvatarRules` 对超过 2 MiB 的字节返回「头像不能超过 2 MiB」。
- Coverage note: 2 MiB 超限只有规则单测；页面/控制器用例实际输入是伪格式，没有用超限字节走一遍页面预检路径。

#### Scenario: 服务端失败保留旧头像

- Test/check:
  - [X] pandora_actions/test/field/profile/profile_avatar_test.dart::上传中显示本地预览；失败后清预览并保留旧文字头像与重试
  - [X] pandora_actions/test/field/profile/profile_avatar_controller_test.dart::服务端失败保留旧头像并暴露错误；预览不残留
- Assertion scope: 服务端上传失败后清除本地预览，回退旧文字头像，显示可重试错误，不显示为成功或审核中。
- Coverage note: 失败分支参数化为服务端错误与选图器异常；未按权限、格式、尺寸、网络逐项参数化服务端失败原因。

#### Scenario: 重复点击

- Test/check:
  - [X] pandora_actions/test/field/profile/profile_avatar_test.dart::上传进行中重复点击不发起第二次上传
  - [X] pandora_actions/test/field/profile/profile_avatar_controller_test.dart::上传进行中拒绝重复提交
- Assertion scope: 上传进行中再次点击头像不会启动第二次选择或第二次上传，控制器拒绝重复提交并只调用一次 `uploadAvatar`。

### Requirement: 头像认证读取与文字回退

#### Scenario: 认证读取头像

- Test/check:
  - [X] pandora_actions/test/core/api/backend_api_avatar_test.dart::读取头像复用 Bearer 认证，但不把字节当 JSON
  - [X] pandora_actions/test/shared/user_avatar_test.dart::有认证头图字节时显示真实图片，未设置时回退姓名首字
  - [X] pandora_actions/test/api_field/avatar_api_repository_test.dart::读取缓存、强制刷新与 404/403 回退为 null
- Assertion scope: 读取 `/api/users/{id}/avatar` 的 GET 请求携带 `Bearer` 当前会话凭据，响应字节按图片而非 JSON 处理；成功字节由 `UserAvatar` 以内存图片呈现；仓储有缓存与强制刷新。
- Coverage note: 测试断言请求头与字节处理，未直接断言组件层绝不使用裸 `NetworkImage` 或公开 URL。

#### Scenario: 未设置头像回退

- Test/check:
  - [X] pandora_actions/test/shared/user_avatar_test.dart::有认证头图字节时显示真实图片，未设置时回退姓名首字
- Assertion scope: 用户没有头像字节时显示姓名首字文字回退，不显示 `Image`，不出现破图。

#### Scenario: 读取失败回退

- Test/check:
  - [X] pandora_actions/test/shared/user_avatar_test.dart::读取失败回退文字，不显示破图
  - [X] pandora_actions/test/api_field/avatar_api_repository_test.dart::读取缓存、强制刷新与 404/403 回退为 null
  - [X] pandora_actions/test/api_field/avatar_api_repository_test.dart::网络/服务端失败继续抛错，不伪装成没有头像
  - [ ] 覆盖缺口：没有用真实网络/服务端 `AppFailure` 驱动 `UserAvatar` 回退；现有"网络/服务端失败"用例实际只注入 `AppFailure.server()`，并验证仓储层抛错和失败后再次读取会重试；也没有图片字节解码失败用例。
- Assertion scope: 通用读取异常（测试注入 `StateError('network')`）时组件回退姓名首字且无异常/破图；404/403 在仓储层回退 null；服务端 `AppFailure.server()` 在仓储层继续抛错；网络 `AppFailure` 与图片解码失败未测试，且未接到组件回退。
- Coverage note: 测试名中的"网络失败"未被实际注入，不要把 `AppFailure.server()` 或通用 `StateError` 外推为网络失败/解码失败已覆盖，也不要把仓储层抛错外推为 UI 已回退。

### Requirement: 我的、人员列表与详情复用统一头像

#### Scenario: 人员列表读取头像

- Test/check:
  - [X] pandora_actions/test/shared/people_lookup_avatar_test.dart::人员行复用认证头像；无图回退姓名首字
- Assertion scope: 人员列表行使用 `UserAvatar` 渲染真实头像；无头像时显示姓名首字文字回退。
- Coverage note: 该测试没有断言姓名、副标题或点击目标在头像替换后保持不变；场景 THEN 的这部分未覆盖。

#### Scenario: 人员详情读取头像

- Test/check:
  - [X] pandora_actions/test/field/person_calendar/person_detail_avatar_test.dart::人员详情已有头像槽使用统一头像组件并保留文字回退
  - [X] pandora_actions/test/field/person_calendar/person_detail_avatar_test.dart::人员详情从统一认证端口显示真实头像
- Assertion scope: 人员详情已有头像槽是 `UserAvatar`，注入统一头像仓储后显示真实图片；无头像时保留文字回退。

#### Scenario: 不可见人员不泄露头像

- Test/check:
  - [X] pandora_actions/test/api_field/avatar_api_repository_test.dart::读取缓存、强制刷新与 404/403 回退为 null
  - [X] pandora_actions/test/shared/user_avatar_test.dart::读取失败回退文字，不显示破图
  - [ ] 覆盖缺口：无权人员不显示他人头像的用例尚未创建。
- Assertion scope: 仓储层把 403 归为 null，组件层对读取失败显示文字回退、不显示破图；两者没有被同一个无权限人员页面用例串起来。
- Coverage note: `[ ]` 行是「不可见人员」页面级组合的覆盖缺口。

### Requirement: 头像选择入口可达与过程反馈

#### Scenario: 头像与按钮均可打开选图

- Test/check:
  - [X] pandora_actions/test/field/profile/profile_avatar_test.dart::头像本身是唯一入口并打开选图
  - [X] pandora_actions/test/shared/avatar_picker_test.dart::androidPhotoPickerAndGalleryOptions
- Assertion scope: 两处点击分别启动一次选择，显式按钮高度至少 48，未进入资料表单。Android 实现启用 `useAndroidPhotoPicker`；适配器真实调用 gallery、1024、质量 90 和关闭元数据并读回字节；非 Android 不改选择实现。
- Coverage note: 应用侧入口、适配器配置和参数可由测试证明；Android 系统窗口显示与旧系统回退仍需真机验收。

#### Scenario: 选择后自动上传并告知结果

- Test/check:
  - [X] pandora_actions/test/field/profile/profile_avatar_test.dart::概览现有头像直接选图并立即生效，不经过资料编辑表单
  - [X] pandora_actions/test/field/profile/profile_avatar_test.dart::上传中显示本地预览；失败后清预览并保留旧文字头像与重试
  - [X] pandora_actions/test/field/profile/profile_avatar_test.dart::上传进行中重复点击不发起第二次上传
- Assertion scope: 点击头像后 `picker.calls == 1`、`uploadAvatarCalls == 1`，上传期间显示「正在上传头像」与本地预览；成功后出现「头像已更新」且头像槽切换为新图字节；上传中再次点击不重复发起。

#### Scenario: 等待选择时防重与取消恢复

- Test/check:
  - [X] pandora_actions/test/field/profile/profile_avatar_test.dart::打开相册期间防重，取消后恢复且不上传
- Assertion scope: 等待选择时显示状态、两处入口禁用，快速重复点击只调用一次；取消无上传无错误，旧头像保持且可再次选择。

#### Scenario: 选图失败明确提示并可重试

- Test/check:
  - [X] pandora_actions/test/field/profile/profile_avatar_test.dart::选图失败按原因提示并可重试
- Assertion scope: 参数化权限、无系统处理程序、插件缺失、`no_valid_image_uri`、`already_active` 及其他平台异常的安全提示、恢复建议，旧头像不变，重试入口恢复可用。

#### Scenario: 上传失败保留旧头像并可重试

- Test/check:
  - [X] pandora_actions/test/field/profile/profile_avatar_test.dart::上传中显示本地预览；失败后清预览并保留旧文字头像与重试
  - [X] pandora_actions/test/field/profile/profile_avatar_controller_test.dart::服务端失败保留旧头像并暴露错误；预览不残留
  - [X] pandora_actions/test/field/profile/profile_avatar_test.dart::已有头像时上传失败：保留原头像图，不回退文字头像
- Assertion scope: 有旧头像时上传失败：仍显示旧头像图、不出现文字头像，出现错误文案与 `avatarRetry` 入口；无旧头像时清除本地预览、回到文字头像；控制器 `avatarPhase = failed`、`avatarRevision = 0`、`avatarPreview = null`。

#### Scenario: 过期选择不上传

- Test/check:
  - [X] pandora_actions/test/field/profile/profile_avatar_test.dart::staleSelectionIsDiscarded
- Assertion scope: 销毁或替换会话后完成选择/异常：无上传、无旧提示、无销毁后状态异常。

### Requirement: 退出后不能恢复原登录状态

#### Scenario: 进程重启保留登录

- Test/check:
  - [X] pandora_actions/test/core/auth/auth_session_controller_test.dart::本机有有效会话时恢复为已登录，且不发起任何后端请求
  - [ ] 覆盖缺口：访问凭据已到期时「用长期刷新凭据换取新的访问凭据并持久化」的重启分支无用例；现有恢复用例只覆盖凭据仍有效的直恢复路径。
- Assertion scope: 未退出时重启从安全存储恢复登录且不发后端请求；到期后经刷新凭据换新凭据的路径无自动化断言（实现见 `auth_session_controller.dart` 恢复流程人工复核）。

#### Scenario: 长时间关闭后仍保持登录

- Test/check:
  - [X] pandora_actions/test/core/auth/auth_session_controller_test.dart::会话已过期时清除本机记录并要求重新登录
  - [ ] 覆盖缺口：该用例覆盖的是「无刷新凭据的旧会话过期即清除」；持有长期刷新凭据、关闭超过访问凭据有效期后重开自动刷新并保持登录的路径无用例。
- Assertion scope: 无刷新凭据的会话过期按未登录处理；有刷新凭据时自动刷新保持登录、不把到期显示成退出登录的断言缺失。

#### Scenario: 重启后发现服务端已撤销

- Test/check:
  - [X] pandora_actions/test/core/auth/auth_session_controller_test.dart::401 清除本机会话
  - [X] pandora_server/src/com/pandora/server/services/AuthSessionService.java:225-260（源码人工复核，非自动化断言）：家族撤销判定使已撤销长期会话的刷新与后续访问都被拒绝
  - [ ] 覆盖缺口：客户端「重启后刷新被拒 → 清除本机凭据并显示登录页」的完整链路无用例；服务端刷新/家族撤销逻辑本身也无自动化用例（属 backend--user 侧缺口），前端 401 清除有控制器用例。
- Assertion scope: 凭据失效响应清除本机会话（前端）；服务端拒绝行为与重启串联链路未验证。

#### Scenario: 刷新结果无法确认

- Test/check:
  - [X] pandora_actions/test/core/auth/auth_session_controller_test.dart::网络故障时结论为不确定：不得当作已登出
  - [X] pandora_actions/test/core/auth/auth_session_controller_test.dart::网络或契约失败不会把用户登出
- Assertion scope: 网络、超时或契约失败时保留本机登录态并如实提示失败，不擅自清除凭据或宣称已退出，后续请求可重试。

### Requirement: 我的页提供客户列表入口

#### Scenario: 客户入口与五栏保持

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_navigation_test.dart::客户入口与五栏保持
- Assertion scope: 任一已登录在职用户从我的点击客户进入同一客户列表路由，由服务端决定可见集合；原五栏顺序和状态保留，不显示客户数、会员数等未授权摘要。

### Requirement: 我的页并排提供风格与明暗控制

#### Scenario: 并排按钮显示当前状态

- Test/check:
  - [x] pandora_actions/test/field/style/field_style_preference_test.dart::两个并排主题按钮显示当前状态
- Assertion scope: 拟建断言修改密码下方同一行存在两个 `Expanded` 包裹的 `PaperButton`，左侧显示“卡通主题”或“办公主题”，右侧显示“白天”或“夜间”；两者都有动态 `semanticHint`（切换到卡通/办公主题、切换到夜间/白天模式）；卡通风格下 `PaperButton.cartoon=true`，办公风格下为 false；页面不存在 `Switch`。

#### Scenario: 风格与明暗分别切换

- Test/check:
  - [x] pandora_actions/test/field/style/field_style_preference_test.dart::风格与明暗分别保存且互不覆盖
- Assertion scope: 拟建断言点击风格只改变 FieldVisualStyle，点击明暗只改变 VisualBrightness；两次写入命中不同存储键，任一操作不覆盖另一项。

#### Scenario: 保存失败按偏好提示

- Test/check:
  - [x] pandora_actions/test/field/style/field_style_preference_test.dart::主题保存失败按偏好提示与重试
- Assertion scope: 拟建断言风格保存失败只显示风格提示，明暗保存失败只显示明暗提示；重试只重写对应键，当前视觉和另一项偏好保持不变。

#### Scenario: 窄屏大字保留布局和业务状态

- Test/check:
  - [x] pandora_actions/test/field/style/field_style_preference_test.dart::320宽大字两个主题按钮可达且保留草稿
- Assertion scope: 拟建断言 320×844、1.5 倍文字下两个按钮均可点击、文字不溢出；不存在固定 `maxHeight`/`SizedBox(height: 40)` 导致文字被截断，卡通模式使用最小高度并允许自然增高；切换后路由、会话、日志草稿、已加载数据和业务请求次数不变。

#### Scenario: 保存期间不接受重复切换

- Test/check:
  - [x] pandora_actions/test/field/style/field_style_preference_test.dart::保存期间只锁对应主题按钮
- Assertion scope: 拟建断言保存中的按钮 `onPressed` 为 null，重复点击不增加对应存储写入；另一偏好按钮仍按自身状态可用，保存结束后恢复。
