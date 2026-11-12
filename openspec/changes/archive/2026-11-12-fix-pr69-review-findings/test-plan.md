# Test Plan

本次回溯重建计划；不代表原实施前已有 Anvil 审阅。[X] 仅表示核对源码的映射，不代表运行。未确认的覆盖保持缺口。

## backend--task-history

### Requirement: 成功任务操作记录完整版本

#### Scenario: 首次成功写入与后续修改

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::recordsImmutableVersionsAndDeduplicates
- Assertion scope: 创建后版本递增、重复去重、旧名称不变、版本分页数量。
- Coverage note: 未直接构造启用前存量任务；未确认所有快照字段及失败/评论/个人名单不产生版本的完整组合。

#### Scenario: 添加及移除后重加记录顺序

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::tagHistoryPreservesSelectionOrderAcrossReaddAndRestore
- Assertion scope: 快照 B/A、移除重加 A/B、历史不变，恢复主色 B。

### Requirement: 恢复生成新版本并原子审计

#### Scenario: 恢复不带关系

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::restoreAppendsVersionAndOneSafeAudit
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::invalidPeopleBlockSelectedRestoreButUncheckedKeepsCurrent
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::restoresAllDayOriginalTimeOfDayAndPreservesCreator
- Assertion scope: 只恢复内容且产生新版本、单次脱敏审计与来源号；不恢复失效人员，保持创建者/时间与全天原时分。
- Coverage note: 未确认两个 false 时非空当前标签与关联人均逐项保持的组合断言。

#### Scenario: 无效关系与并发

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::invalidPeopleBlockSelectedRestoreButUncheckedKeepsCurrent
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::invalidTagsBlockSelectedRestoreAndRollback
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::staleTokenRejectsWithoutPartialWrite
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::concurrentRestoresUsingSameTokenHaveExactlyOneWinner
- Assertion scope: 失效人员/标签与过期令牌拒绝，任务版本不部分写入，取消失效勾选可重试，同令牌并发仅一成功。
- Coverage note: 未确认失效标签提示的具体名称断言。

#### Scenario: 恢复标签顺序与任务主色

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::tagHistoryPreservesSelectionOrderAcrossReaddAndRestore
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::lateRestoreFailureRollsBackTagReordering
- Assertion scope: 集合相同顺序不同仍恢复 B/A 主色 B，单版本/成功审计；晚失败回滚顺序、版本及成功审计。

## frontend--admin-organization

### Requirement: 组织维护人员字段统一使用职工树

#### Scenario: 团队成员候选仍受限制

- Test/check:
  - [X] pandora_actions/test/admin/organization/admin_department_membership_test.dart::团队成员候选只来自部门成员，且排除高位人员
  - [X] pandora_actions/test/admin/organization/organization_people_lookup_repository_test.dart::管理端按账号搜索，回填部门后仍保留账号并遵守候选交集
- Assertion scope: 组织表单排除无部门、未知身份及高位人员；目录端口账号查询受 allowedPersonIds 交集限制，不返回被排除员工。
- Coverage note: 表单首例未在职工树实际进入其他部门再尝试选入不合格人员，候选交集单测与跨部门 UI 组合覆盖有别。

#### Scenario: 清空可选负责人

- Test/check:
  - [X] pandora_actions/test/admin/organization/organization_empty_picker_test.dart::空候选显示字段说明、禁用选择且可清空已有可选负责人
- Assertion scope: 有初始负责人但无候选时，移除标签后不再有 InputChip，保存回调得到空 leader 字符串。
- Coverage note: 未直接覆盖树内确认空选择/改选后取消仍保留甲的返回合同；本用例仅覆盖表单草稿清空与提交回调。

#### Scenario: 管理端按账号搜索

- Test/check:
  - [X] pandora_actions/test/admin/organization/organization_people_lookup_repository_test.dart::管理端按账号搜索，回填部门后仍保留账号并遵守候选交集
