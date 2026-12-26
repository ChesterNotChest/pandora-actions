# Proposal

## Why

CodeArts 的历史映射与当前主规格已发生漂移，既有覆盖与远端描述不能代表当前需求。需要恢复可核对的双向追踪。

## What Changes

- 盘点现行规格与历史工作项的差异，复用有效工作项，按职责补充缺失需求。
- 回读并更新 CodeArts，维护本地永久映射和规格关联区，保留未决问题与历史证据。
- 验证覆盖、层级、去重及双向引用，记录实际核验结果。

## Capabilities

### New Capabilities

无。

### Modified Capabilities

无；执行现有 `standard--codearts-traceability`，不改变业务需求。

## Impact

涉及 CodeArts 项目、`openspec/codearts`、主规格关联区及本地忽略的核验缓存；不修改业务实现。
