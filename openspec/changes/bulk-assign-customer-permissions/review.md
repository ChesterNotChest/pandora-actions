# Plan Review

## Review Record

- Change: bulk-assign-customer-permissions
- Reviewer: fresh-context 独立只读审查（本轮重新审查；原 intern-ai reviewer 无产物）
- Access: read-only；唯一写入本文件 `openspec/changes/bulk-assign-customer-permissions/review.md`
- Reviewed plan: `proposal.md`、`specs/frontend--field-customer-detail/spec.md`、`design.md`、`test-plan.md`
- Context checked: 主规格 `openspec/specs/frontend--field-customer-detail/spec.md` 与 `test-plan.md`、既有客户授权 UI/repository/controller/页面、共享人员树选择器、`CustomerUserService` 及既有客户授权测试
- Invalidation scope: any semantic change to a requirement, scenario, design decision, scenario mapping, test/check locator, Assertion scope, or Coverage note. Recomputing a checkbox after checking unchanged assertions, or external run/log changes alone, does not invalidate this review.
- Scope limit: planning only. Implementation, task completion, test execution, and archive readiness are out of scope.

## Findings

### Blocking

- `openspec/changes/bulk-assign-customer-permissions/specs/frontend--field-customer-detail/spec.md:35-47` 与 `design.md:48-50` 把新增流程定义为 `POST 409 → PUT` 整组覆盖，但主规格 `openspec/specs/frontend--field-customer-detail/spec.md:105-108` 仍要求“新增走 POST、已有行走 PUT；409 提示已有授权并刷新”。本 delta 只修改“六项授权由创始人维护”并新增两条 requirement，没有 MODIFIED 该冲突 requirement/scenario；同步后主规格会同时保留两套互斥的 409 行为。最小修正：在 delta 中 MODIFIED 对应 requirement/scenario（或明确替换范围），写清批量新增入口的 409 转 PUT 覆盖，同时保留单人编辑的 404/400/409 语义，并同步测试映射/说明。
- `design.md:40` 规定批量统一收回时刻下界为 `earliestRevokeMinute(DateTime.now())`，并明确“不提供过去时刻的立即收回”；但主规格 `openspec/specs/frontend--field-customer-detail/spec.md:88-93` 仍规定最早可选为 `created_at` 向上取整且合法过去时刻可“保存后立即收回”。具体输入：同时选择创建时间较早的既有员工和新建员工并选择过去时刻时，两处契约直接矛盾。最小修正：在 delta 中补 MODIFIED requirement/scenario，明确批量统一配置采用当前分钟向上取整的下界、不提供过去时刻立即收回，同时明确单人编辑仍保持既有 `created_at` 下界与立即收回语义；补对应测试映射。
- `design.md:64` 声称失权后把“已成功：…；未提交：…”作为一次性提示留在授权区，但 `customer_detail_controller.dart:110-121` 的 `handleFailure` 会把 `view=null` 且 `accessLost=true`，随后 `field_customer_detail_page.dart:100-111,134-136` 不再渲染 `buildManagement`/`CustomerUserAccessSection`，该 section 及其本地 `_notice` 会被卸载。具体输入：第一人成功后第二人返回 403，`spec.md:49-52` 要求的“明示已成功与未提交人员”无法呈现。最小修正：在设计/规格中定义失权时仍可呈现该结果的可行位置（例如先在弹窗或路由级一次性提示中展示结果，再执行既有失权清理），明确不保留旧权限与重试入口，并在测试计划中给出对应断言。
- `openspec/changes/bulk-assign-customer-permissions/specs/frontend--field-customer-detail/spec.md:37` 写“400 保留草稿供修正”，与同文件 `:46-47`、`design.md:60-62`、`test-plan.md:52` 的“已有成功人员时本批配置固定，仅重试未成功人员；零成功时才可改草稿”冲突。具体输入：第一人成功、第二人 400 时用户不得修改本批配置。并且 `design.md:62` 的“沿用本批首次提交的整组开关与收回时刻”在“首次全失败 → 修改草稿 → 重试部分成功”时会指向修改前的旧配置，而不是产生成功结果时的配置。最小修正：把 400 留草稿限定为“尚无成功结果时可改”；将固定配置表述改为“首次产生成功结果时所使用的整组配置（含零成功后修改并重试时的该版草稿）”；同步 spec/design/test-plan。
- `test-plan.md:10-12` 将既有测试 `customer_user_access_test.dart::六项授权与真实姓名` 标为 `[X]` 并称多选入口改动后继续验证六项开关与姓名，但实际测试 `pandora_actions/test/field/customers/customer_user_access_test.dart:206-246` 在第 219 行明确断言 `新增授权`，而 `design.md:38` 将批量配置弹窗标题改为 `批量授权（N 人）`。按当前计划实施后该既有断言会失败，映射并非“现有代码与断言已确认有效”。最小修正：或者保留单人选择时兼容标题/流程（若确有此意图），或者更新 test-plan 的 Assertion scope/Coverage note，明确该既有测试的标题与流程断言需随多选弹窗迁移，并在映射状态上如实反映。
- `design.md:36` 在选择器返回后只校验 `customerId` 与 `canManage`，而 `design.md:54` 又提到以 `generation/客户` 做迟到隔离，`spec.md:49-52` 要求退出或切换后不得重新打开旧配置。具体输入：同一客户下切换账号/会话时 `customerId` 与新的 `canManage` 都可能保持不变。最小修正：在打开人员选择器前捕获 `CustomerDetailController.generation`，在返回后、打开配置弹窗前及刷新前同时校验 generation、customerId 与 canManage，并把该断言落入测试计划场景。

