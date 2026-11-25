# frontend--field-task-detail Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 任务详情提供独立评论区

#### Scenario: 已关闭任务评论

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_annotation_flow_test.dart::已关闭任务仍可发表评论且评论区内没有删除入口
  - [X] pandora_actions/test/field/annotations/annotation_sections_test.dart::task本人及他人评论均无删除入口，新发表后仍不可删除
  - [X] pandora_actions/test/field/annotations/annotation_sections_test.dart::journal本人及他人评论均无删除入口，新发表后仍不可删除
- Assertion scope: 组件用例由 `AnnotationTarget.values` 生成 task、journal 两条，分别断言本人、他人和新发表评论都没有删除入口；页面用例用 `closed` 任务视图和注入的评论/标签端口，断言一般编辑与标签编辑入口都不出现、评论输入仍可发表、发表后评论区范围内没有删除文字，且创建者逻辑删除入口仍在。
- Coverage note: 页面用例补齐旧表缺失的“已关闭任务仍可评论”页面集成断言；组件用例负责评论组件自身的删除入口缺失。

#### Scenario: 独立失败

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_annotation_flow_test.dart::评论读取失败只影响评论区，任务正文与未提交的编辑草稿都保留
  - [X] pandora_actions/test/field/annotations/annotation_sections_test.dart::发布成功但刷新失败仍展示已发表，输入已清除且不自动重发
  - [X] pandora_actions/test/field/annotations/annotation_sections_test.dart::结果未知保留输入并提示核对，不自动重发
- Assertion scope: 页面用例让已成功的评论刷新失败，断言任务正文和编辑中的名称仍在、评论输入值与重试入口仍在、没有触发任务写入；组件用例断言发布成功而刷新失败时仍显示已发表并清空输入、只写一次，结果未知时保留输入并提示核对。
- Coverage note: 页面用例覆盖“分页/刷新失败 + 任务草稿不丢失”；组件用例覆盖评论发布失败与结果未知两种独立失败。

#### Scenario: 新旧任务评论均不可删除

- Test/check:
  - [X] pandora_actions/test/field/annotations/annotation_sections_test.dart::task本人及他人评论均无删除入口，新发表后仍不可删除
  - [X] pandora_actions/test/field/annotations/annotation_sections_test.dart::journal本人及他人评论均无删除入口，新发表后仍不可删除
  - [X] pandora_actions/test/field/task_detail/task_detail_annotation_flow_test.dart::已关闭任务仍可发表评论且评论区内没有删除入口
- Assertion scope: 组件用例由 `AnnotationTarget.values` 生成 task、journal 两条，任务和日志两个宿主都断言本人、他人、新发表三类评论没有删除入口；页面用例把断言限定在评论区范围内，另证明任务自身的逻辑删除入口不会与评论删除混淆。
- Coverage note: 旧评论、新评论与两个评论宿主均已覆盖。

### Requirement: 任务详情支持多标签且独立保存标记

#### Scenario: 多标签保存

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_annotation_flow_test.dart::连续添加两个标签只调用标记接口，首标签着色并按服务端状态呈现
  - [X] pandora_actions/test/field/task_detail/task_detail_annotation_flow_test.dart::标签标记失败保留任务编辑草稿
  - [X] pandora_actions/test/field/task_detail/task_detail_annotation_flow_test.dart::遮挡期间的刷新只登记待刷新，恢复可见后自动补读一次
  - [X] pandora_actions/test/field/annotations/annotation_sections_test.dart::连续选择多标签，移除首个再添加时排在末尾
  - [X] pandora_actions/test/field/annotations/tag_color_test.dart::标签决定颜色，任务状态不再决定主体底色，极端HEX仍有文字对比
- Assertion scope: 页面用例连续添加“重要”“设计”，断言只发生两次 `mark`、任务端点只有自动读取（首取后至少两次刷新）、没有内容编辑/重提/关联人调用，任务名称与详情不变；第二次标记后任务状态按注入服务端返回变为待审核，名称卡颜色取首标签 `#FF0000`。标记失败用例在任务编辑态下断言名称草稿仍在、可继续提交，且未发生任务写入。控制器用例断言遮挡期间 `refresh` 不发请求、恢复可见后只补读一次并读取到新状态/首色。组件用例负责多标签集合/顺序、移除后追加顺序及颜色函数。
- Coverage note: 页面用例使用注入端口而非真实 HTTP；标签选择器是覆盖详情页的路由，生产控制器在遮挡时只登记待刷新，恢复可见后自动补读一次，测试等待自动读取次数而不手工刷新。

