# standard--repo-layout Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 仓库顶层结构

#### Scenario: 顶层结构符合约定

- Test/check:
  - [X] scripts/ci/tests/test_repo_layout.py::RepoLayoutTest.test_required_project_directories_exist
  - [ ] `manual check: enumerate the repository root and compare it with the three-directory rule`
- Assertion scope: 断言 `openspec/`、`pandora_actions/`、`pandora_server/` 三个目录都存在；人工检查计划按规格字面枚举根目录。
- Coverage note: 该用例只检查三个目录存在，不检查“仓库根仅包含三个目录”。当前检出根目录另有 `.github/`、`ci/`、`deploy/`、`githooks/`、`scripts/`，规格这一句与现状不符，且没有门禁断言该字面约束。

#### Scenario: 遗留目录已清除

- Test/check:
  - [X] scripts/ci/tests/test_repo_layout.py::RepoLayoutTest.test_legacy_server_directories_are_absent
- Assertion scope: 断言 `pandora_server/backend/` 与 `pandora_server/frontend/` 均不存在。

### Requirement: 客户端工程承载两个端

#### Scenario: README 说明管理端位置

- Test/check:
  - [X] scripts/ci/tests/test_repo_layout.py::RepoLayoutTest.test_client_readme_documents_admin_ui_entrypoint_and_build_command
- Assertion scope: 读取 `pandora_actions/README.md`，断言其中说明管理后台 UI 在本工程内，并出现入口 `lib/main_admin.dart` 与 `flutter build web` 构建命令。
- Coverage note: 只核对文档中的三个关键表述，不校验命令参数是否与当前构建脚本完全一致。

### Requirement: 版本控制忽略规则

#### Scenario: 构建产物不被追踪

- Test/check:
  - [X] scripts/ci/tests/test_repo_layout.py::RepoLayoutTest.test_gitignore_covers_build_ide_and_os_paths
- Assertion scope: 对 `pandora_actions/build/`、`.dart_tool/`、`pandora_server/target/`、`pandora_actions/node_modules/` 四个示例路径执行 `git check-ignore`，断言均命中忽略规则。
- Coverage note: 这是忽略规则匹配检查，不是完成构建后的实际 `git status`；只覆盖示例路径，不枚举全部构建产物。

#### Scenario: IDE 与系统文件不被追踪

- Test/check:
  - [X] scripts/ci/tests/test_repo_layout.py::RepoLayoutTest.test_gitignore_covers_build_ide_and_os_paths
- Assertion scope: 对 `.idea/workspace.xml`、`.vscode/settings.json`、`.DS_Store`、`Thumbs.db` 执行 `git check-ignore`，断言均命中忽略规则。
- Coverage note: 示例检查不能证明所有用户级 IDE 配置和系统文件都被忽略。

### Requirement: 独立文档目录禁止与门禁

#### Scenario: 根目录存在 docs

- Test/check:
  - [X] scripts/ci/tests/test_check_no_docs.py::NoDocsTest.test_empty_root_docs_fails
  - [X] scripts/ci/tests/test_check_no_docs.py::NoDocsTest.test_main_reports_root_docs_and_exits_nonzero
- Assertion scope: 空根目录 `docs/` 被 `find_docs` 发现；`check_no_docs.main()` 返回 1，并把 `docs/` 报告到 stderr。

#### Scenario: 版本控制范围包含嵌套 docs

- Test/check:
  - [X] scripts/ci/tests/test_check_no_docs.py::NoDocsTest.test_nested_untracked_and_tracked_docs_fail
  - [X] scripts/ci/tests/test_check_no_docs.py::NoDocsTest.test_main_reports_nested_docs_and_exits_nonzero
- Assertion scope: 已跟踪和未跟踪的嵌套 `docs` 文件都能被发现；`main()` 对嵌套路径返回 1 并把具体文件路径报告到 stderr。

#### Scenario: 资料归档且无独立 docs

- Test/check:
  - [X] scripts/ci/tests/test_check_no_docs.py::NoDocsTest.test_clean_and_archived_evidence_pass
  - [X] scripts/ci/tests/test_check_no_docs.py::NoDocsTest.test_ignored_dependencies_do_not_fail
  - [X] scripts/ci/tests/test_check_no_docs.py::NoDocsTest.test_main_passes_clean_tree
- Assertion scope: OpenSpec 归档中的资料不触发检查；被 `.gitignore` 忽略的目录中的 `docs/` 不计入；干净仓库上 `main()` 返回 0。
- Coverage note: 忽略目录用例使用临时仓库中的 `.cache/` 规则，不枚举所有构建产物或缓存路径；归档路径仅使用一个代表性目录。
