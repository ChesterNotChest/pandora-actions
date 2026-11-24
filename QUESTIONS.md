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
| 任务列表字段与筛选（feat-task-list-apperence） | 10 |
| 每日事项（feat-personal-plans-matter-backend） | 4 |
| 首页每日事项（feat-personal-plans-matter-frontend） | 4 |
| 资料与个人置顶（feat-better-for-eyes-8 至 10） | 3 |
| 通知收件修正（feat-notify-correction） | 5 |
| 组织人事后端（feat-organization-personnel-backend） | 1 |
| 合计 | 44 |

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

## Q-feat-task-list-apperence-1

「完全复刻飞书的字段数量」按几列算？截图有任务名称、截止日期、紧急程度、完成情况、进度备注、负责人六个数据列，另有勾选、序号与「自有产品」分组带。

取五列：任务名称（含标签）、截止日期、完成情况、进度备注、负责人。紧急程度与优先级在数据表中不存在，按用户要求排除；勾选、序号与分组带不是字段，不实现。若以后新增优先级或分组字段，需另立规格并加列。

引用：`openspec/changes/archive/2026-11-03-align-task-list-fields-with-feishu/`；`openspec/questions/archive/2026-11-03-task-list-fields.md`。

## Q-feat-task-list-apperence-2

「完成情况」显示二值（已完成/未完成）还是真实状态？

显示任务真实状态文字（待审核、已驳回、进行中、待关闭、已关闭），复用统一状态胶囊。不把审核状态压成二值；二值会丢失待审核与待关闭在列表中的可见性。

引用：`openspec/changes/archive/2026-11-03-align-task-list-fields-with-feishu/`；`openspec/specs/frontend--field-task-overview/spec.md`。

## Q-feat-task-list-apperence-3

数据表没有「事件类型」列，按什么筛选？

取任务相对查看者的来源派生：个人事件为我创建，公司事件为他人创建（仍以查看者可见范围为界）。服务端 `eventType` 参数与摘要 `source` 使用同一判定，不新增存储列。若本意是标签分类或其它业务分类，需要新增字段并改筛选口径。

引用：`openspec/changes/archive/2026-11-03-align-task-list-fields-with-feishu/`；`openspec/specs/frontend--field-task-overview/spec.md`。

## Q-feat-task-list-apperence-4

默认只显示自己关联和创建的任务后，首页待审核入口怎么办？

普通任务列表固定「我的任务」（`mineOnly=true`），不提供放宽到「全部可见」的入口；首页待审核铃铛以独立审核上下文打开，路由带 `scope=visible` 并预选待审核与待关闭，只有该上下文保留范围切换，保证审核人能看到下级任务。若要求铃铛也只显示自己的任务，删除路由中的 `scope=visible` 即可，但审核队列会受影响。

引用：`openspec/changes/archive/2026-11-03-fix-task-list-scope-and-status-recheck/`；`openspec/specs/frontend--field-task-overview/spec.md`。

## Q-feat-task-list-apperence-5

左右滑动时是否冻结任务名称列？

不冻结：表头与数据行放进同一个横向滚动容器，五列固定列宽整表同滚。窄屏查看负责人列需横向滑动；如需冻结列，需另做双滚动同步实现。

引用：`openspec/changes/archive/2026-11-03-align-task-list-fields-with-feishu/`；`openspec/specs/frontend--field-task-overview/spec.md`。

## Q-feat-task-list-apperence-6

「需要设计小系统是系统的前端展示」指什么？

按「为任务列表建立小型设计系统」实现：列宽、行高、表头底色、行底色、截断行数集中为令牌，单元格组件复用统一状态胶囊，不新建全局设计系统包。若指独立的后台管理子系统，属于另一个变更。

引用：`openspec/changes/archive/2026-11-03-align-task-list-fields-with-feishu/`；`openspec/specs/frontend--field-task-overview/spec.md`。

## Q-feat-task-list-apperence-7

截止日期用飞书的 `2025/09/12` 还是应用统一格式？

用应用统一的 `YYYY.MM.DD`（`AppDate.dayShort`），不引入第二套日期写法。与截图字面不同，但避免同一应用并存两种日期格式。

引用：`openspec/changes/archive/2026-11-03-align-task-list-fields-with-feishu/`；`openspec/specs/frontend--field-task-overview/spec.md`。

## Q-feat-task-list-apperence-8

行底色沿用标签原色还是低饱和叠加？

表格行底色改为标签色 12% 叠加在内容表面上的最终色，满足主规格「低饱和着色」；标签胶囊仍用原色。员工端浅色主题原先 `tagTint` 返回原色，直接铺满行会压过文字；其它页面不受影响。

引用：`openspec/changes/archive/2026-11-03-align-task-list-fields-with-feishu/`；`openspec/specs/frontend--field-task-overview/spec.md`。

