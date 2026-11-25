# Test Plan

## frontend--field-notification

### Requirement: 通知列表按时间展示事件摘要

#### Scenario: 请求和结果按时间混排

- Test/check:
  - [ ] pandora_actions/test/field/notifications/notification_pages_test.dart::requestOnlyInboxUsesExistingInterfaces
- Assertion scope: 计划断言：仅展示服务端通过资源权限与事件细筛返回的本人通知，按时间顺序混排并显示对应标题与摘要，不套用任务总表布局，不额外通过推送或旁路补入条目
- Coverage note: 计划方法，尚未实现；请求既有接口，顺序正确，无推送订阅、平行查询或旧缓存补入。

#### Scenario: 空与失败不同

- Test/check:
  - [ ] pandora_actions/test/field/notifications/notification_pages_test.dart::requestEmptyAndFailureRemainDistinct
- Assertion scope: 计划断言：空集合显示“暂无通知”，失败显示可重试错误；失败不显示空态，不把历史通知数改成零
- Coverage note: 计划方法，尚未实现；成功空结果与请求失败分别呈现空态和重试错误，不回退历史内容。

### Requirement: 审核结果使用统一工作变动提示

#### Scenario: 创建和编辑审核通过文案一致

- Test/check:
  - [ ] pandora_actions/test/field/notifications/notification_list_state_test.dart::通知结果失权不返回脱敏详情
- Assertion scope: 计划断言：列表及详情均展示对应任务名称和统一审核通过正文，不展示内容更新提醒或待处理动作
- Coverage note: 计划方法，尚未实现；核对完成不构成独立删除及共用访问资格。

#### Scenario: 成功关闭提示工作动向

- Test/check:
  - [ ] pandora_actions/test/field/notifications/notification_list_state_test.dart::通知结果失权不返回脱敏详情
- Assertion scope: 计划断言：列表及详情均展示对应任务名称和统一关闭成功正文
- Coverage note: 计划方法，尚未实现；核对完成不构成独立删除及共用访问资格。

#### Scenario: 失权结果通知不泄露任务

- Test/check:
  - [ ] pandora_actions/test/field/notifications/notification_list_state_test.dart::通知结果失权不返回脱敏详情
- Assertion scope: 计划断言：从当前集合移除并拒绝详情读取，不另提供脱敏通知记录，不显示旧名称或从旧正文恢复任务名称
- Coverage note: 计划方法，尚未实现；核对完成不构成独立删除及共用访问资格。

### Requirement: 通知失权沿用当前权限判断

#### Scenario: 已阅读时权限被撤销

- Test/check:
  - [ ] pandora_actions/test/field/notifications/notification_pages_test.dart::通知有效资格刷新与脱敏
- Assertion scope: 计划断言：该条移出当前列表并清除旧正文，详情按权限拒绝，只给通用失败反馈，不展示额外脱敏通知记录

- Coverage note: 计划方法与本轮修正规则对应，尚未实现；实现时核对完整前置与断言。

#### Scenario: 目标删除

- Test/check:
  - [ ] pandora_actions/test/field/notifications/notification_pages_test.dart::通知有效资格刷新与脱敏
- Assertion scope: 计划断言：按服务端共用权限结果移除或拒绝，不基于管理员/非管理员身份另造通知访问入口；任务完成不视为目标消失

- Coverage note: 计划方法与本轮修正规则对应，尚未实现；实现时核对完整前置与断言。

### Requirement: 详情下方快捷进入当前合法目标

#### Scenario: 从审核请求进入处理

- Test/check:
  - [ ] pandora_actions/test/field/notifications/notification_processing_test.dart::当前审核人处理入口
- Assertion scope: 计划断言：先进入该通知对应任务详情，再在既有操作区同意或驳回；通知详情自身没有一键审核或绕过确认的隐藏动作

#### Scenario: 仅失去处理权

- Test/check:
  - [ ] pandora_actions/test/field/notifications/notification_processing_test.dart::当前审核人处理入口
- Assertion scope: 计划断言：仅当仍满足该事件当前收件条件时可读通知并显示查看任务；不再符合事件候选时移出通知集合，不能只凭任务可见保留旧请求

