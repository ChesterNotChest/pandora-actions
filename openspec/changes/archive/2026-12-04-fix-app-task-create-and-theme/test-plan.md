# Test Plan

<!-- Mapping only. New/changed tests are planned and remain unchecked until created and their assertions are reviewed. -->

## frontend--field-task-detail

### Requirement: 任务的可见属性

#### Scenario: 查看一个任务

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::名称、进度、详情、关联人、截止时间在场；不出现优先级/紧急程度/职称/百分比
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::当前负责人只读与操作边界
- Assertion scope: 详情页不出现 `所属部门` 文本、不出现裸部门 ID `10`；名称、进度、详情、关联人、截止时间、创建人/负责人照常显示。

#### Scenario: 部门负责人经锚点打开非关联任务

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskPermissionTest.java::personAndDepartmentAnchorUnion
- Assertion scope: 既有服务端用例验证部门组织锚点允许读取该部门任务；详情前端不因可读而出现编辑入口。

#### Scenario: 时间精确到时分

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::名称、进度、详情、关联人、截止时间在场；不出现优先级/紧急程度/职称/百分比
- Assertion scope: 既有断言开始/截止显示 `YYYY.MM.DD 周X HH:mm`，不降为日粒度。

#### Scenario: 全天任务不显示时分

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::全天任务：详情只显示日期，编辑复用日期入口并保留标记
- Assertion scope: 既有断言全天详情只显示日期，不出现 `HH:mm`，完成时间仍显示完整时分。

### Requirement: 新建任务选择固定所属部门

#### Scenario: 普通创建人使用本人部门

- Test/check:
  - [X] pandora_actions/test/field/navigation/task_create_entry_gate_test.dart::有部门普通用户点击入口进入创建页并复用部门事实
  - [X] pandora_actions/test/field/task_detail/task_create_page_test.dart::普通创建人部门只读且随创建提交，不能选择负责人
  - [X] pandora_actions/test/api_field/task_detail_api_test.dart::普通创建上下文使用当前部门，候选池人员没有创建资格
- Assertion scope: 入口用例断言点击页眉“新建任务”后进入创建页，部门只读显示“研发部”，且只复用入口已读取的创建上下文；页面用例断言草稿 departmentId=10 且不出现负责人选择，API 用例断言响应负责人为创建人。

#### Scenario: 顶层创建人显式选择

- Test/check:
  - [X] pandora_actions/test/field/navigation/task_create_entry_gate_test.dart::创始人点击入口进入创建页并保留部门选择器
  - [X] pandora_actions/test/field/task_detail/task_create_page_test.dart::顶层创建人必须显式选择部门，不自动选择第一项
  - [X] pandora_actions/test/api_field/task_detail_api_test.dart::创始人与管理员加载有效部门所有页但不自动选中
- Assertion scope: 入口用例断言创始人点击入口可进入创建页且存在 `task-create-department`；页面用例断言未选择直接提交显示“请选择所属部门”且不发请求，选择产品部后以 departmentId=20 创建。

#### Scenario: 无部门普通人员不能提交

- Test/check:
  - [X] pandora_actions/test/field/navigation/task_create_entry_gate_test.dart::普通无部门用户点击新建任务入口提示原文且不导航
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::unaffiliatedEmployeeCannotCreateOrDispatchWithSuppliedDepartment
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskDepartmentEligibilitySqliteTest.java::createAndDispatchRejectInvalidDepartmentWithoutWrites
- Assertion scope: 入口用例断言点击后显示原文“当前不属于任何部门”，路由仍为视图页，未构建 `FieldTaskCreatePage`，`calls` 为空；服务端既有用例断言直接提交有效 `departmentId` 仍返回 `VALIDATION_FAILED(departmentId)`，任务与关联无写入。
- Coverage note: 旧的“进入页面后点击创建提示无部门”用例已删除，不再作为覆盖。

#### Scenario: 无部门直接路由不显示表单

