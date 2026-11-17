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
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::名称、进度、详情、关联人、截止时间在场；不出现优先级/紧急程度/职称/百分比
- Assertion scope: 页面同时断言名称、真实状态（进度区）、详情正文、两名关联人、截止时间；并断言不出现 `%`、优先级、紧急程度、职称，也不以“任务详情”标题替代内容。
- Coverage note: 该用例同时覆盖“进度不换算百分比”和本场景的 THEN 可见属性。

#### Scenario: 时间精确到时分

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::名称、进度、详情、关联人、截止时间在场；不出现优先级/紧急程度/职称/百分比
  - [X] pandora_actions/test/core/theme/app_theme_test.dart::完整业务墙钟 YYYY.MM.DD 周X HH:mm，两位 24 小时制
  - [X] pandora_actions/test/field/task_detail/task_detail_time_and_limits_test.dart::全天任务详情只显示日期，已记录的完成时间仍显示完整时分
- Assertion scope: 页面非全天用例断言开始 `09:30`、截止 `18:00` 都显示完整业务墙钟且截止日粒度文本不出现；格式函数用例断言两位 24 小时制、零分补零与 `23:59` 边界；全天关闭用例断言已记录完成时间 `12:34` 仍显示完整时分。
- Coverage note: 非全天关闭任务的完成时间复用同一 `AppDate.dateTime` 路径；完成时间的实际页面呈现由全天关闭用例补证。

#### Scenario: 全天任务不显示时分

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::全天任务：详情只显示日期，编辑复用日期入口并保留标记
  - [X] pandora_actions/test/field/task_detail/task_detail_time_and_limits_test.dart::全天任务详情只显示日期，已记录的完成时间仍显示完整时分
- Assertion scope: 第一例断言全天详情开始/截止只显示 `YYYY.MM.DD 周X`、不出现 `HH:mm`，编辑复用日粒度入口并保留 `allDay`；第二例断言已记录完成时间仍显示完整时分。
- Coverage note: 这两条合起来覆盖“开始/截止无时分、完成时间保留时分”。

### Requirement: 详情如实呈现状态与状态型进度

#### Scenario: 不按上级账号数量推断审核状态

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::待审核不显示按账号数量推断的缺少审核人提示
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::创建者看不到审核入口，状态之外不重复解释审核规则
  - [X] pandora_actions/test/api_field/task_detail_api_test.dart::审核资格只消费服务端投影且不扫描组织目录
- Assertion scope: 页面用例断言待审核时没有“暂无可用审核人”提示、状态仍是待审核且创建者不出现审核/重提动作；API 用例断言只消费 `reviewEligible` 投影，不请求部门、团队、成员、人员目录或 `/api/users` 集合。
- Coverage note: 页面与 API 两侧分别覆盖“不扫描人员目录”和“不显示缺少审核人”。

#### Scenario: 待审核不冒充进行中

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::四种状态各自如实呈现，不把待审核伪装成进行中
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::创建者看不到审核入口，状态之外不重复解释审核规则
  - [X] pandora_actions/test/api_field/task_detail_api_test.dart::本人和不可审核状态不显示审核动作
- Assertion scope: 页面遍历五种状态断言各自真实标签，待审核创建者不出现“修改并重新提交”或审核动作；API 用例覆盖本人和进行中/已驳回/已关闭时即使投影为 true 也不出现接受/驳回。
- Coverage note: 页面用假仓储视图，API 用真实投影解码；两侧合起来覆盖“待审核不能靠编辑变成进行中”。

#### Scenario: 已关闭任务没有后续动作

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::已完成任务不提供审核重提或终止，不常驻重复规则说明
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::待审核与已驳回不提供删除入口，进行中与已完成保留
  - [X] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::已关闭任务不能进入编辑，也不能提交内容或关系变更
  - [X] pandora_actions/test/field/task_detail/task_detail_annotation_flow_test.dart::已关闭任务仍可发表评论且评论区内没有删除入口
