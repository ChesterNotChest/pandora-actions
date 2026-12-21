# frontend--admin-operation-audit Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 管理端提供只读系统日志入口

#### Scenario: 管理员打开系统日志

- Test/check:
  - [X] pandora_actions/test/admin/audit/admin_audit_page_test.dart::adminRouteShowsSystemLogListNotRuntimeFacts
  - [X] pandora_actions/test/admin/shell/admin_nav_test.dart::systemGroupContainsOnlySystemLog
- Assertion scope: `/audit` 显示“系统日志”和筛选/列表，不含平台/构建/渲染器；系统分组只保留系统日志入口，不再混入系统信息。

#### Scenario: 非管理员被拒绝

- Test/check:
  - [X] pandora_actions/test/admin/audit/admin_audit_page_test.dart::forbiddenClearsRowsTotalAndLoading
- Assertion scope: 403 时只显示无权限与返回入口，旧账号/旧查询行、总数、加载态消失。

#### Scenario: 页面只读

- Test/check:
  - [X] pandora_actions/test/admin/audit/admin_audit_page_test.dart::systemLogPageHasNoEditDeleteClearOrExportActions
- Assertion scope: 页面无编辑、删除、清空、导出动作，数据不能客户端改写；展开/复制是只读，不是写入动作。

#### Scenario: 仅 Web 管理端提供入口

- Test/check:
  - [X] pandora_actions/test/admin/shell/admin_nav_test.dart::systemGroupContainsOnlySystemLog
- Assertion scope: Web 管理端仅在管理员导航出现“系统日志”；APP 不新增审计页面/入口，员工端原日历与日志补写入口不变。
- Coverage note: 现有 admin 导航测试只覆盖 Web 管理端入口；APP 入口缺失是客户端范围约束，不新增 APP 测试，也不改员工端业务。

### Requirement: 系统日志筛选与分页使用服务端结果

#### Scenario: 应用筛选与翻页

- Test/check:
  - [X] pandora_actions/test/admin/audit/admin_audit_responsive_layout_test.dart::应用筛选与翻页
- Assertion scope: 合法输入后核对请求带相同条件、稳定顺序和连续页无重复遗漏。

#### Scenario: 非法日期区间

- Test/check:
  - [X] pandora_actions/test/admin/audit/admin_audit_responsive_layout_test.dart::非法日期区间
- Assertion scope: 单端、逆序和超过 31 日逐项验证原位提示和不发请求。

#### Scenario: 重置筛选

- Test/check:
  - [X] pandora_actions/test/admin/audit/admin_audit_responsive_layout_test.dart::重置筛选
- Assertion scope: 检查最近七个业务日、空关键词、全部选项、保持当前容量和请求第一页。

#### Scenario: 按结果筛选

- Test/check:
  - [X] pandora_actions/test/admin/audit/admin_audit_responsive_layout_test.dart::按结果筛选
- Assertion scope: 分别断言 success 省略、true、false，无 onlyFailed，保留其他条件从第一页读。

#### Scenario: 切换每页条数

- Test/check:
  - [X] pandora_actions/test/admin/audit/admin_audit_responsive_layout_test.dart::切换每页条数
- Assertion scope: 从零基页 3 容量 20 改为容量 50 请求页 1，沿用筛选，翻页仍为 50，last 截止。验证容量上下限 1 和 100。

#### Scenario: 紧凑筛选保留应用语义

- Test/check:
  - [X] pandora_actions/test/admin/audit/admin_audit_responsive_layout_test.dart::紧凑筛选保留应用语义
- Assertion scope: 宽屏同排，窄屏可访问全部条件，选择不立即查询，应用及重置可用。

### Requirement: 系统日志页面呈现真实加载空态与失败态

#### Scenario: 空结果

- Test/check:
  - [X] pandora_actions/test/admin/audit/admin_audit_page_test.dart::emptyResultIsNotPermissionOrFailure
- Assertion scope: 空态显示，筛选仍可用，不出现占位记录或错误。

#### Scenario: 查询失败

- Test/check:
  - [X] pandora_actions/test/admin/audit/admin_audit_page_test.dart::failureKeepsFiltersAndShowsRetry
- Assertion scope: 可重试失败态，保留条件，不用旧结果冒充当前结果。

#### Scenario: 快速切换筛选

- Test/check:
  - [X] pandora_actions/test/admin/audit/admin_audit_controller_test.dart::staleResponseCannotOverwriteCurrentFilter
- Assertion scope: 旧响应不覆盖当前筛选、分页位置和结果；结果/页大小切换沿用同一 generation 保护。

### Requirement: 系统日志列表显示结果并提供安全详情

#### Scenario: 展示一条密码重置日志

