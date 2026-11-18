# Proposal

## Why

主报告D部分CORE-095～CORE-121尚有旧分类、笼统输入及“同上/无异常域”占位，与C部分范本不一致。需要逐个方法核实业务断言，按同一格式完成D的用例与当前执行证据。

## What Changes

- 仅整理D的27个方法，用五列表格、具体参数tuple、VEC/IEC和“查看测试”链接替换旧表，保留业务归属编号和已有有效用例。
- 优先在既有部门、团队、成员、评论、审计测试中补真实约束的五点边界；用真实SQLite验证无效目标不会误停用其他关系。
- 对照6个既有主规格更新D范围的测试映射，执行负责范围的JUnit、SQLite和隔离MySQL测试并记录数量、失败和跳过。

## Capabilities

### New Capabilities

无；skip_specs=true，不引入或改变业务要求。

### Modified Capabilities

无。仅修正测试、报告和映射，不改变主规格spec.md。

## Impact

openspec/后端核心业务测试用例报告.md的D部分及顶部汇总、6份主规格test-plan.md、对应既有Java测试、此变更的计划与本地证据。业务代码、A/B/C/E正文、依赖、CI、迁移不改。后续补足与归档在本PR完成。
