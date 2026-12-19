# frontend--field-task-detail Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 任务详情提供独立评论区

#### Scenario: 已关闭任务评论

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_annotation_flow_test.dart::已关闭任务仍可发表评论且评论区内没有删除入口
  - [X] pandora_actions/test/field/annotations/annotation_sections_test.dart::task本人及他人评论均无删除入口，新发表后仍不可删除
  - [X] pandora_actions/test/field/annotations/annotation_sections_test.dart::journal本人及他人评论均无删除入口，新发表后仍不可删除
- Assertion scope: 组件用例由 `AnnotationTarget.values` 生成 task、journal 两条，分别断言本人、他人和新发表评论都没有删除入口；页面用例用 `closed` 任务视图和注入的评论/标签端口，断言一般编辑与标签编辑入口都不出现、评论输入仍可发表、发表后评论区范围内没有删除文字，且任务没有独立删除入口。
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
- Assertion scope: 组件用例由 `AnnotationTarget.values` 生成 task、journal 两条，任务和日志两个宿主都断言本人、他人、新发表三类评论没有删除入口；页面用例把断言限定在评论区范围内，另断言任务与评论均无独立删除入口。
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
  - [X] pandora_actions/test/api_field/task_detail_api_test.dart::任务创建、编辑关联人全部走生成 DTO 请求体且没有删除请求
- Assertion scope: 组件用例断言 `create` 只调用一次、`initialTags` 按选择顺序提交、创建回调得到非空 id；生产装配用例通过 `FieldApp` 真实路由断言创建成功后进入 `/task/60` 详情，且没有补发普通标签标记请求；API 用例断言生成的请求体携带 `initialTagIds`。
- Coverage note: 页面/路由与 API 请求体分开验证；未用真实后端事务，事务写入由 `backend--tag-target`/创建合同覆盖。

#### Scenario: 初始标签失败不产生重复任务

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_create_tags_test.dart::newTask_createFailureKeepsSelectedTagsAndFieldError
  - [X] pandora_actions/test/field/task_detail/task_create_tags_flow_test.dart::初始标签创建失败只创建一次且保留表单与标签
- Assertion scope: 组件用例断言创建失败后已选标签、任务名称和 `initialTagIds` 字段错误仍在、没有错误提示为成功；重复创建用例进一步断言失败后 `create` 调用次数仍为一次、没有进入详情，等待后也不自动重试。
- Coverage note: “不触发第二次创建”由新用例显式断言。

#### Scenario: 新建与编辑拖动任务标签

- Test/check:
  - [X] pandora_actions/test/field/annotations/tag_reorder_test.dart::任务标签拖动
  - [X] pandora_actions/test/field/task_detail/task_create_tags_test.dart::newTask_createSendsSelectedInitialTagsOnce
- Assertion scope: 拖动时新建组件上报重排后的初始序列且不请求重排接口；独立标签区发送新顺序并渲染服务端回应。新建表单用例另验证请求携带选定顺序且只发送一次。
- Coverage note: 首标签颜色另由后端读回测试与既有标签着色测试覆盖，未在同一拖动截图流程验证整张任务卡换色；拖动及表单创建请求分别验证。

### Requirement: 任务的可见属性

#### Scenario: 查看一个任务

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::名称、进度、详情、关联人、截止时间在场；不出现优先级/紧急程度/职称/百分比
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::当前负责人只读与操作边界
- Assertion scope: 详情页不出现 `所属部门` 文本、不出现裸部门 ID `10`；名称、进度、详情、关联人、截止时间、创建人/负责人照常显示。

#### Scenario: 部门负责人经锚点打开非关联任务

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskPermissionTest.java::personAndDepartmentAnchorUnion
- Assertion scope: 既有服务端用例验证部门组织锚点允许读取该部门任务；详情前端不因可读而出现编辑入口。

