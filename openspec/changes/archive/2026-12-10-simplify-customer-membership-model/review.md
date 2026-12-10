# Plan Review

## Review Record

- Change: simplify-customer-membership-model
- Reviewer: 同一非作者独立 review 会话复审（复用旧 change 的独立审查身份；未调用子代理）
- Access: 只读主规格、proposal、全部 delta、design、test-plan 与旧 `add-customer-excel-import` 只读原文；本文件及 `import-customers-from-excel/review.md` 是本次授权写入
- Reviewed plan: proposal.md、specs/**/spec.md（9 个 delta，26 个场景）、design.md、test-plan.md（31 个 check）；旧 `add-customer-excel-import` 仅作行为/场景/断言归属比对
- Scope basis: 旧计划 55 场景/58 check 已只读比对；A 承接原客户字段、投影、退役、审计、role、common、frontend detail/list，并新增 `backend--customer-user` 旧会员列表表述清退（3 个场景）。B 承接 sourceOrderAt、导入、审计导入和标签/视觉；A 不实现导入或 sourceOrderAt。当前 A/B 合计 60 场景（A26+B34，含两处共享场景）、65 check，全部为 `[ ]`。
- Validation: `openspec validate "simplify-customer-membership-model" --type change --strict --no-interactive` 通过；未执行代码测试，不按未实现判失败。
- Invalidation scope: 任何 requirement、scenario、design 决策、场景映射、test/check locator、Assertion scope 或 Coverage note 的语义变化都会使本结论失效；重算 checkbox（断言未变）或外部运行/日志变化不使本结论失效。
- Scope limit: planning only；不审实现、任务完成、测试执行或归档就绪性；tasks 尚不存在。

## Findings

### Blocking

None.

### Non-blocking

None.

## Verdict

VERDICT: APPROVE

## 用户补充：会员身份派生（2026-12-10）

- 用户明确会员身份只按到期日判断，四项授权 bool 保持独立。计划现已明确空日期或早于业务当天为非会员，当天及之后为会员，不新增独立会员身份字段或开关。
- 上述 APPROVE 对应原已审计划；本次补充涉及字段语义及断言范围，实施前复核该增量。


## 用户补充：新增统计查看开关（2026-12-10）

- 用户确认保留原会员权益分组，仅增加活动参与次数和未中奖次数两个查看开关；合计六项，沿用现有客户授权弹窗，不采用逐字段选人或共享标签条。
- 新增开关在 customer_user 存储，原有和新增关系均默认 false；两个统计不再是默认可见基本字段，列表、搜索和详情按对应开关裁剪。
- 本次增量同步到 proposal、design、delta、tasks 和 test-plan；原审查记录保留，当前增量待独立复审后实施。

## 增量计划复审：会员身份与六项授权（独立复审）

### Review Record

- Change: simplify-customer-membership-model
- Reviewer: 独立计划审查会话（非计划作者；只读仓库；仅本文件可写；未运行产品测试/CICD）
- Access: 只读 proposal、全部 9 份 delta、design、test-plan、tasks 与相关主规格/源码；本文件追加，不覆盖历史
- Reviewed plan: proposal.md、specs/**/spec.md（9 个 delta，36 个 ADDED/MODIFIED 场景）、design.md、test-plan.md（36 个场景、44 个 check）；tasks.md 仅作衔接核对
- Validation: `openspec validate "simplify-customer-membership-model" --type change --strict --no-interactive` 通过；未运行产品测试/CICD；未改动独立 picker 面包屑/task_overview 样式及其主规格
- Invalidation scope: 任何 requirement、scenario、design 决策、场景映射、test/check locator、Assertion scope 或 Coverage note 的语义变化均使本结论失效；仅重算未变断言的 checkbox 不失效
- Scope limit: planning only；不审实现、任务完成、测试执行或归档就绪性

### Findings

#### Blocking

1. `specs/backend--role-permission/spec.md:12` 与同文件 `:21` 自相矛盾：前者写“本规格 SHALL 只登记 cust（客户）”，后者写“本规格 SHALL 登记 ectr（劳动合同）”，两句不可能同时成立；`:16` 的场景也只覆盖 cust。
   - 明确改法：将 `:12` 改为“本增量／客户权限矩阵只登记 cust（客户）”，保留 `:21` 的 ectr 登记；不要把“只登记”写成整个规格的范围。