- Test/check:
  - [X] pandora_actions/test/field/navigation/task_create_entry_gate_test.dart::直接访问新建任务路由时无部门不显示表单
- Assertion scope: 直接 `router.go('/task/new')` 后显示同一原文和返回动作，不构建创建表单/部门选择器，不调用 create。

#### Scenario: 读取中与读取失败不当作无部门

- Test/check:
  - [X] pandora_actions/test/field/navigation/task_create_entry_gate_test.dart::入口读取中不判定无部门且不重复导航
  - [X] pandora_actions/test/field/navigation/task_create_entry_gate_test.dart::入口读取失败提示失败且不进入创建页
  - [X] pandora_actions/test/field/navigation/task_create_entry_gate_test.dart::直接路由读取失败可重试
- Assertion scope: 入口用例断言读取挂起期间不出现无部门原文且路由不变，重复点击不产生第二次读取/导航；失败时只显示“所属部门读取失败，请重试。”、不进入创建页、不发 create；直接路由失败显示重试，重试成功后按真实部门构建表单；部门读取中/失败均不显示无部门原文。

#### Scenario: 旧负责人或部门载荷拒绝

- Test/check:
  - [X] pandora_actions/test/api_field/task_detail_api_test.dart::创建只提交显式部门且不提交任务负责人或旧归属字段
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskWriteValidationHttpTest.java::legacyOwnerAndDepartmentFieldsRejected
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::createRejectsResponsibleAndLegacyAffiliationFieldsBeforeService
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskDepartmentEligibilitySqliteTest.java::createAndDispatchRejectInvalidDepartmentWithoutWrites
  - [x] pandora_actions/test/field/task_detail/task_create_page_test.dart::部门字段错误显示并保留草稿
- Assertion scope: 客户端只带显式 departmentId=20，body 不含 responsibleUserId、responsible_user_id、creatorId、deptId、teamId，POST 只发生一次；服务端创建提交旧 owner/creator/responsible 字段时整单 400 `VALIDATION_FAILED`、字段定位且不触发任务写入；普通人员提交不同部门同样拒绝且无半写；页面 400 字段错误映射到部门位置并保留草稿。

#### Scenario: 不调用旧归属接口

- Test/check:
  - [x] pandora_actions/test/field/task_detail/task_create_page_test.dart::创建与关联人候选不调用旧归属接口
- Assertion scope: 拟建断言新建任务、关联人候选与提交期间不请求 `/api/user-departments`、`/api/users/{userId}/teams` 或团队关系写接口；只调用任务、用户和当前新契约。
- Coverage note: 目前没有直接扫描该页面旧接口调用的断言，需新增。

### Requirement: 新建任务可选关联本人授权客户

#### Scenario: 空选择和零候选可创建

- Test/check:
  - [x] pandora_actions/test/field/task_detail/task_create_page_test.dart::零候选客户仍可创建
- Assertion scope: 拟建断言客户选择器空态显示“暂无可选客户”或等价真实空状态；不选客户仍可提交，创建请求的 customerIds 为空或缺省，任务创建成功。

#### Scenario: 只出现本人有效授权客户

- Test/check:
  - [x] pandora_actions/test/field/task_detail/task_create_page_test.dart::创始人客户候选不出现全量客户
  - [x] pandora_actions/test/api_field/customer_api_repository_test.dart::创建前候选只按本人 customer_user 查询
  - [x] pandora_server/src/com/pandora/server/tests/CustomerTaskTest/CustomerTaskMysqlTest.java::创建前候选只含本人授权
- Assertion scope: 拟建断言普通员工和创始人候选都只包含本人有效 customer_user 关系中的客户，不包含全量目录、组织范围或客户管理范围客户；repository 调用的 URL 是无 taskId 的创建前候选端点。
- Coverage note: 后端用例与服务端批次/创建事务分开，未创建前均为待办。

#### Scenario: 多选随创建一次提交