## Q-feat-task-list-apperence-9

普通任务列表是否允许扩大到与自己无关的任务？

不允许。普通列表固定为「我创建」与「我有效关联」的并集；只有首页待审核入口打开的独立审核上下文保留范围切换。有下级查看权限的用户也不能从普通列表任意放宽到全部可见，避免看到自己既未创建也未关联的任务；审核队列仍可在审核上下文查看下级任务。

引用：`openspec/changes/archive/2026-11-03-fix-task-list-scope-and-status-recheck/`；`openspec/specs/frontend--field-task-overview/spec.md`。

## Q-feat-task-list-apperence-10

摘要状态在读取详情后已经变化（例如另一位审核人刚通过）时，任务应显示在哪个筛选结果里？

按详情读取后的最终状态复核所选状态；最终状态不属于已选状态时不再展示该条，空态与分页按复核后结果判断。这样只筛选「待审核」时不会把已经变成「进行中」的任务继续留在列表里，代价是该条会在本轮读取中消失，刷新后由服务端以最新状态返回。

引用：`openspec/changes/archive/2026-11-03-fix-task-list-scope-and-status-recheck/`；`openspec/specs/frontend--field-task-overview/spec.md`。

## Q-feat-personal-plans-matter-backend-1

每日事项的 `content` 上限取多少？

采用 200 个 UTF-16 代码单元，数据库列为 `VARCHAR(200)`；DTO compact constructor 先 `strip()`，再由 Bean Validation 校验，Service 再防御性校验。200 与任务名称同量级，足以承载单行事项；若需要更长文本，应另立迁移与契约变更，不能只放宽前端。

引用：`openspec/changes/archive/2026-11-04-add-private-daily-items/specs/backend--daily-item/spec.md`「每日事项表保持最小形状」「创建与时间输入」；`openspec/changes/archive/2026-11-04-add-private-daily-items/design.md` D1、D5。

## Q-feat-personal-plans-matter-backend-2

`GET /api/daily-items` 的范围读取分页还是返回完整 list？

采用完整 list：两个范围参数必填，左闭右开，按 `start_time`、`id` 升序，不分页；无匹配返回成功空数组。日历一次只读一个有限区间，分页会要求前端循环拼接，并让边界与拖放后重读更难保持一致。标准没有要求所有集合读取都必须分页；本资源规格把时间范围内的完整集合声明为非分页形状。若以后需要超大区间，应另立上限或分页规格，不在本接口偷加 `page`/`size`。

引用：`openspec/changes/archive/2026-11-04-add-private-daily-items/specs/backend--daily-item/spec.md`「时间范围读取」；`openspec/changes/archive/2026-11-04-add-private-daily-items/design.md` D4。

## Q-feat-personal-plans-matter-backend-3

非本人已存在的每日事项返回 403 还是 404？

采用 403 `FORBIDDEN`；不存在返回 404 `NOT_FOUND`；两者都不返回他人内容。主管、管理员、创始人同样不绕过。这样遵循项目「存在但无权与不存在相区分」的统一判据，代价是请求方能确认该 id 存在。若产品要求完全隐藏存在性，需修改公共错误判据并同步规格，不能在单个资源内改成 404。

引用：`openspec/changes/archive/2026-11-04-add-private-daily-items/specs/backend--daily-item/spec.md`「每日事项仅由本人读写」；`openspec/changes/archive/2026-11-04-add-private-daily-items/design.md` D2。

## Q-feat-personal-plans-matter-backend-4

每日事项的请求与查询字段用 snake_case 还是现有接口常见的 camelCase？

本次委派保留 `start_time`、`start_time_from`、`start_time_to` 的 snake_case，并用 DTO 的 `@JsonProperty` 与显式查询参数名固定；本资源不与任务接口的 camelCase 混用，前端已按此同步。若未来统一改成 camelCase，应另立契约变更，同时修改 DTO、测试和 OpenAPI 快照，避免半套命名。

引用：`openspec/changes/archive/2026-11-04-add-private-daily-items/specs/backend--daily-item/spec.md`「创建与时间输入」「时间范围读取」；`openspec/changes/archive/2026-11-04-add-private-daily-items/design.md` D2、D5。

## Q-feat-personal-plans-matter-frontend-1

顶部右侧的「公司十大重要事项」是否仍是现有公司十大任务，只是改显示标题？

当前计划按「保留并改名」处理：沿用现有 upcoming-home 任务数据、查询、最多十条、展开列表和任务详情，只把首页可见标题改为「公司十大重要事项」。如果产品要的是独立的公司重要事项数据源，需要新增后端资源、权限和详情，不应把共享任务套上「事项」名称冒充。

