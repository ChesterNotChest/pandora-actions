# CodeArts 初始化清单

项目：[爱与正义的火箭队（工作项列表）](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/workitem/list)，项目 ID `63a38a7675b34b5a8dfec42659837fe6`。

## 当前交付状态

12 个分类模块及 205 个工作项已真实录入；主代理独立实时回读全部工作项，核对标题、类型、父级、分类模块、完整描述与来源标识。项目级实时列表的 ID 集合与全部 checkpoint 完全一致，无额外或重复项。

**初始化已完成**：205 个工作项的详情链接与全部 44 份主规格关联区均已补齐，共 292 行关联。用户复制的实际工作项 71163314 确证了 `/task/detail/{issue_id}` 路由；所有链接结合已回读的真实 ID 生成，精确核对项目、主机与编号。11 份业务表后端、17 份公共规格和 16 份前端均保留原正文与页面边界。

## 模块与真实 ID

每个业务表模块均由独立 DSH 会话负责，公共能力另设专属代理与协作验收代理，见 [责任登记](agents.md)。每个模块有且仅有一个 Epic；Feature 与 Story 按能力与可验收行为划分。

| 模块 | 分类 module_id | Epic ID | Feature | Story | 记录 |
|---|---:|---:|---:|---:|---|
| 用户 | 6020448 | [71163316](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163316) | 3 | 10 | [user](modules/user/remote.json) |
| 任务 | 6020455 | [71163452](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163452) | 8 | 18 | [task](modules/task/remote.json) |
| 日志 | 6020457 | [71163459](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163459) | 3 | 8 | [journal](modules/journal/remote.json) |
| 目标 | 6020446 | [71163304](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163304) | 4 | 5 | [goal](modules/goal/remote.json) |
| 任务—用户关系 | 6020460 | [71163525](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163525) | 4 | 8 | [task-user](modules/task-user/remote.json) |
| 部门 | 6020458 | [71163523](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163523) | 3 | 4 | [department](modules/department/remote.json) |
| 用户—部门关系 | 6020462 | [71163556](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163556) | 2 | 3 | [user-department](modules/user-department/remote.json) |
| 团队 | 6020459 | [71163524](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163524) | 3 | 5 | [team](modules/team/remote.json) |
| 用户—团队关系 | 6020461 | [71163555](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163555) | 3 | 3 | [user-team](modules/user-team/remote.json) |
| 职位—权限实体关系 | 6020447 | [71163315](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163315) | 3 | 9 | [role-permission](modules/role-permission/remote.json) |
| AI 分析报告 | 6020456 | [71163458](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163458) | 5 | 11 | [ai-report](modules/ai-report/remote.json) |
| 公共能力（非业务表） | 6020449 | [71163317](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317) | 15 | 53 | [common](modules/common/remote.json) |
| 合计 | 12 个模块 | 12 个 Epic | 56 | 137 | 205 个工作项 |

## 范围与未决事项

44 份主规格的 243 条 Requirement 均已映射，其中 11 份业务表后端规格共 83 条要求。前端仍按页面保存 SPEC，页面行为分段挂到所属业务表模块；公共基础设施、页面框架、标准和流程归公共能力，不虚构业务表。

当前 `QUESTIONS.md` 的 21 个编号问题均保留：Q-42、Q-43、Q-44、Q-45、Q-47、Q-48、Q-49、Q-51、Q-52、Q-56、Q-58、Q-59、Q-60、Q-61、Q-62、Q-63、Q-64、Q-66、Q-67、Q-68、Q-69。各模块草稿、远端描述和审查说明记录相应待确认项；未因录入擅自确定公式、枚举、鉴权机制或界面取值。

没有创建 Task/Bug，也没有恢复职称、晋升通道、AI 日志拆解或活动衍生表。本次未显式指定受派人、迭代或期限；API 默认将受派人设为当前创建者，并为 Story 设置默认故事点。这些属于平台建单默认，不代表人员分工、工作量评估或产品业务状态。

## 验收证据

- [跨模块审查](review.md)：人工语义审查及独立实时回读记录。
- [最终实时回读证据](live-verification.json)：收尾时重新读取全部 205 个工作项，并精确核对 12 个分类模块的 ID 与名称；记录核验时间及 checkpoint 哈希。
- [覆盖报告](audit/coverage.md)：绑定草稿与 checkpoint 哈希的来源、层级、描述和链接核验。
- [CLI 证据](cli-evidence.md)：官方接口、实际响应及恢复边界。
- [关联区计划](audit/assoc-plan.md)：44 份规格按实际覆盖引用 292 行需求项，来源覆盖完整。
- CLI、远端证据和关联区助手合计 113 个离线测试通过，包含未知结果恢复、防重复、围栏模板、CRLF 字节保留和精确详情 ID。OpenSpec 全量严格校验 51 项通过、0 项失败。
- `python -B openspec/codearts/audit/verify.py --require-remote --strict` 最终验收通过，FAIL 0 / REVIEW 0 / PENDING 0：12 个模块、205 个工作项、44 份规格、243 条 Requirement 全部覆盖；该结果表示初始化及追踪证据完整，21 个业务设计问题仍未定值。
- 主代理分别比较所有 checkpoint 既有字段及规格正文，确认这轮关联回填只补链接和末尾关联区；`QUESTIONS.md` 原样保留。前端关联区由单一页面整合代理串行写入，没有并发抢写页面。