### Requirement: 收件箱分隔行与组合筛选

#### Scenario: 不同时间和读态

- Test/check:
  - [ ] pandora_actions/test/field/notifications/notification_pages_test.dart::当前有效集合分隔行与组合筛选
  - [ ] pandora_actions/test/field/notifications/notification_list_state_test.dart::筛选刷新保读态与个人删除
- Assertion scope: 计划断言：在服务端返回的当前可见通知集合内，仅本人关系 `read_at` 为空的条目显示红点；右侧显示刚刚或几分钟/小时/天/月/年前，详情仍有精确时间；已处理未读可同时灰色并有红点，失权或关系无效条目不由旧缓存恢复

#### Scenario: 窄屏与筛选返回

- Test/check:
  - [ ] pandora_actions/test/field/notifications/notification_pages_test.dart::当前有效集合分隔行与组合筛选
  - [ ] pandora_actions/test/field/notifications/notification_list_state_test.dart::筛选刷新保读态与个人删除
- Assertion scope: 计划断言：筛选可访问不溢出，返回保持筛选和列表位置，GET/筛选不写已读，不把旧筛选迟到结果混入新列表

### Requirement: 收件关系刷新后的通知展示

#### Scenario: 新审核人看到既有事件

- Test/check:
  - [ ] pandora_actions/test/field/notifications/notification_task_request_test.dart::顺延后请求收件人与旧审核人移出
- Assertion scope: 计划断言：下一次请求通知列表时出现对应事件，新关系的已读为空、处理状态按原事件真实展示；不出现重复条目，已存在关系的读态不重置

#### Scenario: 刷新不重置已读

- Test/check:
  - [ ] pandora_actions/test/field/notifications/notification_task_request_test.dart::顺延后请求收件人与旧审核人移出
- Assertion scope: 计划断言：本人读态、个人删除状态、共享处理人、处理时间与结果保持不变，不重新标为未读

#### Scenario: 旧审核人移出列表

- Test/check:
  - [ ] pandora_actions/test/field/notifications/notification_task_request_test.dart::顺延后请求收件人与旧审核人移出
- Assertion scope: 计划断言：该通知从当前列表、未读与处理入口移除，历史关系与已读时间仍保留，不伪造处理结果

#### Scenario: 普通顺延补齐当前请求

- Test/check:
  - [ ] pandora_actions/test/field/notifications/notification_task_request_test.dart::顺延后请求收件人与旧审核人移出
- Assertion scope: 计划断言：列表按刷新后的当前审核人显示可处理请求，已读与历史处理状态保留；旧负责人/旧审核人不出现处理入口

#### Scenario: 归档不补投

- Test/check:
  - [ ] pandora_actions/test/field/notifications/notification_task_request_test.dart::顺延后请求收件人与旧审核人移出
- Assertion scope: 计划断言：归档不新建事件或刷新收件关系；既有任务通知因普通 getter 不返回目标而从本次列表、未读与详情中排除，原通知关系与读态保留；管理员身份不使通知接口改用归档 getter

## frontend--field-task-detail

### Requirement: 任务的可见属性

#### Scenario: 查看一个任务

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::当前负责人只读与操作边界
- Assertion scope: 计划断言：可见其名称、所属部门、当前负责人、进度、详情、关联人、截止时间，不出现优先级或紧急程度，部门与负责人不可编辑

#### Scenario: 部门负责人经锚点打开非关联任务

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::当前负责人只读与操作边界
- Assertion scope: 计划断言：服务端按部门组织锚点允许读取，详情正常展示；不因可查看而出现编辑入口，编辑仍只对当前负责人

#### Scenario: 时间精确到时分

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::当前负责人只读与操作边界
- Assertion scope: 计划断言：开始与截止时间按 `YYYY.MM.DD 周X HH:mm` 显示到分钟，已完成任务的完成时间同样带时分

#### Scenario: 全天任务不显示时分

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::当前负责人只读与操作边界
- Assertion scope: 计划断言：开始与截止只显示日期与星期，不出现 `HH:mm`；完成时间若已记录仍显示完整时分

### Requirement: 详情如实呈现状态与状态型进度