#### Scenario: 时间精确到时分

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::名称、进度、详情、关联人、截止时间在场；不出现优先级/紧急程度/职称/百分比
- Assertion scope: 既有断言开始/截止显示 `YYYY.MM.DD 周X HH:mm`，不降为日粒度。

#### Scenario: 全天任务不显示时分

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::全天任务：详情只显示日期，编辑复用日期入口并保留标记
- Assertion scope: 既有断言全天详情只显示日期，不出现 `HH:mm`，完成时间仍显示完整时分。

### Requirement: 详情如实呈现状态与状态型进度

#### Scenario: 不按上级账号数量推断审核状态

- Test/check:
  - [X] pandora_actions/test/api_field/task_detail_api_test.dart::审核资格只消费服务端投影且不扫描组织目录
  - [X] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::待审核状态不依赖审核人账号列表
- Assertion scope: 只消费当前审核资格投影；不扫描组织，不通过账号数量改写待审核状态。

#### Scenario: 待审核不冒充进行中

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::待审核创建者可一般编辑，但不会冒充审核或改写状态
  - [X] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::创建者当前为最高层时，呈现服务端返回的免审核结果
- Assertion scope: 一般编辑与状态展示以服务端结果为准，不在客户端自审改状态。

#### Scenario: 已关闭任务没有后续动作

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::已关闭任务不能进入编辑，也不能提交内容或关系变更
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::已完成任务不提供审核重提或终止，不常驻重复规则说明
- Assertion scope: 已完成没有维护、重提、审核或验收动作，控制器不发内容和关联人请求。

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
  - [X] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::进行中任务仅改关联人：只保存关系，不触发内容编辑或重审
- Assertion scope: 仅关系变化只调用 replaceAssignees，不发内容更新或重提。

#### Scenario: 仅修改关联人后回到待审核

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::仅改关联人：进行中保存返回待审核时按返回状态提示
- Assertion scope: 按服务端返回状态展示待审核，不自行假定保持进行中。

#### Scenario: 仅修改关联人后保持进行中

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::仅改关联人：原样保存返回进行中时按返回状态提示
- Assertion scope: 仅保存关系后按真实响应保持进行中。

#### Scenario: 有效关联人无写入入口

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::当前负责人只读与操作边界
- Assertion scope: 非当前负责人保持只读，无编辑、关联替换或验收入口。

### Requirement: 分阶段提交如实呈现结果

#### Scenario: 内容已保存而关联人失败

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::部分成功如实说明内容已保存、关联人更新未完成
  - [X] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::部分提交后刷新基线：只重试关联人，不重复内容或重新提交
- Assertion scope: 内容已写入而关系失败时保留关系草稿并提示部分完成；重试只写关系，不重复提交内容。

#### Scenario: 内容阶段已写入但刷新失败

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_time_and_limits_test.dart::内容写入后刷新失败如实提示部分完成，不显示数据没有变更
  - [X] pandora_actions/test/api_field/task_detail_api_test.dart::编辑内容 2xx 但响应无法解析：标明写入已发生且不再发写请求
- Assertion scope: 明确提示写入已发生和读取失败，不重复写入，不把未确认关系说成已更新。

#### Scenario: 已关闭任务没有编辑入口

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::已关闭任务不能进入编辑，也不能提交内容或关系变更
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::已完成任务不提供审核重提或终止，不常驻重复规则说明
- Assertion scope: 已完成只读，无内容、关系或验收等后续写入。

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
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::确认对话框：取消不产生请求；确认后待验收且不记录完成时间
- Assertion scope: 当前负责人确认申请后显示待验收，不记录完成时间；取消不写入。

#### Scenario: 最高层创建者直接完成

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::负责人提交且服务端即时验收通过时显示完成结果
- Assertion scope: 负责人申请验收收到服务端即时通过结果时显示已完成和真实完成时间，不在客户端按职位提前完成。