#### Scenario: 新建任务随创建一次提交标签

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_create_tags_test.dart::newTask_createSendsSelectedInitialTagsOnce
  - [X] pandora_actions/test/field/task_detail/task_create_tags_flow_test.dart::新建任务带初始标签创建成功后直接进入详情且不补发标记请求
  - [X] pandora_actions/test/api_field/task_detail_api_test.dart::任务创建、编辑关联人、删除全部走生成 DTO 请求体
- Assertion scope: 组件用例断言 `create` 只调用一次、`initialTags` 按选择顺序提交、创建回调得到非空 id；生产装配用例通过 `FieldApp` 真实路由断言创建成功后进入 `/task/60` 详情，且没有补发普通标签标记请求；API 用例断言生成的请求体携带 `initialTagIds`。
- Coverage note: 页面/路由与 API 请求体分开验证；未用真实后端事务，事务写入由 `backend--tag-target`/创建合同覆盖。

#### Scenario: 初始标签失败不产生重复任务

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_create_tags_test.dart::newTask_createFailureKeepsSelectedTagsAndFieldError
  - [X] pandora_actions/test/field/task_detail/task_create_tags_flow_test.dart::初始标签创建失败只创建一次且保留表单与标签
- Assertion scope: 组件用例断言创建失败后已选标签、任务名称和 `initialTagIds` 字段错误仍在、没有错误提示为成功；重复创建用例进一步断言失败后 `create` 调用次数仍为一次、没有进入详情，等待后也不自动重试。
- Coverage note: “不触发第二次创建”由新用例显式断言。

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
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::全天任务：详情只显示日期，编辑复用日期入口并保留标记
  - [X] pandora_actions/test/field/task_detail/task_detail_time_and_limits_test.dart::全天任务详情只显示日期，已记录的完成时间仍显示完整时分
- Assertion scope: 第一例断言全天详情开始/截止只显示 `YYYY.MM.DD 周X`、不出现 `HH:mm`，编辑复用日粒度入口并保留 `allDay`；第二例断言已记录完成时间仍显示完整时分。
- Coverage note: 这两条合起来覆盖“开始/截止无时分、完成时间保留时分”。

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
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::名称、进度、详情、关联人、截止时间在场；不出现优先级/紧急程度/职称/百分比
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::四种状态各自如实呈现，不把待审核伪装成进行中
- Assertion scope: 默认进行中页面断言没有百分号并显示真实状态；另一用例遍历 TaskStatus.values，只断言各状态标签和任务名称出现。
- Coverage note: 尚未逐一在五状态下断言百分比缺失；状态循环不直接检查零值、日志数或时间比例生成的百分比，不能由状态标签存在推断。

### Requirement: 员工端任务文本编辑栏显示计数上限

#### Scenario: 名称计数与上限

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_text_limit_widget_test.dart::新建任务名称/详情显式显示 UTF-16 计数，超限阻止提交
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::名称超 200 码元：显示计数与字段错误，且不提交
- Assertion scope: 新建页从 `0/200` 起，100 个 emoji 显示 `200/200`，再加一个字符显示 `201/200` 与上限错误且不发创建请求；编辑/重提页从 `8/200` 起，101 个 emoji 显示 `202/200`、字段错误并阻止任务写入。
- Coverage note: 新建、编辑与重提三种入口都覆盖；计数器始终显示在编辑栏。

#### Scenario: 详情计数与上限

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_text_limit_widget_test.dart::新建任务名称/详情显式显示 UTF-16 计数，超限阻止提交
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::详情超 20,000 码元：显示计数与字段错误，且不提交
- Assertion scope: 新建页显示 `0/20,000`，20,001 个字符显示 `20,001/20,000` 与上限错误且不创建；编辑/重提页输入 20,001 字符后同样显示计数与错误，并阻止任务写入。
- Coverage note: 新建和编辑/重提两种入口均覆盖。