#### Scenario: 不按上级账号数量推断审核状态

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::唯一审核人自审与归档只读
- Assertion scope: 计划断言：按服务端当前唯一审核人投影显示真实状态，不扫描人员目录或提示缺少审核人，不把任务改为免审核

#### Scenario: 待审核不冒充进行中

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::唯一审核人自审与归档只读
- Assertion scope: 计划断言：状态保持待审核，不能用一般编辑直接改成进行中；实际执行人是当前审核人时按服务端即时通过与状态展示

#### Scenario: 已关闭任务没有后续动作

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::唯一审核人自审与归档只读
- Assertion scope: 计划断言：只呈现真实状态与只读内容，不提供一般编辑、重提、审核、验收、删除或关联人改动入口

#### Scenario: 进度不换算百分比

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::唯一审核人自审与归档只读
- Assertion scope: 计划断言：进度区域显示真实状态，不用零值、日志数或时间比例生成百分比

### Requirement: 任务完成沿用验收且无独立删除入口

#### Scenario: 待审核详情没有删除入口

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::任务完成无独立删除入口
- Assertion scope: 计划断言：操作区只有一般编辑，没有「删除任务」，也没有等价删除入口

- Coverage note: 已实现并运行 `task_detail_page_test.dart::任务完成无独立删除入口`；四种状态均无「删除任务」按钮。

#### Scenario: 已驳回详情没有删除入口

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::任务完成无独立删除入口
- Assertion scope: 计划断言：操作区只有修改并重新提交，没有「删除任务」

- Coverage note: 已实现并运行 `task_detail_page_test.dart::任务完成无独立删除入口`；四种状态均无「删除任务」按钮。

#### Scenario: 进行中申请验收而已完成只读

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::任务完成无独立删除入口
- Assertion scope: 计划断言：进行中只提供既有申请验收动作；已完成只读，两个页面均无独立删除入口，不调用独立删除接口

- Coverage note: 已实现并运行 `task_detail_page_test.dart::任务完成无独立删除入口`；四种状态均无「删除任务」按钮。

#### Scenario: 状态冲突不当作任务消失

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::任务完成无独立删除入口
- Assertion scope: 计划断言：保留当前详情并刷新真实状态，不把任务当作已删除或移出列表

- Coverage note: 独立删除接口已从控制器、仓储与页面移除，不再存在「删除被状态冲突拒绝」的路径；本场景保留为 `[ ]`，待确认是否需要以只读展示覆盖。

### Requirement: 展示关闭申请与审核动作

#### Scenario: 创建者申请关闭

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_close_review_test.dart::负责人申请与唯一审核人处理
- Assertion scope: 计划断言：展示待验收且不显示完成时间，提示等待当前审核人

#### Scenario: 最高层创建者直接完成

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_close_review_test.dart::负责人申请与唯一审核人处理
- Assertion scope: 计划断言：显示已完成及完成时间，不提示仍需上级审核

#### Scenario: 上级审核关闭申请

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_close_review_test.dart::负责人申请与唯一审核人处理
- Assertion scope: 计划断言：如实显示已完成或进行中，反馈与实际结果一致

### Requirement: 审核资格预判失败只收窄不阻断详情

#### Scenario: 服务端投影为有权

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::唯一审核人自审与归档只读
- Assertion scope: 计划断言：显示接受与驳回动作，即使查看者就是当前负责人；不调用部门、团队、成员或人员目录接口

#### Scenario: 投影为无权或字段缺失

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::唯一审核人自审与归档只读
- Assertion scope: 计划断言：不显示接受与驳回动作，任务详情内容照常展示；不尝试旧端点、旧缓存或客户端职位推断

#### Scenario: 本人和不可审核状态不显示审核

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::唯一审核人自审与归档只读
- Assertion scope: 计划断言：不显示接受或驳回动作，不把较高职位、历史审核身份或关联人当作审核资格

#### Scenario: 服务端拒绝审核

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::唯一审核人自审与归档只读
- Assertion scope: 计划断言：给出可行动失败提示，不把客户端投影当作授权或成功

#### Scenario: 组织范围读取失败仍展示详情

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::唯一审核人自审与归档只读
- Assertion scope: 计划断言：任务详情仍展示真实内容与状态；不显示接受或驳回动作，不显示无权限提示，不把失败当作有权或把任务改成免审核