2. 金额边界在 API 与 APP 之间不一致：`specs/backend--customer/spec.md:7` 只写“最多 16 位整数和 2 位小数”，没有“非负”；`specs/frontend--field-customer-list/spec.md:31` 与 `specs/frontend--field-customer-detail/spec.md:21` 要求“金额非负”，却只限制 2 位小数、未限制 16 位整数。结果是负金额可绕过 APP 直写 API，17 位整数会被 APP 判为合法后由 API 拒绝；`test-plan.md:11` 只断言字符串金额，`test-plan.md:215` 只测负金额/2 位小数，未覆盖 16 位整数上限。
   - 明确改法：backend added requirement/scenario 与 `tasks.md:14` 明确“非负且最多 16 位整数 + 2 位小数”，backend 测试补负金额与 17 位整数拒绝；两个 frontend 边界要求与 `test-plan.md:215` 增加“最多 16 位整数”，测试补 16 位合法/17 位拒绝。若金额契约确为 JSON 十进制字符串，也应在 backend added requirement 或 design 明确，否则 `test-plan.md:11` 的“字符串精确返回”是额外假设。

3. 会员身份派生缺少可执行的业务日时钟和可见状态：`design.md:43`、`specs/frontend--field-customer-detail/spec.md:51,56`、`tasks.md:24` 要求按“业务当天/当前业务日期”判断会员/非会员，但没有说明业务日期来源；现有 `field_customer_detail_page.dart`、`customer_detail_controller.dart` 没有注入 `BusinessTime` 或 clock，`customer_route_pages.dart:268` 也未传入。`test-plan.md:181` 又要求“固定业务日期……断言前两者为非会员、后两者为会员”，却没有可固定的时钟，也没有规定页面上哪个可见元素承载“会员/非会员”，因此该断言不可复现/不可验证。
   - 明确改法：在 design 与 `frontend--field-customer-detail` 明确使用现有 `BusinessTime`（`PANDORA_TIME_ZONE`，默认 `+08:00`）作为业务日口径，并给详情页/controller 注入 clock（由路由从 `FieldPageDependencies` 传入），测试固定该时钟；同时新增一条展示要求（例如详情基础信息中“会员身份：会员/非会员”，仅 `can_view_membership=true` 时展示），或删掉页面级会员/非会员断言、改为纯派生函数测试。`test-plan.md:181` 的 Assertion scope 随之落到具体可见元素/固定日期。

4. `specs/backend--customer/spec.md:12` 的 THEN 含“空日期、昨日为非会员，今日、明日为会员”，但 `test-plan.md:11` 的后端断言只覆盖日期值、过期可读、无身份字段，`test-plan.md:12` 的 Coverage note 未说明该部分由 APP 测试覆盖。按审查规则，这是未声明的 partial THEN。
   - 明确改法：在该场景的 Coverage note 明确“会员/非会员派生由 `frontend--field-customer-detail` 的固定业务日测试覆盖；backend 只存/返回日期且不新增身份 bool”，或补一个后端固定业务日的派生断言/纯函数测试。

#### Non-blocking

1. `specs/frontend--field-customer-list/spec.md:7,12` 要求列表提供“客户资料手工维护入口/动作”，但当前 `field_customer_list_page.dart:36-52` 只有新建客户和会员目录，编辑在详情页；`tasks.md:23` 只写“保留”，没有定义入口形态，`test-plan.md:199` 却断言“有新建/资料维护”。请明确是“点击客户行进入详情维护”（并在测试中断言），还是新增列表编辑按钮（并补 task）；否则“动作”不可验证，B 的“保留资料维护”断言也没有落点。

2. 任务内客户投影未交代：`tasks.md:16` 只要求共用有效授权谓词，`tasks.md:19` 只列授权 DTO；而 `CustomerOperations.project`（`CustomerOperations.java:219-222`）仍使用只含四 bool 的 `CustomerUserGrantSnapshot`。若客户详情新增两个统计而 `project` 不同步，任务内客户摘要会偏离其“与客户详情同一组键和字段裁剪”的注释。请明确任务内客户摘要是否展示两个统计：若展示，扩展 snapshot 与任务测试；若不展示，在 backend--customer 要求或 design 写明该例外。

3. `openspec/specs/backend--customer-user/spec.md:50` 的“物理删除范围 MUST NOT 扩至客户、任务关联、会员或通知”仍是旧会员模型文案，delta 未修改；会员表退役后“会员”没有删除对象。建议在 `backend--customer-user` delta 或同步主规格的 follow-up 中改为“客户会员字段”或删去“会员”，避免主规格残留旧模型表述。

