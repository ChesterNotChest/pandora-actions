# standard--pull-request-format Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: PR 描述本次交付

#### Scenario: 仅修复变更

- Test/check:
  - [X] scripts/ci/check_pr.py:240-260：只要 `present` 中存在至少一栏且该栏有非占位条目即通过，未出现 NEW 不报错
  - [X] scripts/ci/tests/test_check_pr.py:69-79：`test_fix_only_is_valid` 断言仅 FIX 条目（含验证说明）校验通过
  - [X] scripts/ci/tests/test_check_pr.py:259-272：`test_only_wu_in_every_column_fails` 断言每栏都写「无」时才失败
- Assertion scope: 校验只要求“至少一栏有非占位条目”，不要求 NEW 与 COMING 同时存在。

#### Scenario: 省略验证说明

- Test/check:
  - [X] scripts/ci/tests/test_check_pr.py:274-282：`test_missing_verification_is_valid` 断言无验证说明仍通过
  - [X] scripts/ci/check_pr.py:33-34、152-155：`验证…`/`通过率` 标题被当作 `_OTHER_HEADING`，不参与必填判定也不产生错误
  - [X] scripts/ci/tests/test_check_pr.py:284-310、317-318：验证段只含代码块、只含 HTML 注释或写「待填写」都通过
- Assertion scope: 验证说明与通过率在解析层就是可选内容，缺失或占位都不影响退出码。

### Requirement: 模板内容不能冒充交付说明

#### Scenario: 原样保留模板

- Test/check:
  - [X] scripts/ci/tests/test_check_pr.py:431-436：`test_template_placeholders_cannot_pass_validation` 直接读 `.github/pull_request_template.md` 断言校验失败
  - [X] .github/pull_request_template.md:16、21：交付位是 `- <在此填写：…>` 占位
  - [X] scripts/ci/check_pr.py:173-205、256-260：`is_placeholder` 覆盖空条目、纯省略号、`TODO`、`待填写`、`<…>`、`（请填写）`，失败理由指出“没有有效条目”
  - [X] scripts/ci/check_pr.py:75-137：先剔除 HTML 注释与围栏代码块，注释/示例里的条目不计入
- Assertion scope: 模板原样提交必失败，且失败信息可操作；占位识别按“整条即占位”判定，不做语义判断。

### Requirement: PR 修改触发结构重验

#### Scenario: 修改正文修复缺项

- Test/check:
  - [X] .github/workflows/pr-format.yml:3-5：`pull_request: types: [opened, edited, synchronize, reopened, ready_for_review]`，正文编辑触发重跑
  - [X] .github/workflows/pr-format.yml:20-25：检出 base 版本脚本，只把 event JSON 当数据执行 `check_pr.py --event "$GITHUB_EVENT_PATH"`
  - [X] scripts/ci/check_pr.py:265-281、340-347：每次运行都重新读 `pull_request.body` 并重新判定通过/失败
  - [X] scripts/ci/tests/test_check_pr.py:386-413：同一校验器对“占位正文”返回 1、对“有效正文”返回 0，可据修正后的正文重新通过
- Assertion scope: 正文修改会触发重验，且校验器对同一正文是确定性的；没有断言 GitHub 上“重跑后变绿”的端到端结果。

### Requirement: PR 与 commit 格式分别维护

#### Scenario: 修改既有行为的提交

- Test/check:
  - [X] scripts/ci/check_pr.py:20-34：只识别 `NEW`/`FIX` 两种栏目，脚本内不解析 commit 或提交信息
  - [X] scripts/ci/README.md:83、93：commit 使用 `- AMEND …` 条目格式，同时明确“标题不受 commit hook 的条目格式约束”，PR 与 commit 各自维护
  - [X] scripts/ci/README.md:99：PR 正文编辑仅重跑格式检查（pr-format），与回归/提交规范分开
  - [ ] 覆盖缺口：仓库内无 commit message 校验脚本或 hook 校验用例，因此“AMEND 提交不会被 PR 栏目改写”只由“PR 检查不看 commit”间接保证。
- Assertion scope: 断言 PR 校验器只认 `NEW`/`FIX` 两类栏目、全程不解析 commit 或提交信息，因此 `- AMEND …` 类提交条目与 PR 栏目互不影响；文档层面声明两者独立维护，但没有 commit message 侧的可执行断言。