- Assertion scope: 已关闭页面断言没有编辑、重提、接受、驳回、申请关闭，状态仍为已关闭且完成时间可显示；删除矩阵断言已关闭创建者仍保留删除入口；控制器断言不能开始编辑或提交内容/关联人；评论页用例断言关闭后仍可评论且没有标签编辑入口。
- Coverage note: 删除入口按删除合同保留，不属于“后续编辑动作”；服务端写拒绝没有独立页面路径，因为页面已不提供写入口。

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
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::仅改关联人：按一般编辑保存，不重提且状态保持已驳回
- Assertion scope: 仅改关联人只调用 `assignees`，不调用内容/重提；页面按服务端返回的已驳回状态显示提示。
- Coverage note: 现有用例只覆盖已驳回返回；待审核与进行中返回由下列场景补齐。

#### Scenario: 仅修改关联人后回到待审核

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::仅改关联人：进行中保存返回待审核时按返回状态提示
- Assertion scope: 保存后页面主状态区显示待审核、不再显示进行中，提示文案为“已保存关联人，当前状态：待审核。”，且只调用关联人端点。
- Coverage note: 页面状态与提示由同一条用例断言，fake 已支持注入 `assigneeStatus`。

#### Scenario: 仅修改关联人后保持进行中

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::仅改关联人：原样保存返回进行中时按返回状态提示
- Assertion scope: 服务端返回进行中时页面主状态区仍显示进行中、不显示待审核，提示状态取自响应。
- Coverage note: 页面状态与提示由同一条用例断言，fake 已支持注入 `assigneeStatus`。

### Requirement: 分阶段提交如实呈现结果

#### Scenario: 内容已保存而关联人失败

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::部分成功如实说明内容已保存、关联人更新未完成
  - [X] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::部分提交后刷新基线：只重试关联人，不重复内容或重新提交
  - [X] pandora_actions/test/api_field/task_detail_api_test.dart::编辑内容已保存、关联人更新失败时标记 partialSaved 并给出明确文字
- Assertion scope: 页面断言失败后显示“任务内容已保存，关联人员更新未完成”和“部分操作已完成”，提交按钮仍在（编辑态保留）并刷新基线；控制器断言刷新后草稿只剩关联人差异，重试只调用 `assignees`，`resubmit` 始终一次；API 断言两阶段请求顺序和 `partialSaved`。
- Coverage note: 页面、控制器、API 三层分别覆盖呈现、重试端点选择和部分保存标记。

#### Scenario: 内容阶段已写入但刷新失败

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_time_and_limits_test.dart::内容写入后刷新失败如实提示部分完成，不显示数据没有变更
  - [X] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::部分提交后基线刷新失败：下一次提交不重复内容或重新提交
  - [X] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::内容已写入但刷新失败，重读后无差异：按已保存收尾
  - [X] pandora_actions/test/api_field/task_detail_api_test.dart::编辑内容 2xx 但响应无法解析：标明写入已发生且不再发写请求
  - [X] pandora_actions/test/api_field/task_detail_api_test.dart::重新提交 2xx 但响应无法解析：标明写入已发生且不再发关联人请求
- Assertion scope: 页面断言“部分操作已完成”而非“数据没有变更”，草稿保留，`resubmit` 只一次；控制器断言无法刷新基线时拒绝重复写入，能重读且无差异时按已保存收尾；API 断言 2xx 后解析失败仍标记 `partialSaved` 且不再发关联人请求。
- Coverage note: 页面用例用注入 `partialSaved` 失败和失败读取构造；API 用例覆盖真实响应解析失败分支。

