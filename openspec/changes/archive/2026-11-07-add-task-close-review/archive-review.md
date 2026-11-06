# 归档核验 — add-task-close-review

- 日期：2026-11-06
- 基线：`06b625e`（`fix/home-notification-header`）
- Schema：`spec-driven`（未改成 anvil；本核验按用户指定的 Anvil 快速归档口径补 test-plan 与替代说明，不伪造 anvil `review.md`/`verify.md`）
- 主规格同步结论：**不执行 sync，归档使用 `--skip-specs`**。关闭审批的核心需求已在主规格中；`backend--task`、`frontend--field-ai`、`frontend--field-task-detail` 的 MODIFIED block 已被后续 change 改写，`frontend--field-home` 的旧铃铛需求已被整条删除。

## Delta 逐块核对

| Delta | 当前主规格 | 结论 |
|---|---|---|
| `backend--task` ADDED「创建者申请关闭进行中的任务」 | `specs/backend--task/spec.md:172` 已存在；主规格把审核人写成「符合权限规格下级定义的上级」，delta 仍是「严格高于创建者职位的上级」 | 已同步且后续收窄了措辞，禁止覆盖 |
| `backend--task` MODIFIED 七块（持久化、取值、状态、完成率、UTC、异常、删除） | 主规格均已包含五态、待关闭冻结、审核资格投影、通知等后续修改 | 旧 block 禁止覆盖 |
| `backend--task-user` ADDED「待关闭任务关联保持且不可替换」 | `specs/backend--task-user/spec.md:273` 同名需求与场景存在 | 已同步，不重写 |
| `frontend--field-ai` MODIFIED「呈现客观数据」 | `specs/frontend--field-ai/spec.md:17` 已存在；五态计数与待关闭分母已进入主规格 | 已同步，不重写 |
| `frontend--field-home` MODIFIED「首页独立待审核入口」 | 主规格已无此需求；被 `2026-11-03-add-task-notification-center` 替换为「首页固定通知入口与未读徽标」 | **淘汰，不写入主规格** |
| `frontend--field-task-detail` ADDED「展示关闭申请与审核动作」 | `specs/frontend--field-task-detail/spec.md:304` 同名需求与两个场景存在 | 已同步，不重写 |
| `frontend--field-task-detail` MODIFIED「详情如实呈现状态」「删除入口」 | 主规格已存在，并新增 `reviewEligible` 投影等后续规则 | 旧 block 禁止覆盖 |

## 任务收口

- `tasks.md` 原第 5 项「用户截图审核及 MySQL 验证完成后归档」未勾选。MySQL 部分已由 CI run 40833538673 的真实 MySQL 验证完成（V37 迁移、`TaskContractMysqlTest` 两项、关闭申请并发审核），`verification.md` 有记录。
- 截图三张保存在 `evidence/`，但本会话没有用户逐张审阅的证据。第 5 项改为按本轮快速归档指示收口：**不声称截图已审核**，只把截图作为随档证据；归档前置由本次用户指示取代。
- 其余任务 7/7 已勾选。

## 测试与证据

- `verification.md`：后端本地 239 项（排除 MySQL）、前端 850 项与全量 2746 项、`flutter analyze` 无问题、OpenSpec 65 项严格校验通过；CI MySQL 证据见 run 40833538673。
- `test-plan.md`：本次新建，并已按独立 review 的 REVISE 阻断点修正：补入非空标签冻结的直接 MySQL 用例、标签原样重放用例，收窄待审核删除的 Assertion scope，修正最高职位/自审措辞；`frontend--field-home` 的旧铃铛场景明确不映射，避免用旧 `home_review_entry_test.dart` 支撑已删除的主规格要求。
- 已知缺口：`openspec/specs/backend--task-user/test-plan.md` 没有「待关闭任务关联保持且不可替换」条目；`openspec/specs/frontend--field-ai/test-plan.md` 的排版行仍写四列/2×2，未反映五态。两项都是既有 sidecar 缺口，本 change 不在未同步主规格的情况下顺手改写，留待独立跟进。
- 独立审查：已出 REVISE（`review.md`）；test-plan 已按阻断点修正，等待审查员重审。

## 执行状态

本会话 shell 在启动前被 Windows 文件权限阻塞（`SetNamedSecurityInfoW failed (Win32 5): grantWrite(...)`），无法运行 `openspec validate`/`openspec archive`，因此本 change 仍在活动目录。具备 shell 后的收口命令：

```powershell
openspec validate add-task-close-review --strict
openspec archive add-task-close-review --skip-specs --yes
```
