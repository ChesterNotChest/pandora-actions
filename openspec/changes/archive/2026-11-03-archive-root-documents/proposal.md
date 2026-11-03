# Proposal

## Why

独立文档目录使验证记录和设计资料脱离对应变更，后续查找与维护困难。

## What Changes

- 根据 Git 首次引入时间和内容归属，将原有资料迁入对应的 OpenSpec 已归档变更，并修复现用引用。
- 禁止仓库根部独立 `docs` 目录及版本控制范围中的嵌套 `docs` 路径，通过共享质量门禁检查。

## Capabilities

### New Capabilities

无。

### Modified Capabilities

- `standard--repo-layout`：规定资料归属位置与禁止独立 docs 的质量门禁。

## Impact

涉及资料路径、截图导出位置、仓库布局规格以及 GitHub Actions 和 Jenkins 的共享检查。