### Requirement: 任务关联人选择复用职工树

#### Scenario: 新建与编辑共享交互

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::关联人只读与负责人替换
- Assertion scope: 计划断言：现有草稿人员以标签保留，确认后回写草稿，取消不产生变更；有效关联人打开详情时只读，无选择入口

### Requirement: 任务详情按变更范围选择写入端点

#### Scenario: 仅修改关联人

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::负责人写入端点选择
- Assertion scope: 计划断言：保存只调用关联人端点，不触发内容编辑或重新提交；是否回到待审核由服务端判定，页面按返回状态呈现

#### Scenario: 仅修改关联人后回到待审核

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::负责人写入端点选择
- Assertion scope: 计划断言：页面与提示更新为待审核，不再显示进行中；不调用内容编辑或重新提交端点

#### Scenario: 仅修改关联人后保持进行中

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::负责人写入端点选择
- Assertion scope: 计划断言：页面保持进行中，提示状态取自服务端返回，不自行推断为待审核

#### Scenario: 有效关联人无写入入口

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::负责人写入端点选择
- Assertion scope: 计划断言：页面不显示编辑、重提、关联替换，服务端返回 `FORBIDDEN`，任务与关联不变

### Requirement: 通知来源详情绑定原请求轮次与处理记录

#### Scenario: 从当前请求通知执行同意

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::当前审核人轮次与旧请求隔离
- Assertion scope: 计划断言：使用既有审核操作区和确认交互，提交绑定原请求轮次；成功后展示服务端确认的处理人、时间及结果，不通过阅读通知模拟审核成功

#### Scenario: 旧请求页面遇到新轮次

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::当前审核人轮次与旧请求隔离
- Assertion scope: 计划断言：旧页面提交不会处理新轮次；冲突后重取通知与任务，显示旧请求结果并移除对应审核动作，不擅自换用新轮次重试

#### Scenario: 并发处理结果刷新

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::当前审核人轮次与旧请求隔离
- Assertion scope: 计划断言：页面不显示本人的假成功，也不清除其他收件人未读；刷新显示真实处理人和结果，可按通知来源返回

#### Scenario: 普通详情入口仍可处理

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::当前审核人轮次与旧请求隔离
- Assertion scope: 计划断言：沿用既有业务操作并由服务端结案对应通知；不强迫其先取得历史通知收件关系

### Requirement: 分阶段提交如实呈现结果

#### Scenario: 内容已保存而关联人失败

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::分阶段写入结果展示
- Assertion scope: 计划断言：页面提示内容已保存、关联人更新未完成，保留关联人草稿并保持编辑态；重试时只调用关联人端点，不再次提交内容或重新提交

#### Scenario: 内容阶段已写入但刷新失败

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::分阶段写入结果展示
- Assertion scope: 计划断言：页面提示该写入已经发生，不显示“数据没有变更”，也不把尚未核实的关联人状态说成已更新

#### Scenario: 已关闭任务没有编辑入口

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::分阶段写入结果展示
- Assertion scope: 计划断言：只呈现真实状态与只读内容，不提供一般编辑、重提、审核、终止或关联人修改入口；服务端拒绝写请求时如实提示

### Requirement: 新建任务选择固定所属部门

#### Scenario: 普通创建人使用本人部门

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_create_page_test.dart::部门固定与负责人默认为创建人
- Assertion scope: 计划断言：所属部门显示本人当前部门且只读，提交 `departmentId` 与本人部门一致并成功创建，负责人自动为创建人

#### Scenario: 顶层创建人显式选择

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_create_page_test.dart::部门固定与负责人默认为创建人
- Assertion scope: 计划断言：提供有效部门选择器且必填，以 `departmentId` 提交；未选择或值为 null 时不允许提交，创建/派发都须提交该部门；不能选择负责人

#### Scenario: 无部门普通人员不能提交

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_create_page_test.dart::部门固定与负责人默认为创建人
- Assertion scope: 计划断言：页面提示先分配部门并禁用创建/派发提交，不发送相关请求；不能通过填写 departmentId 绕过，直接请求仍被服务端拒绝