## Verdict

VERDICT: REVISE

## 修正复核：关闭上一轮问题（独立复审）

### Review Record

- Scope: 仅复核上一轮 4 项 Blocking 与 3 项 Non-blocking 的修正，不重做全量计划审计
- Reviewed: 当前 proposal、9 份 delta、design、test-plan、tasks（36 个 ADDED/MODIFIED 场景，46 个 check）
- Validation: `openspec validate "simplify-customer-membership-model" --type change --strict --no-interactive` 通过；未运行产品测试/CICD；不按尚未实现判错
- Invalidation scope: 本轮修正内容若再发生 requirement、scenario、design 决策、场景映射、test/check locator、Assertion scope 或 Coverage note 的语义变化，本结论失效

### 修正核对

- **Blocking 1（role 范围）已关闭**：`specs/backend--role-permission/spec.md:12` 已限定为“本客户权限矩阵增量 SHALL 只登记 cust”，`:21` 仍登记 ectr，两句不再冲突。
- **Blocking 2（金额边界）已关闭**：`specs/backend--customer/spec.md:7,12` 已明确非负 JSON 十进制字符串、16 位整数/2 位小数及拒绝行为；两个前端 delta 已补“16 位整数”上限；`tasks.md:14,25` 与 `test-plan.md:11,217` 均覆盖 16 位合法、17 位/负数/超 2 位小数拒绝。前后端口径一致，不再有负金额或 17 位整数的 API/APP 分歧。
- **Blocking 3（会员身份时钟/展示）已关闭**：`design.md:44` 明确 `BusinessTime.today(clock)` 取业务日、模型 `isMemberOn(业务日期)` 纯派生；`frontend--field-customer-detail/spec.md:51` 明确当前页面不新增身份行，只保留日期/金额可见性；`test-plan.md:182-183` 用固定 clock 的纯派生测试覆盖空/昨日/今日/明日，`tasks.md:24` 同步。没有残留的页面时钟或身份展示断言。
- **Blocking 4（后端身份场景映射）已关闭**：`test-plan.md:12` 已明确身份派生边界由 `frontend--field-customer-detail` 的固定业务日纯派生测试覆盖，后端只存/返回 DATE；partial THEN 已被显式说明。
- **Non-blocking 1（列表维护入口）已关闭**：`frontend--field-customer-list/spec.md:7,12`、`design.md:48`、`tasks.md:23`、`test-plan.md:201` 均明确点击客户行进入详情后原位编辑，不再要求列表独立编辑按钮。
- **Non-blocking 2（任务内客户投影）已关闭**：`backend--customer/spec.md:18`、`design.md:45`、`tasks.md:15` 明确扩展 `CustomerUserGrantSnapshot`、仓储标量查询和 `CustomerOperations.project`，与客户详情同六项字段组；`test-plan.md:41-42` 增加 `CustomerTaskMysqlTest::任务内客户六项权限裁剪`，并保留任务查看 + 有效客户关系的双侧前提。未发现新的权限扩权矛盾。
- **Non-blocking 3（主规格旧“会员”文案）已关闭**：`tasks.md:44` 明确同步主规格时将“自动到期清理的窄删除”中的“会员”改为“客户会员字段”，仅清退文案，原三场景和清理行为保持。

### Findings

#### Blocking

None.

#### Non-blocking

- 可选 traceability 补强：`tasks.md:15,24,27` 的验证清单尚未点名新增的 `CustomerTaskMysqlTest::任务内客户六项权限裁剪`、`customer_detail_page_test.dart::会员身份只按固定业务日派生` 以及两个统计 HTTP 测试的 locator；`test-plan.md` 已给出这些 locator，5.1 全量回归也会执行。若要求 task 到 test 的逐条追溯，可把 locator 补进相应任务的验证列表；这不是行为或规格矛盾，不阻塞。

## Verdict

VERDICT: APPROVE

## 实现走审（父代理，2026-12-10）

### Review Record

