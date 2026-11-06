# 下级日志筛选与 Web 准入验证

日期：2026-10-23。工作区包含本变更及上一轮未提交的 `expand-task-assignee-search`，全量结果覆盖二者当前代码；未提交、推送或部署。

## 交付与问题归档

- 下级日志提供创建人姓名/账号、开始日期、结束日期、应用及重置控件。人员是字面子串、忽略大小写，日期默认最近十个业务日；始终排除本人，按日期倒序及日志 id 倒序分页。条件变更从第一页开始，旧响应不可覆盖；空结果或错误时仍可改筛选。
- 管理员日志查看继续 `mng`，其他职位遵循原矩阵 `hie`；未修改矩阵或迁移。筛选只收窄既有授权范围。
- Web 全部有效职位可登录；修正两个仍排除员工的遗留辅助判断。真实业务权限仍按矩阵核验；验证员工无法因 Web 准入获得公司目标写权限。
- 分组名已为“目标”，Web `/task`、`/tasks` 均不提供任务页面或导航；既有任务后端和员工端能力保留。
- 已归档 [Q-restrict-view-and-subordinate-journals-3、-4、-5 与 Q-fix/calendar-hour-layout-7、-8](../../questions/archive/2026-10-23-subordinate-journal-and-web-access.md)。根目录 QUESTIONS.md 保留 8 项待确认问题。

## 最终验证

| 检查 | 结果 |
| --- | --- |
| Flutter 全量测试 | 2489 项通过，0 失败 |
| Flutter 静态分析 | No issues found |
| Dart 全工程格式 | 最终检查 505 个文件，0 changed |
| 前端行覆盖率 | 89.63% |
| Maven clean verify、覆盖率及打包 | 820 项，0 失败、0 错误、1 项跳过 |
| MySQL 测试（包含在后端总数内） | 98 项全部通过 |
| 后端覆盖率 | 行 92.32%，分支 78.26% |
| OpenSpec 1.14.1 validate --all --strict | 59 项全部通过（含两个活动变更） |
| git diff --check | 通过 |

后端跳过项为 `ReportRevisionRealModelTest`。未验证真实外部模型调用、生产数据、移动端安装运行。本轮使用隔离测试 MySQL，测试后已关闭本轮实例。

## 重点回归

- MySQL：人员与日期联合过滤；数据和 total 同源，跨页不重复；本人和无权限上级不进入结果；空关键词保留默认，百分号字面匹配；逆序日期拒绝。
- 前端：空结果仍有控件，应用及重置从第一页读取；旧筛选响应不能覆盖新筛选；320 宽、1.6 文字缩放下无布局溢出；API start/end/creatorKeyword 参数准确传递。
- Web：员工有效凭据可登录管理端；权限矩阵种子保持 70 格；无权写目标被拒绝；导航“目标”及任务路由退役回归通过。

## 契约与可复核证据

从本地运行的后端导出更新 OpenAPI，仅新增下级日志可选 creatorKeyword 参数，已有 start/end 保留。两份契约快照同步后通过 `scripts/generate-clients.sh` 重新生成客户端，未手工修改生成代码。

原始日志留在执行机器 `outputs/journal-filter-contract.log`、`journal-filter-generate.log`、`journal-filter-frontend-full.log`、`journal-filter-backend-full.log`、`journal-filter-specs-final.log`。最初的定向检查为前端 543 项、后端 44 项通过；最终结果以上表全量检查为准。
