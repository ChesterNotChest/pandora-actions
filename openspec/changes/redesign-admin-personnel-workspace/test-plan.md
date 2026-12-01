# Test Plan

本计划按场景记录测试映射；勾选表示已核对测试正文覆盖对应范围，不代表运行结果。未勾选项仍需补充证据。

## backend--user

### Requirement: 人员列表支持内容关键词搜索

#### Scenario: 姓名、登录名、电话分别命中
- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/UserSearchSqliteTest.java::keywordMatchesEachFieldAndDeduplicates
- Assertion scope: 输入：同一个关键词分别只出现在一名人员的姓名、登录名或电话号码中。断言：三类人员都出现在结果中，任一字面命中即可。

#### Scenario: 同一人员多字段命中只返回一次
- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/UserSearchSqliteTest.java::keywordMatchesEachFieldAndDeduplicates
- Assertion scope: 输入：同一人员的姓名和登录名都包含关键词。断言：该人员按 `userId` 去重后只出现一次。

#### Scenario: 关键词与状态和权限 AND
- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/UserSearchSqliteTest.java::keywordAndStatusAndPermissionAreAnded
- Assertion scope: 输入：请求同时给出关键词与状态，或操作者没有用户查看权限。断言：只返回同时满足状态与权限条件的人员；无查看权限时按既有权限失败处理，不从搜索接口泄露对象。

#### Scenario: 分页和 total 使用同一最终集合
- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/UserSearchSqliteTest.java::paginationAndTotalUseFinalDeduplicatedSet
- Assertion scope: 输入：同一关键词匹配多个人员并分页读取。断言：各页按既有稳定排序且不重不漏，`total` 等于最终集合数量，而不是某个字段的命中次数。

#### Scenario: 空关键词不限制内容
- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/UserSearchSqliteTest.java::blankKeywordDoesNotRestrictContent
- Assertion scope: 输入：`keyword` 缺省、为空串或仅含空白。断言：不施加内容限制，状态、权限与逻辑删除条件照常生效。

#### Scenario: 特殊字符按字面匹配
- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/UserSearchSqliteTest.java::specialCharactersAreLiteralInRealSql
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/UserTableQueryMysqlTest.java::columnSearchTreatsWildcardAndEscapeCharactersLiterally
- Assertion scope: 输入：`keyword` 包含 `%`、`_` 等字符。断言：只有字段中真实包含该字面字符的人员命中，不展开为通配符或正则。

#### Scenario: 不搜索密码、散列、认证信息与职位枚举
- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/UserSearchSqliteTest.java::undeclaredFieldsAreNotSearched
- Assertion scope: 输入：关键词只命中密码散列、令牌/认证信息或职位名，而姓名、登录名、电话均不含该词。断言：不返回任何人员，搜索字段不因这些未声明属性扩大。

### Requirement: 人员列表状态 ALL 使用统一查询

#### Scenario: 缺省仍只看在岗
- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/UserSearchSqliteTest.java::blankKeywordDoesNotRestrictContent
- Assertion scope: 输入：请求未给出 `status` 或给出空白。断言：按 `ENABLED` 读取，不因新增 `ALL` 改变既有默认。

#### Scenario: ALL 一次查询包含两种状态
- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/UserSearchSqliteTest.java::allStatusUsesOneUnifiedQuery
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/UserSearchSqliteTest.java::productionServiceCombinesFiltersAndRejectsInvalidQueries
- Assertion scope: 输入：请求 `status=ALL` 且同一关键词同时命中在岗与离职人员。断言：两类人员出现在同一分页结果中，按 `userId` 去重并统一排序，`total` 是该最终集合的数量。

#### Scenario: 非法状态被拒
- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/UserSearchSqliteTest.java::productionServiceCombinesFiltersAndRejectsInvalidQueries
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::invalidStatusIsRejectedBeforeSearch
- Assertion scope: 输入：请求 `status=ARCHIVED` 等未声明取值。断言：返回 `VALIDATION_FAILED` 并定位 `status`，不执行搜索、不返回部分结果。

### Requirement: 人员表格查询支持列筛选排序