- Test/check:
  - [x] pandora_actions/test/field/task_detail/task_create_page_test.dart::多选客户随创建请求一次提交
  - [x] pandora_actions/test/api_field/task_detail_api_test.dart::创建请求携带 customerIds 且不补发绑定
- Assertion scope: 拟建断言已选两个客户以 chip 显示并可移除；提交请求一次携带去重后的 customerIds，创建成功后不调用 bindTaskCustomer 或创建后客户绑定接口。

#### Scenario: 授权撤销整单失败并保留草稿

- Test/check:
  - [x] pandora_actions/test/field/task_detail/task_create_page_test.dart::客户授权撤销时整单失败保留草稿
  - [x] pandora_server/src/com/pandora/server/tests/CustomerTaskTest/TaskCreateCustomerTransactionMysqlTest.java::任一客户无权整单回滚
- Assertion scope: 拟建断言页面收到 `VALIDATION_FAILED(customerIds)` 后保留名称、详情、关联人、初始标签和已选客户，显示客户字段错误且不显示创建成功；后端断言任务、关联、标签和 customer_task 全部不存在。

#### Scenario: 候选读取失败仍可无客户创建

- Test/check:
  - [x] pandora_actions/test/field/task_detail/task_create_page_test.dart::客户候选失败仍可无客户创建
- Assertion scope: 拟建断言候选接口失败显示独立失败与重试，不显示“暂无客户”；用户不选客户仍能提交，创建请求不携带 customerIds，任务创建不被阻断。

#### Scenario: 候选搜索与分页边界

- Test/check:
  - [x] pandora_actions/test/api_field/customer_api_repository_test.dart::创建前候选分页、排序与128码点
  - [x] pandora_actions/test/field/task_detail/task_customer_picker_test.dart::候选第二页失败保留并切条件丢弃旧响应
- Assertion scope: 拟建断言候选按名称 ASC、id ASC 分页，第二页失败保留已有项并可重试；128 码点 trim 后查询，129 码点不请求且保留输入与已选客户；切搜索后旧页响应不混入。

## backend--task

### Requirement: 创建任务可原子写入客户关联

#### Scenario: 合法客户随创建一次写入

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/CustomerTaskTest/TaskCreateCustomerTransactionMysqlTest.java::合法客户随创建写入
- Assertion scope: 拟建断言同一事务内生成 task、task_user、tag_target 和 customer_task；创建响应后详情可读到客户；外部没有创建后绑定调用。

#### Scenario: 空或缺省客户不建立关系

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/CustomerTaskTest/TaskCreateCustomerTransactionMysqlTest.java::空数组或缺省 customerIds 不建关系
  - [x] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::创建请求解析可选 customerIds
- Assertion scope: 拟建断言省略和 `[]` 都创建成功且 customer_task 计数为 0；请求解析不把可选字段误判为必填。

#### Scenario: 仅重复标识去重后建立一条

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/CustomerTaskTest/TaskCreateCustomerTransactionMysqlTest.java::重复customerIds去重后写一条
- Assertion scope: 拟建断言 `[5,5]` 去重为 `[5]`，创建成功后 customer_task 恰有一条 customer_id=5，不出现 0 条或 2 条。

#### Scenario: 混合重复标识保序去重

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/CustomerTaskTest/TaskCreateCustomerTransactionMysqlTest.java::混合customerIds按首次出现保序
- Assertion scope: 拟建断言 `[5,6,5,7]` 按首次出现去重为 `[5,6,7]`，建立三条关系；不按数值排序、不重复写客户 5。

#### Scenario: 任一客户无权时整单回滚

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/CustomerTaskTest/TaskCreateCustomerTransactionMysqlTest.java::任一客户无权整单回滚
  - [x] pandora_server/src/com/pandora/server/tests/CustomerTaskTest/TaskCreateCustomerTransactionMysqlTest.java::预检后撤销并发返回客户字段错误