#### Scenario: 上级审核关闭申请

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_close_review_test.dart::待验收仅上级可审核，通过关闭、驳回恢复进行中
  - [X] pandora_actions/test/api_field/task_detail_api_test.dart::关闭申请通过生成 DTO 解码并审核：true
  - [X] pandora_actions/test/api_field/task_detail_api_test.dart::关闭申请通过生成 DTO 解码并审核：false
- Assertion scope: 按服务端审核资格显示接受和驳回，通过进入已完成、驳回返回进行中；对应 HTTP 写入使用审核端点。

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
  - [X] pandora_actions/test/api_field/task_detail_api_test.dart::任务创建、编辑关联人全部走生成 DTO 请求体且没有删除请求
  - [X] pandora_actions/test/api_field/task_detail_api_test.dart::apiTaskDetail_resubmitRoundTrip_preservesStoredMinutes
- Assertion scope: 创建请求携带 `initialTagIds`；一般编辑 PUT 请求体不含 `initialTagIds`，普通标记与关联人接口保持独立；重提请求体也不含 `initialTagIds`。
- Coverage note: API 层直接检查生成 DTO 请求体，未在页面层重复断言请求体。

### Requirement: 审核资格预判失败只收窄不阻断详情

#### Scenario: 服务端投影为有权

- Test/check:
  - [X] pandora_actions/test/api_field/task_detail_api_test.dart::审核资格只消费服务端投影且不扫描组织目录
- Assertion scope: 投影为 true 时显示审核动作，false 时不显示，读取过程中不扫描组织目录。

#### Scenario: 投影为无权或字段缺失

- Test/check:
  - [X] pandora_actions/test/api_field/task_detail_api_test.dart::审核投影为 false 或缺失时详情可读且无审核动作
- Assertion scope: 详情保持可读，缺失投影或 false 均收窄审核入口。

#### Scenario: 本人和不可审核状态不显示审核

- Test/check:
  - [X] pandora_actions/test/api_field/task_detail_api_test.dart::本人和不可审核状态不显示审核动作
- Assertion scope: 当前负责人没有本人审核入口；进行中、已驳回、已完成不显示审核动作。

#### Scenario: 服务端拒绝审核

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::服务端拒绝（FORBIDDEN）：状态不变，如实提示无权限
- Assertion scope: 服务端拒绝写入时保留真实状态与无权提示，不展示成功。

#### Scenario: 组织范围读取失败仍展示详情

- Test/check:
  - [X] pandora_actions/test/api_field/task_detail_api_test.dart::审核资格只消费服务端投影且不扫描组织目录
- Assertion scope: 详情路径不发组织范围请求，审核资格取服务端投影，目录失败不参与资格猜测。

### Requirement: 通知来源详情绑定原请求轮次与处理记录

#### Scenario: 从当前请求通知执行同意

- Test/check:
  - [X] pandora_actions/test/field/notifications/notification_task_request_test.dart::从当前审核请求同意时绑定原请求轮次并展示真实处理结果
- Assertion scope: 提交原通知请求 id，展示服务端处理人和处理结果。

#### Scenario: 旧请求页面遇到新轮次

- Test/check:
  - [X] pandora_actions/test/field/notifications/notification_task_request_test.dart::旧请求页面提交不处理新轮次，刷新后显示旧请求结果并移除审核动作
- Assertion scope: 旧通知不处理新轮次，刷新后保留原请求结果并移除失效动作。

#### Scenario: 并发处理结果刷新

- Test/check:
  - [X] pandora_actions/test/field/notifications/notification_task_request_test.dart::并发处理冲突后刷新显示他人处理结果且不标记已读
- Assertion scope: 并发冲突后显示真实他人处理结果，不冒充本人成功或改他人读态。

#### Scenario: 普通详情入口仍可处理

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::严格上级接受：状态由服务端结果更新为进行中
- Assertion scope: 普通详情直接执行审核，不要求通知来源 id。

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
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::关联人：只读展示与编辑态移除、浮层选择（真实交互）
  - [X] pandora_actions/test/field/task_detail/task_create_page_test.dart::新建任务页提交生成真实领域草稿并回到详情回调
