## 已验证的最终结构

- 48 份主规格：11 个 `backend--` 业务表模块、7 个 `standard--backend-` 技术标准，其余前端、标准与流程分类保留。
- 原认证安全与密码仓储入口已归用户模块，原安全主规格退役；用户模块为 22 条要求、58 个场景。职位权限、准入名单与其他业务表合同未改。
- 日志模块定义原文保存与报告失败衔接，报告模块及错误标准通过引用使用。
- 所有主规格与本次变更通过 OpenSpec 严格校验；现行清单覆盖 318 条 Requirement，所有 217 个工作项的 ID、名称、模块、父级与历史反链版本保留。

## 完整性证据

迁移前 Git 基线：`89203754466ce6437f1925e6f41ab661bc935792`。本地工作区快照位于 `.cache/openspec/separate-backend-standards/baseline.json`，SHA256：`eb3a35f6a302f8ee566c0a3dc93c22a9be83a9eecfd16e6d6a7045b704c3faf5`。

`migration-map.json` 提供全部 320 条原要求及 804 个原场景的落点；其中密码条款存在一对多归并映射。744 个非用户场景均作全文对照，其中 739 个只替换规格标识、5 个按明确的命名/归属修正核对；其余 60 个用户相关来源场景经映射及独立人工复核。34 条不涉及业务归属调整的技术要求全文核对一致。158 个既有归档文件的 SHA256 均未变，权限矩阵与除用户、报告衔接外的业务合同全文也经引用归一后核对一致。

机械检查脚本及结果保存在 `.cache/openspec/separate-backend-standards/verify_migration.py`、`verification-summary.json`。DSH（官方 `deepseek-flash`）执行用户条款归并及独立只读复核；主代理核对了全部归并要点，并补齐用户错误表的 `RATE_LIMITED / 429`。复核提到的 null 场景计数经 JSON 实测为 3，说明中的原计数正确，不采纳误报。

## 测试与工具验收

- `openspec validate --all --strict`：主规格与本次变更全部通过。
- `python -B -m unittest discover -s openspec/codearts/scripts/tests`：123 项通过。
- `python -B -m unittest discover -s openspec/codearts/audit -p 'test_*.py'`：60 项通过。
- `python -B -m unittest discover -s scripts/ci/tests`：48 项通过。
- `manifest_store.py check`：12 模块 / 217 工作项 / 48 规格 / 318 要求，结构及 Story 覆盖通过。
- 真实本地缓存生成的关联区计划：48 规格，迁移涉及的用户与 7 份技术标准无阻断项，用户归属仍为 user，无旧技术规格的写盘目标。
- `bash -n githooks/pre-commit` 与 `git diff --check` 通过；钩子执行位仍为 `100755`。

本轮仅修改规格、追踪兼容工具及说明引用，未改 Java/Dart 运行逻辑或数据库。DSH 子代理因其 Windows shell 沙箱初始化失败未能自行运行测试；上述结果均由主代理实际执行确认。

## 既有历史审计限制

完整 `verify.py --require-remote --strict` 的离线历史审计仍有 38 个 FAIL 和 1 个 REVIEW：旧草稿引用已关闭的 Q 编号、任务进度及详情旧标题、用户—部门关系维护条款未覆盖等。以迁移前主规格、原清单及 Git 基线中的原审计实现重新运行，与迁移后逐项比较，失败和待复核集合完全相同，本次新增项为零。对照报告：`.cache/openspec/separate-backend-standards/audit-baseline-comparison.json`。

历史冻结基线检查也如实报告原任务进度及详情标题的两处既有漂移；本次只兼容已经登记的迁移，不将这些无关旧问题加入映射以消除报错。未覆盖历史缓存，未联网重写或重新核验 CodeArts 远端对象。
