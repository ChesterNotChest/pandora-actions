# Plan Review

## Review Record

- Change: complete-backend-core-test-coverage
- Reviewer: fresh-context independent reviewer; not the plan author (no authoring history in this session)
- Access: read-only; this file is the only write. `git fetch --all --prune` succeeded; origin/dev is `28284678`. Reviewed the working-tree `proposal.md`, `design.md`, and `test-plan.md`; the reviewed test-plan is the `b1040f64` version. `.openspec.yaml` has `skip_specs: true`; no delta specs exist. Main specs and Java test source were read only to check scenario wording, locator existence, and assertion scope.
- Invalidation scope: any semantic change to a requirement, scenario, design decision, scenario mapping, test/check locator, Assertion scope, or Coverage note. Recomputing a checkbox after checking unchanged assertions, or external run/log changes alone, does not invalidate this review.
- Scope limit: planning only. Implementation, task completion, test execution/pass-fail, and archive readiness are out of scope. Test source was read only to verify locators and declared assertions; no run result is used here.

## Findings

### Blocking

- `test-plan.md:483-487` maps "关联人命中仍须符合权限与状态" (`openspec/specs/backend--task/spec.md:300-302`) only to `TaskServiceTest.java::listKeywordStillHonorsViewScope`. That method (`pandora_server/src/com/pandora/server/tests/TaskServiceTest.java:302-314`) creates two tasks with no assignees and searches task names; it never creates an effective association hit and does not assert status/date filtering, disabled accounts/relations, or total/pagination. The Assertion scope "关联命中不扩大查看范围" is therefore not established by the listed row, and no Coverage note records the gap. Correction: map the existing `TaskSearchSqliteTest.java::keywordMatchesActiveAssignees` (`pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java:126-152`; optionally `expandedPeopleSearchUsesTheSamePermissionStatusDateAndPageSet`, `:84-124`) and update the Assertion scope; add a Coverage note for any remaining THEN part. The preceding "关键词跨名称与详情 OR" row (`test-plan.md:459-463`) also omits the assignee-name/account and dedup portion of its THEN; the same locator or a Coverage note is needed.

- `test-plan.md:99-104` maps "队长审核员工任务" only to `TaskPermissionTest.java::reviewIsIndependentOfEdit` and `::reviewRequiresStrictlyHigher`. Those tests (`pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java:36-44,167-183`) use role-level facts only; they do not construct department/team membership or assert the scenario's "同部门其他团队或其他部门员工的任务拒绝审核" (`openspec/specs/backend--role-permission/spec.md:229-231`). The Assertion scope "严格更高且组织范围内可审" claims organizational-scope coverage that the listed tests do not assert, with no Coverage note. Correction: add the existing `OrganizationSubordinateSqliteTest.java::teamLeadExcludesOtherTeamEvenInSameDepartment` (`pandora_server/src/com/pandora/server/tests/OrganizationSubordinateSqliteTest.java:97-106`) and `::departmentIncludesDirectAndBothTeamMembersButNotOtherDepartment` (`:82-96`); otherwise narrow the Assertion scope and record the gap in Coverage note.

- `test-plan.md:1258-1262` maps "时间缺少偏移或超过毫秒被拒绝" to `DailyItemServiceTest.java::createRejectsNullRequestAndSubMillisecondPrecision`. That test (`pandora_server/src/com/pandora/server/tests/DailyItemServiceTest.java:127-137`) covers a null request and sub-millisecond precision but never submits a timestamp without offset and never asserts that no row is created. The scenario (`openspec/specs/backend--daily-item/spec.md:73-75`) requires both missing-offset and over-precision input to return 400 `VALIDATION_FAILED` with no record. The Assertion scope "null/亚毫秒 400" covers only part of the THEN, with no Coverage note. Correction: map the existing `DailyItemApiTest.java::createRejectsTimeWithoutOffsetOrExcessPrecision` (`pandora_server/src/com/pandora/server/tests/DailyItemApiTest.java:214-229`), which posts both invalid forms, asserts 400/`VALIDATION_FAILED`, and `verifyNoInteractions(dailyItems)`; update the Assertion scope.

- `test-plan.md:1452-1457` maps "带偏移输入归一为 UTC" to `BusinessTimePartitionTest.java::parseInstantNormal` and `::parseOffsetNormal`. Those methods (`pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java:139-141,196-199`) only assert parsing to `Instant`/`OffsetDateTime`; they do not assert response serialization. The scenario (`openspec/specs/standard--backend-api-contract/spec.md:69-71`) requires the response to be `2026-10-01T00:00:00.123Z`. The Assertion scope "带空白/偏移解析为同一瞬时" covers only the input side, with no Coverage note. Correction: add `TimeZoneProtocolTest.java::outputHasFixedMillis` (`pandora_server/src/com/pandora/server/tests/TimeZoneProtocolTest.java:80-87`) for fixed UTC `Z`/3 ms output and, for the HTTP round trip, `TaskApiTest.java::successUsesUnifiedEnvelope` (`pandora_server/src/com/pandora/server/tests/TaskApiTest.java:123`, asserts a `+08:00` input serialized as `2026-10-01T01:00:00.000Z`); update the Assertion scope.

### Non-blocking

- `test-plan.md:3` says scenario names are verbatim but does not state the mapping's selection rule. The plan maps 191 scenarios in 20 capability sections, while those same specs contain 953 scenarios. Add a scope sentence that this plan is the evidence mapping for the 227-method core scope, and that omitted main-spec scenarios are outside this plan and are not claimed as covered. This is a scope clarification, not a request to invent mappings for the omitted scenarios.

## Verdict

VERDICT: REVISE
