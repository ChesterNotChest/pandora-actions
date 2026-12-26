# Test Plan

本变更 `skip_specs: true`，不新增或修改业务场景，因此无场景映射。

机械检查：

- `python -B openspec/codearts/scripts/manifest_store.py check`：核对清单结构和当前规格覆盖。
- `python -B openspec/codearts/audit/verify.py --require-remote --strict`：使用已核验的最新 checkpoint 检查覆盖和远端证据。
- `python -B openspec/codearts/audit/assoc_footer.py check`：核对关联区，确认实际检查数量非零且覆盖适用规格。
- 逐工作项实时回读，核对名称、描述、模块、父级和反向链接，并检查项目工作项集合及重复项。
- `python -B -m unittest discover -s openspec/codearts/scripts/tests` 和 `python -B -m unittest discover -s openspec/codearts/audit -p 'test_*.py'`：校验工具回归。

具体步骤：保存 `python -B openspec/codearts/scripts/codearts_req.py modules` 与 `issues` 的分页输出；对每个列表 ID 调用 `HcloudClient.show_issue` 并保存原始详情与 SHA256。比较列表与详情 ID 集合、重复 ID、模块 ID、tracker、父级和名称；对照来源按同一模块和业务行为人工复核可能重复项，并将未决候选与未覆盖条款记入审计报告。重建 draft/checkpoint 前先验证符合工具输入结构且每项有可追溯回读；历史材料缺失或来源无法确定时保留 PENDING，严格命令失败不得按成功报告。