#### Scenario: 旧负责人或部门载荷拒绝

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_create_page_test.dart::部门固定与负责人默认为创建人
- Assertion scope: 计划断言：服务端返回 400，页面显示字段错误并保留草稿；不静默丢弃、不重试旧接口
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 不调用旧归属接口

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_create_page_test.dart::部门固定与负责人默认为创建人
- Assertion scope: 计划断言：只调用任务与用户列表新契约，不调用 `/api/user-departments`、`/api/users/{userId}/teams` 或团队关系写接口
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 归档任务详情只读

#### Scenario: 管理员只读查看归档任务

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::归档任务只读
- Assertion scope: 计划断言：通过管理员独立归档只读查询显示完整历史与状态，不调用普通任务 getter、不执行任何自动工作，不显示写操作或顺延结果

#### Scenario: 非管理员被拒

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::归档任务只读
- Assertion scope: 计划断言：显示无权/归档只读说明，不返回任务正文、名称或关联人

#### Scenario: 旧操作入口消失

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::归档任务只读
- Assertion scope: 计划断言：审核、验收、删除、关联人、标签、编辑与转交负责人入口均不出现，直接请求也被服务端拒绝

### Requirement: 当前负责人展示与无人工转交

#### Scenario: 展示当前负责人

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::当前负责人只读与操作边界
  - [ ] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::顺延后刷新与无转交
- Assertion scope: 计划断言：当前负责人作为只读字段展示，历史创建人若展示不获得任何操作资格

#### Scenario: 顺延后详情刷新

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::当前负责人只读与操作边界
  - [ ] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::顺延后刷新与无转交
- Assertion scope: 计划断言：负责人显示服务端新值，旧负责人失去编辑/审核/删除入口，任务状态与历史不变

#### Scenario: 无人工转交入口

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::当前负责人只读与操作边界
  - [ ] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::顺延后刷新与无转交
- Assertion scope: 计划断言：不存在修改/选择/转交负责人的控件或接口调用；负责人仅由系统顺延

#### Scenario: 旧创建人无操作

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::当前负责人只读与操作边界
  - [ ] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::顺延后刷新与无转交
- Assertion scope: 计划断言：若服务端不授权查看则显示无权；即使通过当前组织锚点可查看，也不出现编辑、重提、验收、审核或删除动作

#### Scenario: 已完成负责人保持完成时值

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::已完成任务负责人固定且只读
- Assertion scope: 计划断言：仍显示完成时负责人，页面只读；无权人员按既有权限被拒绝，不把保留负责人当作授权

- Coverage note: 计划方法与本轮修正规则对应，尚未实现；实现时核对完整前置与断言。

## frontend--field-task-overview

### Requirement: 我的任务分页

#### Scenario: 默认只读我的任务

- Test/check:
  - [ ] pandora_actions/test/field/task_overview/task_overview_page_test.dart::我的任务按负责人与有效关联过滤
- Assertion scope: 计划断言：首次请求带 `mineOnly=true`，列表只出现本人当前负责或当前有效关联的未归档任务；下级创建且本人既非负责人也非关联人的任务、以及仅历史创建的任务不出现

#### Scenario: 多页任务

- Test/check:
  - [ ] pandora_actions/test/field/task_overview/task_overview_page_test.dart::我的任务按负责人与有效关联过滤
- Assertion scope: 计划断言：后续页沿用同一组条件直到末页，无重复记录，总数与取页由服务端同一结果判定

#### Scenario: 读取失败与权限失效

- Test/check:
  - [ ] pandora_actions/test/field/task_overview/task_overview_page_test.dart::我的任务按负责人与有效关联过滤
- Assertion scope: 计划断言：明确呈现失败并允许重试，不以空结果冒充成功，也不通过客户端扩大权限

### Requirement: 归档任务不进入员工端总表

#### Scenario: 归档任务从总表消失

- Test/check:
  - [ ] pandora_actions/test/field/task_overview/task_overview_page_test.dart::归档任务排除与团队停用
- Assertion scope: 计划断言：该任务不再出现在任何员工端列表、日历或首页集合，分页总数同步减少

#### Scenario: 团队停用不改变总表

