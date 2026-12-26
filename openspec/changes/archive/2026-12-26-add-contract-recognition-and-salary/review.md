# Plan Review

## Review Record

- Change: add-contract-recognition-and-salary
- Reviewer: 独立全新上下文 OpenSpec Anvil 计划审查者（只读）
- Access: read-only; this file is the only write
- Reviewed plan: proposal.md, specs/**/spec.md, design.md, test-plan.md
- Invalidation scope: any semantic change to a requirement, scenario, design decision, scenario mapping, test/check locator, Assertion scope, or Coverage note. Recomputing a checkbox after checking unchanged assertions, or external run/log changes alone, does not invalidate this review.
- Scope limit: planning only. Implementation, task completion, test execution, and archive readiness are out of scope. 本次审查仅只读核对本地计划、主规格及相关源码与测试定位，未执行测试，未调用网络或模型。

## Findings

### Blocking

- None.

### Non-blocking

- `openspec/changes/add-contract-recognition-and-salary/test-plan.md:30`（对应 `specs/backend--employee-contract/spec.md:23`）：`modelReadsChinesePdfPageImagesInOrder` 的 Assertion scope 覆盖了全部页 `image_url`、页序、几何与单次调用，但未包含场景 THEN 要求的文字提示内容块；建议补充断言请求的 user `content` 同时包含文字提示块（或把该缺口写入 Coverage note），避免缺失提示词的实现通过该测试。
- `openspec/changes/add-contract-recognition-and-salary/test-plan.md:49-50`（对应 `specs/backend--employee-contract/spec.md:32`）：失败场景 Assertion scope 声称“模型未配置”返回 HTTP 502，但所列测试与 Coverage note 只定位了共享层缺配置项名称检查以及非 2xx、超时、畸形响应映射，未说明模型未配置时识别端点的实际断言落点；建议在既有失败/重试用例或新增测试中补充该分支，或在 Coverage note 明确其覆盖方式。

## Verdict

VERDICT: APPROVE
