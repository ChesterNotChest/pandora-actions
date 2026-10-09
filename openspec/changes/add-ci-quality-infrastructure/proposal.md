# Proposal

## Why

现有 Jenkins 负责构建与部署，但 PR 缺少自动回归、契约漂移和覆盖率报告，报告格式也只靠人工约定。本次在 master 建立可复用的检查入口，让 GitHub Actions 负责合入前反馈，Jenkins 保留发布验证与部署。

## What Changes

- 增加 GitHub Actions 的规格、基础设施脚本、Java、Flutter 与完整契约链路检查，失败产生可见的检查结果。
- 增加 NEW / FIX 的 PR 模板和轻量格式校验，允许省略无内容栏目，验证说明、通过率和 COMING 均为可选；编辑正文后重验。
- Java 接入 JaCoCo，Flutter 输出 LCOV；独立统计两端覆盖率和报告基线，初期不设置未经测量的覆盖率阈值。
- 抽取可供本地、Actions 与 Jenkins 调用的检查脚本，保留既有客户端先构建、服务端后打包及部署顺序。
- 清退 Q-50 的人工契约校验缺口；其他未决问题继续保留。整理权限矩阵的既有 Markdown 结构，使全库严格校验可运行，不改变矩阵内容。

## Capabilities

### New Capabilities

- `standard--pull-request-format`：PR 的栏目、非占位内容、验证说明及自动校验边界。
- `standard--test-coverage`：代码覆盖率的统计、报告、基线与测试语义的独立约束。

### Modified Capabilities

- `procedure--ci-pipeline`：Actions 与 Jenkins 的职责、共享检查入口、回归结果和契约链路放行。

## Impact

涉及 .github、scripts/ci、Jenkinsfile、ci/Dockerfile 的工具链和 junit 插件、Maven 覆盖率插件、Flutter 生成配置及必需依赖、契约输入和派生客户端、OpenSpec 主规格及变更记录、QUESTIONS.md。不修改业务功能或部署凭据。仓库文件完成后另行推送才会在 GitHub 执行；合入必需检查通过仓库设置启用，不把本地验证冒充远端运行记录。
