# Plan Review

## Review Record

- Change: preview-employee-contract-inline
- Reviewer: fresh-context reviewer（独立上下文复核）
- Access: read-only；唯一写入为 review.md
- Reviewed plan: proposal.md, specs/frontend--admin-personnel/spec.md, design.md, test-plan.md
- Invalidation scope: any semantic change to a requirement, scenario, design decision, scenario mapping, test/check locator, Assertion scope, or Coverage note. Recomputing a checkbox after checking unchanged assertions, or external run/log changes alone, does not invalidate this review.
- Scope limit: planning only. Implementation, task completion, test execution, and archive readiness are out of scope.

## Findings

### Blocking

- None.

### Non-blocking

- 预览计划已给出三处消费调用的 `closeSignal`/`isCurrent` 契约及测试边界，但同计划树消费文档仍保留旧入口签名与“关闭/代数机制”措辞：`prefill-existing-employee-contracts/design.md:7,63-65`、`require-contract-on-employee-create/design.md:14,110,112` 仍只写 `{bytes, loadBytes}` 调用，二者 test-plan（`prefill-existing-employee-contracts/test-plan.md:48`、`require-contract-on-employee-create/test-plan.md:157`）也未断言成对参数；此外 `preview-employee-contract-inline/test-plan.md:62-63,71-72` 引用的消费端新用例名与消费计划现有 test-plan 定位不一致。建议在消费计划进入实现前同步更新这些引用，避免调用方漏传 `closeSignal`/`isCurrent` 或测试名无法落地。

## Verdict

VERDICT: APPROVE

## 2026-12-22 实现复审与收尾

- 复审提交：作者新增的 `cbb31c13`、补修 `83b5b7b7`，并已正常合并最新 `origin/dev`。
- 精确关闭：预览持有自身 DialogRoute；目标失效、窗格卸载和控制器替换会移除该预览，上方其它弹窗保留。对应入口与窗格回归通过。
- 资源释放：全局视图工厂改为捕获局部 holder，关闭后清空 iframe 引用，解除工厂对 State 及附件字节的持有。
- 补齐四个既定用例：本地字节直接预览、受控附件路径及认证、预览失败窗内提示、切换员工或合同及迟到响应隔离。
- 实测：相关 VM 测试 111 项通过；真实 Chrome 验收 1 项通过，iframe 尺寸为 608×388，校验 PDF MIME 与实际字节，关闭后 iframe 脱离 DOM、Blob URL 失效，页面地址与下载锚点保持一致。所改 Dart 文件静态分析通过。
- 测试接线：该浏览器用例启用真实平台消息并提交引擎帧，结束后恢复测试环境；沿用现有 `chrome_ui_acceptance.dart` 入口。
- 主规格已包含本 change 的两个 Requirement、八个 Scenario；补回主规格侧缺失的测试映射。新增人员表单的两项消费端用例保留待办，由 `require-contract-on-employee-create` 实施。
- 本 change 五项任务完成，change 与主规格严格校验通过。

VERDICT: APPROVE