#### Scenario: 组合过滤与稳定分页
- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/UserTableQueryMysqlTest.java::combinesLiteralFiltersAndCountsBeforeStablePagination
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/UserTableQueryMysqlTest.java::enumSelectionsAreOrWithinColumnAndAndAcrossColumns
- Assertion scope: 输入：同名同职位人员跨页，叠加列条件与 keyword 后按姓名排序。断言：结果为所有条件交集，页间不重不漏，count 同谓词且姓名同值按 userId 升序。

#### Scenario: 白名单与字面筛选
- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/UserControllerTest.java::invalidTableParametersAreRejectedBeforeQuery
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/UserTableQueryMysqlTest.java::columnSearchTreatsWildcardAndEscapeCharactersLiterally
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/UserSearchSqliteTest.java::productionServiceCombinesFiltersAndRejectsInvalidQueries
- Assertion scope: 输入：提交非法排序列、status 与 statuses 并存，或含百分号下划线的列筛选。断言：非法参数整次拒绝不拼 SQL；合法文本按字面处理，既有调用无新参仍 userId ASC。

## frontend--admin-personnel

### Requirement: 人员管理以列表形式呈现

#### Scenario: 列表形态
- Test/check:
  - [x] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::列表形态与状态呈现 管理员以列表看到人员、职位、电话、MBTI 与在职/已离职
  - [x] pandora_actions/test/admin/personnel/personnel_inline_edit_test.dart::切人前可取消或放弃草稿，右栏原位编辑
- Assertion scope: 输入：管理员进入人员管理。断言：人员以左表右详情呈现，点击不同员工行替换右栏；MBTI 只在详情出现。

### Requirement: 人员表单登记身份证号邮箱与生日

#### Scenario: 只读推导生日
- Test/check:
  - [x] pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart::合法身份证号实时推导生日，编辑表单没有独立日期控件
  - [x] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::完整生命周期：变更资料 留空电话/MBTI 清除，生日以身份证推导展示且不单独提交
  - [x] pandora_actions/test/api_admin/personnel/backend_personnel_repository_test.dart::roleReadOnly
- Assertion scope: 输入：管理员新建或编辑人员并填写合法身份证号。断言：表单显示推导生日，提交 payload 不包含 `birthday`，且没有独立日期控件。

#### Scenario: 留空提交
- Test/check:
  - [x] pandora_actions/test/api_admin/personnel/backend_personnel_repository_test.dart::新建时邮箱留空并省略生日、角色和归属
- Assertion scope: 输入：邮箱留空、身份证号合法并提交。断言：请求成功，邮箱为空，请求不包含 `birthday` 或角色/归属，也没有可独立留空或清除的生日输入项。

#### Scenario: 不提交生日
- Test/check:
  - [x] pandora_actions/test/api_admin/personnel/backend_personnel_repository_test.dart::affiliationReadOnlyAndOrgCommandEntry
  - [x] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::完整生命周期：变更资料 留空电话/MBTI 清除，生日以身份证推导展示且不单独提交
- Assertion scope: 输入：管理员保存人员资料。断言：请求不携带 `birthday`，旧后端生日字段即使存在也不作为写入或展示依据。

#### Scenario: 列表不出现身份证号
- Test/check:
  - [x] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::列表形态与状态呈现 管理员以列表看到人员、职位、电话、MBTI 与在职/已离职
- Assertion scope: 输入：打开人员列表。断言：列表行只有登录名、姓名、职位、电话与状态；MBTI 只在详情出现，不含身份证号；职位只读。

### Requirement: 人员页按用户上下文进入并刷新

#### Scenario: 从组织成员进入人员详情
- Test/check:
  - [x] pandora_actions/test/admin/organization/admin_membership_router_flow_test.dart::从组织成员进入人员页直接选中该成员
  - [x] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::人员详情部门与团队归属 singleAffiliationDetail
- Assertion scope: 输入：组织页携带用户标识进入人员页。断言：人员页直接打开该用户详情，而不是默认选中列表首行。