#### Scenario: 代理对不被少算

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_text_limit_widget_test.dart::新建任务名称/详情显式显示 UTF-16 计数，超限阻止提交
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::名称超 200 码元：显示计数与字段错误，且不提交
  - [X] pandora_actions/test/field/task_detail/task_detail_time_and_limits_test.dart::超限输入与完整代理对不会被计数控件截断
- Assertion scope: 三个用例都用 emoji（Dart `String.length` 为 2 个 UTF-16 码元）验证 100 个 emoji 为 200、101 个为 202，并断言不按可见字素或码点少算；超限阻止提交；新用例进一步断言 201 个 ASCII 与 101 个 emoji 的输入文本长度分别保持 201/202，不被计数控件截断。
- Coverage note: 覆盖完整代理对不被少算/不截断；未构造非法半个代理项，输入控件也不改写用户文本。

#### Scenario: 服务端仍是最终校验

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::服务端校验失败：字段错误展示且草稿保留
  - [X] pandora_actions/test/field/task_detail/task_detail_time_and_limits_test.dart::客户端计数未超限时服务端拒绝仍显示字段错误并保留草稿
  - [X] pandora_actions/test/api_field/task_detail_api_test.dart::任务校验失败把服务端全部字段错误映射到表单字段
- Assertion scope: 页面既覆盖普通服务端字段错误，也覆盖名称恰好 `200/200` 未触发客户端上限时服务端仍拒绝并显示字段错误；两个页面用例都断言失败后草稿保留、仍可提交，新用例还显式断言没有成功提示。API 用例断言服务端 `name`、`endTime`、`initialTagIds` 字段错误都映射到对应表单字段。
- Coverage note: 客户端上限和服务端独立上限分别由页面与 API 用例证明；没有把服务端拒绝改写成成功或静默截断。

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

### Requirement: 详情返回进入它的来源页面

#### Scenario: 不同来源返回各自原位

- Test/check:
  - [X] pandora_actions/test/field/home/home_expanded_navigation_test.dart::HomeSectionId.companyTasks 展开列表打开任务详情时，详情是最上层路由且返回保留列表
  - [X] pandora_actions/test/field/navigation/field_shell_integration_test.dart::任务详情从十大任务 push 后返回，仍在十大任务且草稿不丢
  - [X] pandora_actions/test/field/task_detail/task_detail_return_test.dart::从首页进入：返回首页栏根
  - [X] pandora_actions/test/field/task_detail/task_detail_return_test.dart::从日历进入：返回日历栏根，所选日期不被重置为今天
  - [X] pandora_actions/test/field/task_detail/task_detail_return_test.dart::从个人十大任务面进入：返回该面而不是日志面或首页
  - [X] pandora_actions/test/field/task_detail/task_detail_return_test.dart::push 进入详情：返回弹出到来源页并保留其未保存输入
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::有未保存修改时返回需要确认；取消则留在编辑态
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::系统返回有未保存修改时同样需要确认，不能直接丢草稿
  - [X] pandora_actions/test/field/navigation/field_return_to_source_test.dart::任务详情页眉返回保留进入前的页面
  - [X] pandora_actions/test/field/navigation/field_return_to_source_test.dart::任务详情系统返回保留进入前的页面
  - [X] pandora_actions/test/field/navigation/field_return_to_source_test.dart::任务详情有未提交修改时页眉返回先确认再回首页
  - [X] pandora_actions/test/field/navigation/field_return_to_source_test.dart::任务详情有未提交修改时系统返回先确认再回首页