#### Scenario: 已关闭任务没有编辑入口

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::已完成任务不提供审核重提或终止，不常驻重复规则说明
  - [X] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::已关闭任务不能进入编辑，也不能提交内容或关系变更
  - [X] pandora_actions/test/field/task_detail/task_detail_time_and_limits_test.dart::过期编辑提交被服务端拒绝时保留详情并提示刷新
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::服务端校验失败：字段错误展示且草稿保留
- Assertion scope: 已关闭页面没有一般编辑、重提、审核、终止入口；控制器对关闭状态直接拒绝内容/关联人写入；新用例模拟页面停留在旧“进行中”草稿而服务端已关闭任务，提交被状态冲突拒绝后保留原详情与草稿、显示可行动提示且不退出详情；通用字段错误用例补充服务端校验失败的字段呈现。
- Coverage note: 已关闭页面本身没有写入口；过期编辑的写拒绝由状态冲突用例覆盖。未构造“关闭页面主动向服务端发写”的伪路径，因为该入口按规格不存在。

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

### Requirement: 删除入口按任务状态给出

#### Scenario: 待审核详情没有删除入口

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::待审核与已驳回不提供删除入口，进行中与已完成保留
  - [X] pandora_actions/test/field/task_detail/task_close_review_test.dart::待验收仅上级可审核，通过关闭、驳回恢复进行中
- Assertion scope: 待审核创建者页面没有“删除任务”；待关闭待处理时同样没有删除入口。
- Coverage note: 删除矩阵按状态逐项断言，待关闭另由关闭审核用例覆盖。

#### Scenario: 已驳回详情没有删除入口

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::待审核与已驳回不提供删除入口，进行中与已完成保留
- Assertion scope: 已驳回创建者页面只有“修改并重新提交”，没有“删除任务”。
- Coverage note: 同一用例还断言进行中/已关闭保留删除入口。

#### Scenario: 进行中与已关闭仍可删除

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::待审核与已驳回不提供删除入口，进行中与已完成保留
  - [X] pandora_actions/test/field/task_detail/task_detail_time_and_limits_test.dart::确认删除后调用删除接口并离开详情
- Assertion scope: 进行中、已完成创建者页面都出现“删除任务”；进行中确认用例只调用删除接口，成功后按来源合同离开详情。
- Coverage note: 状态矩阵只核对进行中/已完成可见删除入口；点击确认成功并离开详情的用例仅构造进行中，已完成的完整删除交互尚无直接断言。

#### Scenario: 服务端状态冲突不当作删除成功

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::服务端状态冲突不把详情当作已删除
  - [X] pandora_actions/test/field/task_detail/task_detail_time_and_limits_test.dart::删除被服务端状态冲突拒绝时保留详情并提示无法删除
- Assertion scope: 冲突时页面保留任务名称与详情、不离开页面、不把任务当已删除；新用例进一步断言显示“操作未完成”和无法删除的具体提示，且 `deleted` 仍为 false。
- Coverage note: 旧用例覆盖不离开页面，新用例补齐用户可见的失败提示。

### Requirement: 展示关闭申请与审核动作

#### Scenario: 创建者申请关闭

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::确认对话框：取消不产生请求；确认后待验收且不记录完成时间
- Assertion scope: 取消不产生请求；确认后只调用 `terminate`，页面显示待验收，不显示完成时间。
- Coverage note: 同一用例覆盖取消与确认两个分支。

#### Scenario: 上级审核关闭申请

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_close_review_test.dart::待验收仅上级可审核，通过关闭、驳回恢复进行中
- Assertion scope: 待验收仅严格上级出现接受/驳回；接受后状态 closed 且记录完成时间；驳回后状态 ongoing 且无完成时间；成功提示与结果一致。
- Coverage note: 创建者视角同时断言没有审核、删除、编辑或申请关闭入口。