#### Scenario: 返回刷新
- Test/check:
  - [x] pandora_actions/test/admin/organization/admin_membership_router_flow_test.dart::组织人员上下文双向刷新
  - [x] pandora_actions/test/admin/organization/admin_membership_router_flow_test.dart::非详情入口从组织返回仍刷新当前人员
  - [x] pandora_actions/test/admin/organization/admin_membership_router_flow_test.dart::组织返回后可再次选择同人和不同人：侧栏
  - [x] pandora_actions/test/admin/organization/admin_membership_router_flow_test.dart::组织返回后可再次选择同人和不同人：系统返回
- Assertion scope: 输入：从人员详情进入组织页维护后返回。断言：左表与右栏重新读取最新事实，保留当前所选员工、筛选与排序；此后仍能点击任意员工切换详情，不存在旧弹窗打开锁。

### Requirement: 表头排序与多列筛选共同作用

#### Scenario: 多个筛选驻留
- Test/check:
  - [x] pandora_actions/test/admin/personnel/personnel_table_query_test.dart::多列筛选组合保留，超限输入不请求
- Assertion scope: 输入：同时选择员工、在职、姓名包含顾，再切电话排序。断言：三项过滤继续共同生效；表头保留激活标识和已选值，total 与结果一致。

#### Scenario: 筛选空结果失败和字面字符
- Test/check:
  - [x] pandora_actions/test/admin/personnel/personnel_table_query_test.dart::字面筛选空结果与失败分开，重试保留条件
  - [x] pandora_actions/test/api_admin/personnel/backend_personnel_repository_test.dart::特殊字符关键词只 trim 后按字面提交
- Assertion scope: 输入：搜索或列筛选含百分号、下划线后为空或读取失败。断言：字符按字面；成功空结果与失败分开，失败可重试且条件保留，不筛当前页冒充完整结果。

#### Scenario: 每列排序循环和组合过滤
- Test/check:
  - [x] pandora_actions/test/admin/personnel/personnel_table_query_test.dart::五列表头排序三态切换，其他条件驻留并回到首批
  - [x] pandora_actions/test/admin/personnel/personnel_table_query_test.dart::多列筛选组合保留，超限输入不请求
  - [x] pandora_actions/test/api_admin/personnel/backend_personnel_repository_test.dart::每个排序列和方向都准确传给服务端
- Assertion scope: 输入：依次对姓名、职位、登录名、电话、状态使用筛选和ASC→DESC→默认排序，同列选择两个职位或状态并叠加其它列。断言：五列均有可操作筛选及小三角；请求准确对应各列参数和三态排序，同列多选OR、跨列及搜索AND，切排序保留所有筛选，条件变化回第一页且total与服务端集合一致。

### Requirement: 上方动作与原字段编辑

#### Scenario: 资料原位切换与取消
- Test/check:
  - [x] pandora_actions/test/admin/personnel/personnel_inline_edit_test.dart::切人前可取消或放弃草稿，右栏原位编辑
  - [x] pandora_actions/test/admin/personnel/personnel_inline_edit_test.dart::原位保存提交资料并保留详情
  - [x] pandora_actions/test/api_admin/personnel/backend_personnel_repository_test.dart::affiliationReadOnlyAndOrgCommandEntry
- Assertion scope: 输入：点击资料编辑、填写后取消，再编辑保存。断言：仅合法可写字段原位置变化；取消恢复服务器事实；保存仍不提交生日、角色、部门、团队或密码。

#### Scenario: 输入边界不请求且动作靠上
- Test/check:
  - [x] pandora_actions/test/admin/personnel/personnel_inline_edit_test.dart::原位编辑非法输入显示字段错误且不发送更新
  - [x] pandora_actions/test/admin/personnel/personnel_inline_edit_test.dart::切人前可取消或放弃草稿，右栏原位编辑
  - [x] pandora_actions/test/admin/personnel/personnel_inline_edit_test.dart::合同扩展入口仅在注入实现并获权限时出现，返回保留当前人员
- Assertion scope: 输入：姓名输入 33 码点、非法手机号或 129 码点邮箱后保存。断言：对应字段就近提示并阻止请求；资料编辑、管理合同插槽、密码和人事动作位于右栏上方。

### Requirement: 详情选择与跳转生命周期分离

