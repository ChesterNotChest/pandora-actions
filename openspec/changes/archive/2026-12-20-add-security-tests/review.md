# Plan Review

## Review Record

- Change: add-security-tests
- Reviewer: Independent fresh-context subagent (did not author the plan)
- Access: read-only; this file is the only write
- Reviewed plan: proposal.md, design.md, test-plan.md (with `.openspec.yaml` `skip_specs: true` and no delta specs; the 56-case definitions in `Pandora后端安全测试方案.md` were read as the change's stated case source)
- Invalidation scope: any semantic change to a requirement, scenario, design decision, scenario mapping, test/check locator, Assertion scope, or Coverage note. Recomputing a checkbox after checking unchanged assertions, or external run/log changes alone, does not invalidate this review.
- Scope limit: planning only. Implementation, task completion, test execution, and archive readiness are out of scope.

## Findings

### Blocking

- Several Assertion scopes drop required expected results from `openspec/changes/add-security-tests/Pandora后端安全测试方案.md` without recording the missing parts in any Coverage note: `test-plan.md:37` (AUTH-08 omits using multiple accounts for the source threshold and the account/source thresholds not bypassing each other), `test-plan.md:45` (AUTH-10 omits wrong/missing `Bearer` prefix, duplicate Authorization headers, and "不产生可用旧凭据" after concurrent refresh), `test-plan.md:53` (AUTH-12 omits handling of existing access/refresh credentials after a valid password change and "无成功审计" for a rejected reset), `test-plan.md:57` (AUTH-13 omits the response not leaking setup credentials), `test-plan.md:135` (ACL-19 omits "越权尝试不写入成功审计"), `test-plan.md:153` (SQL-04 omits response/log checks for SQL syntax, stack, or table details and the status/business-code/timing comparison evidence), `test-plan.md:169` (SQL-08's "结果状态符合合同" omits comparing result set, status code, and business code against a normal request), `test-plan.md:223` (FILE-08 omits covering both avatar and contract upload endpoints and response path leakage), `test-plan.md:227` (FILE-09 omits covering both avatar and contract upload endpoints), `test-plan.md:231` (FILE-10 omits the positive signed-link control), and `test-plan.md:235` (FILE-11 does not state the required headers—Content-Type, Content-Disposition, X-Content-Type-Options—or both avatar and contract downloads). Correction: rewrite each Assertion scope to state the concrete observable assertions that cover every expected result in the corresponding scheme row, or explicitly record any intentionally missing/blocked expectation in a per-case `- Coverage note:`; do not silently weaken or omit expected results.

- `test-plan.md:131` (ACL-18) requires reusing an old ETag on customer, task, and notification conditional GETs. Customer endpoints have no ETag/If-None-Match/304 contract or implementation (`pandora_server/src/com/pandora/server/controller/CustomerController.java:40-75`), and conditional GET handling is registered only for `/api/tasks` and `/api/notifications` (`pandora_server/src/com/pandora/server/controller/NotificationConditionalGetFilter.java:41-49`). As written, the customer-ETag part of ACL-18 cannot be executed or asserted. Correction: scope the ETag-reuse assertions to the task-list and notification-list endpoints where 304 exists, and validate customer permission revocation through an ordinary GET (denied, no content); if the scheme's customer-ETag wording is meant to remain, record that sub-case explicitly as not applicable/blocked with the contract reason instead of claiming a test for it.

- `test-plan.md:231` (FILE-10) requires testing tampered "签名下载链接" and a valid signed-link positive control, but the current contract exposes no signed download link: contract attachment download is an Authorization-token direct streaming endpoint (`pandora_server/src/com/pandora/server/controller/EmployeeContractController.java:106-124`), and `openspec/specs/backend--employee-contract/spec.md:55` explicitly says download is authorized directly and does not publish Bucket or long-lived signed URLs; only the upload receipt is HMAC-signed (`EmployeeContractAttachments.java`). There is no defined signed-download-link artifact to tamper with or validate. Correction: align FILE-10 with actual artifacts—upload-receipt expiry/tamper/replay, cross-user/actor use, forged contract or object key, and direct attachment authorization—and assert that responses never expose object keys or signed URLs; explicitly record the scheme's signed-download-link clause as unsupported/not applicable (or blocked) rather than asserting a nonexistent mechanism.

- Several Assertion scopes are too vague or disjunctive to be mechanically implemented and can hide failures: `test-plan.md:25` (AUTH-05 "或按规格到期后拒绝" allows passing without verifying logout revocation, although current `AuthOperations.logout` revokes the session family immediately via `AuthSessionOperations.revoke`), `test-plan.md:41` (AUTH-09 "可比较耗时" defines no measurement method or tolerance), `test-plan.md:219` (FILE-07 "按合同处理" states no expected accept/reject outcome at the exact limit), `test-plan.md:227` (FILE-09 refers to "上限" without defining which limit applies per endpoint—avatar 2 MiB, contract 20 MiB, servlet `max-file-size=21MB`/`max-request-size=22MB`—or which checks must use the real HTTP server), and `test-plan.md:145`/`test-plan.md:177` (SQL-02/SQL-11 "按约定/现行匹配语义" does not state the concrete rule that `%` and `_` are literal and not wildcards per `openspec/specs/backend--task/spec.md:182`). Correction: pin the expected observable contract for AUTH-05 to immediate invalidation after logout; define AUTH-09's sampling/comparison method and acceptable threshold; state FILE-07's exact-boundary success and response assertions; enumerate FILE-09's per-entry byte boundaries, endpoints, expected 4xx/success statuses, and server mode; and state SQL-02/SQL-11's exact literal-matching result-set/total expectations.

### Non-blocking

- `test-plan.md:188` and `design.md:44-49`: the only locator for SQL-09 is the planned command `bash security/run-security.sh sqlmap`, but the plan defines no pass/fail or exit-code contract, how the isolated target server and synthetic session are started/supplied, where evidence is written, or how "tool unavailable/rate-limited + manual comparison" is represented mechanically. Suggest defining the script's arguments/environment, exit codes and output/evidence paths so the command has a checkable result.

- `design.md:32`: treating `@SpringBootTest` + `ModuleTestConfiguration`/synthetic accounts as the default fixture for all four classes conflicts with real login/session cases. `ModuleTestConfiguration` supplies a `@Primary` `TestUsers` `CurrentActorPort` that only recognizes its own in-memory tokens (`pandora_server/src/com/pandora/server/tests/shared/ModuleTestConfiguration.java:29-31,317-327`), so real tokens issued by `/api/auth/login` will not resolve through `PermissionService` when that configuration is imported; existing real-credential tests such as `FrontendCredentialFlowMysqlTest` omit it. Suggest specifying per test class whether real `app_user`/`auth_session` rows and production auth are used (no `ModuleTestConfiguration`) or synthetic fixture tokens are used, and forbidding mixed token sources.

- `test-plan.md:141`, `test-plan.md:145`, `test-plan.md:149` and `design.md:40`: SQL-01/02/03 mix "静态核对" of query code and "保留代码定位证据" into JUnit methods, which are not mechanical assertions unless the evidence capture/verification is defined. Suggest naming the evidence artifact/location and how completeness is checked (or adding a separate mechanical check), rather than relying on manual review prose inside a planned JUnit test.

- `design.md:54` and `test-plan.md:237`: the plan says existing-test locators may be added and checkboxes updated during implementation, but Anvil invalidation rules require a new review whenever a test/check locator, Assertion scope, or Coverage note changes (`openspec/schemas/anvil/schema.yaml:252-259,394-396,429-432`). Suggest stating explicitly that any such plan update must be followed by a new review before apply continues, or identify the reused existing locators now.

- `test-plan.md:237`: the pending-status and coverage explanation is a single trailing bold paragraph instead of the schema's per-entry `- Coverage note:` field, and does not list the partial/missing expectations found above. Suggest using `- Coverage note:` on planned unchecked entries (or a clearly labeled shared note) and enumerating any remaining partial/blocked coverage per entry.

## Verdict

VERDICT: REVISE

# Plan Review — 2026-12-16 (fresh-context re-review)

## Review Record

- Change: add-security-tests
- Reviewer: Independent fresh-context subagent (did not author the plan and did not participate in the prior revision)
- Access: read-only; the only write is appending this section to `openspec/changes/add-security-tests/review.md`; the prior review history above is preserved unchanged
- Reviewed plan: `.openspec.yaml` (`anvil`, `skip_specs: true`, no delta specs), `proposal.md`, `design.md`, `test-plan.md`, and the case source `Pandora后端安全测试方案.md`; the prior `review.md` was read as history; relevant existing source, tests, and main specs were checked read-only to assess locator and assertion feasibility
- Invalidation scope: any semantic change to a requirement, scenario, design decision, scenario mapping, test/check locator, Assertion scope, or Coverage note. Recomputing a checkbox after checking unchanged assertions, or external run/log changes alone, does not invalidate this review.
- Scope limit: planning only. Implementation, task completion, test execution, and archive readiness are out of scope. Planned unchecked locators are not treated as blocking merely because the tests or scripts do not exist yet.

## Findings

### Blocking

- `test-plan.md:276-278` (FILE-08): the Assertion scope still omits the two upload entry points required by `Pandora后端安全测试方案.md:74` (avatar upload and employee-contract upload). The prior finding asked for both the two endpoints and response path leakage; only the response-leakage part was added, so a test covering only one upload endpoint would satisfy the stated scope. Correction: state explicitly that each listed filename case is exercised against both `POST /api/profile/avatar` and `POST /api/users/{userId}/employee-contract-uploads`, asserting for both the rejection or server-generated object key, no write outside the storage root, no overwrite of an existing object, no response path leakage, and no database/storage residue.

- `test-plan.md:286-288` (FILE-10): the Assertion scope requires "重放" to be rejected in all cases ("过期、篡改、重放、跨用户/操作者凭证与伪造对象键全部被拒，无合同记录…"), but the current employee-contract contract makes a same-receipt, same-field retry idempotent: it returns the original contract without creating a duplicate or a new audit entry (`pandora_server/src/com/pandora/server/services/EmployeeContractModule/EmployeeContractOperations.java:97-104`; `openspec/specs/backend--employee-contract/spec.md:101-111`). Reusing the receipt for changed facts yields `409` conflict, while replaying it for another actor/employee is rejected by receipt verification. As written, a test for same-receipt same-field replay must either fail against the documented contract or be weakened to avoid testing it. The downloaded-attachment and no-signed-link corrections are otherwise closed. Correction: define "replay" precisely in the Assertion scope—expired/tampered/cross-actor/cross-employee/forged-key cases rejected with no new record/object/audit; consumed-receipt reuse with changed fields or another target rejected (`409`/`400`) with no new record or audit; same-receipt same-field retry is a positive idempotency control returning the original contract with no duplicate record or audit. If the scheme's blanket "replay rejected" wording is intended to remain as an unmet security expectation, record that sub-case explicitly as conflicting/blocked in the per-entry Coverage note instead of claiming blanket rejection is the current contract.

- `design.md:42,48` and `test-plan.md:172-186` (SQL-01/02/03 static check): `bash security/run-security.sh static` is named as a mechanical check, but its validation contract is not mechanically defined. No schema is specified for `security/sql-review.json`, no authoritative entry set for SQL-01/02/03 is listed, and there is no rule for how a script decides that a "参数绑定结论仍与源码一致" or that an entry is "缺项". A script could pass by only checking self-declared rows, or could not deterministically detect drift or an omitted query. Correction: specify the JSON schema (at minimum file, method, line/symbol, query kind, expected binding form/parameters), the required inventory of query implementations or endpoints mapped to SQL-01/02/03, and the exact verification algorithm and drift/missing failure conditions (including how line shifts versus method/signature changes are handled), so exit codes 0/1/2 have deterministic meaning.

### Non-blocking

- `design.md:49` and `test-plan.md:214-217` (SQL-09): the fixed sqlmap argument list includes `--forms=false`; sqlmap's `--forms` is a boolean switch, not a value option, so this spelling is likely rejected or misparsed. The run contract also says "仅请求 SQL-09 列出的只读端点" while SQL-09 lists login (a POST) alongside read endpoints and write endpoints are excluded. Suggest using valid sqlmap flags and enumerating the concrete endpoint/method/parameter manifest plus how the in-memory session token is attached; clarify whether login is scanned or only used for authentication. Also state that `summary.json`/`summary.md` are still emitted on exit code 2.

- `test-plan.md:273,283` (FILE-07/09): the numeric limits and real-container requirement are now consistent with the implementation in `design.md:9,36,63` and source (`AvatarImageNormalizer.MAX_UPLOAD_BYTES`, `EmployeeContractAttachments.MAX_PDF_BYTES`, `application.yml` `max-file-size: 21MB`/`max-request-size: 22MB`), but the Assertion scopes do not restate them. For a self-contained mechanical scope, include the exact byte values (`2,097,152`, `20,971,520`, 21 MB file, 22 MB request), the boundary samples, and that container-limit cases use the random-port real HTTP server rather than MockMvc.

- `test-plan.md:266-268` (FILE-06): the scope still says "返回附件或受控下载链接", while `design.md:9` and `EmployeeContractController.java:107-129` establish that contract attachment download is an Authorization-authenticated streaming attachment with no download link. Suggest asserting the direct attachment response bytes match the preset sample, with controlled PDF content type and safe Content-Disposition, and that no object key or link is returned.

## Verdict

VERDICT: REVISE

# Plan Review — 2026-12-16（本轮 fresh-context 复审）

## Review Record

- Change: add-security-tests
- Reviewer: Independent fresh-context subagent (did not author the plan and did not participate in either prior review or revision round)
- Access: read-only; the only write is appending this section to `openspec/changes/add-security-tests/review.md`; the prior review history above is preserved unchanged
- Reviewed plan: `.openspec.yaml` (`anvil`, `skip_specs: true`, no delta specs), `proposal.md`, `design.md`, `test-plan.md`, and the case source `Pandora后端安全测试方案.md`; prior `review.md` was read as history; relevant existing source, tests, and main specs were checked read-only to assess locator/assertion feasibility
- Invalidation scope: any semantic change to a requirement, scenario, design decision, scenario mapping, test/check locator, Assertion scope, or Coverage note. Recomputing a checkbox after checking unchanged assertions, or external run/log changes alone, does not invalidate this review.
- Scope limit: planning only. Implementation, task completion, test execution, and archive readiness are out of scope. Planned unchecked locators are not treated as blocking merely because the tests or scripts do not exist yet.

## Findings

### Blocking

- `design.md:43`, `test-plan.md:174`, `test-plan.md:180`, `test-plan.md:186` (SQL-01/02/03 static check symbol resolution): the authoritative inventory and JSON entries use `TaskOperations.java::list` as the symbol key for both SQL-01 and SQL-03, but the current source has seven `list` overloads in `TaskOperations.java:244-336` (six delegating wrappers plus the full-parameter implementation at `TaskOperations.java:324`). The script contract says only to locate by method/field name and Java declaration block, with no overload disambiguation or signature matching rule; depending on whether an implementation picks the first declaration or merges all same-named declarations, a valid source can either fail falsely or pass while checking the wrong overload. The same paragraph also claims a signature change causes symbol/token failure, yet the JSON schema has no signature field. Correction: record the parameter signature (or full method signature) in the authoritative inventory and every `sql-review.json` entry (for example `TaskOperations.java::list(long,Collection,String,Instant,Instant,boolean,Long,boolean,boolean,Long,Long,int,int)`), require the resolver to match the declaration signature exactly, and define a nonzero exit for ambiguous or missing symbols. Update `design.md:43` and the SQL-01/02/03 Assertion scopes accordingly.

- `design.md:43`, `design.md:49`, `test-plan.md:174`, `test-plan.md:180`, `test-plan.md:186` (SQL static check validation and exit codes): the schema shows `requiredTokens: []` and the algorithm never requires each entry to carry at least one binding-relevant token/forbidden pattern; the authoritative inventory hardcodes only `(id,file,symbol)` presence, not the expected binding tokens or minimum patterns. A JSON file with empty token/pattern arrays therefore passes after symbol existence alone and does not verify the claimed parameter binding or `%`/`_` escaping. The exit-code contract is also internally inconsistent: "字段缺失" is exit 2 while "`requiredTokens` 缺失" is exit 1, without distinguishing an absent field from an empty list. In addition, `design.md:43` mentions a `line` reference field that is absent from the declared schema. Correction: make the strict schema explicit (optional `line` ignored or remove the reference; required enum values for `queryKind`/`bindingForm`; define absent/empty `requiredTokens` unambiguously) and hardcode minimum required/forbidden tokens or structural checks per authoritative entry (for example named-parameter markers and `likePattern` escaping for SQL-02, `PageRequest.of(page, size)` for SQL-03) so source drift cannot be hidden by an empty JSON declaration. Align the exit-code summary in `design.md:49` and the test-plan text with one deterministic mapping.

### Non-blocking

- `design.md:50` and `test-plan.md:216` (SQL-09): the read-only endpoint manifest includes path-parameter routes `GET /api/customers/{id}/liaisons`, `GET /api/tasks/{id}`, `GET /api/journals/{id}` and `GET /api/comments` (which requires `targetType` and `targetId`), but the command contract only defines `--base-url`, `--evidence-dir`, and credential environment variables. It does not state how concrete visible IDs are seeded or discovered for the synthetic account; scanning placeholder or non-visible IDs could return 400/403/404 and still yield exit 0 without exercising the queries. Suggest specifying a deterministic fixture precondition or discovery rule (for example require the synthetic account to own/see seeded customer, task, journal, and comment targets, or resolve IDs from the list endpoints before scanning and treat missing targets as exit 2 blocked), plus how sqlmap output is classified into exit 0 versus exit 1.

- `test-plan.md:288` (FILE-10): the remaining phrase "过期附件请求" is ambiguous because the current contract has no expiring attachment-download artifact; only the upload receipt is time-limited (`design.md:9`, `EmployeeContractAttachments.verify`). Suggest replacing it with "过期上传凭证的合同创建请求" (or removing it) so the assertion scope tests only real artifacts. The previous signed-download-link positive control has been removed and the idempotent/rejected replay distinction now matches the contract.

## Verdict

VERDICT: REVISE

# Plan Review — 2026-12-16（本轮 fresh-context 复审）

## Review Record

- Change: add-security-tests
- Reviewer: Independent fresh-context subagent (did not author the plan and did not participate in any prior review or revision round)
- Access: read-only; the only write is appending this section to `openspec/changes/add-security-tests/review.md`; the prior review history above is preserved unchanged
- Reviewed plan: `.openspec.yaml` (`anvil`, `skip_specs: true`, no delta specs), `proposal.md`, `design.md`, `test-plan.md`, and the case source `Pandora后端安全测试方案.md`; the prior `review.md` was read as history; relevant current source, tests, and main specs were checked read-only to verify locator/assertion feasibility and current contract alignment
- Invalidation scope: any semantic change to a requirement, scenario, design decision, scenario mapping, test/check locator, Assertion scope, or Coverage note. Recomputing a checkbox after checking unchanged assertions, or external run/log changes alone, does not invalidate this review.
- Scope limit: planning only. Implementation, task completion, test execution, and archive readiness are out of scope. Planned unchecked locators are not treated as blocking merely because the tests or scripts do not exist yet.
- Closure verification (prior-round findings):
  - SQL-01/02/03 static check (`design.md:43,49`, `test-plan.md:172-186`): closed. The plan now defines the JSON schema, exact authoritative inventory with `symbolKind` and parameter signatures, per-entry required/forbidden tokens, unique signature resolution (0 missing / >1 ambiguous fail), line-drift tolerance, method/field rename or signature/type change failure, and deterministic exit codes 0/1/2. All listed signatures and tokens match current source: `TaskOperations.list(long,Collection,String,Instant,Instant,boolean,Long,boolean,boolean,Long,Long,int,int)` (`TaskOperations.java:324-404`), `TaskRepository.findSummaryRowsFiltered(...)` (`TaskRepository.java:207-230`), `TaskRepository.KEYWORD_FILTER` (`TaskRepository.java:71-80`), `CustomerOperations.likePattern(String)`/`page(PermissionEvaluator.UserFact,String,int,int)` (`CustomerOperations.java:112-124,330-341`), and `CustomerRepository.searchPage(String,Long,Instant,Pageable)`/`countSearch(String,Long,Instant)` (`CustomerRepository.java:48-60`); all required tokens occur verbatim and forbidden `PageRequest.of(page, size,` / `"${"` do not occur in those symbols.
  - SQL-09 (`design.md:50`, `test-plan.md:214-217`): closed. The invalid `--forms=false` flag is gone; login is explicitly authentication-only and not scanned; discovery rules for concrete visible customer/task/journal IDs and comments `targetType=TASK`+`targetId` are specified; listed endpoints/query parameters match `TaskController.java:71-97`, `NotificationController.java:35-53`, `CustomerController.java:40-85`, `CommentController.java:17-21`, and `JournalController.java:35-48`; summary output and exit code 0/1/2 semantics are specified, including summary on blocked/failed runs.
  - FILE-10 (`test-plan.md:286-289`): closed. The former "过期附件请求" phrasing is removed; expired upload-receipt creation is distinguished from the direct Authorization attachment download, and the same-receipt same-field idempotent retry versus changed-field/target 409/400 distinction now matches `EmployeeContractOperations.java:97-104,216-228` and `openspec/specs/backend--employee-contract/spec.md:101-111,128-133`.
  - FILE-08 (`test-plan.md:276-279`): closed. Both avatar and contract upload entry points are explicitly covered, with the storage-root boundary, no-overwrite, no-path-leak, and no-residue assertions.
  - FILE-06/07/09/10/11 contract alignment (`test-plan.md:266-294`): scopes are mechanically executable and consistent with the scheme and current contract: direct Authorization streaming PDF download with safe filename and no link/key (`EmployeeContractController.java:110-130`, `EmployeeContractService.java:114-121`), exact limits 2,097,152 / 20,971,520 bytes with container 21MB/22MB (`design.md:9,36`, `AvatarImageNormalizer.java:25`, `EmployeeContractAttachments.java:40`, `application.yml:60-62`), multipart container cases on a real HTTP server, receipt idempotency/rejection split, and both download headers/polyglot uploads. Non-blocking baseline observations are recorded below.

## Findings

### Blocking

None.

### Non-blocking

- `design.md:43` (SQL static-check normalization and matching scope): the declared signature normalization ("忽略参数名/空白/注解") does not explicitly state two transformations required to match the listed authoritative signatures against current source: erasing generic type arguments (for example source `Collection<TaskStatus>`/`Collection<Long>` at `TaskOperations.java:324-333` and `TaskRepository.java:209-212` versus listed `Collection`) and normalizing fully qualified names to simple names (source `java.time.Instant` at `CustomerRepository.java:50,59` versus listed `Instant`). It also does not state whether required/forbidden token matching is restricted to the resolved symbol slice and whether that slice includes the method's leading annotations and a field's initializer—both required for the listed `@Query(...)`, `@Param(...)`, and `KEYWORD_FILTER` tokens. The authoritative inventory key stores no expected field type even though field type changes must fail, and schema fields `endpoint`/`queryKind`/`bindingForm` only have type/enum checks without authoritative expected values (nor is `version == 1` explicitly listed in the validation algorithm). Correction: add one sentence defining type normalization (strip generic arguments, use simple type names), token search scope (resolved symbol only, including annotations and field initializer), canonical repo-relative `file` values, and either the expected field type / metadata values or explicitly limit those metadata fields to schema/enum validation. Non-blocking because the listed signatures/tokens are unambiguous targets and all currently match the source.

- `design.md:49` and `test-plan.md:174,180,186` (exit-code wording consistency): `design.md:43` maps missing/unreadable JSON or syntax parse failure to exit 2 and schema field/type/enum errors, unknown entries, missing files/symbols, ambiguity, signature mismatch, missing required tokens or present forbidden tokens to exit 1, while `design.md:49` summarizes exit 2 only as "清单不可读" and exit 1 as "缺项或源码漂移"; the test-plan scopes omit schema/enum errors in their summary. Correction: make `design.md:49` state "2 表示文件缺失/不可读或 JSON 语法解析失败；1 包括 schema 字段/类型/枚举错误、条目或源码漂移" and mirror that phrasing in the three SQL-01/02/03 Assertion scopes. Non-blocking because `design.md:43` gives the deterministic mapping.

- `design.md:50` and `test-plan.md:216` (SQL-09 discovery and marker details): `<uid>` in the journal discovery URL is not explicitly sourced (available as `data.user.userId` in `AuthDtos.LoginResult`, `AuthDtos.java:48-65`), the "空目标" blocked rule reads as applying to all manifest requests including parameterless `unread-count`, and the injectable/vulnerable output markers plus minimal `summary.json` fields are not enumerated. Correction: state `uid = login response data.user.userId`, limit the empty-target check to the list endpoints used for ID discovery, and list the exact marker strings/regexes and minimum summary fields. Non-blocking because discovery, endpoints, flags, summary emission, and exit codes are otherwise mechanically defined.

- `test-plan.md:293` (FILE-11) and `test-plan.md:283` (FILE-09): both scopes are mechanically executable and match the scheme, but two baseline contract observations should be recorded so execution outcomes are not misread as plan errors: the current controllers set no `X-Content-Type-Options: nosniff` header (`AvatarController.java:53-71`, `EmployeeContractController.java:110-130`), and Spring `@RequestPart("file")` binding has no explicit rejection path for duplicate/multi file parts in `AvatarController.java:43-49` or `EmployeeContractController.java:77-84`. Correction: add a per-entry `- Coverage note:` noting these current baseline gaps are expected to surface as failed assertions (reported per `design.md:19-22` Non-Goals) unless production changes land before execution; do not weaken the scheme expectations. Non-blocking because the assertions remain testable and agree with `Pandora后端安全测试方案.md:75,77`.

## Verdict

VERDICT: APPROVE

# Implementation Review — 2026-12-17（独立实现走审）

## Review Record

- Change: `add-security-tests`；被审提交：`f3bcf2a61177260e27f711488523ef0fb5cc51a8`（`origin/feat-change`）；对照基线：`origin/dev` `b127171d`，规划基线 `a2b3bbcd`
- Reviewer: 独立审查者；本文件仅追加本节，未修改任何代码、测试、报告或证据，未执行 Git 提交/合并/归档，未启动容器/服务/扫描
- Reviewed: 全部 24 个改动文件（6 个 SecurityTest Java 文件、`security/` 全部脚本/报告/证据、`openspec/changes/add-security-tests/` 全部文档）已逐文件读取；另只读核对了 `ModuleTestConfiguration`、`AuthSessionOperations`、`NotificationOperations`、`TaskOperations`/`TaskReviewerResolver`/`TaskPermission`、`EmployeeContractOperations`/`EmployeeContractDtos`、`GlobalExceptionHandler` 及相关现行主规格
- Verification performed: 读取并核对 `security-report.md` 的 56 行结果统计（50 通过/6 失败）；执行了轻量只读静态校验 `python security/check_sql_review.py`（exit 0，`OK: 9 SQL review entries verified`）；读取了 `E:/AI/pandora-actions/outputs/reviews/pr146/evidence/sqlmap-error-repro/` 的摘要与日志。未重跑完整 JUnit/sqlmap（工作区无 Surefire 明细，且任务要求不无故全量重跑），因此“50/6”的逐方法结果以提交的报告/证据为原始记录核对，而非本次重新执行所得
- Scope limit: 审查安全测试资产与报告真实性；不要求修复生产行为，也不以将来 PR147 计划豁免当前测试自身错误

## 结果分类核对

- `SECURITY-REPORT` 中 56 条、50 通过、6 失败、0 阻塞与报告表格一致；静态 SQL 审查清单 9 条与设计权威清单一致且脚本当前返回 0。
- SQL-12/SQL-13、FILE-09/FILE-11 的失败现象与现有生产实现一致（SQL-12 的 `page=2147483647` 进入未捕获异常路径返回 500；SQL-13 的 `text/plain` 触发 `HttpMediaTypeNotSupportedException` 未被 `GlobalExceptionHandler` 专用处理而落入 500；FILE-09 重复 multipart 字段被接受返回 200；FILE-11 头像下载缺少 `X-Content-Type-Options`）。这些是已如实记录的当前生产差异，本身不作为该测试 PR 的生产修复缺陷；但下文指出的测试未执行范围、错误预期和虚假通过风险属于测试资产自身问题。
- Synthetic token 核对：`SecurityAuthTest` 未导入 `ModuleTestConfiguration`，使用真实登录令牌和真实 `app_user`/`auth_session`；`SecurityAccessTest`/`SecuritySqlInjectionTest`/`SecurityFileTest` 使用 `ModuleTestConfiguration.TestUsers` 合成令牌。合成令牌只替换 `CurrentActorPort` 身份解析，被测控制器/服务仍走生产资源权限、数据库事实和文件存储替身；在 ACL-05/ACL-18 等失权用例中观察到数据库授权撤销后请求被拒。未发现合成令牌直接绕过本 PR 所验证资源权限的实现路径；但下文的错误预期和掩盖性删除仍需单独处理。

## Blocking Findings

### 1. SQL-09 wrapper 将连接失败/非零退出误判为 clean 0，且正常路径不会创建证据目录（真实虚假通过）

- 位置：`security/run_sqlmap_readonly.py:102-117`。`proc.returncode == 1` 且输出无 `MARKERS` 命中时，第 115 行条件 `if proc.returncode not in (0, 1) and not marker:` 不会进入 blocked，循环结束后第 117 行返回 `status="clean", exit_code=0`；`MARKERS`（第 10 行）也不识别 `[CRITICAL] unable to connect to the target URL`。
- 复现证据：在隔离的封装脚本检查中，以合成 HTTP 基线响应及扫描器退出码 1、输出 `[CRITICAL] unable to connect to the target URL` 执行结果分类。`E:/AI/pandora-actions/outputs/reviews/pr146/evidence/sqlmap-error-repro/` 的 8 个日志均记录该错误，`summary.json` 却返回 `"status": "clean", "exitCode": 0, "reason": "scan completed"`。此检查复现了封装脚本的错误分类；本轮未实际运行 sqlmap 扫描。
- 违反合同：`design.md:50` 明确“工具不可用/限流/目标非本机/连通失败或 sqlmap 因环境非零退出为 2（blocked），发现标记为 1，全部清单端点成功完成且未发现注入为 0；无论退出码为何都写入 `summary.json`/`summary.md`”；`test-plan.md:216` 同义要求工具/目标阻塞返回 2，仅全部端点完成且无注入返回 0。
- 连带影响：`security/report.py:109-128` 按 `summary.exitCode` 映射，错误生成的 clean 摘要会被报告计为 SQL-09 PASS。当前提交的报告记录了历史 SQL-09 PASS，而对应脱敏扫描日志未随仓库提供；应修复分类后重新取得扫描证据并更新报告。
- 目录缺陷：`write_summary()` 在第 13 行才 `evidence.mkdir`，而正常扫描路径在第 112 行直接写 `sqlmap-*.log` 前没有创建目录；若 `--evidence-dir` 指向不存在目录，第一次成功请求会抛 `FileNotFoundError`，既不写日志也不写 summary，违反 `design.md:50`“无论结果都输出 summary”。另 `subprocess.run(..., timeout=180)` 的 `TimeoutExpired` 等异常未捕获，同样不会产出 summary。
- 最小修正：在 wrapper 中把 sqlmap 任何非零退出（且无有效注入标记）及连接/CRITICAL 输出归类为 blocked exit 2；只有全部清单命令 `returncode == 0` 且无注入标记才返回 clean 0；`evidence.mkdir(parents=True, exist_ok=True)` 放在首次写日志前，并用异常兜底保证始终写 summary；随后重新执行 SQL-09、保留脱敏日志并重新生成 `security-report.md`/`security-issues.md`。

### 2. AUTH-10 断言与现行正式 SPEC 相反（刷新凭据同值，不是轮换）

- 位置：`pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityAuthTest.java:368-376`。测试断言刷新返回的 `refreshToken` 必须 `isNotEqualTo(refresh)`（第 373 行），并断言用旧 `refresh` 重放必须返回 401（第 374-375 行）。
- 正式 SPEC 依据：`openspec/specs/backend--user/spec.md:682` 规定“刷新 SHALL 只签发新的访问记录”，`openspec/specs/backend--user/spec.md:686-692` 场景明确“刷新凭据本身继续有效直到显式退出或安全撤销”；`openspec/specs/backend--user/test-plan.md:1033` 明确“刷新凭据本身保持同值，新访问记录写入摘要”。现行生产实现 `AuthSessionOperations.java:144-188` 返回同一个 `refreshToken`，既有正式测试 `AuthServiceTest.java:99-112`、`AuthSessionServiceTest.java:67-87` 也断言同值。
- 影响：该错误预期直接导致 AUTH-10 失败（报告失败信息正是 `isNotEqualTo`），且失败发生在第 373 行，使后续并发刷新断言（第 377-397 行）完全未执行；不能据此宣称并发表述已验证。PR147 `align-security-test-expectations` 可承接计划对齐，但当前 PR146 测试自身仍是错误预期，不能按现状宣称 AUTH-10 断言正确。
- 最小修正：按正式 SPEC 改为断言刷新后 `refreshToken` 保持同值且仍可继续刷新、新访问凭据生效、旧访问凭据不能访问；如需验证“刷新轮换/旧刷新拒绝”的安全期望，必须先在独立计划复审中将其明确标记为与现行 SPEC 的冲突/未满足项，而不是作为现行合同断言或虚假失败项。

### 3. ACL-14 删除断言与现行正式 SPEC 相反，且遗漏计划要求的审计/列表/未读数断言

- 位置：`SecurityAccessTest.java:359-362` 对非收件人 B 的 `DELETE /api/notifications/{id}` 断言状态在 `[403, 404]`。
- 正式 SPEC 依据：`openspec/specs/backend--notification/spec.md:234` 规定删除 SHALL 幂等；`spec.md:372-374` 场景“个人删除关系幂等”明确“关系存在时写入本人的 `deletedAt`；关系不存在时按幂等成功处理，不报错、不建立关系、不修改通知事件或其他收件人关系”。生产 `NotificationOperations.java:510-518` 正是对无收件关系返回成功无操作（`readAt`/`deletedAt` 不变）。B 对仅 A 的通知没有本人关系，返回 200 是当前正式合同，不是生产缺陷。
- 覆盖缺口：即使按计划 `test-plan.md:141`，也要求“审计无成功删除记录”并核对 A 查询详情、列表和未读数原值；当前测试只在第 365-370 行核对 A 的一行数据库字段和详情正文，没有核对 A 的列表、未读数、删除审计记录，也没有核对被拒写入没有新审计。
- 最小修正：删除断言按正式 SPEC 改为幂等成功无操作（或若坚持“非收件人必须拒绝”的安全期望，通过独立计划复审明确记录为与正式 SPEC 冲突的阻塞项，不能伪装为当前合同失败）；补齐 A 的列表/未读数/审计不变断言。PR147 可承接计划对齐，但当前测试预期和覆盖缺口仍须如实修正。

### 4. ACL-16 跨部门关联计划范围与正式 SPEC 相反，测试用手工删除掩盖了 200 接受

- 位置：`SecurityAccessTest.java:438-460`。跨部门 `assigneeUserIds` 请求若返回 200，测试在第 454-456 行直接 `delete from task_user`/`delete from task` 手工清理，再以第 460 行 `task` 总数未变作为通过条件；这掩盖了当前合同实际接受跨部门关联的结果。
- 正式 SPEC 依据：`openspec/specs/backend--task-user/spec.md:42-47` 明确“任务关联 SHALL 允许指定上级或跨部门的用户，SHALL NOT 因职位高于创建者或没有共同部门而拒绝关系”，场景“员工关联跨部门上级”要求接受该关联；`backend--task/spec.md:1021-1025` 只禁止写请求改写部门/负责人/创建者字段，并不禁止跨部门关联人。因此 `test-plan.md:151` 中“跨部门关联被拒且无任务或关联关系残留”是计划范围与现行合同冲突，不是生产漏拒。
- 影响：测试在允许 200 后删除业务数据，既未验证“被拒且无残留”的计划预期，也未验证当前合同应有的“接受且关系保留”，属于掩盖合同差异的虚假通过路径。
- 最小修正：按现行 `backend--task-user` 合同断言跨部门关联被接受、任务与 `task_user` 关系真实保留、任务归属/负责人/状态未被额外字段篡改，并移除手工删除掩盖；若产品确实要新增“拒绝跨部门关联”的规则，必须走独立规格/计划变更，不能在本 PR 改生产或让测试条件删除掩盖。另第 421-436 行对 `reviewerUserId` 等字段篡改未断言审核人不变，应补上。

### 5. 多处断言弱化/遗漏导致“通过”未覆盖 Assertion scope

以下均位于本次新增 SecurityTest 资产，属于测试自身覆盖问题，不要求修改生产：

- `SecurityAccessTest.java:292-294`（ACL-11 现审核人正向处理）与 `SecurityAccessTest.java:493-495`（ACL-17 合法审核人正向处理）均以 `isIn(200, 409)` 接受冲突结果；`test-plan.md:125-127`、`test-plan.md:155-157` 要求现审核人/合法角色“可处理/可执行”，接受 409 会在正向控制实际未生效时仍通过。最小修正：断言预期 200 及状态/审计/轮次实际变化（或明确记录 409 对应的合同限制并调整计划）。
- `SecurityAccessTest.java:333-348`（ACL-13）：B 越权评论被拒后，只在 A 合法评论后断言 `notification` 总数 `>= notificationsBefore`，没有在拒绝请求后立即断言通知事件/收件关系未新增；`test-plan.md:135-137` 要求“无通知事件或收件关系新增”，当前断言恒真，存在虚假通过。应快照通知及 `notification_user` 并在拒绝后立即断言不变，同时检查被拒目标正文不泄露。
- `SecurityAccessTest.java:106-117`（ACL-03）只查审核状态和成功审计，未查计划要求的“无结果通知”；`SecurityAccessTest.java:308-326`（ACL-12）未查审计无变化；`SecurityAccessTest.java:380-413`（ACL-15）未查“无成功审计”；`SecurityAccessTest.java:469-491`（ACL-17）未查标签关系/通知处理状态不变；`SecurityAccessTest.java:546-567`（ACL-19）未对非管理员覆盖 `GET /api/users` 列表计数及 `POST /api/customers/import` 提交接口。均需补齐对应断言。
- `SecurityFileTest.java:242-260`（FILE-06）与 `SecurityFileTest.java:490-494`（FILE-11）只断言 `Content-Disposition` 以 `attachment;` 开头且不含 `..`/`contract-test/`；虽然测试用含 `/`、`:` 的合同编号，但没有断言安全规范化后的具体文件名/编码，`test-plan.md:267-269` 与 `backend--employee-contract/spec.md:129-135` 要求的“安全规范化文件名”未被验证。应断言安全规范名及无原始分隔符/响应头注入。
- `SecurityFileTest.java:286-314`（FILE-08）未逐例保存对象键并验证“不覆盖已有对象”，拒绝分支也未验证存储/数据库无残留；当前仅检查最终 `storage.size() >= 1` 和键无穿越字符，未覆盖 `test-plan.md:277-279` 的不覆盖/无残留预期。
- `SecurityFileTest.java:461-468`（FILE-10 伪造对象键）：`forged` 请求使用的是已绑定原目标 `target` 的 `receipt`，而请求目标是 `other`，因此 400/403/409 很可能来自收据目标不匹配；且 `EmployeeContractDtos.CreateRequest`（`EmployeeContractDtos.java:47-56`）没有 `attachmentObjectKey` 字段，未知字段不会参与入库。该断言未隔离验证“伪造对象键”场景，也未核对失败请求无新审计。应使用匹配操作者/目标的独立有效凭据测试未知对象键字段，并验证合同仅引用收据对象键且无伪造对象/记录/成功审计。
- `SecurityAuthTest.java:256-267`（AUTH-08）未验证账号锁定不能通过换来源绕过（仅同一来源达到账号阈值），`test-plan.md:43-45` 要求账号与来源阈值互不绕过；应补同账号换来源仍被拒断言。
- `SecuritySqlInjectionTest.java:177-192`（SQL-04）未检查响应/日志中 SQL 语法、堆栈、表结构信息及明文口令，也未断言失败登录未产生成功会话；`test-plan.md:190-192` 明确要求响应与日志检查及成功会话检查。`SecuritySqlInjectionTest.java:337-384`（SQL-10）创建了标签但未通过标签检索，通知只断言状态 200 而未做载荷检索/无 SQL 详情断言，部门名/团队名也未覆盖检索，未完整覆盖 `test-plan.md:220-222`。
- `SecurityFileTest.java:341-374`（FILE-09）与 `SecurityFileTest.java:481-514`（FILE-11）、`SecuritySqlInjectionTest.java:494-548`（SQL-13）、`SecuritySqlInjectionTest.java:443-492`（SQL-12）在单个断言失败后直接终止：记录到的 FILE-09 失败发生在第 345 行重复头像字段，后续多文件字段及真实 HTTP 21MB/22MB 容器上限（第 347-374 行）未执行；FILE-11 失败在第 485 行头像 `nosniff`，后续合同下载头与多态文件拒绝（第 487-514 行）未执行；SQL-13 失败在第 512 行错误 Content-Type，后续未知字段/重复键/超长/超限（第 513-547 行）未执行；SQL-12 失败在第 470 行 `page=2147483647`，其余分页/日期用例未执行。报告虽将这些用例标为失败，但没有记录这些子场景未执行，不能宣称其断言已验证；应拆分独立测试/断言或在报告和 Coverage note 中明确列出未执行范围，并重跑补齐。

## 报告记录补充

- `security/security-report.md:4` 记录执行时 HEAD 和基线均为 `a2b3bbcd`，测试资产随后在 `f3bcf2a6` 提交。执行发生在未提交工作树时，这两个 SHA 可以相同；请补充当时的工作树资产说明，或在修复后的提交上记录新的执行版本，便于定位被测代码与测试脚本。
- `security/security-issues.md:76` 引用 `security/evidence/sqlmap/sqlmap-*.log`，但当前仓库只有 `security/evidence/sqlmap/summary.json` 与 `summary.md` 被跟踪，缺少所引用日志；同时 SQL-09 报告 PASS 依赖的 clean 摘要在 wrapper 连接失败复现下可被伪造成同样输出。应保留脱敏日志或修正引用，并在修复 wrapper 后重新取得有效证据，再更新报告/问题清单的 SQL-09 结论。

## Non-blocking / Verified Items

- `security/check_sql_review.py` 与 `security/sql-review.json` 的当前 9 条权威清单在本次只读执行中返回 exit 0；条目键、完整参数签名、字段签名及必需/禁止 token 的校验结构与 `design.md:43,49`、`test-plan.md:174/180/186` 一致。
- `SecurityAuthTest` 使用真实登录与 `app_user`/`auth_session`，其余三类使用 `ModuleTestConfiguration` 合成令牌；在已执行通过的失权、权限隔离、文件上传路径中未观察到合成令牌绕过生产权限判断。
- 其余已通过且未列入上文的用例，其执行路径与报告结果未发现新的虚假通过；SQL-12/13、FILE-09/11 的生产差异记录与代码路径基本吻合（但注意上述未执行子范围）。

## Verdict

VERDICT: REVISE

阻塞点：SQL-09 wrapper 的虚假 clean/缺失 summary 目录缺陷；AUTH-10/ACL-14 与现行正式 SPEC 相反的测试预期（PR147 对齐计划可承接修改，但当前资产不能按现状视为正确）；ACL-16 跨部门关联的计划范围错误与手工删除掩盖；以及多处可导致虚假通过的弱断言/遗漏断言和报告证据引用缺失。修正测试预期与覆盖、修复 wrapper 并重新生成可复现证据/报告后，方可再评估 LGTM。

## Anvil 复审：AUTH-10 / ACL-14 对齐（2026-12-17）

- 范围：仅复审 `align-security-test-expectations` 涉及的 AUTH-10 与 ACL-14 测试预期及 `test-plan.md`、`design.md` 措辞对齐。
- 依据：`backend--user`（刷新返回新访问凭据且 `refreshToken` 与登录时同值、不轮换）、`backend--notification`（个人删除关系不存在时按幂等成功无操作处理）。
- 核对：
  - `SecurityAuthTest#auth10TokenFormatAndRefresh` 已移除刷新令牌轮换、旧刷新凭据重放拒绝、并发刷新至多一个成功的旧断言；覆盖畸形头拒绝、令牌通道隔离、串行刷新同值 `refreshToken`、两次并发刷新均 200 且各自返回可用新访问凭据、退出后全部访问凭据与刷新凭据 401。
  - `SecurityAccessTest#acl14NotificationUnreadDeleteDenied` 已验证非收件人未读被拒、非收件人删除幂等 200 无操作、事件行与全部 `notification_user` 行快照不变、A 的 `read_at`/`deleted_at` 不变、响应不泄露正文。
  - `test-plan.md` 的 AUTH-10、ACL-14 Assertion scope 与 Coverage note 已对齐主规格；`design.md` 不再保留刷新重放/轮换措辞。
- 结论：AUTH-10、ACL-14 的测试预期与权威规格一致，不再构成阻塞。

VERDICT: APPROVE

## 关闭说明（基于 64fe6bbc 及后续修复分支）

前文 Implementation Review 的 REVISE 阻塞项已在 `64fe6bbc` 修复并随 PR #146 合入 dev：SQL-09 wrapper 对非零退出/连接阻断按 blocked 记录、AUTH-10/ACL-14 预期已对齐主规格、ACL-16 跨部门关联按 `backend--task-user` 保留关系、弱断言/遗漏断言已补齐、报告与脱敏证据引用已更新。本节之后的 AUTH-10/ACL-14 复审（VERDICT: APPROVE）只覆盖该项对齐，不改变上述关闭结论；最终状态以本节为准。

## CI 修复记录：SQL-10 全量测试库分页定位（2026-12-18）

- Jenkins #158 在 `SecuritySqlInjectionTest#sql10StoredFieldSecondOrder` 第 390 行 `tagFound` 失败：共享测试库已有超过 100 个标签时，新创建标签不保证位于 `GET /api/tags?page=0&size=100` 第一页。同一用例对全局 `/api/departments`、`/api/teams` 列表也存在同样的第一页假设。
- 修正仅调整测试的读取方式：按既有端点正常分页逐页查找新创建标签、含载荷部门和团队，保持 SQL 注入文本完整回读、`assertNoSqlDetails` 与既有业务排序不变，不清理共享测试库、不改排序、不减少原断言。
- 本次在独立隔离库定向复测 `sql10StoredFieldSecondOrder` 通过；其余未受影响的 SQL 用例与 AUTH/ACL/FILE 类复用 Jenkins #158 结果。

## 2026-12-20 归档核对

- 安全测试资产及 PR #149、#150 的修复均已合入 `dev`，15 项任务已完成；本 change 声明 `skip_specs: true`。
- `security/security-report.md` 保留 12 月 18 日报告时的 54 通过、2 失败快照。后续文件边界修复的实现复审及任务记录位于 `../2026-12-18-fix-security-file-boundaries/`：隔离 MySQL 回归 32 项通过，含 SecurityFileTest 全部 11 项与原失败 FILE-09、FILE-11。
- 核对现行两个上传入口的单文件部分校验、头像与合同附件的 nosniff 响应头，以及 SQL-10 分页修正，已有失败项均已闭合。本轮归档并修正运行工具、报告与方案的文件引用。