- Assertion scope: 从首页、日历和个人十大任务进入可读任务详情后，页眉返回原来源，日历所选日期与来源未保存输入保留；从首页任务展开列表进入后返回同一列表并保留滚动偏移。生产外壳用例从视图页眉的十大任务进入详情，返回后地址仍是 `/calendar` 的十大任务子路由、底部仍选视图，且未保存的名单草稿和未保存提示仍在。`field_return_to_source_test` 使用生产 `FieldApp` 和测试认证运行时，断言无草稿的详情页眉/系统返回都回到来源页且外壳 State 不变；有草稿时先确认，取消保留草稿，放弃后回首页。
- Coverage note: 来源页面和数据端口使用测试替身；未在真机重复三来源矩阵。原根页用例仅证明无确认框，不能单独作为已离开详情的证据。**已移除过时的 `HomeSectionId.myRelatedTasks` 映射**：当前 `HomeSectionId` 只有 `companyGoals`/`companyTasks`，`home_expanded_navigation_test.dart` 只参数化 `companyTasks`；个人十大任务是视图页眉页面而非首页展开格，其详情返回由 `task_detail_return_test.dart::从个人十大任务面进入：返回该面而不是日志面或首页` 与 `field_shell_integration_test.dart::任务详情从十大任务 push 后返回，仍在十大任务且草稿不丢` 覆盖。

### Requirement: 新建任务表单以整合日期时间弹窗选择起止

#### Scenario: 新建任务在同一弹窗选择日期与时分

- Test/check:
  - [X] pandora_actions/test/core/ui/paper_date_time_field_test.dart::paperDateTimeField_opensOneDialogWithSummaryCalendarAndTwoCompactWheels
  - [X] pandora_actions/test/core/ui/paper_date_time_field_test.dart::paperDateTimeField_confirmCommitsDateAndMinuteTogether_andPreservesUtc
  - [X] pandora_actions/test/field/task_detail/task_create_page_test.dart::newTask_usesDateAndTimePickers_andSubmitsSelectedMinutes
- Assertion scope: 同一弹窗同时存在摘要、日历、24 小时双轮；两列实际高度 50，分钟 00–59，邻项可见；选满 14:30 后一次写回并随创建请求提交，秒以下清零。
- Coverage note: 组件层与新建页分别验证弹窗结构和创建请求。

#### Scenario: 取消整次日期时间选择

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_create_page_test.dart::newTask_cancelDateOrTime_keepsDraft
  - [X] pandora_actions/test/core/ui/paper_date_time_field_test.dart::paperDateTimeField_cancelAfterEditing_keepsOriginalValue
- Assertion scope: 改动日期与双轮后取消，字段和草稿都没有半次写回；再次打开仍从草稿值开始。
- Coverage note: 页面与组件各覆盖一次取消路径。

#### Scenario: 开始与截止分别使用同一个整合弹窗

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_create_page_test.dart::newTask_integratedDialog_selectionIsScopedPerField
- Assertion scope: 两个入口分别打开同结构弹窗，带各自初值；确认一个只改对应字段。
- Coverage note: 同一用例还断言取消不写回和创建请求携带整合后的值。

#### Scenario: 无自由文本且提交中不可改

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_create_page_test.dart::newTask_timeEntryIsReadOnly_andDisabledWhileSubmitting
  - [X] pandora_actions/test/core/ui/paper_date_time_field_test.dart::paperDateTimeField_disabledDoesNotOpenDialogOrWriteBack
  - [X] pandora_actions/test/core/ui/paper_date_time_field_test.dart::paperDateTimeField_disabledWhileDialogOpen_doesNotWriteBack
- Assertion scope: 弹窗内无 TextField、不弹键盘、无旋转表盘；字段只读；请求未完成时入口禁用且点按不打开弹窗；弹窗等待期间失活也不写回。
- Coverage note: 页面覆盖提交中禁用，组件覆盖禁用与失活写回。

### Requirement: 整合日期时间弹窗的紧凑布局

#### Scenario: 紧凑双轮保留当前行与邻项

- Test/check:
  - [X] pandora_actions/test/core/ui/paper_date_time_field_test.dart::paperDateTimeField_opensOneDialogWithSummaryCalendarAndTwoCompactWheels
  - [X] pandora_actions/test/core/ui/paper_date_time_field_test.dart::paperDateTimeField_wheelDragsVertically_withOneMinuteGranularity
  - [X] pandora_actions/test/core/ui/paper_date_time_field_test.dart::paperDateTimeField_hourAndMinuteEndpoints_stayIn24HourRange