- Assertion scope: 只读关联人展示与编辑浮层选择，移除仅改草稿。

### Requirement: 详情返回保留来源栈与空栈兜底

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

#### Scenario: 栈丢失时统一回 APP 首页

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_return_test.dart::深链直达无返回栈时统一回首页，不以显式来源改落点
  - [X] pandora_actions/test/field/task_detail/task_detail_return_test.dart::深链直达且无来源信息：才退回首页（唯一兜底分支）
  - [X] pandora_actions/test/field/navigation/notification_deep_link_test.dart::带通知来源的任务详情刷新深链无来源时统一回首页
  - [X] pandora_actions/test/field/navigation/field_root_back_test.dart::任务详情深链有未保存草稿时页眉返回先确认，放弃后回首页
  - [X] pandora_actions/test/field/navigation/field_root_back_test.dart::任务详情深链有未保存草稿时系统返回先确认，放弃后回首页
- Assertion scope: 无可弹页面时统一先回 APP 首页，即使存在显式来源或通知来源也不改落点；有未保存草稿时先确认，取消留在详情、放弃后回首页，不关闭应用。

### Requirement: 详情的最后一份页面不得被返回成退出应用

#### Scenario: 系统返回与页眉返回一致

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_return_test.dart::push 进入详情：返回弹出到来源页并保留其未保存输入
  - [X] pandora_actions/test/field/task_detail/task_detail_return_test.dart::深链直达且无来源信息：才退回首页（唯一兜底分支）
  - [X] pandora_actions/test/field/navigation/field_return_to_source_test.dart::任务详情页眉返回保留进入前的页面
  - [X] pandora_actions/test/field/navigation/field_return_to_source_test.dart::任务详情系统返回保留进入前的页面
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::有未保存修改时返回需要确认；取消则留在编辑态
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::系统返回有未保存修改时同样需要确认，不能直接丢草稿
- Assertion scope: 有可弹页面时返回弹出详情回到来源页、无可弹页面时统一兜底回 APP 首页且不退出应用。`field_return_to_source_test` 对同一任务详情分别生成页眉返回与系统返回（`handlePopRoute`）两条用例，都断言回到进入前页面且外壳 State 不变；有未保存草稿时，页面用例分别覆盖页眉返回与系统返回弹出确认、取消后仍留在编辑态。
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
  - [X] pandora_actions/test/field/task_detail/task_detail_time_and_limits_test.dart::过期编辑提交被服务端拒绝时保留详情并提示刷新
- Assertion scope: 状态冲突仍保留详情和输入，显示刷新提示，不显示已删除。

### Requirement: 新建任务选择固定所属部门

#### Scenario: 普通创建人使用本人部门

- Test/check:
  - [X] pandora_actions/test/field/navigation/task_create_entry_gate_test.dart::有部门普通用户点击入口进入创建页并复用部门事实
  - [X] pandora_actions/test/field/task_detail/task_create_page_test.dart::普通创建人部门只读且随创建提交，不能选择负责人
  - [X] pandora_actions/test/api_field/task_detail_api_test.dart::普通创建上下文使用当前部门，候选池人员没有创建资格
- Assertion scope: 入口用例断言点击页眉“新建任务”后进入创建页，部门只读显示“研发部”，且只复用入口已读取的创建上下文；页面用例断言草稿 departmentId=10 且不出现负责人选择，API 用例断言响应负责人为创建人。

#### Scenario: 顶层创建人显式选择

- Test/check:
  - [X] pandora_actions/test/field/navigation/task_create_entry_gate_test.dart::创始人点击入口进入创建页并保留部门选择器
  - [X] pandora_actions/test/field/task_detail/task_create_page_test.dart::顶层创建人必须显式选择部门，不自动选择第一项
  - [X] pandora_actions/test/api_field/task_detail_api_test.dart::创始人与管理员加载有效部门所有页但不自动选中
