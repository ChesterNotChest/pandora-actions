# frontend--field-navigation Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 员工端底部导航

#### Scenario: 导航入口构成

- Test/check:
  - [X] pandora_actions/test/field/navigation/field_tabs_test.dart::恰好五个入口，名称对应主页/视图/日志/AI 分析/我的
  - [X] pandora_actions/test/field/navigation/field_tabs_test.dart::五个入口在界面上都可点，且各自呈现自己的栏
- Assertion scope: 底栏名称顺序为首页、视图、日志、AI 分析、我的，点击仍进入既有对应栏目。

### Requirement: 无导航不可达的顶层页面

#### Scenario: 遍历顶层页面

- Test/check:
  - [X] pandora_actions/test/field/navigation/field_tabs_test.dart::遍历全部顶层页面，每个都能由某个入口到达
  - [X] pandora_actions/test/field/navigation/field_page_router_test.dart::五个栏根都命中真实页面类
- Assertion scope: 五个栏根均能命中真实页面；遍历底部入口后五个栏都可到达，个人十大任务不是第六个顶层入口。

### Requirement: 个人十大任务归视图栏

#### Scenario: 从视图页眉进入十大任务面

- Test/check:
  - [X] pandora_actions/test/field/navigation/field_shell_integration_test.dart::从视图页眉进入后底部仍选视图，地址是视图栏子路由
  - [X] pandora_actions/test/field/navigation/field_shell_integration_test.dart::进入十大任务不会丢日志草稿
  - [X] pandora_actions/test/field/navigation/field_page_router_test.dart::个人十大任务已接真实页面：视图栏子路由、底部仍选视图
  - [X] pandora_actions/test/field/navigation/field_journal_flip_test.dart::入口在视图页眉：push 视图栏子路由，底部仍选视图
  - [X] pandora_actions/test/field/navigation/field_page_router_test.dart::个人十大任务归视图栏，旧日志路径仍解析到同一页面
- Assertion scope: 页面呈现在 `/calendar/personal-top-tasks`，底部 `NavigationBar` 仍选「视图」；进入前后日历页保持同一个 State；日志草稿在进入十大任务后仍可恢复。路由测试同时断言旧日志路径解析到同一页面、个人十大任务不在 `topLevel`。
- Coverage note: 使用生产 `FieldApp` 路由与真实会话；未接真实后端数据。

#### Scenario: 日志页眉不含任务入口

- Test/check:
  - [X] pandora_actions/test/field/navigation/field_shell_integration_test.dart::日志页眉不含个人十大任务入口
  - [X] pandora_actions/test/field/navigation/field_page_router_test.dart::「个人十大任务」入口只在视图页眉，日志页眉不再提供
  - [X] pandora_actions/test/field/journal/journal_calendar_page_test.dart::日志页眉只保留创建日志，不提供人员查找或下级日志入口
- Assertion scope: 日志页眉没有「个人十大任务」入口，也没有旧的「切换到个人十大任务」；视图页眉仍保留「个人十大任务」入口。第三个日志页用例额外否定「人员查找」与「查看下级日志」，但不把它扩展为视图侧人员入口的证据。
- Coverage note: 本场景不证明视图页眉的「人员查找」入口；该入口及人员视图打开/返回路径由 `frontend--field-calendar` 的「视图页眉提供人员查找入口」映射覆盖。日志页用例直接核对动作集合为「创建日志」。

#### Scenario: 从十大任务面回到视图

- Test/check:
  - [X] pandora_actions/test/field/navigation/field_shell_integration_test.dart::页眉返回视图：回到 /calendar 且日历仍是同一份 State
  - [X] pandora_actions/test/field/navigation/field_shell_integration_test.dart::返回视图后再进入：未保存名单与顺序草稿仍在
  - [X] pandora_actions/test/field/navigation/field_shell_integration_test.dart::系统返回：十大任务回原视图，选择列表先关闭并保留草稿
  - [X] pandora_actions/test/field/navigation/field_shell_integration_test.dart::任务详情从十大任务 push 后返回，仍在十大任务且草稿不丢
  - [X] pandora_actions/test/field/navigation/field_journal_flip_test.dart::系统返回/页眉返回都落回 /calendar，十大任务页仍保活
  - [X] pandora_actions/test/field/navigation/field_journal_flip_test.dart::切到日志再从底部回视图，落在 /calendar 且草稿页仍保活