- Assertion scope: 两列滚轮实际高度 50；摘要显示当前 14:30；上一项 13/29 与下一项 15/31 都露出；上下各 10 高渐变遮罩存在；拖动可逐分钟改变；23:59 边界不越界。
- Coverage note: 当前值高亮与遮罩触摸穿透没有单独的样式/命中测试；现有用例覆盖摘要值、几何、邻项、拖动与边界。

#### Scenario: 六周月份与大字号不遮挡确定按钮

- Test/check:
  - [X] pandora_actions/test/core/ui/paper_date_time_field_test.dart::paperDateTimeField_sixWeekMonthAtTextScale13_keepsConfirmVisibleAndWheels50
  - [X] pandora_actions/test/core/ui/paper_date_time_field_test.dart::paperDateTimeField_narrowShortDialogScrollsContent_butKeepsWheelAndActions
  - [X] pandora_actions/test/field/task_detail/date_editor_visual_test.dart::APP 六周月份 1.3 倍字号仍保留确定按钮与 50px 双轮截图
- Assertion scope: 2026 年 8 月六周、1.3 倍文字与 390×844 下确定按钮仍在视口内；双轮高度仍为 50；330×560 窄屏滚动回归断言取消/确定都在视口内且可继续改分钟。
- Coverage note: 组件用例验证几何，视觉用例在生产页面上留截图证据。

### Requirement: 整合日期时间弹窗的年份浏览

#### Scenario: 远年跳转与取消不提交

- Test/check:
  - [X] pandora_actions/test/core/ui/paper_date_time_field_test.dart::paperDateTimeField_yearJump2026To2036_respectsBounds_andCancelKeepsValue
- Assertion scope: 月份标题可点开 YearPicker；2026→2036 仅切换浏览月份，取消后字段仍为 2026-09-10 14:30。
- Coverage note: 同一用例连续覆盖“取消”和“确定”两个分支。

#### Scenario: 年份浏览受首末日期约束

- Test/check:
  - [X] pandora_actions/test/core/ui/paper_date_time_field_test.dart::paperDateTimeField_yearJump2026To2036_respectsBounds_andCancelKeepsValue
- Assertion scope: 自定义 firstDate/lastDate 下选 2036 夹取到 2036年3月，下个月入口禁用，摘要等待点日期后才变化。
- Coverage note: 与“远年跳转”共用同一用例，断言边界分支。

#### Scenario: 年份浏览后的日期与时分一次提交

- Test/check:
  - [X] pandora_actions/test/core/ui/paper_date_time_field_test.dart::paperDateTimeField_yearJump2026To2036_respectsBounds_andCancelKeepsValue
- Assertion scope: 重新跳至 2036、点 2036-03-20 后确定，才一次写回 2036-03-20 14:30。
- Coverage note: 同一用例的后半段断言一次性写回。

### Requirement: 新建任务按业务时区提交完整时分

#### Scenario: 默认时刻跨业务日界

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_create_page_test.dart::newTask_defaultStartRoundsUp_toNextHalfHourAcrossDay
- Assertion scope: 业务 23:50 默认开始取整到次日 00:00、截止 01:00；提交的 UTC 时刻秒/毫秒/微秒归零。
- Coverage note: 用例同时断言默认值的显示与创建请求。

#### Scenario: 分钟级逆序被拦下

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_create_page_test.dart::newTask_rejectsReversedMinuteDeadline
- Assertion scope: 分钟 1 分钟粒度可到 10:29，逆序显示“截止时间不能早于开始时间”且不发创建请求；相等时刻允许提交。
- Coverage note: 同一用例覆盖逆序与相等边界。

#### Scenario: 一般编辑与重提支持完整时分

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::编辑与重提可修改完整时分、取消保留原值 TaskStatus.ongoing
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::编辑与重提可修改完整时分、取消保留原值 TaskStatus.rejected
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::editAndResubmit_preserveStoredMinutes_whenOnlyDateChanges
- Assertion scope: 一般编辑/重提复用两个 PaperDateTimeField；只改日期保留原 09:15/18:45，小时和分钟可明确修改与取消。
- Coverage note: 进行中与已驳回两种入口各跑一遍，另有仅改日期专门用例。