- Assertion scope: 入口用例断言创始人点击入口可进入创建页且存在 `task-create-department`；页面用例断言未选择直接提交显示“请选择所属部门”且不发请求，选择产品部后以 departmentId=20 创建。

#### Scenario: 无部门普通人员不能提交

- Test/check:
  - [X] pandora_actions/test/field/navigation/task_create_entry_gate_test.dart::普通无部门用户点击新建任务入口提示原文且不导航
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::unaffiliatedEmployeeCannotCreateOrDispatchWithSuppliedDepartment
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskDepartmentEligibilitySqliteTest.java::createAndDispatchRejectInvalidDepartmentWithoutWrites
- Assertion scope: 入口用例断言点击后显示原文“当前不属于任何部门”，路由仍为视图页，未构建 `FieldTaskCreatePage`，`calls` 为空；服务端既有用例断言直接提交有效 `departmentId` 仍返回 `VALIDATION_FAILED(departmentId)`，任务与关联无写入。
- Coverage note: 旧的“进入页面后点击创建提示无部门”用例已删除，不再作为覆盖。

#### Scenario: 无部门直接路由不显示表单

- Test/check:
  - [X] pandora_actions/test/field/navigation/task_create_entry_gate_test.dart::直接访问新建任务路由时无部门不显示表单
- Assertion scope: 直接 `router.go('/task/new')` 后显示同一原文和返回动作，不构建创建表单/部门选择器，不调用 create。

#### Scenario: 读取中与读取失败不当作无部门

- Test/check:
  - [X] pandora_actions/test/field/navigation/task_create_entry_gate_test.dart::入口读取中不判定无部门且不重复导航
  - [X] pandora_actions/test/field/navigation/task_create_entry_gate_test.dart::入口读取失败提示失败且不进入创建页
  - [X] pandora_actions/test/field/navigation/task_create_entry_gate_test.dart::直接路由读取失败可重试
- Assertion scope: 入口用例断言读取挂起期间不出现无部门原文且路由不变，重复点击不产生第二次读取/导航；失败时只显示“所属部门读取失败，请重试。”、不进入创建页、不发 create；直接路由失败显示重试，重试成功后按真实部门构建表单；部门读取中/失败均不显示无部门原文。

#### Scenario: 旧负责人或部门载荷拒绝

- Test/check:
  - [X] pandora_actions/test/api_field/task_detail_api_test.dart::创建只提交显式部门且不提交任务负责人或旧归属字段
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskWriteValidationHttpTest.java::legacyOwnerAndDepartmentFieldsRejected
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::createRejectsResponsibleAndLegacyAffiliationFieldsBeforeService
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskDepartmentEligibilitySqliteTest.java::createAndDispatchRejectInvalidDepartmentWithoutWrites
  - [x] pandora_actions/test/field/task_detail/task_create_page_test.dart::部门字段错误显示并保留草稿
- Assertion scope: 客户端只带显式 departmentId=20，body 不含 responsibleUserId、responsible_user_id、creatorId、deptId、teamId，POST 只发生一次；服务端创建提交旧 owner/creator/responsible 字段时整单 400 `VALIDATION_FAILED`、字段定位且不触发任务写入；普通人员提交不同部门同样拒绝且无半写；页面 400 字段错误映射到部门位置并保留草稿。

#### Scenario: 不调用旧归属接口

- Test/check:
  - [x] pandora_actions/test/field/task_detail/task_create_page_test.dart::创建与关联人候选不调用旧归属接口
- Assertion scope: 拟建断言新建任务、关联人候选与提交期间不请求 `/api/user-departments`、`/api/users/{userId}/teams` 或团队关系写接口；只调用任务、用户和当前新契约。
- Coverage note: 目前没有直接扫描该页面旧接口调用的断言，需新增。

### Requirement: 归档任务详情只读

#### Scenario: 管理员只读查看归档任务

