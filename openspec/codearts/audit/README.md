# 审计与关联区工具

本目录是 CodeArts 追踪证据的**只读核验**与关联区写入助手，全部只用 Python 标准库，不联远端、不改 `QUESTIONS.md` 或主 SPEC 正文。

| 文件 | 作用 |
|---|---|
| `verify.py` | 跨模块验收：草稿结构、来源 Requirement 精确存在、主 SPEC 覆盖、checkpoint 证据、主 SPEC 关联区 norm，以及轻量清单 `manifest.json` 的永久映射与 SPEC 覆盖校验。 |
| `assoc_footer.py` | 关联区计划（`plan`）、打印（`render`）、写入（`apply --write`）、比对（`check`）。任一被引用工作项缺确证 `detail_url` 即拒绝写入。 |
| `test_remote_stage.py` / `test_assoc_footer.py` | 离线 fixture 验证（含缓存回退、仓库优先、缺证据不冒充完成、清单校验）。 |
| `fixtures/` | 测试用最小 SPEC 与草稿样例。 |

## 运行证据来源

当前规格的改名与条款归并登记在 [`../spec-migrations.json`](../spec-migrations.json)。审计与关联区计划只转换用于判定的来源副本；一条旧要求拆为多条新要求时，全部落点都须存在并计入覆盖。旧草稿、checkpoint、冻结基线及固定提交上的反链保持原样，远端描述仍按原始证据核对。

可用 `--spec-migrations <文件>` 或 `CODEARTS_SPEC_MIGRATIONS` 显式选择映射；未登记旧名仍报错，非法映射不会静默放行。迁移后的清单来源指向现行规格，`source_revision` 仍记录既有远端反链版本，离线兼容不表示重新实时回读。

完整 `draft.json` / `remote.json` checkpoint 不进版本库，镜像在仓库根 `.cache/codearts/modules/`。两个工具都按 **仓库 `modules/` 优先、本地镜像回退** 读取：

```powershell
python -B openspec/codearts/audit/verify.py --require-remote --strict   # 最终严格验收（读缓存）
python -B openspec/codearts/audit/verify.py --no-cache                  # 只读仓库：缺证据只报告未实时核验
python -B openspec/codearts/audit/assoc_footer.py plan                  # 计划写入 .cache/codearts/audit/
```

`--cache-dir` 指定镜像目录（默认 `.cache/codearts`，可用环境变量 `CODEARTS_CACHE_DIR` 覆盖）。缓存缺失时 `plan` 的「可写」为 0、`verify` 记 PENDING/REVIEW，**绝不声称完成**；清单只能证明静态期望与 SPEC 覆盖，永久映射仍需 checkpoint 才能实时核对。

## 已移入缓存的报告

`assoc-plan.json` / `assoc-plan.md`（完整关联区计划）、`audit-notes.md`、`coverage.md`（上一轮严格验收报告）都在 `.cache/codearts/audit/`。仓库只保留本说明与工具源码；结论摘要见 [`../inventory.md`](../inventory.md)。排期与规划的远端证据在 `.cache/codearts/planning/`。

## 已登记的决策（不是放宽校验）

两处需要人工决策、且已被明确登记的情形，工具按登记判定，未登记时仍报 REVIEW：

| 登记 | 位置 | 语义 |
|---|---|---|
| `CROSS_MODULE_AGGREGATES` | `verify.py` 顶部 | 模块对业务主规格的**横切聚合**（公共能力承担各表的计数/统一错误族要求）；表的所有权与全量 Requirement 覆盖仍属原模块，未登记的跨模块覆盖仍报 REVIEW。 |
| `LEGACY_NODE_KEYS` | `verify.py` 顶部 | 迁移后**保留的历史 source key**（改父级/模块但不重命名来源标识，保证可追溯）；未登记的 key 前缀不符仍报 REVIEW。 |

## 稳定反链与缓存衔接（历史事实）

初始化批次曾把 205 个工作项的反向引用统一改为固定提交 `90b0673acd9cb0b6306ea674bd905bccc2073d00`（只读核验 `link-migration/reports/verification.json`：checked 205 / failures 0）；迁移前基线完整冻结在 `.cache/codearts/baseline-history/pre-stable-links/`（逐文件 SHA256，不可覆盖）。

**43ab430c 同步**把全部 217 个工作项的来源规格反链与描述文本一起重写为 `43ab430caab7581a6404d875cc646d751836ee6d`（`codearts_req.py` 不再硬编码提交，默认读 `manifest.json` 的 `source_revision`），并用 `ShowIssueV4` 逐项回读核对描述 SHA256、名称、模块与父级（217/217，`problems=[]`），再用 `ListIssuesV4` 核对项目级 ID 集合（217/217，无缺失/多余）。同步前的清单与 12 个 checkpoint 冻结在 `.cache/codearts/baseline-history/pre-43ab430c/`（完整逐字节副本随批次保存在缓存）；本轮实时回读与 checkpoint SHA256 见 `.cache/codearts/live-verification.json`，逐文件校验见 `.cache/codearts/CACHE-MANIFEST.json`（旧哈希保留在 `previous_hashes`，历史条目只追加）。初始化批次的长报告原文未改，只在末尾附批次说明。

一次性迁移工具（`scripts/stabilize_links.py` 及其测试）已随批次迁出跟踪，只读保留在 `.cache/codearts/tool-retirement/`；完整过程叙述见该目录 `history-notes.md`。
