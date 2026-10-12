## REMOVED Requirements

### Requirement: 任务页展示任务列表与详情
**Reason**: 日志入口翻转的另一面改为「个人十大任务」，不再是全部任务列表；全任务浏览由视图页的月周日视图完整替代。
**Migration**: 名单展示与「点击标题进入完整详情」迁至 `frontend--field-personal-top-tasks`；全任务浏览迁至 `frontend--field-calendar` 的月周日视图；完整详情仍归 `frontend--field-task-detail`。

### Requirement: 任务面保留两类关联任务
**Reason**: 新面只展示本人自选的最多十条有效关联任务，不再并列保留公司任务与个人任务的全部关联列表。
**Migration**: 关联资格、权限复用与「关联移除后不再展示」迁至 `frontend--field-personal-top-tasks`；关联事实仍由 `backend--task-user` 承载。

### Requirement: 任务的可见属性
**Reason**: 完整属性归详情页。
**Migration**: 参见 frontend--field-task-detail，保留进度位置并直接显示任务状态，不换算百分比。