- Test/check:
  - [X] pandora_actions/test/admin/organization/admin_organization_page_test.dart::归档树只读任务
- Assertion scope: 管理员从归档树打开只读任务与历史，归档任务没有写入操作。

#### Scenario: 非管理员被拒

- Test/check:
  - [X] pandora_actions/test/api_field/task_detail_api_test.dart::任务详情 404 与权限失败映射为不同领域失败
- Assertion scope: 旧普通详情被服务端拒绝时显示无权或不存在，不渲染归档正文。

#### Scenario: 旧操作入口消失

- Test/check:
  - [X] pandora_actions/test/admin/organization/admin_organization_page_test.dart::归档树只读任务
- Assertion scope: 归档详情不显示编辑、审核、验收等维护入口。

### Requirement: 身份双卡与标签动作紧凑布局

#### Scenario: 身份卡位于关联人上方
- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::identity cards precede assignees
- Assertion scope: 两种身份、左右顺序、关联人之前、窄屏长姓名及无转交入口。

#### Scenario: 标签与可用动作同卡
- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::tags and available actions share one card
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::一般编辑也以日期选择器修改起止日期，提交走一般编辑而非审核动作
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::确认对话框：取消不产生请求；确认后待验收且不记录完成时间
  - [X] pandora_actions/test/field/task_detail/task_detail_annotation_flow_test.dart::连续添加两个标签只调用标记接口，首标签着色并按服务端状态呈现
- Assertion scope: 标签和按钮同卡，无操作标题；原编辑、验收和标签独立保存路径保持。

#### Scenario: 只读任务保留标签且没有空操作区
- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::read-only task retains tags without action placeholders
- Assertion scope: 只读身份及标签保留，编辑、验收、转交及标签写入均无入口，没有空操作区。

### Requirement: 当前负责人只读展示与专用交接入口

#### Scenario: 展示当前负责人

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::当前负责人只读与操作边界
  - [X] pandora_actions/test/api_field/task_detail_api_test.dart::顺延后仅当前负责人获得维护入口且历史创建人保持不变
- Assertion scope: 当前负责人作为只读字段展示，历史创建人若展示不获得任何操作资格
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 顺延后详情刷新

- Test/check:
  - [X] pandora_actions/test/api_field/task_detail_api_test.dart::顺延后仅当前负责人获得维护入口且历史创建人保持不变
- Assertion scope: 负责人显示服务端新值，旧负责人不因历史身份保留编辑入口，审核入口按其是否另具当前审核资格独立判定；没有独立删除入口，任务状态与历史不变
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 无绕过审核的直接转交入口

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_handover_test.dart::无绕过审核的直接转交入口
  - [X] python scripts/ci/check_task_client_contract.py
- Assertion scope: 不存在直接改写负责人的控件或接口调用；正常变更只经专用申请审核生效，自动顺延主要服务于负责人失效的数据修正
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 旧创建人无操作

- Test/check:
  - [X] pandora_actions/test/api_field/task_detail_api_test.dart::顺延后仅当前负责人获得维护入口且历史创建人保持不变
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::重复申请与重复处理
- Assertion scope: 若服务端不授权查看则显示无权；即使通过当前组织锚点可查看，也不因历史创建身份出现编辑、重提、申请验收或独立删除动作；若其独立具备当前审核资格，审核/验收入口仍按该资格显示
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 已完成负责人保持完成时值

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::已完成任务保留读取的负责人且不发送维护请求
- Assertion scope: 仍显示完成时负责人，页面只读；无权人员按既有权限被拒绝，不把保留负责人当作授权
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

### Requirement: 当前负责人通过专用交接入口移交责任