- Assertion scope: 页眉返回和系统返回都落回 `/calendar`，日历 State 不变；再次进入时未保存名单、顺序与未保存提示仍在；选择列表打开时系统返回先取消选择而不 pop 页面；任务详情 pop 后回到十大任务且草稿不丢。
- Coverage note: 当前 spec 正文中的旧深链重定向由 `field_shell_integration_test.dart::旧日志深链兼容：重定向到视图栏并返回 /calendar` 与 `field_journal_flip_test.dart::旧日志深链重定向到视图栏新路径并选中视图` 覆盖；spec 未将其单列为 Scenario。

#### Scenario: 动作有文字说明

- Test/check:
  - [X] pandora_actions/test/field/navigation/field_journal_face_header_test.dart::页眉提供「返回视图」动作；深链直达也回到 /calendar
  - [X] pandora_actions/test/field/navigation/field_shell_integration_test.dart::页眉返回视图：回到 /calendar 且日历仍是同一份 State
- Assertion scope: 十大任务页眉动作的 tooltip/语义名为「返回视图」，不出现「切换到日志」；深链直达时该动作仍回到 `/calendar`。

### Requirement: 个人十大任务保持既有业务范围

#### Scenario: 不恢复全任务列表

- Test/check:
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_page_test.dart::不提供任务创建与全任务筛选入口
  - [X] pandora_actions/test/field/navigation/field_journal_flip_test.dart::个人十大任务不是第六个底部入口
- Assertion scope: 个人十大任务页不出现创建、筛选或过滤入口；底部仍恰好五个入口，个人十大任务不新增顶层入口。
- Coverage note: 该用例只断言无创建/筛选/过滤文案，不证明服务端没有下发全任务列表；全任务浏览仍由视图月周日视图承载。

#### Scenario: 选择子流程不是全任务浏览

- Test/check:
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_picker_page_test.dart::候选范围不扩大：只呈现本人有效关联且可查看的条目
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_picker_page_test.dart::跨分页勾选保留，确认后存续保序、新增按勾选顺序追加
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_picker_page_test.dart::第 11 条勾选被拒绝并给出明确文字，候选列表不受上限影响
  - [X] pandora_actions/test/field/navigation/field_journal_flip_test.dart::个人十大任务不是第六个底部入口
- Assertion scope: 选择列表只呈现仓储返回的本人候选（测试中 t1/t2 可见、t3 与“全公司”不出现），确认后只把勾选结果回写名单草稿，不新增顶层入口；候选分页不被名单上限截断。
- Coverage note: 资格过滤由假仓储提供候选集合，未接真实后端；未单独构造“非关联/无权限候选混入”场景。

### Requirement: 未选中页不产生常驻加载态与无效请求

#### Scenario: 未选中页没有常驻加载动画

- Test/check:
  - [X] pandora_actions/test/field/navigation/field_shell_visibility_test.dart::未选中页不呈现加载动画
- Assertion scope: 不可见栏不呈现常驻加载动画。

#### Scenario: 未选中页不发无效请求

- Test/check:
  - [X] pandora_actions/test/field/navigation/field_shell_visibility_test.dart::未选中页不发无效请求，切回后只加载一次
- Assertion scope: 不可见栏不发出只有可见时才需要的请求；切回只加载一次。

#### Scenario: 切回只加载一次

- Test/check:
  - [X] pandora_actions/test/field/navigation/field_shell_visibility_test.dart::未选中页不发无效请求，切回后只加载一次
- Assertion scope: 切回目标栏最多发起一次有意义的加载，不叠加重复请求。

#### Scenario: 加载随可见性结束

- Test/check:
  - [X] pandora_actions/test/field/navigation/field_shell_visibility_test.dart::加载过程中离开可见范围：不再呈现进行中，切回按当前数据决定