#### Scenario: 三种返回后继续选人
- Test/check:
  - [x] pandora_actions/test/admin/organization/admin_membership_router_flow_test.dart::组织人员上下文双向刷新
  - [x] pandora_actions/test/admin/organization/admin_membership_router_flow_test.dart::组织返回后可再次选择同人和不同人：侧栏
  - [x] pandora_actions/test/admin/organization/admin_membership_router_flow_test.dart::组织返回后可再次选择同人和不同人：系统返回
  - [x] pandora_actions/test/admin/organization/personnel_browser_history_test.py::native_history_returns
- Assertion scope: 输入：从某员工详情进入组织页，分别用返回按钮、侧栏或浏览器返回，再点原员工和另一员工。断言：均正确显示相应右栏；不遗留浮层、防重标记或旧响应。
- Coverage note: 原生浏览器脚本构建 personnel_browser_history_app.dart 测试入口，注入合成仓储但使用 production bindings/GoRouter；以浏览器后退、前进及真实界面事件验证刷新、查询驻留与切人。该入口不被生产引用。

#### Scenario: 窄视口键盘与凭据保持
- Test/check:
  - [x] pandora_actions/test/admin/personnel/personnel_inline_edit_test.dart::键盘 Enter 与空格选择人员行
  - [x] pandora_actions/test/admin/personnel/personnel_inline_edit_test.dart::窄窗两倍字级可到达右栏并一次性交付密码
  - [x] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::列表形态与状态呈现 管理员以列表看到人员、职位、电话、MBTI 与在职/已离职
- Assertion scope: 输入：在窄窗、两倍字级下用键盘选行并新建人员或重置密码。断言：可滚动到达两栏内容及上方动作；一次性凭据流程仍独立，列不泄露身份证或密码。

### Requirement: 表顶常驻行与轻搜索布局

#### Scenario: 常驻同行和旧区块清退
- Test/check:
  - [x] pandora_actions/test/admin/personnel/personnel_inline_edit_test.dart::根人员在 1200.0 宽两倍字级下同一行
  - [x] pandora_actions/test/admin/personnel/personnel_inline_edit_test.dart::根人员在 960.0 宽两倍字级下同一行
  - [x] pandora_actions/test/admin/personnel/personnel_inline_edit_test.dart::根人员在 800.0 宽两倍字级下同一行
- Assertion scope: 输入：在1200、960、800宽及两倍字级查看多名根人员。断言：根人员同一行且溢出可横滚，轻搜索/加号同行，无旧筛选区、MBTI列或查看按钮。

#### Scenario: 查询输入上限不请求
- Test/check:
  - [x] pandora_actions/test/admin/personnel/personnel_inline_edit_test.dart::搜索超限时显示错误并保持已生效查询
  - [x] pandora_actions/test/admin/personnel/personnel_table_query_test.dart::多列筛选组合保留，超限输入不请求
- Assertion scope: 输入：分别输入搜索129、姓名33、登录名65、电话33码点并提交。断言：各字段旁提示上限，查询API调用次数不增加，已生效其它列过滤不清除。

## frontend--admin-shell（用户本轮明确追加）

### Requirement: 工作区准备完成前隐藏左侧栏目

#### Scenario: 准备期间与完成后的栏目可见性
- Test/check:
  - [x] pandora_actions/test/admin/loading/admin_workspace_gate_test.dart::businessBuilderNotCalledBeforeReady
- Assertion scope: 准备完成前无 AdminNavRail、无导航项和业务内容；完成后导航与原目标人员页同时出现。

#### Scenario: 失败重试与未知深链
- Test/check:
  - [x] pandora_actions/test/admin/loading/admin_workspace_gate_test.dart::failureShowsRetryAndResumes
  - [x] pandora_actions/test/admin/loading/admin_workspace_gate_test.dart::unknownRouteHidesNavigationUntilReady
- Assertion scope: 失败时栏目隐藏而重试可操作；重试完成后显示栏目；未知深链准备期间同样无栏目，完成后显示未找到并保留路径。

## 用户 2026-12-01 追加视觉调整

以下映射只覆盖机械布局及交互；四张标注图的留白、颜色与字号最终效果由用户本机审核。

## frontend--admin-personnel

### Requirement: 人员面板留白与动作间距