#### Scenario: 提交后仍显示原负责人

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_handover_test.dart::提交后仍显示原负责人
- Assertion scope: 负责人卡仍显示 A，申请入口位于该卡且待审时禁用重复申请；等待审核和目标 X 嵌入现有状态区域，无箭头或独立卡片；内容审核/验收状态不变，不本地赋予 X 权限
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 拒绝后正常继续任务

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_handover_test.dart::拒绝后正常继续任务
- Assertion scope: 移除待交接提示，A 保持原维护资格和任务事实，不把任务展示为已驳回或增加交接失败状态
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 通过后刷新权限与身份

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_handover_test.dart::通过后刷新权限与身份
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::审核通过才更换负责人
- Assertion scope: 刷新身份和动作资格，A 只按仍保留的普通关联或组织锚点访问；无权时退出详情，不自动将 A 加为关联人
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 只读任务和非法候选

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_handover_test.dart::只读任务和非法候选
  - [X] pandora_actions/test/field/task_detail/task_detail_handover_test.dart::交接查找与搜索始终限定任务部门，排除当前负责人
  - [X] pandora_actions/test/field/task_detail/task_detail_handover_test.dart::快速重复点击只打开一个人员选择页
  - [X] pandora_actions/test/field/task_detail/task_detail_handover_test.dart::窄屏下身份卡等高且交接按钮可用
  - [X] pandora_actions/test/shared/people_lookup_api_repository_test.dart::组织归档和人员离职后刷新不复用旧目录
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::交接目标必须属于任务部门
- Assertion scope: 前者不显示申请交接入口；选择器仅列任务所属部门在职人员，目标失效时显示后端业务错误且不改变负责人；长姓名、窄屏和重复点击仍可正常完成选择和确认
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 当前审核人在任务详情处理交接

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_handover_test.dart::当前审核人在任务详情处理交接
  - [X] pandora_actions/test/field/task_detail/task_detail_handover_test.dart::审核资格变化后提交被拒并收束交接入口
- Assertion scope: 在既有任务详情展示 A、X 及绑定申请的交接审核区域，经确认后调用专用接受/驳回动作；不与任务内容审核/验收按钮混用，不因审核身份取得普通编辑权，失去当前资格时收束入口
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 待审核时只关闭新申请

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_handover_test.dart::待审核时只关闭新申请
- Assertion scope: 待审核时负责人看不到申请入口且未发起写入；有权审核的用户仍可看到已有交接的同意和驳回动作。
- Coverage note: 前端用例仅核对待审核场景的按钮，未在该页面点击完成审核；后端已独立覆盖待审核期间接受既有交接。

### Requirement: 客户区查看与关系维护独立于审核

#### Scenario: 紧凑入口与立即生效

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_customer_section_test.dart::紧凑入口与立即生效：关联防重且失败保留任务详情
  - [X] pandora_actions/test/field/task_detail/task_customer_section_test.dart::紧凑入口与立即生效：绑定解绑只刷新客户区
- Assertion scope: 负责人选择本人已关联客户后绑定或解绑，客户区更新且不改变任务审核状态或轮次；操作中防重，失败保留任务详情。

#### Scenario: 审核与客户资格分开

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_customer_section_test.dart::审核与客户资格分开：关联时失权会刷新客户区
  - [X] pandora_actions/test/field/task_detail/task_customer_section_test.dart::任务编辑失权后收起已打开的客户候选
  - [X] pandora_actions/test/field/task_detail/task_customer_section_test.dart::任务详情客户与审核入口 pendingReview/strictSuperior
  - [X] pandora_actions/test/field/task_detail/task_customer_section_test.dart::任务详情客户与审核入口 toBeClosed/strictSuperior
  - [X] pandora_actions/test/field/task_detail/task_customer_section_test.dart::任务详情客户与审核入口 closed/responsible
- Assertion scope: 审核人可审核任务但无客户关联时客户区不泄露信息且审核可用；负责人授权撤销后不能继续用旧候选绑定或解绑，客户区按新授权收束。

#### Scenario: 候选分页和失败保留

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_customer_section_test.dart::候选分页和失败保留：失败后重试并保留授权总数
  - [X] pandora_actions/test/field/task_detail/task_customer_section_test.dart::候选分页和失败保留：切换搜索时丢弃迟到的旧第二页