- Assertion scope: 加载中离开可见范围后不再呈现进行中；切回按当前数据决定是否加载。

### Requirement: 通知中心为首页进入的独立覆盖层

#### Scenario: 从首页逐级进入

- Test/check:
  - [X] pandora_actions/test/field/home/home_review_entry_test.dart::通知实际返回链：列表、详情、任务、详情、列表、首页并更新已读
- Assertion scope: 真实页面/路由/适配器链为首页→列表→详情→任务→详情→列表→首页，并更新个人已读数。
- Coverage note: 现有用例采用查看型事件；审核提交后的处理人刷新与原滚动位置仍未覆盖；通知详情/任务来源两条深链缺栈由本文件“刷新深链后没有原返回栈”用例覆盖，日志来源深链仍缺。

#### Scenario: 深链与认证

- Test/check:
  - [X] pandora_actions/test/field/home/home_review_entry_test.dart::通知未知目标类型无跳转入口；退出清除详情
- Assertion scope: 未知目标类型禁用跳转且退出后清除通知详情。
- Coverage note: 登录恢复、403和换账号列表迟到结果的组合另需核对；不能用未知类型用例替代全部认证场景。

### Requirement: 通知来源目标访问保留轮次和返回上下文

#### Scenario: 完成审核后返回

- Test/check:
  - [X] pandora_actions/test/field/home/home_review_entry_test.dart::通知实际返回链：列表、详情、任务、详情、列表、首页并更新已读
- Assertion scope: 真实页面/路由/适配器链为首页→列表→详情→任务→详情→列表→首页，并更新个人已读数。
- Coverage note: 现有用例采用查看型事件；审核提交后的处理人刷新与原滚动位置仍未覆盖；通知详情/任务来源两条深链缺栈由本文件“刷新深链后没有原返回栈”用例覆盖，日志来源深链仍缺。

#### Scenario: 刷新深链后没有原返回栈

- Test/check:
  - [X] pandora_actions/test/field/navigation/notification_deep_link_test.dart::通知详情刷新深链无来源时统一回首页
  - [X] pandora_actions/test/field/navigation/notification_deep_link_test.dart::带通知来源的任务详情刷新深链无来源时统一回首页
- Assertion scope: 生产 FieldApp 路由下直接打开通知详情时使用服务端 readAt、不重复标读、不预读目标任务，无上层历史时返回统一落到 APP 首页而非通知列表；直接打开带 notificationId 的任务详情时只读取服务端当前任务一次，返回统一落到 APP 首页而非通知详情或旧任务栈，不伪造通知或任务栈。

### Requirement: 评论通知保留评论目标与只读来源

#### Scenario: 直接构造不同目标的链接

- Test/check:
  - [X] pandora_actions/test/field/home/home_review_entry_test.dart::通知来源深链目标不匹配不能降级为普通详情
- Assertion scope: 通知来源目标不匹配时不读目标详情，不回退普通入口。
- Coverage note: 通知来源目标不匹配只覆盖任务 id；commentId 不匹配及日志来源目标不匹配仍未覆盖，有效日志来源定位由 `frontend--field-notification` 的评论定位用例覆盖。

### Requirement: 员工端统一返回栈兜底与首页返回退出

#### Scenario: 有可返回页面时逐层返回

- Test/check:
  - [X] pandora_actions/test/field/navigation/field_root_back_test.dart::正常多层返回逐级弹栈：任务→通知详情→通知列表→首页
  - [X] pandora_actions/test/field/home/home_review_entry_test.dart::通知实际返回链：列表、详情、任务、详情、列表、首页并更新已读
  - [X] pandora_actions/test/field/navigation/field_shell_integration_test.dart::任务详情从十大任务 push 后返回，仍在十大任务且草稿不丢
  - [X] pandora_actions/test/field/task_detail/task_detail_return_test.dart::push 进入详情：返回弹出到来源页并保留其未保存输入
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::系统返回有未保存修改时同样需要确认，不能直接丢草稿
- Assertion scope: 从既有页面进入的通知/任务/客户等多层链路按实际路由栈逐层弹回并保留来源页、滚动、草稿与未保存确认；弹窗/选择器先按正常层级关闭，回到首页后不自动触发退出提示。

