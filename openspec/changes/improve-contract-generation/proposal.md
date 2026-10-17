# Proposal

## Why

两条后端分支遇到本机 Dart 生成故障或客户端契约未同步，现有回归只检查漂移，缺少可复用的远端刷新入口。生成脚本还可能将指定的 Flutter 与 PATH 中另一份 Dart 混用。

## What Changes

- 生成脚本统一使用所选 Flutter SDK 内的 Dart，输出实际工具版本，缺失时明确失败。
- 提供固定 Linux/Flutter/JDK/临时 MySQL 的手动刷新工作流，复用现有导出与生成链路，上传两份契约、生成物及来源与哈希清单；不自动提交。
- 对工作流自身及生成工具的 PR 修改实跑刷新，校验同一源码再次生成无变化。
- 自动回归仍只检查、发现漂移即失败，不以刷新替代验收；不绑定业务 API、不升级依赖、不合入业务分支。

## Capabilities

### New Capabilities

无。

### Modified Capabilities

- `procedure--ci-pipeline`: 手动刷新产物与自动漂移门禁分离，并保存可核对的来源。
- `standard--backend-api-contract`: 客户端生成使用同一 Flutter SDK 自带的 Dart，避免 PATH 混用。

## Impact

修改 `scripts/generate-clients.sh`，新增生成工作流、清单校验工具及测试，更新 CI 使用说明。修复独立提向 `dev`，业务分支随后同步并各自提交其契约生成物。
