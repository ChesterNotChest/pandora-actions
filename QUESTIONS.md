# QUESTIONS

| 分类 | 数量 |
|---|---:|
| 数据与接口约定 | 0 |
| 任务 | 1 |
| 用户与AI | 1 |
| 前端边界 | 1 |
| 接口联调 | 0 |
| 组织 | 2 |
| 用户与AI分支审查 | 3 |
| 合计 | 8 |

## Q-112 任务—用户、用户—团队关系的端点与请求／响应形状

- **要决定什么**：两类关系接口的端点、请求／响应形状与分页参数是否写进规格。
- **现状与影响**：`backend--task-user`、`backend--user-team` 全文定义行为、错误映射与「按任一端查询」，但未规定端点、请求／响应形状与分页参数。合并 dev 后分页已统一为共享 `PageResult`；关系读取仍只返回两端标识，姓名与团队名由用户／团队模块的读取接口提供。端点与形状仍未在规格固定；若各模块继续自定路径，两端客户端会出现多套调用约定。
- **依据**：`backend--task-user`、`backend--user-team` 全文；共享 `PageResult`。

## Q-94 本人资料修改与职位变更的字段边界

- **要决定什么**：是否将职位变更限制为管理员维护、普通本人编辑仅修改姓名、年龄、电话号码与 MBTI？如需其他职位任命路径或字段限制，应明确授权者及其边界，不能由页面可见性代替服务端校验。与 `Q-feat-ai-user-09` 的职位变更授权问题相邻，但本条只定本人资料可写字段，不替该条作答。
- **现状与影响**：`backend--user` 的「用户记录职位联系信息与个人信息」「用户读写采用用户资源权限」、`backend--role-permission` 的「权限矩阵决定放行结果」、`frontend--field-profile` 的「修改个人信息」、`frontend--admin-personnel` 的「完整的人员生命周期」之间，用户记录含姓名、年龄、职位名、电话号码与 MBTI，职位名又用于权限判定；用户增改对非管理员采用「自己」准则，但普通资料修改的可写字段没有明确区分职位名。若把本人记录的所有字段都开放编辑，会允许经普通本人资料路径改变权限来源；若把本人资料整体设为只读，又违背已有自己准则。影响 APP 本人资料表单、Web 本人行与人员变更表单、用户更新请求的字段级校验；已有资源权限矩阵不因此自动调整。
- **当前处理**：图稿与本人资料页面继续提供普通资料编辑，用户 id 与职位名只读；管理员人员管理保留既有职位枚举。答复前不通过普通本人编辑路径开放权限来源字段，不将该边界写回为已确认业务要求；服务端字段授权及实际接口仍待确认，不表示接口已实施。相关图稿及索引只指向本问题，不重复维护问题正文。
- **依据**：上述 `backend--user`、`backend--role-permission`、`frontend--field-profile`、`frontend--admin-personnel` 的对应条款。

## Q-97 表单字段的可空、长度及密码策略缺少统一口径

- **要决定什么**：统一姓名、年龄、电话及 MBTI 的可空和边界；本人改密的口令策略；日志两部分的保存校验口径。
- **现状与影响**：`backend--user`、`frontend--field-profile`、`frontend--admin-personnel`、`backend--journal`、`frontend--field-journal` 之间，独立实现曾分别给姓名设置 50／64 字上限、年龄设置 1／0 的下限，并给本人改密增加至少 8 位限制；主规格没有这些数值。日志规格要求当天工作与未来计划两部分，但未明确是否允许只填写其中一部分。最终具体 API 契约同样需要反映已确认规则，不能由页面各自推断。
- **当前处理**：仅保留明确必填、整数类型、确认密码一致等必要的输入结构检查；未规定的长度、年龄上限和密码强度不在前端自行阻断。保留两段日志编辑，不擅自要求每段均非空；服务端的字段拒绝如实反馈且保留草稿。已选的临时校验不得当成已确认需求写回主规格。
- **依据**：`backend--user`、`frontend--field-profile`、`frontend--admin-personnel`、`backend--journal`、`frontend--field-journal`。

## Q-feat-dept-team-2 负责人只校验存在性，不校验职位，且允许被清空

- **要决定什么**：负责人是否必须是团队长（团队）／部门老总（部门）职位；部门负责人是否允许清空。团队侧「null 表示清空」已在主规格明示，部门侧没有对应表述。结论前不改现状。
- **现状与影响**：`TeamService`、`DepartmentService` 的 `requireExistingLeader` 与 `UserFactsAdapter`（停用用户不提供事实）只校验「用户存在且未离职」，不校验职位。员工可被任命为团队负责人，但员工的团队增改准则是拦截、组织边界也只放行管理员、创始人与部门老总，于是该团队此后除管理员与部门老总外无人能维护，负责人自己也改不了。部门侧同理：负责人换成非部门老总职位的用户后，该部门即脱离「本人负责」的维护范围。另外 `updateDepartment` 允许把负责人置空，部门老总清空自己的负责人身份后即失去该部门维护权，属自锁。`backend--team` 只写「负责人 SHALL 引用已存在用户」；`backend--department` 只写「部门负责人 id SHALL 对应一名用户」。
- **依据**：`services/TeamService.java`、`services/DepartmentService.java` 的 `requireExistingLeader`；`adapters/UserFactsAdapter.java`（停用用户不提供事实）；`backend--team` 的「负责人 SHALL 引用已存在用户」；`backend--department` 的「部门负责人 id SHALL 对应一名用户」。