- Test/check:
  - [X] pandora_actions/test/admin/audit/admin_audit_redaction_test.dart::passwordResetRowShowsNoSecret
- Assertion scope: 只显示操作者、USER_PASSWORD_RESET、目标人员 id、结果与时刻；详情只显示 credentialReset 等安全布尔，无新密码/提示/凭据。

#### Scenario: 展示关联目标

- Test/check:
  - [X] pandora_actions/test/admin/audit/admin_audit_page_test.dart::relatedTypeAndIdAreRenderedForMembershipTagAndComment
- Assertion scope: 部门/团队成员、标签关系、评论记录分别显示 related_type/related_id；详情可有界显示白名单标签名/摘要，但不内联成员 PII 或评论全文。

#### Scenario: 失败记录显示结果与原因

- Test/check:
  - [X] pandora_actions/test/admin/audit/admin_audit_detail_test.dart::failureRowShowsSafeCodeAndReason
- Assertion scope: 列表显示失败结果；展开详情显示稳定 errorCode/安全 errorReason 与可用详情，不显示 SQL/堆栈/内部异常原文。

#### Scenario: 动作图标与结果列保留文字语义

- Test/check:
  - [X] pandora_actions/test/admin/audit/admin_audit_page_test.dart::resultColumnAndActionIconKeepTextSemantics
- Assertion scope: 成功/失败结果列可见；动作有图标/语义色但文字名称仍存在，颜色不是唯一语义。

#### Scenario: 展开安全详情

- Test/check:
  - [ ] 现有 `expandedDetailRendersBeforeAndAfterJsonTrees` 断言的行为与主规格相反，不能作为本场景覆盖
- Assertion scope: 主规格要求展开详情不出现前后差异；现有实现与测试会渲染 before/after JSON 树。
- Coverage note: **规格与实现冲突，待产品确认**。`admin_audit_detail_test.dart::expandedDetailRendersBeforeAndAfterJsonTrees` 明确断言 `audit-json-tree-before/after` 与字段值存在，与本场景「不出现前后差异或原始载荷」相反；本 PR 不改实现、不改主规格，只把该场景标为未覆盖。

#### Scenario: 复制脱敏记录

- Test/check:
  - [X] pandora_actions/test/admin/audit/admin_audit_detail_test.dart::copyProducesRedactedJsonSnapshotText
- Assertion scope: 剪贴板得到脱敏后的结构化字段文本（含 `"name"`/`"status"` 等字段名与安全值），不含 `requestBody`/`responseBody`/`password`/`token` 等原始载荷与敏感字段。
- Coverage note: 测试断言的是白名单字段文本，不校验完整长正文的截断。

#### Scenario: 列表无敏感载荷

- Test/check:
  - [X] pandora_actions/test/admin/audit/admin_audit_redaction_test.dart::listAndExpandSurfacesHaveNoSensitiveFields
- Assertion scope: 列表与展开详情无密码、token、证件、电话、原始请求/响应、前后差异、完整长正文或自由文本载荷；结构化详情只显示白名单字段与截断提示。

#### Scenario: 详情截断提示

- Test/check:
  - [X] pandora_actions/test/admin/audit/admin_audit_detail_test.dart::truncationMarkersAreVisibleForBothSnapshots
- Assertion scope: 服务端 `detailsTruncated`/entry `truncated` 为真时页面显示明确截断提示，不把截断内容伪装成完整记录。

### Requirement: 系统日志页面提供最近52周操作结果热力图

#### Scenario: 52周网格与标签

- Test/check:
  - [X] pandora_actions/test/admin/audit/admin_audit_stats_test.dart::renders52WeeksWithMonthAndWeekdayLabels
- Assertion scope: 检查热力图为 52 列×7 行、周一开始并含本周；显示月份标签与周一/三/五标签，未来日期不渲染格子

#### Scenario: 颜色分级与空/失败/混合

- Test/check:
  - [X] pandora_actions/test/admin/audit/admin_audit_stats_test.dart::mapsSuccessFailureEmptyAndMixedCellStyles
- Assertion scope: 检查分别显示中性灰、绿色四级、红色四级、红/绿斜线混合；级别按当日计数相对最大值分四级，不把空日或失败日显示为绿色

#### Scenario: tooltip 与读屏语义

- Test/check:
  - [X] pandora_actions/test/admin/audit/admin_audit_stats_test.dart::tooltipAndSemanticsExposeCounts
- Assertion scope: 检查文案包含业务日期、成功数、失败数、总数和状态（无操作/成功/失败/好坏参半）；不把绿/红说成服务器存活或运行状态

#### Scenario: 宽屏布局与窄 Web 滚动