引用：`openspec/changes/archive/2026-11-04-add-home-personal-plans-calendar/proposal.md`；`openspec/changes/archive/2026-11-04-add-home-personal-plans-calendar/specs/frontend--field-home/spec.md`「公司十大任务展示本人即将到期任务」；`openspec/changes/archive/2026-11-04-add-home-personal-plans-calendar/design.md` D2。

## Q-feat-personal-plans-matter-frontend-2

每日事项 GET 的最终响应形状、字段和分页口径是什么？

已按后端最终契约确定：`GET /api/daily-items?start_time_from=&start_time_to=` 返回 `ApiResponse<List<DailyItemView>>`，是该范围的完整数组，不分页，不附 `page`/`size`；`DailyItemView` 只有 `id`、`content`、`start_time`，不返回 `owner_id` 或审计字段。POST/PATCH 返回 `ApiResponse<DailyItemView>`，DELETE 返回 `ApiResponse<Void>`。前端按月缓存完整数组，网络中断或坏解析时保留上次完整快照，不发布部分计数。`standard--backend-api-contract` 的分页要求只适用于分页集合读取，本端点不属于该形状。

引用：`openspec/changes/archive/2026-11-04-add-private-daily-items/design.md` D2、D4；`openspec/changes/archive/2026-11-04-add-home-personal-plans-calendar/design.md` D3、D6。

## Q-feat-personal-plans-matter-frontend-3

每日事项使用登录 cookie 还是现有 Bearer 会话？

已按后端最终契约确定使用现有 `Authorization: Bearer <token>`，没有 cookie 入口。前端经 `FieldApi`/`BackendApi` 注入 Bearer，不提交 owner，不读取响应 owner，也不新增第二套鉴权；账号隔离依靠会话 token/userId、页面重建和请求世代作废旧响应。

引用：`openspec/changes/archive/2026-11-04-add-private-daily-items/design.md` D2；`pandora_actions/lib/field/api/field_api.dart`；`openspec/changes/archive/2026-11-04-add-home-personal-plans-calendar/design.md` Context、D3、D10。

## Q-feat-personal-plans-matter-frontend-4

每日事项的稳定顺序、表单零点与时刻展示如何约定？

已确定：每日事项按开始时刻升序、同一时刻按 id 升序，服务端返回顺序即直接显示顺序，前两条可见、其余进入浮窗。表单只有内容和业务日期，不提供时刻选择；新建、改日期或仅改内容都提交目标业务日 `00:00:00.000`（+08 下为前一日 `16:00:00.000Z`），即使原记录是 `14:30:45.123` 也在表单保存后归零。只有长按拖动保留原时分秒毫秒：`2026-11-05 14:30:45.123` 拖到 2026-11-06 时 PATCH 精确为 `2026-11-06T06:30:45.123Z`。条目 UI 可以只显示正文，不显示时刻或秒。

引用：`openspec/changes/archive/2026-11-04-add-home-personal-plans-calendar/specs/frontend--field-daily-plans/spec.md`「新建、编辑与删除」「长按拖放改期」；`openspec/changes/archive/2026-11-04-add-home-personal-plans-calendar/design.md` D4、D7、D9。

## Q-feat-better-for-eyes-8

员工本人电话应兼容座机/国际号码，还是限定大陆手机号？

2026-11-18 用户确认大陆手机号11位。本人表单仅允许最多11位ASCII数字，非空保存校验大陆手机号，留空仍清除；后端既有32字符兼容合同及历史数据不批量改写。

## Q-feat-better-for-eyes-9

任务置顶应只保存在本机，还是跨设备同步？

2026-11-18 用户确认后端保存并跨设备同步。独立用户任务偏好不复用个人十大任务顺序；仅显式个人任务列表应用置顶排序，不改业务状态、关联、其他用户或其他视图。

## Q-feat-better-for-eyes-10

工龄遇到闰日、月末时如何表达年月日？

实现决策：以创建日为统一锚点累计不超过读取日的完整日历月，遇月末夹到目标月末，再拆成完整年与0至11个月及余下自然日。例如2024-02-29至2025-02-28为1年0月0天，至2028-02-28为3年11月30天。业务日期由后端配置时区决定，前端不按固定365天/30天折算。详见 `openspec/changes/refine-profile-and-personal-task-pins/design.md`。

## moyi-feat-fronted-admin-1

D 分支在 A/B 新后端与生成客户端尚未提供时，真实接入范围如何安排？

历史记录（已由下述 -3/-4 的继续实施决定替代）：用户当前授权实现 D 的三个管理端能力。已同步 #87 合并后的 dev（8cd7a051）；当前生成客户端仍无单值用户归属字段、原子任命/归属命令、复职和管理员专用归档查询。创建/更新人员的旧生成 DTO 仍会序列化 position:null，与新契约禁止提交角色字段冲突。已询问 A/B 实现分支或是否扩展后端范围；回复前仅完成 D 应用层、只读归档端口和注入测试，不猜测归档 URL、不手改生成文件、不调用旧关系接口回退，不把未接通当作真实集成完成。