- Test/check:
  - [ ] pandora_actions/test/field/task_overview/task_overview_page_test.dart::归档任务排除与团队停用
- Assertion scope: 计划断言：任务仍在员工端总表按原状态展示，不因团队成员变化被隐藏或归档

#### Scenario: 旧链接不打开写入口

- Test/check:
  - [ ] pandora_actions/test/field/task_overview/task_overview_page_test.dart::归档任务排除与团队停用
- Assertion scope: 计划断言：显示归档只读或无权说明，不显示编辑、审核、验收、删除或负责人转交入口

### Requirement: 创建人与当前负责人分别筛选

#### Scenario: 两种人物条件组合及分页

- Test/check:
  - [ ] pandora_actions/test/field/task_overview/task_overview_page_test.dart::创建人与负责人组合筛选沿用分页条件
- Assertion scope: 计划断言：按历史创建人与当前负责人分别发送参数，同时选择则取交集，后续页沿用条件；任务归属与负责人均不改写
- Coverage note: 计划方法，尚未实现；覆盖本场景的触发条件与结果断言。

#### Scenario: 无权或归档任务不因筛选出现

- Test/check:
  - [ ] pandora_actions/test/field/task_overview/task_overview_page_test.dart::人物筛选不授予查看或归档访问
- Assertion scope: 计划断言：服务端普通 getter 不返回该任务，前端不补入历史缓存，不因筛选扩大默认我的任务或普通可见集合
- Coverage note: 计划方法，尚未实现；覆盖本场景的触发条件与结果断言。

## frontend--people-lookup

### Requirement: 共享人员层级查找

#### Scenario: 部门直属成员

- Test/check:
  - [ ] pandora_actions/test/shared/people_lookup_page_test.dart::单值组织与候选池根层
- Assertion scope: 计划断言：通过部门全部人员仍可找到，不因没有团队而遗漏，也不伪造团队路径

#### Scenario: 其他人员

- Test/check:
  - [ ] pandora_actions/test/shared/people_lookup_page_test.dart::单值组织与候选池根层
- Assertion scope: 计划断言：管理员、创始人及无当前有效部门的在职人员可出现；候选池普通人员只按顶层直属展示，用户列表读取失败不冒充无部门或空列表

#### Scenario: 多组织与同页去重

- Test/check:
  - [ ] pandora_actions/test/shared/people_lookup_page_test.dart::单值组织与候选池根层
- Assertion scope: 计划断言：只展示其当前单一部门/团队归属，同一列表只显示一条人员行；不读取旧关系行，也不伪造唯一归属

#### Scenario: 未提供人员点击回调

- Test/check:
  - [ ] pandora_actions/test/shared/people_lookup_page_test.dart::单值组织与候选池根层
- Assertion scope: 计划断言：可查询人员行没有业务导航动作或选中态；无权人员无点击动作且不弹提示，部门与团队行仍可逐级进入和返回

#### Scenario: 提供人员点击回调

- Test/check:
  - [ ] pandora_actions/test/shared/people_lookup_page_test.dart::单值组织与候选池根层
- Assertion scope: 计划断言：只调用一次回调并传入该人员的 `LookupPerson`，不弹出选择结果、不提交组织变更或任务负责人变更，人员查找状态留在原层级

#### Scenario: 回调不是授权范围

- Test/check:
  - [ ] pandora_actions/test/shared/people_lookup_page_test.dart::单值组织与候选池根层
- Assertion scope: 计划断言：它只过滤可见候选，不向回调或目标业务传递授权结论；任务维护、审核和结果通知仍由服务端当前事实决定

#### Scenario: 不调用旧关系接口

- Test/check:
  - [ ] pandora_actions/test/shared/people_lookup_page_test.dart::单值组织与候选池根层
- Assertion scope: 计划断言：只使用用户列表单值标识与部门/团队列表，不调用旧关系或成员接口；旧接口 404 不被 fallback 或缓存掩盖
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 归档与失效组织

- Test/check:
  - [ ] pandora_actions/test/shared/people_lookup_page_test.dart::单值组织与候选池根层
- Assertion scope: 计划断言：该节点/人员不出现在当前有效组织结果；历史任务与审计不进入查找选择器
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。