#### Scenario: 根人员与双栏内容对齐
- Test/check:
  - [x] pandora_actions/test/admin/personnel/admin_personnel_responsive_test.dart::800×600、2 倍字号：搜索与筛选重排，不横向溢出
  - [x] pandora_actions/test/admin/personnel/personnel_inline_edit_test.dart::切人前可取消或放弃草稿，右栏原位编辑
- Assertion scope: 既有窄屏、放大字号和原位编辑交互回归覆盖可达性；不以这些断言宣称像素留白和色值已经用户认可。
- Coverage note: 人员白色标签、卡内边距及按钮间距等待用户查看本机页面确认。

## frontend--admin-home

### Requirement: 绿墙及范围展示尺寸

#### Scenario: 绿墙与范围在卡内展示
- Test/check:
  - [x] pandora_actions/test/admin/home/admin_home_page_test.dart::桌面首页绿墙填充剩余空间且页面不纵向滚动
  - [x] pandora_actions/test/admin/home/admin_home_page_test.dart::窄屏放大字号仍可读且不溢出
- Assertion scope: 桌面内容不溢出且卡片占据剩余空间，窄屏放大字号仍可读；具体视觉位置和字号由本机页面审核补足。
- Coverage note: 网格及统计范围相对蓝框的视觉效果等待用户确认。

## frontend--admin-operation-audit

### Requirement: 紧凑单行筛选和日志记录

#### Scenario: 筛选与日志行压缩展示
- Test/check:
  - [x] pandora_actions/test/admin/audit/admin_audit_responsive_layout_test.dart::referencePageWidthKeepsAllFiltersAndButtonsOnOneRow
  - [x] pandora_actions/test/admin/audit/admin_audit_responsive_layout_test.dart::narrowLargeTextKeepsSingleRowAndScrollsToActions
  - [x] pandora_actions/test/admin/audit/admin_audit_page_test.dart::failureKeepsFiltersAndShowsRetry
  - [x] pandora_actions/test/admin/audit/admin_audit_page_test.dart::pageSizeAutomaticallyFitsViewport
- Assertion scope: 九项同一行、容器与控件紧凑且互不重叠，日期文字完整；窄屏放大字号可横向滚动到按钮；失败保留条件，条数按窗口自动适配。
- Coverage note: 宽表断言同时覆盖姓名括号展示、目标右侧触发标签同行，以及状态、详情和行高；最终视觉效果待用户本机审核。

#### Scenario: 不同目标长度的触发标记列左对齐
- Test/check:
  - [x] pandora_actions/test/admin/audit/admin_audit_responsive_layout_test.dart::triggerTagsShareColumnAcrossDifferentTargetLengths
- Assertion scope: 不同长度目标编号在两种桌面宽度及放大字级下，标记左边界一致，位于目标右侧且同行，无布局溢出。
- Coverage note: 不新增框线通过实现差异及本机截图检查，视觉效果等待用户审核。

## frontend--admin-organization

### Requirement: 组织分区底色标识

#### Scenario: 组织各分区可辨识
- Test/check:
  - [x] pandora_actions/test/admin/organization/organization_dense_tabs_test.dart::收起的部门目录接收普通成员并刷新真实快照
- Assertion scope: 收起组织仍可拖入成员并刷新，底色修改不改变该交互。
- Coverage note: 根人员、收起组织与用户池底色层次等待用户本机审核。

## frontend--admin-shell

### Requirement: 紧凑管理页面标题

#### Scenario: 标题区域压缩
- Test/check:
  - [x] pandora_actions/test/admin/shell/admin_shell_layout_test.dart::工作区按视觉基线保留 24 边距并公布自身矩形
  - [x] pandora_actions/test/admin/shell/admin_shell_layout_test.dart::文字放大后工作区仍可用且无溢出异常
- Assertion scope: 内容上边距从旧基线压缩，保持工作区矩形约定及放大文字后的可用性。
- Coverage note: 全部页面标题与下方内容的实际视觉效果等待用户本机审核。

## frontend--admin-operation-audit

### Requirement: 首屏分页与独立操作统计