#### Scenario: 最高层创建者直接完成

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::已完成任务不提供审核重提或终止，不常驻重复规则说明
- Assertion scope: 注入 closed 响应后的页面显示已完成/完成时间，不显示验收、重提、审核、编辑或重复规则提示。
- Coverage note: 没有从最高层进行中任务点击验收到直接完成的交互用例，未断言该次成功提示不称等待上级审核。此用例只覆盖已完成结果的静态呈现。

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
  - [X] pandora_actions/test/api_field/task_detail_api_test.dart::审核资格只消费服务端投影且不扫描组织目录
  - [X] pandora_actions/test/api_field/task_detail_api_test.dart::关闭申请通过生成 DTO 解码并审核：true
  - [X] pandora_actions/test/api_field/task_detail_api_test.dart::关闭申请通过生成 DTO 解码并审核：false
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::严格上级接受后进行中，并给出成功文字
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::严格上级驳回后转为已驳回，不显示完成时间
  - [X] pandora_actions/test/field/task_detail/task_close_review_test.dart::待验收仅上级可审核，通过关闭、驳回恢复进行中
- Assertion scope: accept 遍历 true、false；待审核 API 用例断言 `reviewEligible=true` 时角色为严格上级、接受与驳回都在动作集合，且没有部门/团队/成员/用户关系或 `/api/users` 集合扫描；待关闭 API 用例断言接受/驳回动作；页面用例断言接受/驳回按钮及状态结果。
- Coverage note: 页面用例使用假仓储的 `viewerRole.strictSuperior`，不经过真实 API 投影；API 用例覆盖投影解码与禁止扫描。两类合起来覆盖场景，但没有单条“真实 API + 页面渲染”的端到端用例。

#### Scenario: 投影为无权或字段缺失

- Test/check:
  - [X] pandora_actions/test/api_field/task_detail_api_test.dart::审核投影为 false 或缺失时详情可读且无审核动作
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::投影不可审核时仍展示详情且不显示无权限提示
- Assertion scope: API 用例在 false 与缺失两种响应下保留任务名称、状态“待审核”和详情正文，动作集合为空；页面用例断言详情仍展示、不显示接受/驳回、“无权限”提示或自动免审。
- Coverage note: false/缺失路径直接覆盖；旧服务端字段缺失与 false 在同一 API 用例中覆盖。

#### Scenario: 本人和不可审核状态不显示审核

- Test/check:
  - [X] pandora_actions/test/api_field/task_detail_api_test.dart::本人和不可审核状态不显示审核动作
- Assertion scope: 创建者本人收到 true 时角色仍为 creator，动作集合恰为 `{edit}`；进行中、已驳回、已关闭收到 true 时都不出现接受/驳回。
- Coverage note: 模型动作矩阵已有 `task_detail_models_test`；本用例补充 API 投影与身份/状态组合。

#### Scenario: 服务端拒绝审核

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::动作失败提示可被消费，不残留
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::并发冲突：接受失败后状态仍是待审核并提示刷新
- Assertion scope: 控制器断言接受失败后失败对象存在且可清除；页面断言接受冲突后状态仍为待审核并显示刷新提示。
- Coverage note: 既有用例使用假仓储严格上级视图，不经过真实 API 投影；投影解码由 API 用例覆盖，服务端授权由 `backend--task` 的 `TaskServiceTest` 覆盖。

#### Scenario: 组织范围读取失败仍展示详情

- Test/check:
  - [X] pandora_actions/test/api_field/task_detail_api_test.dart::审核投影为 false 或缺失时详情可读且无审核动作
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::投影不可审核时仍展示详情且不显示无权限提示
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationAccessEndToEndMysqlTest.java::associationWithoutReviewScopeKeepsDetailButHidesReview
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationAccessEndToEndMysqlTest.java::taskReadsAndReviewsUseProductionOrganizationScope
- Assertion scope: 前端 API 层在 false/缺失投影时仍解码名称、状态“待审核”和详情正文，动作集合为空；页面层仍展示任务，不显示接受/驳回、“无权限”提示，状态保持待审核。真实 MySQL E2E 断言：组织外团队/部门关联或撤销团队成员关系后详情仍可读但 `reviewEligible=false`；可见待审核非本人任务为 true；本人、进行中/免审任务为 false；审核前 true、审核后 false。
- Coverage note: 客户端已不读取组织接口；`backend--task` 的投影用例覆盖真实 `canReview`。MySQL E2E 覆盖组织事实缺失（撤销团队关系）、范围拒绝（同部门其他团队/其他部门）与 true/false。**数据库/查询异常没有注入模拟，也不在“详情仍可用”的保证内，按既有服务端错误处理**；旧归档的“不可用”措辞保留为历史记录，不修改其 review 结论。