#### Scenario: 空栈非首页统一回首页

- Test/check:
  - [X] pandora_actions/test/field/navigation/field_root_back_test.dart::非首页底部栏根页面系统返回先统一回首页
  - [X] pandora_actions/test/field/navigation/field_root_back_test.dart::客户等根覆盖层深链无返回栈时统一回首页
  - [X] pandora_actions/test/field/navigation/field_root_back_test.dart::任务详情深链有未保存草稿时页眉返回先确认，放弃后回首页
  - [X] pandora_actions/test/field/navigation/field_root_back_test.dart::任务详情深链有未保存草稿时系统返回先确认，放弃后回首页
  - [X] pandora_actions/test/field/navigation/notification_deep_link_test.dart::通知详情刷新深链无来源时统一回首页
  - [X] pandora_actions/test/field/navigation/notification_deep_link_test.dart::带通知来源的任务详情刷新深链无来源时统一回首页
  - [X] pandora_actions/test/field/navigation/field_return_to_source_test.dart::直接打开新建任务后系统返回统一回首页
  - [X] pandora_actions/test/field/navigation/field_return_to_source_test.dart::直接打开任务总表后页眉返回统一回首页
  - [X] pandora_actions/test/field/navigation/field_return_to_source_test.dart::直接打开日志全文后系统返回统一回首页
  - [X] pandora_actions/test/field/navigation/field_return_to_source_test.dart::直接打开人员详情后页眉返回统一回首页
  - [X] pandora_actions/test/field/task_detail/task_detail_return_test.dart::深链直达无返回栈时统一回首页，不以显式来源改落点
- Assertion scope: 已登录用户处于空栈非首页（通知深链、任务/日志/客户/人员等直接深链与四个非首页底部栏根）时，系统返回与页眉返回统一先回 APP 首页，不从旧来源/通知列表猜测落点；已有草稿先保留确认，取消留在当前页，放弃后回首页，不退出应用且不额外显示退出轻提示。

#### Scenario: 首页首次返回轻提示与双击退出

- Test/check:
  - [X] pandora_actions/test/field/navigation/field_root_back_test.dart::首次在首页返回只显示底部轻提示，2秒内再次返回退出 Android APP
  - [X] pandora_actions/test/field/navigation/field_root_back_test.dart::首页返回提示超过2秒后再返回重新提示而不退出
  - [X] pandora_actions/test/field/navigation/field_root_back_test.dart::非首页空栈回首页不提示也不退出，首页再返回才提示
- Assertion scope: 首页首次系统返回只显示底部 SnackBar/Toast 轻提示，文案精确为“再次使用返回键将退回桌面”，不显示模态遮罩或对话框；2 秒内再次返回调用 Android 退出，超过 2 秒再次返回重新显示提示而不退出；从非首页空栈回首页的首次返回不额外提示、不触发退出。

#### Scenario: 开屏不进入返回历史

- Test/check:
  - [X] pandora_actions/test/field/navigation/field_root_back_test.dart::冷启动通知经开屏进入目标，返回首页不回到开屏，热恢复不重复开屏
  - [X] pandora_actions/test/field/splash/field_home_preload_test.dart::服务端确认之前不读业务，确认后开屏内预加载，进入首页不重复请求
- Assertion scope: 冷启动通知按会话恢复与必要开屏顺序进入详情，返回先回 APP 首页且不回到开屏；应用已在前台热恢复不重复挂载开屏或重做首页预加载；未登录继续按现有认证合同停在登录页。

### Requirement: 客户路由保留来源上下文

#### Scenario: 任务来源返回原位

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_navigation_test.dart::customer detail returns to the same directory search or task
- Assertion scope: 从任务详情进入客户并返回同一任务原位置；无来源深链被安全拒绝且无返回栈时按统一规则回首页，不能借来源参数取得全量客户列表资格。