#### Scenario: 首屏可见页脚与统计入口
- Test/check:
  - [x] pandora_actions/test/admin/audit/audit_viewport_paging_test.dart::firstScreenPagerAndStatsHeadingAt1284.0
  - [x] pandora_actions/test/admin/audit/audit_viewport_paging_test.dart::firstScreenPagerAndStatsHeadingAt1050.0
  - [x] pandora_actions/test/admin/audit/audit_viewport_paging_test.dart::firstScreenPagerAndStatsHeadingAt320.0
  - [x] pandora_actions/test/admin/audit/audit_viewport_paging_test.dart::viewportResizeAndJumpPreserveAppliedConditions
- Assertion scope: 首屏按钮和统计标题在视口内，实际行数等于请求size，条目内部无纵向Scrollable，页数按431条与size计算；窗口容量变化保留筛选与逻辑位置。
- Coverage note: 独立圆角卡及右侧按钮边界、间距等待用户本机视觉审核。

#### Scenario: 输入页码跳转并验证范围
- Test/check:
  - [x] pandora_actions/test/admin/audit/audit_viewport_paging_test.dart::pageJumpValidatesRangeAndUsesServerPaging
  - [x] pandora_actions/test/admin/audit/audit_viewport_paging_test.dart::viewportResizeAndJumpPreserveAppliedConditions
- Assertion scope: 0、越界、小数、文本不请求并提示；合法输入跳到服务端指定页，保留已应用条件并显示正确页码。

### Requirement: 已知日志动作的中文映射

#### Scenario: 现有动作码完整映射
- Test/check:
  - [x] pandora_actions/test/admin/audit/audit_viewport_paging_test.dart::allBackendActionCodesHaveFrontendLabels
- Assertion scope: 读取现有服务端动作枚举，对每个动作断言存在前端中文标签，人员复职显示复职人员。

## frontend--admin-personnel

### Requirement: 人员条目横向分隔

#### Scenario: 相邻人员条目分隔
- Test/check:
  - [x] pandora_actions/test/admin/personnel/personnel_inline_edit_test.dart::键盘 Enter 与空格选择人员行
- Assertion scope: 人员条目补分隔线后原键盘选择仍可用。
- Coverage note: 细横线的视觉效果由本机人员页截图及用户审核确认。

## frontend--admin-shell

### Requirement: 管理端品牌首字母大写

#### Scenario: 品牌字样展示
- Test/check:
  - [x] pandora_actions/test/admin/shell/admin_shell_layout_test.dart::七条业务路由都渲染在同一个外壳里
- Assertion scope: 各业务路由实际构建的外壳均包含首字母大写的 Pandora 品牌文字。
- Coverage note: 本机脚本及截图作为交付验收辅助，不代替用户最终视觉审核。

## frontend--admin-home

### Requirement: 首页绿墙内容填充卡片

#### Scenario: 宽屏绿墙随卡片放大
- Test/check:
  - [x] pandora_actions/test/admin/home/admin_home_page_test.dart::桌面首页绿墙填充剩余空间且页面不纵向滚动
  - [x] pandora_actions/test/admin/home/admin_home_page_test.dart::窄屏放大字号仍可读且不溢出
  - [x] pandora_actions/test/admin/ui_audit/home_refresh_intrinsic_test.dart::刷新中保留旧值、显示刷新反馈且等高布局不崩溃
- Assertion scope: 桌面固定高度、窄屏和放大字号不溢出，刷新旧数据可用且无布局异常。
- Coverage note: 卡内填充、放大尺寸及留白由本机截图和用户审核确认。

## frontend--admin-operation-audit

### Requirement: 放大操作统计汇总卡

#### Scenario: 汇总卡扩大并对齐
- Test/check:
  - [x] pandora_actions/test/admin/audit/admin_audit_stats_test.dart::renders52WeeksWithMonthAndWeekdayLabels
  - [x] pandora_actions/test/admin/audit/admin_audit_stats_test.dart::wallTotalsAre52WeekAndSeparateFromListTotal
  - [x] pandora_actions/test/admin/audit/admin_audit_stats_test.dart::narrowWebScrollsWallWithoutShrinkingCells
- Assertion scope: 放大汇总后52周格子、准确数值和窄屏可达性保留。
- Coverage note: 蓝色卡宽高、顶部对齐和字号由本机截图及用户审核确认。
