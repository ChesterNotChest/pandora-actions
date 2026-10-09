## 1. 规范

- [x] 1.1 定四个门类前缀及其管辖
- [x] 1.2 定页面规格的判定口径：按落点，页面一律进 `frontend--`
- [x] 1.3 写明只约束新增，存量保留原名
- [x] 1.4 以 `self-contained-build` 为例核对兜底：跨两端者归 `standard--`，四类穷尽
- [x] 1.5 明确 `archive/` 不在校验范围

## 2. 钩子

- [x] 2.1 编写 `githooks/pre-commit`
- [x] 2.2 补执行位：`git update-index --chmod=+x githooks/pre-commit`，核对应为 `100755`
- [x] 2.3 验证（拒绝）：新增一个无前缀 capability，确认提交被拒且不产生提交
- [x] 2.4 验证（放行）：同一 capability 改为带前缀，确认提交通过
- [x] 2.5 验证（放行）：只改既有 capability 正文，确认不触发
- [x] 2.6 验证（放行）：改动 `openspec/changes/archive/` 下的内容，确认不触发
- [x] 2.7 验证（引导）：确认拒绝信息含四个门类的管辖与合规范例
- [x] 2.8 确认 `openspec validate --specs --strict` 与 `openspec validate define-spec-naming --strict` 均通过

> 2.3 与 2.4 各做两次：先直接执行脚本，再走一次真实 `git commit` —— 后者验证的是 `core.hooksPath` 确实把钩子接上了，而不只是脚本自身能跑（真实提交被拒后 HEAD 未移动）。

## 3. 归档

- [x] 3.1 确认存量 24 个 capability 无一被改名
- [ ] 3.2 归档本 change —— **待定**：本条规则先以「已录入、未归档」的状态存在，归档与否由需求方决定