### Non-blocking

- `design.md:51` 写 400“展示服务端字段消息”，但 `design.md:64` 指定的既有 `revokeWriteFailureMessage`（`customer_models.dart:209-217`）对 400 返回固定文案“收回时间无效”，不使用服务端字段消息。建议统一为现有 helper 的文案，或明确优先取 `AppFailure` 可读消息，并同步测试断言，避免实现时二选一。
- `design.md:41` 仅禁用取消/返回与保存按钮；若 `showDialog` 仍允许点击遮罩关闭，提交中可通过遮罩离开并丢失逐人结果。建议在提交中同时禁用 barrier 关闭（并说明迟到循环的停止/结果处理），保持“提交中禁止离开”的设计目标。

## Verdict

VERDICT: REVISE

---

# Plan Review (Re-review)

## Review Record

- Change: bulk-assign-customer-permissions
- Reviewer: fresh-context 独立只读复审
- Access: read-only；唯一写入本文件 `openspec/changes/bulk-assign-customer-permissions/review.md`
- Reviewed plan: `proposal.md`、`specs/frontend--field-customer-detail/spec.md`、`design.md`、`test-plan.md`
- Context checked: 前轮 `review.md` 与上述修订后的计划文件；本轮仅核对前轮 6 项 Blocking 与 2 项 Non-blocking 是否闭合，不扩展审查范围
- Previous review disposition: 前轮 6 项阻塞均已闭合：delta 已 MODIFIED 收回时刻与冲突分流并覆盖批量 409→PUT，同时保留单人语义；批量收回时刻下界与单人 `created_at` 下界已分写；403 结果改为调用 `handleFailure` 前经根 `ScaffoldMessenger` 显示一次性 SnackBar；固定配置统一为首次产生成功结果时的配置且零成功 400 可改；既有 `六项授权与真实姓名` 映射已改为待迁移并说明标题/流程断言更新；选择返回、打开弹窗与刷新前均校验 generation/customerId/canManage。两条非阻塞也已闭合：400 统一使用既有 `revokeWriteFailureMessage` 文案“收回时间无效”；批量弹窗使用 `barrierDismissible: false` 禁止提交中遮罩离开。
- Invalidation scope: any semantic change to a requirement, scenario, design decision, scenario mapping, test/check locator, Assertion scope, or Coverage note. Recomputing a checkbox after checking unchanged assertions, or external run/log changes alone, does not invalidate this review.
- Scope limit: planning only. Implementation, task completion, test execution, and archive readiness are out of scope.

## Findings

### Blocking

- None.

### Non-blocking

- None.

## Verdict

VERDICT: APPROVE

---

# User Increment Review

## Review Record

