# standard--repo-layout Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 仓库顶层结构

#### Scenario: 顶层结构符合约定

- Test/check:
  - [ ] `Get-ChildItem -Force -Directory | Select-Object -ExpandProperty Name`
- Assertion scope: 核对仓库根目录的目录清单是否符合规格。
- Coverage note: 尚未确认检查结果；本地缓存和工具生成目录也可能影响检查。

#### Scenario: 遗留目录已清除

- Test/check:
  - [ ] `Test-Path pandora_server/backend; Test-Path pandora_server/frontend`
- Assertion scope: 检查服务端目录中是否存在两个遗留目录。
- Coverage note: 尚未确认检查结果。

### Requirement: 客户端工程承载两个端

#### Scenario: README 说明管理端位置

- Test/check:
  - [ ] `Get-Content pandora_actions/README.md`
- Assertion scope: 阅读文档，核对管理端 UI 所在工程、入口和构建命令。
- Coverage note: 尚未确认文档是否完整说明上述内容。

### Requirement: 版本控制忽略规则

#### Scenario: 构建产物不被追踪

- Test/check:
  - [ ] `git check-ignore -v pandora_actions/build/example pandora_actions/.dart_tool/example pandora_server/target/example pandora_actions/node_modules/example`
- Assertion scope: 检查所列示例路径是否匹配忽略规则。
- Coverage note: 尚未确认规则；示例路径检查不能代替实际构建后检查所有未追踪产物。

#### Scenario: IDE 与系统文件不被追踪

- Test/check:
  - [ ] `git check-ignore -v .idea/workspace.xml .vscode/settings.json .DS_Store Thumbs.db`
- Assertion scope: 检查所列示例文件是否匹配忽略规则。
- Coverage note: 尚未确认规则；示例检查不能证明所有用户级配置均被忽略。

### Requirement: 独立文档目录禁止与门禁

#### Scenario: 根目录存在 docs

- Test/check:
  - [X] `scripts/ci/tests/test_check_no_docs.py::NoDocsTest.test_empty_root_docs_fails`
- Assertion scope: 空的根目录 docs 被发现并返回路径。
- Coverage note: 测试直接检查发现函数，未断言门禁进程退出码和报告输出。

#### Scenario: 版本控制范围包含嵌套 docs

- Test/check:
  - [X] `scripts/ci/tests/test_check_no_docs.py::NoDocsTest.test_nested_untracked_and_tracked_docs_fail`
- Assertion scope: 已跟踪和未跟踪的嵌套 docs 文件均被发现并返回路径。
- Coverage note: 测试未断言门禁进程退出码和报告输出。

#### Scenario: 资料归档且无独立 docs

- Test/check:
  - [X] `scripts/ci/tests/test_check_no_docs.py::NoDocsTest.test_clean_and_archived_evidence_pass`
  - [X] `scripts/ci/tests/test_check_no_docs.py::NoDocsTest.test_ignored_dependencies_do_not_fail`
- Assertion scope: 归档资料不触发检查；忽略目录中的 docs 不计入检查。
- Coverage note: 测试直接检查发现函数，未断言门禁进程成功退出。
