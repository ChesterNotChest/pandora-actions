# QUESTIONS

| 分类 | 数量 |
|---|---:|
| 全天任务（feat-work-all-day） | 5 |
| 删除与翻月（feat-u-shall-not-DELETE） | 4 |
| 实现决策（feat-better-for-eyes-6） | 1 |
| 关闭审核（task-close-review） | 3 |
| App 截图归档（feat-app-fronted） | 1 |
| 头像入口（feat-better-for-eyes-7） | 1 |
| 旧测试映射（fix-upload） | 1 |
| 通知归档（feat-announcement-system-backend） | 1 |
| 合计 | 17 |

## Q-feat-work-all-day-1

全天任务的结束时刻取「结束日 23:59:59.999」还是「次日 00:00」？

采用默认：开始取开始业务日 `00:00:00.000`，结束取结束业务日 `23:59:59.999`。`end_time` 既有语义是包含式截止；周视图的整日判定已对齐当日最后一毫秒，且详情不会出现「次日 00:00 截止」的含混显示。

引用：`backend--task`「任务具有起止时间」；`design.md` D3。

## Q-feat-work-all-day-2

全天任务的数据库里是否也要存整日边界（`00:00` / `23:59:59.999`）？

采用默认：不。需求原文是「传入的时间戳无变化」，因此写入保持客户端提交的原始时刻，归整只发生在读取装配（`TaskTimes`）。库里因此可能存在 `14:30` 的全天任务；排查时以 `all_day` 为准。若产品希望库里也是整日边界，应改发送逻辑，而不是读取装配。

引用：`backend--task`「全天任务照常存入原始时刻」；`design.md` D2、D5；`Risks / Trade-offs`。

## Q-feat-work-all-day-3

「全天」开关是否也出现在编辑与「修改并重新提交」？

采用默认：只在创建页提供。编辑与重提保留原标记但不再给开关：入口控件按既有标记复用日期选择，提交时原样带回 `allDay`，避免把「改个日期」变成「顺手改类型」。需要取消标记时目前只能重新创建。

引用：`frontend--field-task-detail`「编辑与重提保留原标记」；`design.md` D4、D9。

## Q-feat-work-all-day-4

列表摘要与日历是否要新增 `allDay` 字段或渲染分支？

采用默认：不新增。摘要只返回按业务日归整后的起止时刻，日历「整天」归属继续完全由时刻派生；不新增手工全天类型，也不改日历渲染。代价是客户端无法从摘要区分「全天」与「恰好在整日边界结束的普通任务」，需要区分时读详情。

引用：`frontend--field-calendar`「整天归属由起止时刻派生」；`design.md` D8。

## Q-feat-work-all-day-5

不带 `allDay` 的旧客户端怎么处理？

采用默认：创建时缺省按非全天；编辑与重提缺省保持任务原值（三态），因此旧客户端编辑全天任务不会静默摘掉标记；读取时缺字段按非全天处理，不因缺字段失败。

引用：`backend--task`「编辑缺省保持原值」；`design.md` D4、`Risks / Trade-offs`。

## Q-feat-u-shall-not-DELETE-1

“删除任务需要审核才能删除”是新增删除审批流，还是只按既有审核状态限制删除？

当时默认按后者实现：待审核与已驳回不可删，进行中与已关闭可删；删除仍为同步逻辑删除，不新增状态、表或列。若采用删除审批流，需要新增状态或审批表，并同步考虑状态机、完成率分母与筛选口径。此记录反映当时的决策，后续关闭审批以对应规格为准。

引用：`openspec/changes/archive/2026-10-24-feat-u-shall-not-DELETE/design.md`；`openspec/changes/add-task-close-review/`。

## Q-feat-u-shall-not-DELETE-2

月视图纵向手势与六周月份内部滚动、页面下拉刷新发生冲突时，谁优先？

当时默认格内可滚动时先滚格内，翻月改用页眉箭头或年月选择；月视图内纵向手势不触发下拉刷新。其影响是在小屏、大字号的六周月份无法用纵向手势翻月，刷新入口只剩状态条重试和切换其他视图。此记录是当时决策，现行月视图行为以最新规格为准。

引用：`openspec/changes/archive/2026-10-24-feat-u-shall-not-DELETE/design.md`；`openspec/specs/frontend--field-calendar/spec.md`。

## Q-feat-u-shall-not-DELETE-3

周视图与日视图是否随月视图一起改成纵向翻页？

当时默认只改月视图，周与日保持左右滑动；若要统一为纵向，需要修改轨道方向和三套翻页用例。

引用：`openspec/changes/archive/2026-10-24-feat-u-shall-not-DELETE/design.md`。

## Q-feat-u-shall-not-DELETE-4

