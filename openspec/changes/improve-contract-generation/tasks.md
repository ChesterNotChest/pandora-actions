# Tasks

## 1. 生成脚本

- [x] 1.1 使用所选 Flutter 自带 Dart，输出版本并保留锁文件与失败语义；隔离脚本测试覆盖路径、PATH 诱饵、工具缺失及命令失败。

## 2. 远端刷新与取回

- [x] 2.1 实现输出来源及文件摘要清单，测试篡改、遗漏、额外文件、版本不匹配和路径越界均被拒绝。
- [x] 2.2 添加手动刷新工作流并对工具自身的 PR 实跑，固定工具链与独立测试库，成功时上传完整产物且不提交代码。
- [x] 2.3 文档说明同步 dev、选择业务分支、下载核对、评审提交及普通回归流程，明确自动门禁不刷新。

## 3. 集成与交付

- [x] 3.1 OpenSpec 严格校验、基础设施测试及脚本语法检查通过；以 PR Actions 实际验证刷新、重复生成一致及原回归门禁。
- [x] 3.2 提交独立工程 PR 到 dev，记录实际结果及分支保护要求，不带入业务代码或业务契约。

## Validation evidence

- 工程 PR：[#14](https://github.com/ChesterNotChest/pandora-actions/pull/14)，目标 dev；required checks 为 quality-gate、pr-format，另需一名评审批准。
- 初次提交 fdcfa2f 的[完整回归](https://github.com/ChesterNotChest/pandora-actions/actions/runs/39012841445)、[PR 真实生成](https://github.com/ChesterNotChest/pandora-actions/actions/runs/39012841419)和[分支手动运行](https://github.com/ChesterNotChest/pandora-actions/actions/runs/39012841214)全部成功，后两者完成重复生成一致性检查。
- 本地基础设施测试 72 项通过（Windows 文件符号链接权限导致 1 项跳过，该项由 Linux CI 执行）；OpenSpec 全量严格校验 49 项通过，脚本语法检查通过。
- 取回实测发现 Windows CRLF 输入摘要误报，已补输入行尾规范化和三项边界测试；最终修订另由 PR 检查重验，运行链接见 PR 验证说明。

## Workflow follow-up

- 获得仓库要求的评审批准后合入 dev，由业务成员同步并提交各自的真实生成物。
- 变更记录保留供审查，不自动归档。
