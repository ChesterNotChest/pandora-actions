# 审计与关联区工具

本目录是 CodeArts 追踪证据的**只读核验**与关联区写入助手，全部只用 Python 标准库，不联远端、不改 `QUESTIONS.md` 或主 SPEC 正文。

| 文件 | 作用 |
|---|---|
| `verify.py` | 跨模块验收：草稿结构、来源 Requirement 精确存在、主 SPEC 覆盖、checkpoint 证据、主 SPEC 关联区 norm，以及轻量清单 `manifest.json` 的永久映射与 SPEC 覆盖校验。 |
| `assoc_footer.py` | 关联区计划（`plan`）、打印（`render`）、写入（`apply --write`）、比对（`check`）。任一被引用工作项缺确证 `detail_url` 即拒绝写入。 |
| `test_remote_stage.py` / `test_assoc_footer.py` | 离线 fixture 验证（含缓存回退、仓库优先、缺证据不冒充完成、清单校验）。 |
| `fixtures/` | 测试用最小 SPEC 与草稿样例。 |

## 运行证据来源

完整 `draft.json` / `remote.json` checkpoint 不进版本库，镜像在仓库根 `.cache/codearts/modules/`。两个工具都按 **仓库 `modules/` 优先、本地镜像回退** 读取：

```powershell
python -B openspec/codearts/audit/verify.py --require-remote --strict   # 最终严格验收（读缓存）
python -B openspec/codearts/audit/verify.py --no-cache                  # 只读仓库：缺证据只报告未实时核验
python -B openspec/codearts/audit/assoc_footer.py plan                  # 计划写入 .cache/codearts/audit/
```

`--cache-dir` 指定镜像目录（默认 `.cache/codearts`，可用环境变量 `CODEARTS_CACHE_DIR` 覆盖）。缓存缺失时 `plan` 的「可写」为 0、`verify` 记 PENDING/REVIEW，**绝不声称完成**；清单只能证明静态期望与 SPEC 覆盖，永久映射仍需 checkpoint 才能实时核对。

## 已移入缓存的报告

`assoc-plan.json` / `assoc-plan.md`（完整关联区计划）、`audit-notes.md`、`coverage.md`（上一轮严格验收报告）都在 `.cache/codearts/audit/`。仓库只保留本说明与工具源码；结论摘要见 [`../inventory.md`](../inventory.md)。排期与规划的远端证据在 `.cache/codearts/planning/`。

## 稳定反链与缓存衔接（历史事实）

205 个工作项的反向引用已真实改为固定提交 `90b0673acd9cb0b6306ea674bd905bccc2073d00`（只读核验 `link-migration/reports/verification.json`：checked 205 / failures 0）；迁移前基线完整冻结在 `.cache/codearts/baseline-history/pre-stable-links/`（逐文件 SHA256，不可覆盖）。缓存 checkpoint 的 `response`/`expected_description`/`verified_at` 按已核验 after 的实测读取快照衔接，意图/源键/ID 不变；规划非日期基线仅 description 推进。复制 after 快照只是缓存读取记录，不代表远端改字段；`live-verification.json` 未伪造新的实时调用。

一次性迁移工具（`scripts/stabilize_links.py` 及其测试）已随批次迁出跟踪，只读保留在 `.cache/codearts/tool-retirement/`；完整过程叙述见该目录 `history-notes.md`。