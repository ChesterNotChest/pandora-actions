# procedure--ci-pipeline Test Plan

Spec: [spec.md](spec.md)

Mapping only. `[X]` 表示对应检查脚本用例已核对存在；`[ ]` 表示尚无确认覆盖。勾选不代表最近一次流水线运行结果，结果见 GitHub Actions。

## Current Mapping

### Requirement: 构建在流水线环境完成

#### Scenario: 部署目标上无编译工具链

- Test/check:
  - [ ] 无自动化检查；由部署评审与宿主机清单保证
- Assertion scope: 暂无。
- Coverage note: 该要求描述部署目标的环境事实，仓库内没有可执行的断言；未用 Dockerfile 静态描述冒充测试。

#### Scenario: 部署目标上不执行编译

- Test/check:
  - [ ] 无自动化检查
- Assertion scope: 暂无。
- Coverage note: 与上一条同源，需在部署验收时确认。

### Requirement: 构建顺序

#### Scenario: 客户端构建先于服务端打包

- Test/check:
  - [X] scripts/ci/tests/test_check_backend.py::test_clean_verify_runs_before_coverage_and_keeps_frontend_sources
- Assertion scope: 后端检查先执行 clean verify 并保留前端产物，构建顺序由脚本保证。

#### Scenario: 产物中包含管理端资源

- Test/check:
  - [X] scripts/ci/tests/test_precompress_admin_web.py::test_three_large_resource_types_round_trip_and_are_reproducible
- Assertion scope: 管理端 web 资源参与构建并可重复生成，压缩产物与清单一致。

### Requirement: 镜像在部署目标构建

#### Scenario: 流水线不依赖容器构建能力

- Test/check:
  - [ ] 无自动化检查；由 workflow 静态评审保证
- Assertion scope: 暂无。
- Coverage note: `.github/workflows` 不含 docker build；该事实未被脚本断言。

#### Scenario: 部署目标执行镜像构建

- Test/check:
  - [X] scripts/ci/tests/test_deployment_init.py::test_application_container_reaps_healthcheck_children
- Assertion scope: 应用容器作为 init 进程正确回收健康检查子进程，说明镜像由部署目标构建并运行。

#### Scenario: 镜像带有可回溯的版本标识

- Test/check:
  - [X] scripts/ci/tests/test_client_artifact.py::test_complete_output_and_versions_roundtrip
- Assertion scope: 生成物与来源、版本、校验和一起记录，可回溯到具体提交。

#### Scenario: 回归环境运行独立测试数据库

- Test/check:
  - [X] scripts/ci/tests/test_runner_mysql_preflight.py::test_backend_probes_both_lock_tables
  - [X] scripts/ci/tests/test_runner_mysql_preflight.py::test_contract_does_not_gain_lock_probes
- Assertion scope: 后端回归使用独立 MySQL 并预检锁表授权，契约链路不混用该数据库。

### Requirement: 凭据不落版本库

#### Scenario: 流水线文件中无凭据

- Test/check:
  - [ ] 无自动化检查；需人工或密钥扫描
- Assertion scope: 暂无。
- Coverage note: 仓库没有对 workflow 做凭据扫描的用例。

#### Scenario: 凭据在输出中脱敏

- Test/check:
  - [X] scripts/ci/tests/test_check_pr.py::test_checker_does_not_eval_or_shell_out
- Assertion scope: PR 检查器把正文当数据读取，不执行正文内容，避免把凭据或命令带入执行。
- Coverage note: 未覆盖日志脱敏断言。

#### Scenario: 非凭据的环境相关值可外部调整

- Test/check:
  - [X] scripts/ci/tests/test_contract.py::test_normalization_removes_only_environment_server
- Assertion scope: 契约比对只归一化环境相关的 server 字段，其余内容仍参与比较。

### Requirement: 流水线失败即阻断

#### Scenario: 测试失败时停止

- Test/check:
  - [X] scripts/ci/tests/test_frontend_checks.py::test_format_failure_stops_before_analysis_and_tests
