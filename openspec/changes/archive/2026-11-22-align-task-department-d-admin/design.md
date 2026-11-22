# Design

## Decisions

### D11 前端

- 管理端组织页：左侧部门→团队可展开树，节点显示负责人槽、普通成员栈、下属团队；右侧用户池；拖入/拖出/回池调用归属命令。部门老总/团队长可合法调任，UI 明确“将释放原槽位”。负责人拖入同组织普通栈 MUST 只发一条 `PUT department/team`，不得先 DELETE leader；服务端原子释放原槽并落普通栈。创始人/管理员独立只读区；归档区仅管理员可见，按原树展示已删除部门及组织，任务置于部门级；只调用独立归档只读 getter，无写入口，不触发自动工作。
- 组织页读取：部门/团队列表 + 用户列表单值 `departmentId/teamId` + 负责人槽；不调用旧关系接口。成员分组、人数、人员查找全部由单值字段派生。
- 人员页：角色只读，不提供角色/权限组/部门/团队直接写表单；单值部门+可空团队+独立负责人槽展示；离职保留字段展示但不作为有效成员；复职清池；重复身份证提示与复职入口。

- 管理端 shell 不恢复普通任务管理菜单、普通 `/tasks` 路由或任务管理页；唯一例外是管理员在组织归档树中只读查阅保留任务。该例外不新增任务导航、不授予非管理员、不改任务历史专属导航。


## D 分支实施决定（moyi-feat-fronted-admin）
- 直接使用本 D change，不另建或复制业务规格；仅归档本 D change，不处理 A/B/C/E 的任务完成状态。
- 继续沿用 AdminApi.invoke 的认证、失败映射和 JSON 转换边界。已在后端 B 源码核验管理员任务归档路径 /api/admin/tasks/archive；组织归属/负责人写路径使用 A 规格定义的原子命令。生成客户端尚未发布新 operation 时，使用独立的强类型应用适配器在同一认证边界构造这些已确定的请求，不手改生成文件，不回退旧关系接口。
- A 规格未明确复职与已删除组织集合的路由形状时，选用 POST /api/users/{id}/restore 和管理员只读 GET /api/admin/departments/archive、GET /api/admin/teams/archive；以 QUESTIONS.md 的分支编号记录供协作者对齐，页面不尝试替代或旧路径。
- 收件人/角色/归档权限不由适配器扩权，任务只读使用 B 的管理员归档查询。测试通过真实 HTTP mock 验证路径、认证、载荷、分页和拒绝；生产后端最终发布这些接口仍是外部集成依赖，不阻止 D 页面实现，不宣称后端验收完成。
- 迁移审计遵循 frontend--admin-operation-audit 既有“展开安全详情”：使用已加载 actor 快照显示 0/数据迁移/SYSTEM，不查 user 0；本次只补样本回归，不新增业务规格。

### 重复人员定位与归档历史的实施边界

- 重复身份证错误通过 `AppFailure.fields.existingUserId` 定位，再使用人员详情核对同一证件；元数据缺失时保留明确失败并提供人员查找引导，不凭姓名猜人。见 QUESTIONS.md -5。
- 归档任务历史只读取 `/api/admin/tasks/archive/{id}/history` 分页，条目为 description/createdTime；未发布时独立失败可重试，不影响正文、不回退普通任务接口。B 当前已核验详情尚无历史集合，此扩展仍为对齐假设。见 QUESTIONS.md -6。

- 后端 A 实现分支 `origin/feat-organization-personnel-backend` 的 OrganizationPersonnelController 已确认复职为 POST /api/users/{id}/restore；适配器按此更新，不保留旧暂定路由回退。