- Assertion scope: 部门回填保留 engineer.alpha 账号，大小写/首尾空白搜索找到 id17 及原账号，候选交集排除后搜索为空。
- Coverage note: 未覆盖树界面确认前后的草稿回写与取消；仓库单测不证明 UI 提交流程。

#### Scenario: 空候选不能进入选择

- Test/check:
  - [X] pandora_actions/test/admin/organization/organization_empty_picker_test.dart::空候选显示字段说明、禁用选择且可清空已有可选负责人
- Assertion scope: 显示字段 emptyMessage、不显示更换筛选误导，选择按钮 onPressed 为 null、点击不打开 PeopleLookupPage；仍可移除旧标签且保存空负责人。

## frontend--admin-task-history

### Requirement: 三列任务历史与可恢复版本

#### Scenario: 选择任务和版本

- Test/check:
  - [X] pandora_actions/test/admin/ui_audit/task_history_behavior_test.dart::三列等宽且空选择无提示，选任务不自动选版本
  - [X] pandora_actions/test/admin/ui_audit/task_history_behavior_test.dart::任务切换后旧时间线响应不可覆盖新任务
- Assertion scope: 三列等宽、初始留白、不自动选版；旧任务响应不覆盖新任务。
- Coverage note: 真实版本空态以及窄屏、服务端分页和元数据完整阅读未由这些断言完整覆盖。

#### Scenario: 详情在途切换任务

- Test/check:
  - [X] pandora_actions/test/admin/ui_audit/task_history_behavior_test.dart::详情在途切换任务，旧响应不留下加载或覆盖未选版本的空白
- Assertion scope: 旧详情迟到不能覆盖 B，B 未选版本无加载、无恢复动作；选版后可恢复。
- Coverage note: 未直接断言旧错误分支，另有搜索迟到失败用例。

#### Scenario: 详情失败后重置搜索

- Test/check:
  - [X] pandora_actions/test/admin/ui_audit/task_history_behavior_test.dart::详情失败后搜索清除错误和无效重试目标
  - [X] pandora_actions/test/admin/ui_audit/task_history_behavior_test.dart::搜索作废在途详情，迟到失败不恢复错误或加载
- Assertion scope: 旧错误/重试/加载清除，迟到失败不恢复；未选版本无旧版本。

## frontend--field-task-detail

### Requirement: 任务详情提供独立评论区

#### Scenario: 已关闭任务评论

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_annotation_flow_test.dart::已关闭任务仍可发表评论且评论区内没有删除入口
  - [X] pandora_actions/test/field/annotations/annotation_sections_test.dart::${type.name}本人及他人评论均无删除入口，新发表后仍不可删除
- Assertion scope: type 遍历 AnnotationTarget.values（task、journal）；页面用例用 `closed` 任务视图和注入的评论/标签端口，断言一般编辑与标签编辑入口都不出现、评论输入仍可发表、发表后评论区范围内没有删除文字，且创建者逻辑删除入口仍在；组件用例断言本人、他人和新发表评论都没有删除入口。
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
  - [X] pandora_actions/test/field/annotations/annotation_sections_test.dart::${type.name}本人及他人评论均无删除入口，新发表后仍不可删除
  - [X] pandora_actions/test/field/task_detail/task_detail_annotation_flow_test.dart::已关闭任务仍可发表评论且评论区内没有删除入口
- Assertion scope: type 遍历 AnnotationTarget.values（task、journal）；任务和日志两个宿主都断言本人、他人、新发表三类评论没有删除入口；页面用例把断言限定在评论区范围内，另证明任务自身的逻辑删除入口不会与评论删除混淆。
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

### Requirement: 审核资格预判失败只收窄不阻断详情

#### Scenario: 服务端投影为有权

- Test/check:
  - [X] pandora_actions/test/api_field/task_detail_api_test.dart::审核资格只消费服务端投影且不扫描组织目录
  - [X] pandora_actions/test/api_field/task_detail_api_test.dart::关闭申请通过生成 DTO 解码并审核：$accept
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
