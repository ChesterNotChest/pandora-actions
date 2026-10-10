# Proposal

## Why

即将以表模块为单位初始化 CodeArts 需求管理，需要统一规格与需求项的关联格式，使组员能从 SPEC 找到规划与验收条目，也能从需求项回到规格。

## What Changes

- 新增 `standard--codearts-traceability`，规定 backend/frontend 主规格末尾的 CodeArts 关联区、真实链接、跨模块归属与维护方式。
- 在 OpenSpec 目录索引中登记该规范。
- 本次仅落地关联规范；需求建库与存量规格的链接填充由后续初始化工作执行。

## Capabilities

### New Capabilities

- `standard--codearts-traceability`: SPEC 与 CodeArts 模块及 Epic、Feature、Story 的双向追溯规范。

### Modified Capabilities

无。

## Impact

仅影响 OpenSpec 文档与需求管理约定，不改变业务合同、页面划分、应用代码或远端 CodeArts 数据。