### Requirement: 通知来源详情绑定原请求轮次与处理记录

#### Scenario: 从当前请求通知执行同意

- Test/check:
  - [X] pandora_actions/test/field/notifications/notification_task_request_test.dart::从当前审核请求同意时绑定原请求轮次并展示真实处理结果
  - [X] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::readingOneRecipientDoesNotReadOthersAndOrdinaryReviewClosesSharedRequest
- Assertion scope: 前端用例从 `TASK_REVIEW_REQUESTED`、`canProcess=true`、`requestNotificationId=88` 的通知进入待审核详情，显示既有接受/驳回；点击接受后断言 `reviewRequest('71', 88, true)`，没有调用普通 `acceptTask`，且页面展示服务端处理人、处理时间与“审核通过”结果。服务端用例断言普通审核结案共享请求并保留真实处理人。
- Coverage note: 前端用例使用注入通知/任务端口，不经过真实 HTTP；服务端 MySQL 用例覆盖共享请求结案，二者分工覆盖轮次绑定与处理记录。

#### Scenario: 旧请求页面遇到新轮次

- Test/check:
  - [X] pandora_actions/test/field/notifications/notification_task_request_test.dart::旧请求页面提交不处理新轮次，刷新后显示旧请求结果并移除审核动作
- Assertion scope: 初始旧通知为开放请求；提交前其他人已处理而任务仍处于新待审核轮次，旧通知变为 `canProcess=false` 且已处理。点击接受后断言没有调用 `reviewRequest`（不擅自换用新轮次）、没有假成功、页面刷新显示旧请求的处理人、处理时间与“审核通过”结果并移除接受/驳回。
- Coverage note: 通过“旧通知已处理 + 任务仍待审核”的端口组合模拟新一轮；未构造真实并发时序。

#### Scenario: 并发处理结果刷新

- Test/check:
  - [X] pandora_actions/test/field/notifications/notification_task_request_test.dart::并发处理冲突后刷新显示他人处理结果且不标记已读
  - [X] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::readingOneRecipientDoesNotReadOthersAndOrdinaryReviewClosesSharedRequest
- Assertion scope: 前端用例让 `reviewRequest(71, 88, true)` 返回状态冲突，同时通知被另一人处理；断言没有本人成功提示、刷新后显示“另一位审核人”的处理结果、审核动作移除，且没有调用 `markRead`。服务端用例断言另一收件人仍保持未读、共享请求只结案一次。
- Coverage note: “不清除其他收件人的未读”由前端不调用 `markRead` 与服务端 MySQL 未读断言共同覆盖；通知来源返回链由 `home_review_entry_test` 覆盖。

#### Scenario: 普通详情入口仍可处理

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::严格上级接受：状态由服务端结果更新为进行中
  - [X] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::readingOneRecipientDoesNotReadOthersAndOrdinaryReviewClosesSharedRequest
- Assertion scope: 普通详情接受由服务端状态更新为进行中；普通审核也结案共享通知，不要求先取得历史通知收件关系。
- Coverage note: 普通详情不经过 `NotificationTaskRepository`，由既有控制器与后端用例覆盖。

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
- Assertion scope: 详情编辑移除李二后通过共享选择器勾回并确认，人员重新出现；创建页只验证空关联人草稿随 create 提交。
- Coverage note: 未覆盖创建页非空已选标签、跨团队选择/取消回写；详情用例只核对单人移除与确认选回，不能证明完整共享交互矩阵。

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