#### Scenario: 全天任务按日期校验

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_create_page_test.dart::全天任务按日期校验：同日不同时分合法，结束日更早被拦
  - [X] pandora_actions/test/field/task_detail/task_create_page_test.dart::全天任务：勾选后提交带 allDay=true 且时刻与勾选前一致
- Assertion scope: 同日不同时分不报逆序；提交携带 `allDay=true` 与草稿原时间戳；结束日更早显示日期错误且不创建。
- Coverage note: 两条用例分别覆盖提交载荷与日期校验。

#### Scenario: 全天任务结束日早于开始日

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_create_page_test.dart::全天任务按日期校验：同日不同时分合法，结束日更早被拦
- Assertion scope: 截止日改到开始日前一天后提交，显示“截止日期不能早于开始日期”，且不发送创建请求。
- Coverage note: 同一用例随后改回同日验证允许提交。

### Requirement: 全天任务只选日期且保留既有时间戳

#### Scenario: 勾选后只显示日期

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_create_page_test.dart::全天任务：勾选后只显示日期，入口只开日期选择器
- Assertion scope: 勾选后开始/截止只显示 `YYYY.MM.DD 周X`，不显示 `10:00`；入口只打开 DatePickerDialog，不打开整合日期时间弹窗。
- Coverage note: 直接断言生产创建页的显示与入口类型。

#### Scenario: 切换开关不改写时间戳

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_create_page_test.dart::全天任务：勾选再取消后时间戳不变，提交 allDay=false
- Assertion scope: 勾选再取消后恢复日期时间入口，草稿仍为 10:00/11:00，提交携带 `allDay=false` 与原时刻。
- Coverage note: 覆盖开关往返与提交载荷。

#### Scenario: 只改日期保留隐藏时分

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_create_page_test.dart::全天任务按日期校验：同日不同时分合法，结束日更早被拦
  - [X] pandora_actions/test/field/task_detail/task_detail_time_and_limits_test.dart::全天任务只改日期保留隐藏的秒和毫秒并按 UTC 提交
- Assertion scope: 创建页把截止日改到前一天再改回，草稿保留 11:00 且提交 `allDay=true`；编辑页把全天任务开始日改为 10 月 26 日，草稿保留 14:30:25.123 并仍提交 `allDay=true`。
- Coverage note: 创建与编辑两个入口都覆盖“只改日期保留隐藏时分”。

#### Scenario: 全天日期选择保留秒和毫秒

- Test/check:
  - [X] pandora_actions/test/core/ui/paper_date_field_test.dart::确认后回传所选日历日，并保留既有业务时刻与字段错误语义
  - [X] pandora_actions/test/field/task_detail/task_detail_time_and_limits_test.dart::全天任务只改日期保留隐藏的秒和毫秒并按 UTC 提交
- Assertion scope: 组件用例断言选择 9 月 20 日后仍为 `09:30:25.123`；页面编辑用例断言全天任务改为 10 月 26 日后草稿为 `14:30:25.123`，UTC 标记保留并随编辑提交。
- Coverage note: 组件与页面各覆盖一次，未改用例已有断言。

#### Scenario: 未勾选时行为不变

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_create_page_test.dart::全天任务：勾选再取消后时间戳不变，提交 allDay=false
  - [X] pandora_actions/test/field/task_detail/task_create_page_test.dart::newTask_usesDateAndTimePickers_andSubmitsSelectedMinutes
- Assertion scope: 取消勾选后提交 `allDay=false` 且时刻与勾选前一致；默认非全天创建流程仍使用整合日期时间入口并提交完整时分。
- Coverage note: 覆盖默认/取消两条非全天路径。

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

### Requirement: 新建任务表单提供初始标签选择

#### Scenario: 入口与选中效果

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_create_tags_test.dart::newTask_exposesExistingTagEntryAndShowsSelection
  - [X] pandora_actions/test/field/task_detail/task_create_tags_flow_test.dart::新建任务带初始标签创建成功后直接进入详情且不补发标记请求
- Assertion scope: 页面显示“标签”入口与“未选择标签”；打开后可选 A、B，确认后已选区显示标签名和颜色，入口仍可再次打开；生产装配用例进一步断言已选 chip 的颜色取标签色、名称为“重要”，并再次打开选择弹窗后取消。
- Coverage note: 组件用例覆盖入口与选中态，生产装配用例补齐选中 chip 的颜色与再次打开断言。