- Test/check:
  - [X] pandora_actions/test/admin/audit/admin_audit_stats_test.dart::wideLayoutKeepsWallAndSummarySideBySide
  - [X] pandora_actions/test/admin/audit/admin_audit_stats_test.dart::narrowWebScrollsWallWithoutShrinkingCells
  - [X] pandora_actions/test/admin/audit/admin_audit_responsive_layout_test.dart::桌面首屏可见分页并向下滚动查看独立统计
- Assertion scope: 检查统计卡独立位于列表下方，首屏可见统计标题和分页，宽屏墙与汇总并排；窄 Web 墙横向滚动且格子不压缩、不换行，图例仍可读

#### Scenario: 汇总与列表总数分开

- Test/check:
  - [X] pandora_actions/test/admin/audit/admin_audit_stats_test.dart::wallTotalsAre52WeekAndSeparateFromListTotal
- Assertion scope: 检查墙汇总仍标注“最近52周”总量，列表总数标注当前筛选范围；两者不混用，墙不随列表筛选/分页改变

#### Scenario: 日格不联动列表

- Test/check:
  - [X] pandora_actions/test/admin/audit/admin_audit_stats_test.dart::dayCellDoesNotChangeListFilters
- Assertion scope: 检查不改变列表筛选/页码，不导航到新路由；日格仅用于展示与 tooltip/读屏（参考交互无日格点击）

### Requirement: 热力图加载、失败与权限状态

#### Scenario: 加载中不显示绿墙

- Test/check:
  - [X] pandora_actions/test/admin/audit/admin_audit_stats_test.dart::loadingUsesNeutralSkeletonNotGreenWall
- Assertion scope: 统计加载显示中性骨架/占位，不显示绿/红日格或旧墙。

#### Scenario: 全零空统计

- Test/check:
  - [X] pandora_actions/test/admin/audit/admin_audit_stats_test.dart::zeroWindowShowsGrayWallAndZeroTotals
- Assertion scope: 52 周全零显示全灰墙与 0 汇总，不显示错误/无权限，不伪造绿色格。

#### Scenario: 统计失败可重试不静默绿墙

- Test/check:
  - [X] pandora_actions/test/admin/audit/admin_audit_stats_test.dart::statsFailureShowsRetryAndNoWall
- Assertion scope: 统计超时/500 显示可重试错误，不显示绿墙/旧墙；列表已加载结果不被清空或伪造。

#### Scenario: 统计403无权限

- Test/check:
  - [X] pandora_actions/test/admin/audit/admin_audit_stats_test.dart::statsForbiddenDeniesPageAndClearsWall
- Assertion scope: stats 403 进入无权限态并清空旧墙/旧总数；不显示空墙或绿墙。

#### Scenario: 统计与列表独立状态

- Test/check:
  - [X] pandora_actions/test/admin/audit/admin_audit_stats_test.dart::statsFailureKeepsListStateAndViceVersa
- Assertion scope: 列表成功/统计失败、统计成功/列表失败分别如实呈现；统计失败不改列表，列表失败不伪造统计；APP 不新增审计入口。

### Requirement: 紧凑单行筛选和日志记录

#### Scenario: 筛选与日志行压缩展示

- Test/check:
  - [X] pandora_actions/test/admin/audit/admin_audit_responsive_layout_test.dart::referencePageWidthKeepsAllFiltersAndButtonsOnOneRow
  - [X] pandora_actions/test/admin/audit/admin_audit_responsive_layout_test.dart::narrowLargeTextKeepsSingleRowAndScrollsToActions
  - [X] pandora_actions/test/admin/audit/admin_audit_page_test.dart::failureKeepsFiltersAndShowsRetry
  - [X] pandora_actions/test/admin/audit/admin_audit_page_test.dart::pageSizeAutomaticallyFitsViewport
- Assertion scope: 九项同一行、容器与控件紧凑且互不重叠，日期文字完整；窄屏放大字号可横向滚动到按钮；失败保留条件，条数按窗口自动适配。
- Coverage note: 宽表断言同时覆盖姓名括号展示、目标右侧触发标签同行，以及状态、详情和行高；最终视觉效果待用户本机审核。

#### Scenario: 不同目标长度的触发标记列左对齐

- Test/check:
  - [X] pandora_actions/test/admin/audit/admin_audit_responsive_layout_test.dart::triggerTagsShareColumnAcrossDifferentTargetLengths
- Assertion scope: 不同长度目标编号在两种桌面宽度及放大字级下，标记左边界一致，位于目标右侧且同行，无布局溢出。
- Coverage note: 不新增框线通过实现差异及本机截图检查，视觉效果等待用户审核。

### Requirement: 首屏分页与独立操作统计

#### Scenario: 首屏可见页脚与统计入口