- Change: bulk-assign-customer-permissions
- Reviewer: fresh-context 独立只读复核
- Access: read-only；唯一写入本文件 `openspec/changes/bulk-assign-customer-permissions/review.md`
- Reviewed plan: `specs/frontend--field-customer-detail/spec.md`、`design.md`、`test-plan.md`、`tasks.md`
- Reviewed implementation: `pandora_actions/lib/field/features/customer/widgets/customer_user_access_section.dart`、`pandora_actions/test/field/customers/customer_user_access_test.dart`、`pandora_actions/test/field/customers/customer_user_access_preview_test.dart`
- Scope: 仅复核用户追加的“批量弹窗内人员标签可叉除、`person_add` 继续选人、回树传入本批当前已选 `LookupPerson`、首次入口仍空”增量；重点核对 selected 回传/取消、开关与收回时刻保留、0 人禁存、仅删本批不收回旧授权、首次成功后配置与名单锁定。本轮按要求未运行测试或 CI。
- Result: 计划、规格、设计、测试映射与实现相符；继续选人传入 `_people` 的完整 `LookupPerson`，取消返回不改名单，确认后同步人数/标签/待提交名单并保留开关与时刻；移除全部时保存按钮禁用且继续选人可用；叉除仅修改本批列表不调用收回接口；首次成功后 `_locked` 固定配置、名单与开关/时刻，仅保留未成功人员重试。5 项新增测试 locator 存在且断言对应上述增量行为。
- Invalidation scope: any semantic change to a requirement, scenario, design decision, scenario mapping, test/check locator, Assertion scope, or Coverage note. Recomputing a checkbox after checking unchanged assertions, or external run/log changes alone, does not invalidate this review.
- Scope limit: 本次仅复核用户增量计划与实现一致性；不扩展新需求，不判定未执行的测试结果或归档准备度。

## Findings

### Blocking

- None.

### Non-blocking

- None.

## Verdict

VERDICT: APPROVE

---

# PR Review Findings Fix Record

## Review Record

- Change: bulk-assign-customer-permissions
- Source: PR #164 `CHANGES_REQUESTED` on `ee1b44c9c`（4 项行内问题）
- Scope: 仅处理该轮 4 项评审问题及对应规格/设计/测试映射同步；本次不合并 PR。
- Plan artifacts updated: `design.md`、`specs/frontend--field-customer-detail/spec.md`、`test-plan.md`、`tasks.md` 已同步记录提交前时刻重校验、401 中止清理、系统返回处理与失权反馈范围。

## Findings

### Blocking / P1

- 过期收回时刻可能立即撤销已有授权：已在 `_submit` 开始、循环内每名员工写入前与 `409` 转 PUT 前以当前本地时刻重新校验 `revokeAt` 不早于 `earliestRevokeMinute(now)`；过期立即停止写入。零成功时保持草稿可重选时刻并重试，已有成功时提示“本批收回时刻已过期，请关闭后重新发起”，保留逐人结果且不提供重试。新增 3 项组件测试覆盖提交开始、中途及 409 转 PUT 前校验点（通过注入时钟确定性推进时间）。
- 401 后仍处理后续员工：`isCustomerAccessDenied` 已同时识别 `FailureKind.forbidden` 与 `FailureKind.unauthorized`，批量 POST 及 409 转 PUT 收到 401 都立即停止后续请求并沿既有 `handleFailure` 清理/关闭；新增 2 项组件测试覆盖两条路径。

### Non-blocking / P2

- 部分成功后系统返回跳过名单刷新：批量弹窗以 `PopScope` 拦截系统返回；非提交中系统返回与当前“关闭/取消”动作一致，结果态返回已成功标记触发刷新；提交中系统返回被忽略，待本轮完成后再呈现结果或自动关闭。新增 2 项组件测试覆盖结果态返回刷新与提交中返回阻断。
- 失权提示遗漏此前失败员工：`_stopOnAccessDenied` 在调用 `handleFailure` 前将 `_failed` 中的人员姓名与失败原因作为“本次失败：…”一并纳入一次性 SnackBar，保证每位已选员工均有明确结果；新增 1 项组件测试覆盖。

## Verification

- `flutter test test/field/customers/customer_user_access_test.dart`：33 项通过。
- 受影响 9 个测试文件（客户授权/预览/详情与人员管理相关）：173 项通过。
- `openspec validate bulk-assign-customer-permissions --strict` 与 `git diff --check` 通过。
- 已清理测试生成的未跟踪截图产物与无关的 Linux 生成文件改动，仅保留本次评审修复相关文件。
