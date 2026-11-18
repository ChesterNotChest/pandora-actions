# standard--test-coverage Test Plan

Spec: [spec.md](spec.md)

Mapping only. `[X]` 表示对应测试/检查已核对存在；`[ ]` 表示尚无确认覆盖。勾选不代表最近一次运行结果，运行结果见 CI 与测试日志。

## Current Mapping

### Requirement: 各端覆盖率分别报告

#### Scenario: 前端没有分支数据

- Test/check:
  - [X] scripts/ci/tests/test_coverage.py::test_generated_exclusion_does_not_hide_business
- Assertion scope: LCOV 无分支记录时，解析结果的分支指标为 `None`；该测试断言行覆盖率为 50%。
- Coverage note: 尚未单独断言完整报告对未采集分支指标的展示。

**Requirement-level check：后端与前端分别产出报告**

- Test/check:
  - [X] scripts/ci/tests/test_coverage.py::test_jacoco_uses_root_totals_only
  - [X] scripts/ci/tests/test_coverage.py::test_lcov_merges_repeated_sources
- Assertion scope: 分别检查 JaCoCo 根 `counter` 汇总和 LCOV 重复源文件的行、分支合并；未验证两端完整报告生成流程。

### Requirement: 覆盖率报告必须来自有效执行数据

#### Scenario: 没有执行数据

- Test/check:
  - [X] scripts/ci/tests/test_coverage.py::test_missing_report
  - [X] scripts/ci/tests/test_coverage.py::test_report_only_cli_and_invalid_input_failure
- Assertion scope: 缺失 LCOV 文件时解析抛出 `OSError`；CLI 对无效输入返回非零。未断言缺失文件时 CLI 的退出码及输出内容。

**Requirement-level check：生成代码排除不扩散**

- Test/check:
  - [X] scripts/ci/tests/test_coverage.py::test_generated_exclusion_does_not_hide_business
  - [X] scripts/ci/tests/test_coverage.py::test_invalid_lcov
  - [X] scripts/ci/tests/test_coverage.py::test_invalid_xml_counters
- Assertion scope: 给定生成文件与业务文件混合的夹具中，业务行覆盖率为 50%；非法 LCOV 或 JaCoCo 计数抛出 `ValueError`。未穷举所有生成路径和业务路径。

### Requirement: 初始基线不擅自形成阻断阈值

#### Scenario: 基线以后增加代码

- Test/check:
  - [X] scripts/ci/tests/test_coverage.py::test_baseline_below_does_not_fail_or_hide_the_delta
- Assertion scope: LCOV 当前行覆盖率为 0%，基线为 99%；CLI 仍以 0 退出，报告中出现 `-99.00 pp`，机器可读输出保留真实的 0% 覆盖率。
- Coverage note: 覆盖单个 suite/metric 的基线变化；未验证所有 suite 与基线文件缺项/损坏组合。该用例锁定“初期不以低于基线阻断”，不表示以后不能另立阈值。

### Requirement: 测试语义与覆盖率分别验收

#### Scenario: 执行了分支但没有验证结果

- Test/check:
  - [ ] 该要求是验收原则，没有可执行断言
- Assertion scope: 暂无；覆盖率工具只统计执行范围，无法判断断言是否验证了业务结果。
- Coverage note: 由评审流程约束，非自动化测试可覆盖对象；不以覆盖率数字代替断言验收。
