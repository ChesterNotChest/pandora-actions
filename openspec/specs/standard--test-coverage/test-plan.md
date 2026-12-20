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

#### Scenario: 登录失败仍保留真实采样

- Test/check:
  - [X] 执行检查：真实 JMeter 使用 `performance/auth-tasks.jmx` 与 `performance/auth-tasks/flow.groovy` 发起返回 500 的登录请求
- Assertion scope: JTL 保留 `responseCode=500`、实际 elapsed、失败正文与 `success=false`；每用户 CSV 保留 `code=500`、实际 `elapsed_ms` 与 `error=http-500`。
- Coverage note: 本机短回归调用 `outputs/verify_fixes.py::verify_login_failure`，检查真实 JMeter 采样输出。

#### Scenario: 统一入口与独立入口断言不同

- Test/check:
  - [X] Agent 走审：`performance/gui/完整性能测试.jmx`、`performance/auth-tasks/flow.groovy` 与四份 `add-load-test-*` 的设计和测试映射
- Assertion scope: 统一入口的 auth index replay/control 按 HTTP 304、ETag 和空正文声明断言；独立 runner 的 `windows.csv` SQL 对照按独立入口声明。通知条件 304 按可观察的响应描述，执行路径分类与实际采集依据对应。

### Requirement: 测试基础设施失败必须阻断后续负载并保留清理

#### Scenario: 准备失败后下游请求为零

- Test/check:
  - [X] performance/gui/test_env_control.py::UnifiedPlanTests::test_failure_policies_and_teardown
  - [X] performance/gui/test_env_control.py::EnvControlTests::test_sql_sampler_early_exit_fails_without_first_data
- Assertion scope: setUp/档位准备/push 预检/校准/对账失败策略为停止后续线程，测试计划启用停止后清理；SQL 采集提前退出时启动检查抛错且清空状态，不继续采样。
- Coverage note: 最小真实 JMeter 失败准备回归另以本地脚本核对下游请求为 0；该测试文件自身不启动容器或压测。

#### Scenario: 同会话再次启动重新准备

- Test/check:
  - [X] performance/gui/test_env_control.py::EnvControlTests::test_clear_prepared_markers
  - [X] performance/gui/test_env_control.py::EnvControlTests::test_setup_clears_stale_markers
- Assertion scope: setup 开始时清除旧的 `prepared-*.ok`/`prepared-*.failed` 标记，保留其他运行文件；同一运行目录再次 setup 后准备不会因旧标记跳过或沿用失败。

#### Scenario: 采集无首条数据或提前退出

- Test/check:
  - [X] performance/gui/test_env_control.py::EnvControlTests::test_first_pool_row_requires_data
  - [X] performance/gui/test_env_control.py::EnvControlTests::test_sql_sampler_early_exit_fails_without_first_data
- Assertion scope: 仅头部没有数据行的 `pool.csv` 不算首条数据；采集进程无首条数据即退出时抛错并清理状态。

#### Scenario: 停止采集不误杀进程

- Test/check:
  - [X] performance/gui/test_env_control.py::EnvControlTests::test_pid_alive_does_not_terminate_process
- Assertion scope: 对运行中的真实子进程执行存活探测后进程仍存活且未退出。