## Q-feat-dept-team-5 离职用户的部门归属无法通过接口移除

- **要决定什么**：离职用户的归属保留为历史事实（那就需要给出停用部门或团队时的清理口径），还是允许移除（那就不该在移除路径上要求用户为在用状态）。结论前不改现状，避免移除语义被实现自行改写。
- **现状与影响**：`UserDepartmentService.remove` 中的 `userFacts.exists` 检查与 `UserFactsAdapter`（`DISABLED` 用户不提供事实）使移除路径也校验用户存在；用户事实对离职用户返回空，于是离职人员的部门归属无法通过接口移除，也没有其他接口可以清理。`backend--user-department` 错误表的 `NOT_FOUND` 只写「写入时任一端（用户或部门）记录不存在」，而「移除关系 SHALL 以逻辑唯一键定位；关系不存在时 SHALL 保持成功」表明移除的原意是维护动作，两者不一致。
- **依据**：`services/UserDepartmentService.java`（`remove` 中的 `userFacts.exists` 检查）、`adapters/UserFactsAdapter.java`（`DISABLED` 用户不提供事实）；`backend--user-department` 错误表 `NOT_FOUND` 与「移除关系 SHALL 以逻辑唯一键定位；关系不存在时 SHALL 保持成功」。

## Q-feat-ai-user-06 登录名的大小写口径由库排序规则决定

- **要决定什么**：登录名是否统一不区分大小写；大小写归一放在应用层还是依赖库排序规则。
- **现状与影响**：`backend--user` 的「账号由具备管理权限的人员建立并自动生成初始密码」中，`AuthService.normalize` 只做 `trim`；`app_user.username` 列使用 `utf8mb4_unicode_ci`。应用层不做大小写归一，库层却不区分大小写：唯一键与查询都视 `Admin` 与 `admin` 为同一账号，落库保留用户输入的原样大小写，登录时任意大小写都能进。账号的「唯一」与「展示」用了两套口径。换个部署把列改成 `utf8mb4_bin`（或迁到区分大小写的库），同一批数据会突然出现两个账号或登录失败。规格没有定这条。
- **建议（只是建议，不自动采纳）**：明确登录名不区分大小写：应用层统一 `toLowerCase(Locale.ROOT)` 后存取，不再依赖库排序规则。（原审查成立度：中；处理方式：可自行裁定。）
- **依据**：`backend--user` 的「账号由具备管理权限的人员建立并自动生成初始密码」；`AuthService.normalize` 只做 `trim`；`app_user.username` 列使用 `utf8mb4_unicode_ci`。

## Q-feat-ai-user-08 在岗计数没有按「可查看范围」过滤

- **要决定什么**：「可查看范围」是否等于矩阵 `user.view` 放行的范围；代码是否需要按矩阵显式过滤，还是当前矩阵取值下即可。
- **现状与影响**：`backend--user` 的「在岗人员计数排除已离职用户」要求统计当前可查看范围内的在岗人员记录数；`UserService.activeCount` 直接对全表 `countByStatus(ENABLED)`。实现统计的是全表在岗人数。目前 `user.view` 对所有职位都是「完全放行」，两者恰好等价；一旦矩阵把查看范围收窄，计数会越过可见范围。口径的正确性完全搭在矩阵当前的取值上，代码里没有对应的过滤。首页指标一旦被用于跨角色对比，会先在这里出问题。
- **建议（只是建议，不自动采纳）**：「可查看范围」= 矩阵 `user.view` 放行的范围；当前为「完全放行」，代码按矩阵判定即已满足，不加范围过滤。（原审查成立度：弱；处理方式：可自行裁定，规格补一句。）
- **依据**：`backend--user` 的「在岗人员计数排除已离职用户」；`UserService.activeCount` 直接对全表 `countByStatus(ENABLED)`。

## Q-feat-ai-user-09 「非管理员不得改职位」写在代码里，规格与矩阵都没有这条

- **要决定什么**：「职位变更」是否明确为管理员专属，并写进 `backend--user` 而不是矩阵 `edit` 的一部分。与 Q-94 的本人资料字段边界相关，但本条定授权归属，不替 Q-94 决定页面字段边界。
- **现状与影响**：`backend--user` 的「用户读写采用用户资源权限」中，`UserService.update` 有 `actor.role() != ADMIN && wanted != target.getPosition()` → `FORBIDDEN`。矩阵的 `user.edit` 对非管理员是「自己」，按矩阵读法，员工改自己的资料是被允许的；实现额外拦掉了「改自己的职位」。规格没有单独写「职位变更只限管理员」，这条限制只存在于代码里。权限来源分裂成两处 —— 矩阵一处、代码一处。矩阵将来把 `edit` 放到更宽的范围时，职位仍改不了，而且拦截理由不是矩阵给出的，排查时容易误判为矩阵配置错误。
- **建议（只是建议，不自动采纳）**：明确「职位变更」为管理员专属并写进 `backend--user`；不把它当作矩阵 `edit` 的一部分。（原审查成立度：中；处理方式：需群里确认（权限模型归属）。）
- **依据**：`backend--user` 的「用户读写采用用户资源权限」；`UserService.update` 中的 `actor.role() != ADMIN && wanted != target.getPosition()` → `FORBIDDEN`。