#### Scenario: 只选已有标签且无管理入口

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_create_tags_test.dart::newTask_tagPickerOnlySelectsExistingTags
- Assertion scope: 标签弹窗中没有新建、保存、删除标签入口，也没有管理用 TextField，只能勾选目录中已有标签。
- Coverage note: 直接断言生产新建页的标签选择弹窗。

#### Scenario: 目录读取失败仍可无标签创建

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_create_tags_test.dart::newTask_tagCatalogFailureCanRetryAndCreateWithoutTags
- Assertion scope: 目录读取失败显示失败与重试，不显示成空目录；不选择标签仍能创建，创建请求 `initialTags` 为空；重试成功后恢复选择入口。
- Coverage note: 同一用例覆盖失败、重试与无标签创建。

#### Scenario: 创建失败保留选择并定位字段

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_create_tags_test.dart::newTask_createFailureKeepsSelectedTagsAndFieldError
  - [X] pandora_actions/test/field/task_detail/task_create_tags_flow_test.dart::初始标签创建失败只创建一次且保留表单与标签
- Assertion scope: 创建失败后已选标签、任务名称与 `initialTagIds` 字段错误仍在、页面没有成功提示；新用例同时断言只创建一次、不进入详情、等待后不自动重试。- Coverage note: 组件用例覆盖表单保留，新用例覆盖不重复创建。

#### Scenario: 提交中不可修改标签

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_create_tags_test.dart::newTask_submittingDisablesTagChanges
- Assertion scope: 提交中标签选择按钮 `onPressed` 为 null，已选标签 chip 的 `onDeleted` 为 null，已选标签不被改写。
- Coverage note: 直接检查提交中控件的实际禁用状态。

#### Scenario: 编辑与重提不带初始标签

- Test/check:
  - [X] pandora_actions/test/api_field/task_detail_api_test.dart::任务创建、编辑关联人、删除全部走生成 DTO 请求体
  - [X] pandora_actions/test/api_field/task_detail_api_test.dart::apiTaskDetail_resubmitRoundTrip_preservesStoredMinutes
- Assertion scope: 创建请求携带 `initialTagIds`；一般编辑 PUT 请求体不含 `initialTagIds`，普通标记与关联人接口保持独立；重提请求体也不含 `initialTagIds`。
- Coverage note: API 层直接检查生成 DTO 请求体，未在页面层重复断言请求体。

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

### Requirement: 查看型来源不升级为审核入口

#### Scenario: 查看变更通知时目标正在重审

- Test/check:
  - [X] pandora_actions/test/field/notifications/notification_task_request_test.dart::查看型通知进入待审核任务时不显示审核动作
  - [X] pandora_actions/test/field/notifications/notification_comment_target_test.dart::任务评论通知进入任务详情并定位原评论
  - [X] pandora_actions/test/field/home/home_review_entry_test.dart::通知实际返回链：列表、详情、任务、详情、列表、首页并更新已读
- Assertion scope: 新用例让 `TASK_CONTENT_UPDATED` 通知进入待审核任务，且任务投影明确为 `strictSuperior`；仍断言详情可读、没有接受/驳回或“同意”，不把查看型来源当作审核令牌。任务评论通知用例断言进入任务详情后高亮“通知对应评论”并显示原评论正文，没有接受/驳回。生产链用例断言 `TASK_CONTENT_UPDATED` 实际返回链并更新已读，任务页没有接受/驳回。
- Coverage note: 新用例补上了旧生产链用例未设置 `reviewEligible` 的资格边界；通知说明、commentId 定位和返回链分别由任务评论通知用例与生产链用例覆盖。

### Requirement: 任务关联人选择复用职工树

#### Scenario: 新建与编辑共享交互

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::关联人只读与负责人替换
- Assertion scope: 计划断言：现有草稿人员以标签保留，确认后回写草稿，取消不产生变更；有效关联人打开详情时只读，无选择入口

### Requirement: 详情返回保留来源栈与登记来源