任务详情的删除入口是否提供给非创建者但具备任务增改权限的部门老总或管理员？

当时沿用现状：前端只给创建者，后端仍按权限矩阵放行。因此前端按钮范围比后端权限窄，不同角色看到的可用动作可能不同。

引用：`openspec/changes/archive/2026-10-24-feat-u-shall-not-DELETE/design.md`。

## Q-feat-better-for-eyes-6

历史上已经删除的评论如何保留？

保留旧 `disabled` 列作为不可写的历史过滤标记，实体以私有 `legacyDisabled` 映射并设置 `updatable=false`、标记不可变；删除所有设置、停用、删除和恢复方法，只在读取时排除旧记录。新评论没有逻辑删除能力；既不恢复也不清理历史数据，此决策不阻塞实现。直接移除旧列会重新显示已删除内容，删除历史行则破坏数据保全。

引用：`openspec/changes/archive/2026-10-24-make-comments-append-only/design.md`。相关问题 1～3 见[任务表格问题归档](openspec/questions/archive/2026-10-24-better-for-eyes.md)，问题 4～5 见[评论删除范围确认](openspec/questions/archive/2026-10-24-comment-deletion.md)。

## Q-task-close-review-1

最高职位没有严格上级时如何关闭任务？

当时沿用严格上级审核规则，不自审、不自动通过。因此管理员或创始人创建的任务可能缺少审核人；是否设置例外仍需用户确定。

引用：`openspec/changes/add-task-close-review/verification.md`。

## Q-task-close-review-2

关闭是否等同于逻辑删除？

按用户指定进入 `CLOSED`，保留可见任务、内容和关联；原逻辑删除独立，不因关闭自动隐藏任务或释放个人名单。

引用：`openspec/changes/add-task-close-review/`。

## Q-task-close-review-3

待关闭状态是否允许编辑和关联变更？

待关闭期间冻结编辑、关联变更和逻辑删除；审核驳回后可继续执行，以防审批期间内容变化。

引用：`openspec/changes/add-task-close-review/`。

## Q-feat-app-fronted-archive

App SVG-2 截图审核相关问题的处理结果在哪里？

`feat-app-fronted-1` 至 `feat-app-fronted-4` 已随用户截图审核通过。

引用：[App SVG-2 归档决策](openspec/changes/archive/2026-10-30-app-svg2-frontend/decisions.md)。

## Q-feat-better-for-eyes-7

手机点击头像没有选图窗口时，当时的修复边界是什么？

当时以同步后的 `origin/dev@bb13a724` 为排查基线，保留现有上传与 2 MiB PNG/JPEG 合同，选择增加明确按钮、选图防重及安全错误提示；Android 启用插件支持的 Photo Picker，由插件处理系统兼容回退，不新增整库读取权限。Android 进程回收后的 `retrieveLostData` 属于另一条恢复路径，不纳入当时普通点击问题。当时要求受影响设备验收，不能以 widget 截图或替身测试宣称真机成功。该记录是历史方案；后续头像入口以 `fix-avatar-picker-entry` 的已归档规格为准。

引用：`openspec/changes/archive/2026-10-30-fix-mobile-avatar/`；`openspec/changes/archive/2026-11-03-fix-avatar-picker-entry/`。

## Q-fix-upload-1

从旧表迁移的 test-plan 映射，哪些测试定位和断言仍需要核对？

待处理，不阻塞本轮头像修复与文档归档。部分旧测试定位、断言范围和覆盖缺口尚未逐条核实，已在对应 `test-plan.md` 标记 `[ ]`；部分旧定位在当前源码中未匹配到。后续以当前主规格场景和测试源码为准，逐条确认定位符与实际断言，修正失效定位并补充确有必要的测试；未覆盖的行为保留 Coverage note。映射勾选不表示测试运行通过。

引用：`backend--journal`、`backend--role-permission`、`backend--task`、`frontend--field-journal`、`frontend--field-task-detail` 的本轮迁移条目。

## Q-feat-announcement-system-backend-1

通知归档后哪些验收与测试映射仍需核对？

用户确认保留缺口并归档，不将未核对项写成已通过。归档 tasks.md 保留 14 项未勾选任务；六项主规格的 test-plan.md 均按 Requirement / Scenario 对齐，新增的 127 项映射仅定位到套件入口、尚待核对具名测试与断言，其中包含历史主规格的映射欠账，不等于新增功能存在 127 个缺陷。既有未确认映射也继续保留。映射勾选不表示本轮运行通过。

引用：[通知归档任务](openspec/changes/archive/2026-11-03-add-task-notification-center/tasks.md)、[归档整理报告](openspec/changes/archive/2026-11-03-add-task-notification-center/evidence/archive-cleanup-20261103.md)。
