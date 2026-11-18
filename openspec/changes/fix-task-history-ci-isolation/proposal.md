# Proposal

## Why

PR79后端全量运行暴露TaskHistoryMysqlTest的全局任务计数隔离假设，导致backend失败并连带quality-gate失败。

## What Changes

仅修复historyPagingUsesDocumentedSizeAndKeywordBounds及create辅助方法，按独立SQL基数校验空关键词与非空关键词，保留所有边界拒绝和夹具清理。校正C表TC-HISTORY-019对应预期和受影响源码链接，保存本地与远端CI验证证据，按用户授权推送test-D并更新PR79。

## Capabilities

### New Capabilities

无，skip_specs=true。

### Modified Capabilities

无，不改变主规格或业务行为。

## Impact

仅TaskHistoryMysqlTest、报告C相关预期/链接和此变更资料。原D变更已由远端并行提交cc7a5055归档，其补测、报告及归档资料全部保留；本CI修复独立管理。原D与先前本地运行证据均保留，合并后的测试另行执行。不改业务代码、依赖或CI门禁，不强推，不重新归档远端已完成的变更。