- Test/check:
  - [X] pandora_actions/test/admin/audit/audit_viewport_paging_test.dart::firstScreenPagerAndStatsHeadingAt1284.0
  - [X] pandora_actions/test/admin/audit/audit_viewport_paging_test.dart::firstScreenPagerAndStatsHeadingAt1050.0
  - [X] pandora_actions/test/admin/audit/audit_viewport_paging_test.dart::firstScreenPagerAndStatsHeadingAt320.0
  - [X] pandora_actions/test/admin/audit/audit_viewport_paging_test.dart::viewportResizeAndJumpPreserveAppliedConditions
- Assertion scope: 首屏按钮和统计标题在视口内，实际行数等于请求 size，条目内部无纵向 Scrollable，页数按 431 条与 size 计算；窗口容量变化保留筛选与逻辑位置。
- Coverage note: 独立圆角卡及右侧按钮边界、间距等待用户本机视觉审核。

#### Scenario: 输入页码跳转并验证范围

- Test/check:
  - [X] pandora_actions/test/admin/audit/audit_viewport_paging_test.dart::pageJumpValidatesRangeAndUsesServerPaging
  - [X] pandora_actions/test/admin/audit/audit_viewport_paging_test.dart::viewportResizeAndJumpPreserveAppliedConditions
- Assertion scope: 0、越界、小数、文本不请求并提示；合法输入跳到服务端指定页，保留已应用条件并显示正确页码。

### Requirement: 已知日志动作的中文映射

#### Scenario: 现有动作码完整映射

- Test/check:
  - [x] `pandora_actions/test/admin/audit/audit_models_test.dart::CUSTOMER_IMPORT与历史会员标签`
  - [x] pandora_actions/test/admin/audit/audit_models_test.dart::CUSTOMER_MEMBERSHIP_ADD_REMOVE标签与旧合同动作不存在
- Assertion scope: CUSTOMER_IMPORT 显示“客户批量导入”；历史 CUSTOMER_MEMBERSHIP_ADD/REMOVE/MEMBERSHIP_* 标签仍只读显示；USER_RESTORE 仍显示复职人员，未知码原样；无可执行会员写动作。

#### Scenario: 批量导入动作可筛选

- Test/check:
  - [x] `pandora_actions/test/admin/audit/admin_audit_controller_test.dart::批量导入动作筛选与空目标展示`
- Assertion scope: 选择客户批量导入只查 CUSTOMER_IMPORT；空 targetId 不渲染伪造客户/批次链接，计数摘要可读。

### Requirement: 放大操作统计汇总卡

#### Scenario: 汇总卡扩大并对齐

- Test/check:
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_regression_test.dart::汇总卡扩大并对齐
- Assertion scope: 测量统计卡右侧中性汇总区不小于现有宽高、顶部与墙对齐、标题和汇总字号保留放大档位，深色角色不变，窄屏堆叠无溢出且数字完整。

### Requirement: 日志详情使用可理解的文字与差异标记

#### Scenario: 字段新增、删除和修改

- Test/check:
  - [X] pandora_actions/test/admin/audit/admin_audit_detail_test.dart::字段新增、删除和修改
- Assertion scope: 比较前后快照中对象、数组与标量，核对增删标识、变化颜色和不变值，检查嵌套字段名以及空对象、空数组变化标记。
- Coverage note: 检查可比较的安全快照。

#### Scenario: 部分或缺失快照

- Test/check:
  - [X] pandora_actions/test/admin/audit/admin_audit_detail_test.dart::truncationMarkersAreVisibleForBothSnapshots
  - [X] pandora_actions/test/admin/audit/admin_audit_detail_test.dart::triggerOperationShowsBadgeAndEmptyAfterState
- Assertion scope: 截断与缺失快照显示提示，无虚假增删。
- Coverage note: 使用截断和触发式动作夹具，两例均核对无虚假增删。

#### Scenario: 同页查看与切换日志

- Test/check:
  - [X] pandora_actions/test/admin/audit/admin_audit_responsive_layout_test.dart::同页查看与切换日志
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_regression_test.dart::展开日志
- Assertion scope: 验证宽屏右侧独立滚动、切换记录更新和关闭前后列表滚动位置一致，无额外请求或详情弹窗。窄屏原位返回保留条件页码，筛选、翻页或失权时清除旧详情。
- Coverage note: 06 采集右侧打开状态，另测窄屏返回。

#### Scenario: 安全快照字段中文释义

- Test/check:
  - [X] pandora_actions/test/admin/audit/admin_audit_detail_test.dart::安全快照字段中文释义
  - [X] pandora_actions/test/admin/audit/admin_audit_detail_test.dart::copyProducesRedactedJsonSnapshotText
- Assertion scope: 对照后端快照键集合，核对中文释义、嵌套、未知键、原值、空值与复制文本，字段释义不改变差异标记，不追加网络查询。
- Coverage note: 仅解释安全字段，不改变复制协议。