#### Scenario: 状态变更后返回仍在原来源

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_return_test.dart::从日历进入：返回日历栏根，所选日期不被重置为今天
  - [X] pandora_actions/test/field/task_detail/task_detail_return_test.dart::从个人十大任务面进入：返回该面而不是日志面或首页
  - [X] pandora_actions/test/field/task_detail/task_detail_return_test.dart::push 进入详情：返回弹出到来源页并保留其未保存输入
  - [X] pandora_actions/test/field/task_detail/task_detail_return_test.dart::审核接受后返回仍在原来源且所选日期保留
  - [X] pandora_actions/test/field/task_detail/task_detail_return_test.dart::审核驳回后返回仍在原来源且所选日期保留
  - [X] pandora_actions/test/field/task_detail/task_detail_return_test.dart::申请验收后返回仍在原来源且所选日期保留
  - [X] pandora_actions/test/field/task_detail/task_detail_return_test.dart::编辑保存后返回仍在原来源且所选日期保留
- Assertion scope: 从日历（日期保留）、个人十大任务面与 push 进入后经页眉返回回到来源页且未保存输入仍在。状态变更用例从日历来源进入详情，分别执行审核接受、审核驳回、申请验收和编辑保存；每次先断言服务端调用与页面新状态，再返回并断言仍落在 `/calendar`、底部仍选视图、来源页所选日期文本未被重置。
- Coverage note: 状态变更路径只在日历来源上验证；个人十大任务面来源的无状态变更返回由既有用例覆盖，未在状态变更后重复四种动作。

#### Scenario: 栈丢失时回到进入前登记的来源

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_return_test.dart::显式来源优先于推断：未在外壳内也能回到日历
  - [X] pandora_actions/test/field/task_detail/task_detail_return_test.dart::深链直达且无来源信息：才退回首页（唯一兜底分支）
- Assertion scope: 无可弹页面时返回回到进入前登记的来源（显式来源优先于推断）；只有从未登记来源时才回首页，不关闭应用。

### Requirement: 详情的最后一份页面不得被返回成退出应用

#### Scenario: 系统返回与页眉返回一致

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_return_test.dart::push 进入详情：返回弹出到来源页并保留其未保存输入
  - [X] pandora_actions/test/field/task_detail/task_detail_return_test.dart::深链直达且无来源信息：才退回首页（唯一兜底分支）
  - [X] pandora_actions/test/field/navigation/field_return_to_source_test.dart::任务详情页眉返回保留进入前的页面
  - [X] pandora_actions/test/field/navigation/field_return_to_source_test.dart::任务详情系统返回保留进入前的页面
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::有未保存修改时返回需要确认；取消则留在编辑态
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::系统返回有未保存修改时同样需要确认，不能直接丢草稿
- Assertion scope: 有可弹页面时返回弹出详情回到来源页、无可弹页面时兜底回首页且不退出应用。`field_return_to_source_test` 对同一任务详情分别生成页眉返回与系统返回（`handlePopRoute`）两条用例，都断言回到进入前页面且外壳 State 不变；有未保存草稿时，页面用例分别覆盖页眉返回与系统返回弹出确认、取消后仍留在编辑态。
- Coverage note: 两条路径各自有独立用例，但由同一测试模板生成，未在真机分别触发物理返回键与页眉按钮。

### Requirement: 创建任务必须至少一个关联人

#### Scenario: 未选关联人直接提交

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_create_page_test.dart::未选择关联人时创建被拦下，不发请求并提示必填
- Assertion scope: 已填名称、关联人为空时点击创建停留在创建页，关联人下方显示「请至少选择一个关联人」，不发创建请求。

#### Scenario: 选择关联人后提交

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_create_page_test.dart::新建任务页提交生成真实领域草稿并回到详情回调
- Assertion scope: 已选关联人且其它校验通过时创建请求携带所选关联人正常提交，成功后经回调回到详情。

#### Scenario: 编辑已有任务

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::已驳回任务仅改关联人：只保存关系，不重新提交
  - [X] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::重新提交后按服务端判定进入待审核（编辑没有绕过审核）
- Assertion scope: 编辑/重提表单提交内容修改不被「至少一个关联人」拦截，关联人仍由独立的关联管理入口维护，不被内容提交连带改写。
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
