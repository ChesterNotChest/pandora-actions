# QUESTIONS

| 分类 | 数量 |
|---|---:|
| 数据与接口约定 | 2 |
| 任务 | 2 |
| 用户与AI | 0 |
| 前端边界 | 6 |
| 接口联调 | 0 |
| 组织 | 2 |
| 用户与AI分支审查 | 0 |
| 合计 | 12 |

## Q-fix/calendar-hour-layout-1

周视图时间轴是否只显示工作时间，首次进入定位到哪个时段？

采用默认：显示完整 `00:00–24:00` 并可纵向滚动；默认对齐 `07:00`，本周存在更早的可见任务片段时对齐这些片段最早顶部所在整点；跨周任务以裁剪到本周后的片段为准，不使用周外原始开始时刻。

引用：`frontend--field-calendar`「周视图使用七列日期轴与二十四小时时间网格」；`design.md` D3。

## Q-fix/calendar-hour-layout-3

同日重叠任务是否上下叠放，短任务的最小高度如何处理？

采用默认：不叠放；正常片段按真实起止定位，重叠任务并排等分。短任务/零时长可提升最小可见或点击矩形高度，但真实起止与语义不变、不得纵向移位解决碰撞；最终矩形相交时一律横向并排，真实端点相接只在最终矩形也不相交时复用位置。最终矩形限制在日期列与 `00:00–24:00` 内，靠近日终以 `24:00` 为底边裁剪并向上保留最小可操作高度。

引用：`frontend--field-calendar`「同日重叠任务并排显示」；`design.md` D3。

## Q-fix/calendar-hour-layout-4

日历文字不自动滚动后，月、周、日视图如何展示超长任务名称？

采用默认：全部日历任务文字静止，不自动滚动也不横向拖动；月条单行省略；周时间块按块内可用宽高自然换行，末行必要时省略，换行不改变块的时间坐标或真实时长；日卡最多两行；完整原文由读屏语义与任务详情提供。

引用：`frontend--field-calendar`「周视图任务名称按块内高度换行」「日历视图文本不自动滚动」；`frontend--design-language` 自动滚动例外；`design.md` D3、D4。

## Q-fix/calendar-hour-layout-5

新建任务表单的默认开始、截止时刻是什么？

采用默认：业务当天当前时刻向上取整到下一个 30 分钟，截止为开始后 1 小时；跨日则日期随之前移。

引用：`frontend--field-task-detail`「新建任务按业务时区提交完整时分」；`design.md` D1。

## Q-fix/calendar-hour-layout-6

时分选择是否也用于一般编辑与驳回重提？

采用默认：本次只改新建；编辑与重提保留日期选择并保留既有业务时刻。

引用：`frontend--field-task-detail` 两项新增要求；`design.md` D1、Non-Goals。

## Q-fix/calendar-hour-layout-7

删除 Web 任务管理后，导航分组名与 `/tasks` 深链如何处理？

采用默认：分组名收缩为「目标」；`/tasks` 不再注册，深链显示管理端工作区内页面不存在，不重定向首页，也不渲染任务页面。

引用：`frontend--admin-shell`「管理端导航提供目标管理入口」「管理端不提供任务管理入口、路由或页面」；`frontend--admin-task` 的退役要求；`design.md` D6。

## Q-fix/calendar-hour-layout-8

开放其他职位登录是否要改后端，是否影响权限矩阵？

采用默认：从后端管理端准入中解耦职位，所有有效账号取得管理端会话；不修改资源权限矩阵、手机任务接口或任务权限判定。`backend--user` 同步清理按职位准入的认证顺序与准入名单要求，保留账号存在性保护和统一认证失败。

引用：`backend--role-permission`「管理端登录不按职位拦截」；`frontend--admin-shell`「管理端登录不按职位拦截」；`backend--user` 新增/修改要求；`design.md` D7。

## Q-restrict-view-and-subordinate-journals-1

视图里「我创建但我自己也被关联」的任务要不要显示？

采用默认：不显示。按任务原文「不包括我创建的」执行，服务端在 `associatedOnly=true` 下同时要求有效关联且 `creatorId <> 操作者`；若业务希望保留这类任务，只需去掉创建者排除条件。

引用：`frontend--field-calendar`「视图呈现的内容为任务」；`backend--task`「任务集合读取支持仅本人关联的过滤」；`design.md` D1。

## Q-restrict-view-and-subordinate-journals-2

日志页眉的「查看下级日志」对没有下属的员工是否显示？

采用默认：显示。客户端拿不到权限矩阵，也不应凭展示用职位名推断下属，入口对所有日志页可见；服务端按查看准则返回空集合时页面展示「暂无可查看的下级日志」，不报错也不补本人日志。

引用：`frontend--field-journal`「上级查看下级日志列表」；`design.md` D3。

## Q-restrict-view-and-subordinate-journals-3

下级日志列表的时间窗口、排序与是否包含本人？是否需要按人或关键词筛选？

采用默认：缺省最近十个业务日（当前业务日期及此前九天），按业务日期倒序、日志标识兜底；**不含本人**；不提供按人筛选与关键词搜索，与历史列表一致只做滚动分页。

引用：`backend--journal`「日志按下级范围提供只读列表」；`frontend--field-journal`「上级查看下级日志列表」；`design.md` D2、D3。

## Q-restrict-view-and-subordinate-journals-4

管理员的下级日志列表是否也应限制为「自己及下属」？

采用默认：不限制。管理员 `jrnl` 查看准则为 `mng`，列表返回除本人外的全部创建人；其余职位为「自己及下属」，员工得到空集合。若要求管理员也只看下级，需要单独改权限矩阵。

引用：`backend--journal`「日志按下级范围提供只读列表」；`backend--role-permission` 的日志查看准则格。

## Q-restrict-view-and-subordinate-journals-5

「日志的 view 权限都变成自己及下属」是否还需要改权限实体？

采用默认：不需要。核对 `V2__role_permissions.sql`：`jrnl` 的查看准则在创始人、部门负责人、团队长、员工四类职位上已是 `hie`（自己及下属），管理员为 `mng`；本次只把该范围开成只读列表，不改矩阵与迁移。若线上库仍是旧矩阵，应由部署核对权限表而不是在本分支改种子数据。

引用：`backend--role-permission`；`pandora_server/src/resources/db/migration/V2__role_permissions.sql`。
