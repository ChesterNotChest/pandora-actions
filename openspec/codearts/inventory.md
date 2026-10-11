# CodeArts 初始化清单

项目：[爱与正义的火箭队（工作项列表）](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/workitem/list)，项目 ID `63a38a7675b34b5a8dfec42659837fe6`。

## 当前交付状态

12 个分类模块及 205 个工作项已真实录入；主代理独立实时回读全部工作项，核对标题、类型、父级、分类模块、完整描述与来源标识。项目级实时列表的 ID 集合与全部 checkpoint 完全一致，无额外或重复项。

**初始化已完成**：205 个工作项的详情链接与全部 44 份主规格关联区均已补齐，共 292 行关联。所有链接结合已回读的真实 ID 生成，精确核对项目、主机与编号。11 份业务表后端、17 份公共规格和 16 份前端均保留原正文与页面边界。

机器可读的永久映射见 [`manifest.json`](manifest.json)：12 模块 / 205 工作项（12 Epic + 56 Feature + 137 Story）/ 44 份 SPEC / 243 条 Requirement，含每个 source key 的真实 ID、tracker、父级与来源 Requirement。

## 存储边界（为什么仓库里看不到 draft/remote）

仓库**只提交**轻量清单与精简说明；以下完整证据镜像在仓库根 `.cache/codearts/`（同构目录，已 gitignore，可用 `CODEARTS_CACHE_DIR` 覆盖位置）：

| 内容 | 镜像路径（仓库根相对） |
|---|---|
| 模块草稿（含描述、依赖、待确认项） | `.cache/codearts/modules/<module>/draft.json` |
| 真实 checkpoint（模块/工作项 ID、响应、意图、详情链接） | `.cache/codearts/modules/<module>/remote.json` |
| 模块审查记录（12 份） | `.cache/codearts/modules/<module>/review.md` |
| 公共能力草稿分片（15 份） | `.cache/codearts/modules/common/features/*.json` |
| 最终实时回读证据（含 checkpoint SHA256） | `.cache/codearts/live-verification.json` |
| 关联区完整计划与长报告 | `.cache/codearts/audit/assoc-plan.{json,md}`、`audit-notes.md`、`coverage.md` |
| CLI / 规划 API 证据 | `.cache/codearts/cli-evidence.md`、`planning/api/api-evidence.md` |
| 规划真实记录与验收 | `.cache/codearts/planning/api/remote-plans.json`、`planning/live-acceptance.json` |
| 排期草的**完整原件** | `.cache/codearts/planning/schedule/schedule-draft.json`（仓库保留轻量版） |
| 缓存清单（逐文件 SHA256） | `.cache/codearts/CACHE-MANIFEST.json` |

缓存是**离线记录**，不是实时核验：`verify.py --require-remote --strict` 与本目录工具默认从这里读回 checkpoint；缓存缺失时只报告「未实时核验」，不声称完成。业务合同的唯一来源仍是 `openspec/specs/` 下的主 SPEC。

## 模块与真实 ID

初始化批次由 14 个 DSH 会话分工完成（每个业务表模块一个会话，公共能力另设专属与协作验收会话）；该责任登记已随批次结束移出跟踪，原件在 `.cache/codearts/tool-retirement/openspec/codearts/agents.md`。每个模块有且仅有一个 Epic；Feature 与 Story 按能力与可验收行为划分。

| 模块 | 分类 module_id | Epic ID | Feature | Story |
|---|---:|---:|---:|---:|
| 用户 | 6020448 | [71163316](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163316) | 3 | 10 |
| 任务 | 6020455 | [71163452](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163452) | 8 | 18 |
| 日志 | 6020457 | [71163459](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163459) | 3 | 8 |
| 目标 | 6020446 | [71163304](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163304) | 4 | 5 |
| 任务—用户关系 | 6020460 | [71163525](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163525) | 4 | 8 |
| 部门 | 6020458 | [71163523](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163523) | 3 | 4 |
| 用户—部门关系 | 6020462 | [71163556](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163556) | 2 | 3 |
| 团队 | 6020459 | [71163524](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163524) | 3 | 5 |
| 用户—团队关系 | 6020461 | [71163555](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163555) | 3 | 3 |
| 职位—权限实体关系 | 6020447 | [71163315](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163315) | 3 | 9 |
| AI 分析报告 | 6020456 | [71163458](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163458) | 5 | 11 |
| 公共能力（非业务表） | 6020449 | [71163317](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317) | 15 | 53 |
| 合计 | 12 个模块 | 12 个 Epic | 56 | 137 |

## 范围与未决事项

44 份主规格的 243 条 Requirement 均已映射，其中 11 份业务表后端规格共 83 条要求。前端仍按页面保存 SPEC，页面行为分段挂到所属业务表模块；公共基础设施、页面框架、标准和流程归公共能力，不虚构业务表。

当前 `QUESTIONS.md` 的 21 个编号问题均保留：Q-42、Q-43、Q-44、Q-45、Q-47、Q-48、Q-49、Q-51、Q-52、Q-56、Q-58、Q-59、Q-60、Q-61、Q-62、Q-63、Q-64、Q-66、Q-67、Q-68、Q-69。各模块草稿、远端描述和审查说明记录相应待确认项；未因录入擅自确定公式、枚举、鉴权机制或界面取值。

没有创建 Task/Bug，也没有恢复职称、晋升通道、AI 日志拆解或活动衍生表。本次未显式指定受派人、迭代或期限；API 默认将受派人设为当前创建者，并为 Story 设置默认故事点。这些属于平台建单默认，不代表人员分工、工作量评估或产品业务状态。

## 验收证据与复核入口

- 模块级人工语义审查与未决范围：[`modules/README.md`](modules/README.md) 保留精简结论；12 份完整审查记录在缓存 `modules/<module>/review.md`。
- 最终实时回读证据：缓存 `live-verification.json`（收尾时重新读取全部 205 个工作项，记录 12 个分类模块 ID/名称与 checkpoint SHA256）。
- 覆盖报告：缓存 `audit/coverage.md`（绑定草稿与 checkpoint 哈希的来源、层级、描述和链接核验）。
- CLI 与规划 API 证据：缓存 `cli-evidence.md`、`planning/api/api-evidence.md`、`planning/api/remote-plans.json`。
- 关联区计划：缓存 `audit/assoc-plan.{json,md}`（44 份规格按实际覆盖引用 292 行需求项）。
- 离线测试（不触网、不写远端）：CLI 75 项 + 清单存储 12 项 + 远端阶段 31 项 + 关联区助手 16 项 + 规划工具 63 项 = 197 项通过。命令见 [`README.md`](README.md) 的「日常维护入口」。
- 严格验收：`python -B openspec/codearts/audit/verify.py --require-remote --strict` 在本地缓存下 FAIL 0 / REVIEW 0 / PENDING 0：12 个模块、205 个工作项、44 份规格、243 条 Requirement 全部覆盖，并附清单永久映射比对；21 个业务设计问题仍未定值。
- 稳定反链：205 个工作项的反向引用已真实改为固定提交 `90b0673acd9cb0b6306ea674bd905bccc2073d00`；迁移过程与逐项核验见缓存 `link-migration/reports/verification.json` 与 `.cache/codearts/tool-retirement/`（一次性迁移工具已随批次迁出跟踪，迁移前基线冻结在 `baseline-history/pre-stable-links/`）。