- Assertion scope: 拟建断言一个无权/不存在客户使请求返回 `VALIDATION_FAILED(customerIds)`，任务、关联、初始标签和 customer_task 均无记录，审核/通知事实也不产生；预检通过后并发撤销授权的迟到路径仍在锁内返回同一字段错误，不回 403/404 或成功。

#### Scenario: 任务 edit 失败不伪装成客户错误

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/CustomerTaskTest/TaskCreateCustomerTransactionMysqlTest.java::任务edit冲突保持状态冲突
- Assertion scope: 拟建断言客户授权均有效但创建事务内 task edit 复核失败时返回既有状态冲突/权限错误，`error.fields.customerIds` 不存在，任务与客户关系均回滚。

#### Scenario: 创始人也不扩大客户范围

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/CustomerTaskTest/TaskCreateCustomerTransactionMysqlTest.java::创始人不能使用全量客户
- Assertion scope: 拟建断言创始人提交本人 customer_user 外的客户时整次创建失败，不因客户管理权限、组织范围或客户目录可见性获得例外。

#### Scenario: 客户写入不触发重审或通知

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/CustomerTaskTest/TaskCreateCustomerTransactionMysqlTest.java::客户写入不改变审核与通知
- Assertion scope: 拟建断言创建后的任务状态、负责人、审核轮次和通知数量与不带客户的合法创建一致；客户关系本身不追加审核、验收或客户通知。

## backend--customer-task

### Requirement: 创建任务前候选只取本人客户授权

#### Scenario: 创始人只得到本人关联客户

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/CustomerTaskTest/CustomerTaskHttpTest.java::创建前候选创始人只含本人授权
  - [x] pandora_server/src/com/pandora/server/tests/CustomerTaskTest/CustomerTaskMysqlTest.java::创建前候选只含本人授权
- Assertion scope: 拟建断言创始人查询创建前候选只返回其本人有效 customer_user 客户，不返回全量客户或客户管理范围客户。

#### Scenario: 普通创建人只得到本人关联客户

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/CustomerTaskTest/CustomerTaskMysqlTest.java::创建前候选只含本人授权
- Assertion scope: 拟建断言普通创建人只得到本人有效 customer_user 客户，不因组织层级、任务审核资格或客户管理权限扩大。

#### Scenario: 无创建资格不返回候选

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/CustomerTaskTest/CustomerTaskHttpTest.java::创建前候选无创建资格返回403
- Assertion scope: 拟建断言无有效部门普通人员及其他无 task create 资格者调用候选端点返回 403，正文不含客户名称、总数或其他摘要。

#### Scenario: 分页、排序与关键词边界

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/CustomerTaskTest/CustomerTaskMysqlTest.java::创建前候选分页排序与关键词边界
- Assertion scope: 拟建断言同名客户跨页按名称 ASC、id ASC 稳定补序，total 与授权集合一致；128 码点可查询，129 码点返回 `VALIDATION_FAILED(keyword)` 且不执行候选查询。

#### Scenario: 候选查询无写入

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/CustomerTaskTest/CustomerTaskMysqlTest.java::创建前候选不写关系
- Assertion scope: 拟建断言读取/翻页候选前后 customer_task、任务、客户和授权事实不变，也不产生审核或客户通知。

## frontend--field-profile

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

## standard--frontend-visual-style

### Requirement: 员工端风格由程序统一配置

#### Scenario: 配置选择新旧风格

- Test/check:
  - [x] pandora_actions/test/field/style/field_style_preference_test.dart::缺省classic与cheerful启动使用同一主题源
- Assertion scope: 拟建分别以缺省、classic、cheerful 启动员工端，断言各自实际 `MaterialApp` 主题外观/主题源正确；缺省与 cheerful 使用新外观，classic 使用完整旧外观，三者均可重复启动。
- Coverage note: 现有 `本机主题优先级恢复与无效存储回退` 只验证 controller 存储恢复/回退，不启动 FieldApp，不能作为本场景已确认覆盖。

#### Scenario: 运行时切换保留业务状态

- Test/check:
  - [x] pandora_actions/test/field/style/field_style_preference_test.dart::两个并排主题按钮切换保留日志草稿与路由
