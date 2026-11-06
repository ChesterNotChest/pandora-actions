# Plan Review

## Review Record

- Change: add-user-avatars
- Reviewer: fresh-context independent Anvil reviewer；未参与本计划编写。
- Access: read-only; this file is the only write
- Review basis: `openspec/schemas/anvil/schema.yaml` 的 review artifact instruction 与 `templates/review.md`。本轮未运行测试，也不把 test-plan 的 `[X]` 当作执行、通过或最近运行结果。
- Reviewed plan: `proposal.md`；`specs/backend--user/spec.md`；`specs/frontend--field-profile/spec.md`；`specs/frontend--field-person-calendar/spec.md`；`specs/frontend--people-lookup/spec.md`；`specs/standard--backend-containerized-deployment/spec.md`；`design.md`；`test-plan.md`。相关测试与源码只用于核对 locator 和实际断言。
- Prior review status: 上一轮 Blocking 已按当前 test-plan 关闭：`test-plan.md:70-72` 已明确 `rejectsTooLargeDimension` 只断言抛错并新增 planned service 用例；`:181-187` 已将页面/控制器断言限定为伪格式并新增超 2 MiB planned 用例；`:260-264` 已新增姓名/职位 planned 用例和 Coverage note。上述行与 `AvatarImageNormalizerTest.java:73-78`、`profile_avatar_test.dart:306-320`、`person_detail_avatar_test.dart:30-50` 的实际断言核对一致。
- Invalidation scope: any semantic change to a requirement, scenario, design decision, scenario mapping, test/check locator, Assertion scope, or Coverage note. Recomputing a checkbox after checking unchanged assertions, or external run/log changes alone, does not invalidate this review.
- Scope limit: planning only. Implementation, task completion, test execution, and archive readiness are out of scope.

## Findings

### Blocking

None.

### Non-blocking

- `openspec/changes/add-user-avatars/test-plan.md:315,322,339,346,353` — 部署场景的 `rg` 行仍未执行，且 `mkdir -p|chown 100:101|chmod 700` 这类命令用 `|` 连接多个片段，只匹配任意一项，不能证明“创建 + 属主 + 权限”同时成立；“重复部署”还会匹配 `rm -rf`。这些是 `[ ]` planned check，Coverage note 也说明未做运行验证，建议执行时拆成逐项命令或改用能明确返回非零的脚本。
- `openspec/changes/add-user-avatars/test-plan.md:124-128` — “新文件写入失败”映射的 `AvatarServiceTest.java:116-138` 断言服务层抛出 `IllegalStateException` 且旧路径/旧文件仍在，但没有断言 HTTP/API 错误码；`specs/backend--user/spec.md:83-85` 的 THEN 写“接口返回可识别失败”。若“接口”包含 HTTP 层，建议补 Coverage note 或一个 API 用例；服务层异常本身已覆盖“可识别失败”的最低语义。
- `openspec/changes/add-user-avatars/test-plan.md:170-177` — `specs/frontend--field-profile/spec.md:25` 还要求“用户取消选择 SHALL 不改变头像”；`pandora_actions/test/field/profile/profile_avatar_test.dart:322-334` 有对应测试（取消后不报错、旧头像保留），但 test-plan 没有映射到“选择合法图片”或单独补 Coverage note。建议增加该 locator，避免这条现有行为只在规范正文中出现。

## Verdict

VERDICT: APPROVE
