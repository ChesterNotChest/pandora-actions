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
  - [X] pandora_actions/test/admin/audit/admin_audit_controller_test.dart::applyFiltersThenPageKeepsConditions
- Assertion scope: 应用后第一页读取，翻页携带同条件，按服务端顺序展示，不重复页。

#### Scenario: 非法日期区间

- Test/check:
  - [X] pandora_actions/test/admin/audit/admin_audit_controller_test.dart::rejectsPartialReversedOrOver31DayRange
- Assertion scope: 只填一端、逆序、超过 31 日即就地提示，不发请求。

#### Scenario: 重置筛选

- Test/check:
  - [X] pandora_actions/test/admin/audit/admin_audit_controller_test.dart::resetRestoresSevenDaysAndAllFilters
- Assertion scope: 恢复最近七个业务日、空关键词、全部动作/目标/结果，从第一页读取。

#### Scenario: 按结果筛选

- Test/check:
  - [X] pandora_actions/test/admin/audit/admin_audit_controller_test.dart::resultFilterMapsToOptionalSuccessAndResetsPage
- Assertion scope: 全部省略 `success`，成功发送 `success=true`，失败发送 `success=false`；应用结果筛选回第一页并保留其他条件。

#### Scenario: 切换每页条数

- Test/check:
  - [X] pandora_actions/test/admin/audit/admin_audit_controller_test.dart::pageSizeChangeKeepsFiltersAndRequestsFirstPage
  - [X] pandora_actions/test/admin/audit/admin_audit_page_test.dart::pageSizeSelectorOffers20_50_100
- Assertion scope: 切换 20/50/100 时保留筛选、请求 `page=0`、新 size 生效，后续翻页沿用，末页仍由服务端 `last` 判定。

#### Scenario: 紧凑筛选保留应用语义

- Test/check:
  - [X] pandora_actions/test/admin/audit/admin_audit_page_test.dart::filtersShowFullDatesAndKeepExplicitApplyAt$width
- Assertion scope: 宽屏筛选压缩为单行/自然换行，仍保留“应用筛选/重置”，不变成选择即查；窄屏不裁掉筛选字段。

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
- Assertion scope: 52 列×7 行、周一开始含本周；月份标签与周一/三/五标签存在；未来日期不渲染格子。

#### Scenario: 颜色分级与空/失败/混合

- Test/check:
  - [X] pandora_actions/test/admin/audit/admin_audit_stats_test.dart::mapsSuccessFailureEmptyAndMixedCellStyles
- Assertion scope: 空日 #f0f0f0；成功绿四级、失败红四级；同日成功+失败为红/绿斜线；级别按当日计数/最大值分四档；失败/空日不显示绿色。

#### Scenario: tooltip 与读屏语义

- Test/check:
  - [X] pandora_actions/test/admin/audit/admin_audit_stats_test.dart::tooltipAndSemanticsExposeCounts
- Assertion scope: tooltip/读屏包含业务日期、成功数、失败数、总数、状态；图例为无操作/成功/失败/好坏参半；不出现“服务器存活/运行状态”措辞。

#### Scenario: 宽屏布局与窄 Web 滚动

- Test/check:
  - [X] pandora_actions/test/admin/audit/admin_audit_stats_test.dart::wideLayoutKeepsWallAndSummarySideBySide
  - [X] pandora_actions/test/admin/audit/admin_audit_stats_test.dart::narrowWebScrollsWallWithoutShrinkingCells
- Assertion scope: 宽屏墙与汇总并排；窄 Web 墙横向滚动，格子尺寸不压缩/不换行，图例仍可读。

#### Scenario: 汇总与列表总数分开

- Test/check:
  - [X] pandora_actions/test/admin/audit/admin_audit_stats_test.dart::wallTotalsAre52WeekAndSeparateFromListTotal
- Assertion scope: 墙汇总标注最近52周总操作/成功/失败；列表总数标注当前筛选范围；墙不随列表筛选/分页改变。

#### Scenario: 日格不联动列表

- Test/check:
  - [X] pandora_actions/test/admin/audit/admin_audit_stats_test.dart::dayCellDoesNotChangeListFilters
- Assertion scope: 点击日格不改变列表筛选/页码、不导航；日格仅展示与 tooltip/读屏。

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
  - [X] pandora_actions/test/admin/audit/admin_audit_stats_test.dart::renders52WeeksWithMonthAndWeekdayLabels
  - [X] pandora_actions/test/admin/audit/admin_audit_stats_test.dart::wallTotalsAre52WeekAndSeparateFromListTotal
  - [X] pandora_actions/test/admin/audit/admin_audit_stats_test.dart::narrowWebScrollsWallWithoutShrinkingCells
- Assertion scope: 放大汇总后 52 周格子、准确数值和窄屏可达性保留。
- Coverage note: 蓝色卡宽高、顶部对齐和字号由本机截图及用户审核确认。