## moyi-feat-fronted-admin-2

归档读取与普通组织命令如何隔离？

依据 #87 规格：归档使用管理员专用只读端口和不可变展示数据，只能返回部门删除派生的归档任务；普通命令只接受用户标识与目标槽/成员栈，不消费归档结果。归档不补管理员关联、不通知、不顺延。当前页面及注入测试已按此隔离，真实后端凭据及 getter 边界待 A/B 集成验证；不因前端隐藏入口宣称服务端已授权。

## moyi-feat-fronted-admin-3

生成客户端滞后时如何继续 D 实施？

实施决定：不等待、不手改生成文件、不调用旧关系 API。独立应用适配器通过既有 AdminApi.invoke 与其同一个 Chopper 连接发送新契约请求，保留统一认证/失败映射。请求体只含目标命令字段，人员写入不发送 position 或归属。B 的归档任务路由已核验为 /api/admin/tasks/archive。生成客户端发布后可在适配器内替换传输细节，不增加回退分支。

## moyi-feat-fronted-admin-4

复职和归档组织集合的具体路由未在 A 规格明示，如何对齐？

实施决定：D 使用 POST /api/users/{id}/reinstate；归档组织集合使用管理员只读 GET /api/admin/departments/archive 与 GET /api/admin/teams/archive。请求失败如实显示，不降级到普通集合或旧关系查询。已记录为 A/D 合约待对齐点；继续实现 HTTP 请求/拒绝测试。真实后端发布及鉴权仍需 A/B 集成验收，不以页面测试替代。

## moyi-feat-fronted-admin-5

重复身份证响应没有约定既有人标识，复职入口如何准确定位？

实施决定：不按姓名/模糊搜索猜测。创建失败通过共享 AppFailure.fields 的 existingUserId（十进制字符串）指向既有人，再读取已授权人员详情核对身份证完全相同后展示在岗/离职提示及复职确认。标识缺失或核对失败时保留服务端原错误，并引导从人员页查找已离职人员；不自动创建或复职。A 需发布该错误元数据契约，记录为外部集成缺口。

## moyi-feat-fronted-admin-6

归档任务详情现有 B 接口没有历史集合，如何避免走普通 getter？

实施决定：仅通过管理员归档 GET /api/admin/tasks/archive/{id}/history 读取历史分页（items/last），历史项使用 description 及 createdTime；缺失时显示独立的历史读取失败与重试，任务正文仍可读，不使用普通任务历史接口。不把未接通的历史伪装为空。该扩展待 B 发布；D 用请求级测试确认隔离、分页和拒绝呈现。

## moyi-feat-fronted-admin-7

复职暂定路由与新发布 A 实现不同，采用哪一个？

实施决定：以 origin/feat-organization-personnel-backend 的 OrganizationPersonnelController 为准，改用 POST /api/users/{id}/restore；旧暂定 /reinstate 不作为回退。部门/团队命令载荷及单值字段亦已核验一致；归档组织、历史及重复证件元数据仍待发布与联调。

## moyi-feat-fronted-admin-8

“直接拖出来”如何确定离开组织的目标？

实施决定：拖到右侧用户池即离开部门并回池；拖到本部门普通栈即移出团队但保留部门；在没有合法落点的空白松开视为取消，避免普通误操作导致离开组织。合法投放直接执行，不再弹出确认。

## moyi-feat-fronted-admin-9

部门标签及分层搜索如何避免岗位与搜索结果混淆？

实施决定：默认展示上下文部门或首个可见部门，可切换全部部门；部门标签可接收普通成员。各层搜索只过滤其普通成员栈，负责人槽始终显示真实岗位；部门直属、各团队及用户池查询分别保存。跨部门可先投部门标签，再在其团队内调动。大量测试数据只存在于测试 fixture，禁止写入真实人员。

## moyi-feat-fronted-admin-10

文件目录参考图如何映射组织页？

实施决定：以最新参考取代部门标签导航和团队大面板，部门、团队和槽栈按目录树逐层缩进，使用左侧箭头及连续父子连接线。默认展开上下文或首部门及其首团队，其他节点可独立展开；负责人、成员栈、独立搜索、密集排布和用户池继续保留。仅模仿分层结构，使用当前页面主题。
## feat-organization-personnel-backend-1

按PR #92复审澄清：候选池依据当前有效部门投影。部门为空、不存在或停用者进入全局池；有效部门内的失效团队投影为空，仍在部门普通栈。读取不改原始事实；有权的显式分配命令锁后按有效来源/目标授权，释放旧负责人槽、覆盖目标归属并派生员工角色，失败整体回滚。其余A分工事项已由规格确定，旧讨论条目清退。