- Assertion scope: 格式检查失败即停止，不继续执行分析与测试，流水线以非零退出。

#### Scenario: 构建失败时停止

- Test/check:
  - [X] scripts/ci/tests/test_generate_clients.py::test_pub_get_failure_stops_before_dart_build
  - [X] scripts/ci/tests/test_generate_clients.py::test_dart_build_failure_is_not_success
- Assertion scope: 依赖安装或客户端生成失败都以非零退出，不继续后续步骤。

#### Scenario: 部署失败可被察觉

- Test/check:
  - [X] scripts/ci/tests/test_deployment_staging.py::test_failed_upload_preserves_old_target_jar
- Assertion scope: 上传失败保留旧产物并给出失败，不伪装成部署成功。

### Requirement: Actions 提供合入前回归反馈

#### Scenario: 后端测试失败

- Test/check:
  - [X] scripts/ci/tests/test_check_backend.py::test_clean_verify_runs_before_coverage_and_keeps_frontend_sources
- Assertion scope: 后端回归在 coverage 之前执行 clean verify，失败即阻断。
- Coverage note: 该用例验证顺序与产物保留，未直接断言「测试红即失败」的退出码。

#### Scenario: 正文编辑

- Test/check:
  - [X] scripts/ci/tests/test_check_pr.py::test_new_only_is_valid
  - [X] scripts/ci/tests/test_check_pr.py::test_placeholder_items_are_rejected
- Assertion scope: PR 正文的 NEW/FIX 栏目按真实条目校验，占位文字不能通过。

### Requirement: 平台复用检查且部署责任明确

#### Scenario: 相同服务端检查

- Test/check:
  - [X] scripts/ci/tests/test_check_backend.py::test_backend_check_delegates_to_dedicated_script
- Assertion scope: 后端检查委托给专用脚本，Actions 与人工执行同一份检查。

### Requirement: 契约链路检查阻断漂移

#### Scenario: 只修改接口实现

- Test/check:
  - [X] scripts/ci/tests/test_contract.py::test_real_contract_drift_rejected
- Assertion scope: 只改实现不改快照会产生真实漂移，契约检查以非零退出阻断。

#### Scenario: 生成链路失败

- Test/check:
  - [X] scripts/ci/tests/test_generate_clients.py::test_dart_build_failure_is_not_success
- Assertion scope: 客户端生成失败不被当成成功，阻断后续步骤。

### Requirement: 检查报告与必需检查分离

#### Scenario: 工作流首次落库

- Test/check:
  - [X] scripts/ci/tests/test_check_pr.py::test_template_contains_required_markers
- Assertion scope: PR 模板包含必需栏目标记，格式检查与业务检查分开呈现。
- Coverage note: 「首次落库」的仓库状态无法在脚本单测中断言。

### Requirement: 手动契约刷新与自动漂移门禁分离

#### Scenario: 本机无法运行生成器

- Test/check:
  - [X] scripts/ci/tests/test_generate_clients.py::test_missing_paired_dart_fails_without_path_fallback
- Assertion scope: 缺少配套 Dart SDK 时显式失败，不回退到 PATH 中的其他版本。

#### Scenario: 取回的生成物发生变化

- Test/check:
  - [X] scripts/ci/tests/test_client_artifact.py::test_modified_missing_and_extra_outputs_rejected
- Assertion scope: 修改、缺失或多余的生成物都会被拒绝，取回产物必须与清单一致。

#### Scenario: Windows 取回 Linux 生成产物

- Test/check:
  - [X] scripts/ci/tests/test_client_artifact.py::test_windows_input_line_endings_accept_linux_manifest
- Assertion scope: Windows 行尾归一化后仍接受 Linux 生成的清单与产物。

#### Scenario: 原分支仍未提交生成物

- Test/check:
  - [X] scripts/ci/tests/test_client_artifact.py::test_uncommitted_source_is_not_attributed_to_head
  - [X] scripts/ci/tests/test_contract.py::test_real_contract_drift_rejected
- Assertion scope: 未提交的源码不归到 HEAD；漂移检查要求生成物随源码一起提交。