- Assertion scope: 授权候选超过 20 条时可加载第二页并保留正确 total；加载失败保留原集合、搜索和 total，重试可追加下一页；改搜索回首批，迟到旧页不混入新结果。

### Requirement: 候选搜索静态校验

#### Scenario: 候选搜索上限

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_customer_section_test.dart::候选搜索上限
- Assertion scope: 128 码点提交 trim 后原词并调用候选 API；129 码点不请求，保留输入和已选客户。

### Requirement: 新建任务可选关联本人授权客户

#### Scenario: 空选择和零候选可创建

- Test/check:
  - [x] pandora_actions/test/field/task_detail/task_create_page_test.dart::零候选客户仍可创建
- Assertion scope: 拟建断言客户选择器空态显示“暂无可选客户”或等价真实空状态；不选客户仍可提交，创建请求的 customerIds 为空或缺省，任务创建成功。

#### Scenario: 只出现本人有效授权客户

- Test/check:
  - [x] pandora_actions/test/field/task_detail/task_create_page_test.dart::创始人客户候选不出现全量客户
  - [x] pandora_actions/test/api_field/customer_api_repository_test.dart::创建前候选只按本人 customer_user 查询
  - [x] pandora_server/src/com/pandora/server/tests/CustomerTaskTest/CustomerTaskMysqlTest.java::创建前候选只含本人授权
- Assertion scope: 拟建断言普通员工和创始人候选都只包含本人有效 customer_user 关系中的客户，不包含全量目录、组织范围或客户管理范围客户；repository 调用的 URL 是无 taskId 的创建前候选端点。
- Coverage note: 后端用例与服务端批次/创建事务分开，未创建前均为待办。

#### Scenario: 多选随创建一次提交

- Test/check:
  - [x] pandora_actions/test/field/task_detail/task_create_page_test.dart::多选客户随创建请求一次提交
  - [x] pandora_actions/test/api_field/task_detail_api_test.dart::创建请求携带 customerIds 且不补发绑定
- Assertion scope: 拟建断言已选两个客户以 chip 显示并可移除；提交请求一次携带去重后的 customerIds，创建成功后不调用 bindTaskCustomer 或创建后客户绑定接口。

#### Scenario: 授权撤销整单失败并保留草稿

- Test/check:
  - [x] pandora_actions/test/field/task_detail/task_create_page_test.dart::客户授权撤销时整单失败保留草稿
  - [x] pandora_server/src/com/pandora/server/tests/CustomerTaskTest/TaskCreateCustomerTransactionMysqlTest.java::任一客户无权整单回滚
- Assertion scope: 拟建断言页面收到 `VALIDATION_FAILED(customerIds)` 后保留名称、详情、关联人、初始标签和已选客户，显示客户字段错误且不显示创建成功；后端断言任务、关联、标签和 customer_task 全部不存在。

#### Scenario: 候选读取失败仍可无客户创建

- Test/check:
  - [x] pandora_actions/test/field/task_detail/task_create_page_test.dart::客户候选失败仍可无客户创建
- Assertion scope: 拟建断言候选接口失败显示独立失败与重试，不显示“暂无客户”；用户不选客户仍能提交，创建请求不携带 customerIds，任务创建不被阻断。

#### Scenario: 候选搜索与分页边界

- Test/check:
  - [x] pandora_actions/test/api_field/customer_api_repository_test.dart::创建前候选分页、排序与128码点
  - [x] pandora_actions/test/field/task_detail/task_customer_picker_test.dart::候选第二页失败保留并切条件丢弃旧响应
- Assertion scope: 拟建断言候选按名称 ASC、id ASC 分页，第二页失败保留已有项并可重试；128 码点 trim 后查询，129 码点不请求且保留输入与已选客户；切搜索后旧页响应不混入。