- Assertion scope: 拟建断言切换风格后路由、会话、日志草稿、已加载数据和业务请求次数不变；`GoRouter` 与页面 State 保持同一实例。

#### Scenario: 无效配置明确失败

- Test/check:
  - [x] pandora_actions/test/field/style/field_style_preference_test.dart::非法PANDORA_FIELD_STYLE启动明确失败
- Assertion scope: 拟建使用未识别 `PANDORA_FIELD_STYLE` 启动员工端，断言启动阶段抛出/显示明确配置错误，不静默回退或进入混合风格页面。
- Coverage note: 现有存储回退测试不覆盖构建配置解析，不能替代本场景。

#### Scenario: 我的页原地切换主题

- Test/check:
  - [x] pandora_actions/test/field/style/field_style_preference_test.dart::我的页风格按钮原地切换并保留业务状态
- Assertion scope: 拟建断言点击风格按钮后全员工端切换，文案更新；不进入子页面，不触发重复保存；320 宽、大字和深浅色下可操作。

#### Scenario: 本机偏好恢复

- Test/check:
  - [x] pandora_actions/test/field/style/field_style_preference_test.dart::生产默认根等待恢复并沿用保存的风格
- Assertion scope: 拟建断言启动等待风格与明暗恢复；重新创建应用或换账号登录后沿用已保存风格；管理端不读取风格键。

#### Scenario: 主题保存异常与重复操作

- Test/check:
  - [x] pandora_actions/test/field/style/field_style_preference_test.dart::保存期间禁止重复切换风格且失败可重试
- Assertion scope: 拟建断言保存期间风格按钮不接受重复切换；写入失败保留当前视觉并显示“仅本次生效”及重试；重试只保存风格，不改认证或业务数据。

### Requirement: 两端明暗偏好可显式覆盖系统并独立保存

#### Scenario: 无显式偏好跟随系统

- Test/check:
  - [x] pandora_actions/test/core/theme/visual_brightness_test.dart::无偏好跟随系统
  - [x] pandora_actions/test/field/style/field_style_preference_test.dart::系统明暗变化保留员工端路由与草稿
- Assertion scope: 拟建断言默认值为 system，`themeMode` 为 ThemeMode.system；系统浅深变化只影响解析结果，不写存储键；员工端页面随系统切换且当前路由、会话与未保存草稿保持。
- Coverage note: Web 管理端半边由 C 的 `admin_app_font_theme_test.dart`/`admin_shell_theme_test.dart` 计划测试承担；A 不实现 Web。

#### Scenario: 显式白天与夜间持久保存

- Test/check:
  - [x] pandora_actions/test/core/theme/visual_brightness_test.dart::显式白天夜间持久化
- Assertion scope: 拟建断言选择白天/夜间后分别写入 brightnessKey；重建 controller 调用 restore 恢复最新显式值，不被系统亮度覆盖。

#### Scenario: 风格与明暗互不覆盖

- Test/check:
  - [x] pandora_actions/test/core/theme/visual_brightness_test.dart::风格与明暗使用独立键
- Assertion scope: 拟建断言风格写入只改 visual_style 键，明暗写入只改 brightness 键；先后切换后两个值都保持最新，互不清空。

#### Scenario: 明暗切换保留业务状态

- Test/check:
  - [x] pandora_actions/test/field/style/field_style_preference_test.dart::明暗切换保留日志草稿与路由
- Assertion scope: 拟建断言切换明暗后当前路由、会话、日志草稿、已加载数据、滚动位置不变，不新增认证或业务请求。

#### Scenario: 明暗存储失败可重试

- Test/check:
  - [x] pandora_actions/test/core/theme/visual_brightness_test.dart::明暗读取失败回退系统保存失败可重试
- Assertion scope: 拟建断言读取失败回退 system 并给出存储警告；写入失败保持当前明暗，重试只写 brightnessKey，不触碰风格键或认证。