- 对象：`feat/simplify-customer-membership-model` 当前工作区；基线 `origin/dev` 为 `afc8bd83`。实现由 DSH 完成，父代理核对源码、迁移、契约、测试、渲染及完成状态。
- 范围：本 change 全部九份 delta、design、tasks 和 test-plan；12 项 ADDED/MODIFIED requirement、8 项 REMOVED requirement，以及两项随 MODIFIED 一并核对的重命名。
- 用户于 2026-12-10 确认界面截图通过并要求提交、推送和开 PR；按仓库约定同步主规格并归档本 change，交付 PR 待审。

### 核对结果

| 维度 | 结果 |
| --- | --- |
| 完整性 | 17/17 实施任务、46/46 映射已完成；新字段、六项授权、旧能力退役、契约及 APP 接入齐备。 |
| 正确性 | 日期按 DATE 往返，金额用精确十进制字符串；统计默认 0、授权默认 false；列表、搜索、详情和任务内投影按相同六项授权裁剪，隐藏键不序列化。 |
| 一致性 | V65 前向退役两表及 memb，无旧库兼容或备份；无导入入口/sourceOrderAt；保留有效授权谓词、人工/到期物理收回、收回时间选择器、对接时间轴及历史审计读取。 |

- 已检查 `CustomerOperations`、三处 `CustomerUserGrantSnapshot` 仓储查询及任务客户测试，确认创始人的目录管理权限没有绕过任务内本人有效客户关系。
- APP 沿用授权弹窗，保留原四组并增加两个独立统计开关；未实现已经取消的逐字段选人方案。会员身份使用 `isMemberOn(业务日期)` 派生，不新增身份字段或展示行。
- 表单覆盖金额 16/17 位、非负/小数精度、合法日期、次数 2147483647/2147483648 和原资料边界；失败保留草稿。原会员目录、关系列表及对应 API/客户端已移除，历史审计动作及标签保留。
- 本轮另有四个既有测试文件的九处静态分析修正，仅去掉无效空断言或补大括号，测试条件和断言保持。
- test-plan 只记录映射；已清退“尚未创建/更新”等过时进度说明，保留原断言范围和跨端覆盖说明。

### 实际验证

- 后端完整执行：`mvnw.cmd -B -ntp test`，启用真实 MySQL，2225 项、0 failures、1 error、4 skipped。唯一 error 为临时测试账号缺少独立 schema 建库权限；补齐临时环境权限后，`TargetSchemaContractTest,CustomerHttpTest,CustomerUserMysqlTest` 共 25 项复跑通过，未改产品行为或放宽测试。日志：`.cache/backend-full-test.log`、`.cache/backend-retest-failures.log`。
- 四项专用环境测试未启用：真实 AI 模型一项、旧组织迁移专用环境两项、空库管理员注册 HTTP 一项；对应开关为 `AI_REAL_MODEL_TEST`、`ORGANIZATION_MIGRATION_TEST`、`ADMIN_SETUP_HTTP_TEST_DB`。
- 客户 Flutter 43 项通过：`.cache/flutter-customer-tests-final3.log`；API/任务客户 Flutter 30 项通过：`.cache/flutter-customer-api-task-tests-final2.log`。
- 全项目 `flutter analyze` 为 0 issues：`.cache/flutter-analyze-final-zero.log`。
- 实际启动后端导出 OpenAPI 并重新生成客户端；两份契约无旧会员路径，新字段及六项授权一致。
- 父代理复核 `openspec validate simplify-customer-membership-model --type change --strict --no-interactive` 与 `git diff --check`，退出码均为 0。CI、部署配置及主客户规格无本轮修改。
- 实际 Flutter 渲染位于 `.cache/ui-audit/customer-b-preview/` 和 `.cache/ui-audit/add-customer-authorization-expiry/`；临时 MySQL 容器和本地 18080 服务已移除/停止。

### Findings

未发现待修正的实现偏差。代码走审通过；新增客户字段及六项授权界面已获用户截图确认。

### 交付整理

- 已按批准的 delta 同步七份主规格及其映射，退役两份会员主规格和 sidecar；未受影响的要求、场景、映射及 CodeArts 指引保留。两处 Purpose 与客户授权清理的旧会员文案按 tasks 的既定同步要求更新。
- `openspec validate --specs --no-interactive` 为 75/75 通过；客户范围与客户授权两条 requirement 各有一项超过 500 字符的长度警告，保留已批准的行为原文。严格模式将这两项警告记为失败；本 change 的严格校验通过。
- 用户要求提交、推送并开面向 dev 的 PR，保留既有提交，按后端、APP 和规格归档分组交付。

VERDICT: APPROVE
