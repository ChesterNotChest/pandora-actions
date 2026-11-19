# Test Plan

仅记录场景与实际测试断言的映射。[X] 表示 locator 与断言已核对，不代表执行通过或场景全部覆盖；剩余未断言行为在 Coverage note 中明确保留。执行结果只记录在日志或 CI。

## standard--frontend-visual-style

### Requirement: 两端共用视觉语言并适应各自操作环境

#### Scenario: 同一操作跨页面出现

- Test/check:
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::同类组件在员工端各页面使用统一风格
  - [X] pandora_actions/test/field/style/field_style_isolation_test.dart::管理端跨页同类组件保持统一基线
- Assertion scope: 员工端两种风格下十类实际页面内的按钮/输入/Chip继承预期 AppColors 和内嵌字体；管理端登录、人员和组织页继承既有主题的按钮/输入/Chip/卡片定义及正文字号、字重、字体。
- Coverage note: 未逐控件核验所有状态下实际绘制出的圆角、轮廓和字重；不能以 Theme 相同代替每个自绘组件的逐项验收。

#### Scenario: 管理端呈现业务表格

- Test/check:
  - [X] pandora_actions/test/field/style/field_style_isolation_test.dart::员工风格配置不改变管理端主题和布局
- Assertion scope: 切换员工风格控制器后，已准入 AdminApp 的 State、主题与根尺寸保持，且没有新装饰和移动端 NavigationBar；人员/组织页另由跨页基线用例渲染。
- Coverage note: 非法值仅验证员工解析器拒绝且不影响已挂载管理端；未以带非法 dart-define 的独立管理端构建执行集成启动。

### Requirement: 员工端风格由程序统一配置

#### Scenario: 配置选择新旧风格

- Test/check:
  - [X] pandora_actions/test/core/theme/field_visual_style_test.dart::缺省新风格与显式新旧风格选择
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::classic代表页与已确认的视觉基线一致
- Assertion scope: 缺省 cheerful，显式 classic/cheerful 解析与控制器双向选择；classic 的首页、任务、日志、通知、登录浅深十张实际截图，与 ed07cfef 使用同一 fixture/字体的基线 PNG 一致。

#### Scenario: 运行时切换保留业务状态

- Test/check:
  - [X] pandora_actions/test/field/style/field_style_state_test.dart::双向切换保留日志草稿日期会话路由与请求计数
- Assertion scope: 在真实 FieldApp 路由中编辑昨日未保存日志，双向切换保留路由、会话、JournalEditorPage State、编辑控制器、日期和草稿对象；读取计数与保存计数不变。

#### Scenario: 无效配置明确失败

- Test/check:
  - [X] pandora_actions/test/core/theme/field_visual_style_test.dart::未知风格在员工启动阶段明确失败
- Assertion scope: 解析器对空串、空白、未知值和大小写不符值抛 ArgumentError，缺省与两个合法值另有断言。
- Coverage note: 未通过独立启动产物断言非法配置的启动错误画面；当前 FieldApp 在初始化默认控制器时直接调用已验证的解析器。

#### Scenario: 我的页原地切换主题

- Test/check:
  - [X] pandora_actions/test/field/style/field_style_preference_test.dart::我的主题行双向原地切换并保留业务状态
  - [X] pandora_actions/test/field/style/field_style_preference_test.dart::主题行浅深窄屏大字可操作并生成截图
- Assertion scope: 断言主题行紧随修改密码，与修改入口的PaperCard内边距及hairline标志相同，且没有右箭头；点击整行和Switch分别只切换一次，主题值与开关和文案对应；真实FieldApp保留router、session、页面State、日志编辑草稿和请求计数；浅深与320宽1.5倍字无渲染异常且可点，生成双主题截图。
- Coverage note: 卡片实际圆角/轮廓及所有控件的最终像素未逐一断言；测试调用截图生成，最终像素需人工审阅；无异常不能替代真机可达性验收。

#### Scenario: 本机偏好恢复

- Test/check:
  - [X] pandora_actions/test/field/style/field_style_preference_test.dart::本机主题优先级恢复与无效存储回退
  - [X] pandora_actions/test/field/style/field_style_preference_test.dart::生产默认根等待恢复并沿用保存的主题
- Assertion scope: 用注入存储断言已保存选择覆盖classic/cheerful构建初值，null无偏好沿用构建初值且无警告，空串/无效值/读失败回退并警告；重新创建控制器和根恢复偏好，退出换人后主题与存储不变；生产默认插件键通过mock通道检查，登录主题一致，管理端不新增偏好读取。
- Coverage note: 插件仅以模拟MethodChannel验证独立偏好键的读取与写入、应用根重建及退出换人；真机磁盘/系统安全存储与进程重启尚未验收。

#### Scenario: 主题保存异常与重复操作

- Test/check:
  - [X] pandora_actions/test/field/style/field_style_preference_test.dart::保存期间禁止重复切换且失败可重试
- Assertion scope: 延迟存储写入并重复点击确认只有一次写入，失败保留当前视觉、展示仅本次生效与重试，重试只写当前偏好而不改变业务或认证。

### Requirement: 员工端卡通快乐视觉变体

#### Scenario: 核心与次级页面统一呈现

- Test/check:
  - [X] pandora_actions/test/field/style/cheerful_route_inventory_test.dart::全部员工路由和临时界面均有风格验收条目
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::逐页应用新风格且不覆盖标签与权限灰色
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route login light
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route login dark
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route login narrow
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route home light
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route home dark
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route home narrow
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route calendar light
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route calendar dark
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route calendar narrow
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route journal light
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route journal dark
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route journal narrow
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route ai light
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route ai dark
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route ai narrow
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route profile light
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route profile dark
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route profile narrow
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route notifications light
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route notifications dark
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route notifications narrow
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route notificationDetail light
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route notificationDetail dark
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route notificationDetail narrow
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route taskOverview light
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route taskOverview dark
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route taskOverview narrow
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route taskCreate light
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route taskCreate dark
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route taskCreate narrow
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route taskDetail light
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route taskDetail dark
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route taskDetail narrow
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route journalHistory light
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route journalHistory dark
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route journalHistory narrow
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route journalSubordinates light
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route journalSubordinates dark
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route journalSubordinates narrow
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route journalHistoryDetail light
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route journalHistoryDetail dark
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route journalHistoryDetail narrow
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route profileEdit light
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route profileEdit dark
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route profileEdit narrow
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route profilePassword light
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route profilePassword dark
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route profilePassword narrow
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route calendarPersonalTopTasks light
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route calendarPersonalTopTasks dark
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route calendarPersonalTopTasks narrow
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route legacyJournalPersonalTopTasks light
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route legacyJournalPersonalTopTasks dark
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route legacyJournalPersonalTopTasks narrow
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route personCalendar light
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route personCalendar dark
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route personCalendar narrow
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route taskOverviewPendingReview light
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route taskOverviewPendingReview dark
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route taskOverviewPendingReview narrow
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::secondary journal-editor light
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::secondary journal-editor dark
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::secondary journal-editor narrow
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::secondary journal-read light
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::secondary journal-read dark
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::secondary journal-read narrow
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::secondary journal-picker light
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::secondary journal-picker dark
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::secondary journal-picker narrow
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::secondary home-goals light
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::secondary home-goals dark
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::secondary home-goals narrow
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::secondary home-tasks light
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::secondary home-tasks dark
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::secondary home-tasks narrow
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::secondary tags light
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::secondary tags dark
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::secondary tags narrow
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::secondary task-create light
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::secondary task-create dark
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::secondary task-create narrow
- Assertion scope: 清单覆盖当前20个路由常量、全部 field *_page.dart 和列出的共享/非路由入口；实际员工端20入口按浅深/窄屏渲染，七类次级界面另有渲染；主主题存在 CheerfulSkin 且首标签原色和注入的人员端口保持。
- Coverage note: 源文件清单不证明全部业务状态均已覆盖；临时日期/确认/标签弹窗、日历周日切换及每个自绘组件的逐色断言仍未全覆盖。

#### Scenario: 参考手账配色与图案

- Test/check:
  - [X] pandora_actions/test/field/style/cheerful_reference_style_test.dart::手账色板与炭黑按钮粉蓝选中统一且旧风格隔离
  - [X] pandora_actions/test/field/style/cheerful_reference_style_test.dart::本地猫咪图案适配尺寸且不参与命中和读屏
  - [X] pandora_actions/test/field/style/cheerful_reference_style_test.dart::手账风代表页浅深窄屏实际截图
  - [X] pandora_actions/test/core/theme/field_visual_style_test.dart::新风格最终合成色文字与操作对比达标
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::classic代表页与已确认的视觉基线一致
- Assertion scope: 断言纸白/粉彩实际主题值、主按钮炭黑与粉蓝导航角色分离、FilledButton/NavigationBar/Switch主题参数角色一致、classic/admin主题不含新Skin且标签原色保持；猫咪/笔记本图案在大小尺寸与深色绘制无异常且IgnorePointer/ExcludeSemantics生效；从真实Flutter页面生成登录/首页/日志/通知/我的浅深及窄屏截图并检查无渲染异常。既有对比测试验证必要文字、按钮前后景及焦点颜色，classic五类代表页基线保持。
- Coverage note: 三项新测试已建立映射；图案审美及各控件最终像素须人工审阅，未逐页逐状态或真机验收。主题值与无异常断言不代表所有最终绘制像素均满足对比度；对比测试包含新导航强调色对。

#### Scenario: 系统深色与文字放大

- Test/check:
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::深色窄屏大字长内容可读且状态不变
  - [X] pandora_actions/test/core/theme/field_visual_style_test.dart::新风格最终合成色文字与操作对比达标
- Assertion scope: 20入口按深色/320宽1.5倍字渲染，任务详情含长标题和长正文，渲染无框架异常、任务状态未改；另对主题最终颜色组合检查正文/辅助字>=4.5、主动作/焦点>=3。
- Coverage note: 除登录字段的可达性专项外，未逐页滚动/聚焦证明所有必要操作均可达；对比测试覆盖列出的语义底色组合，未遍历全部任意标签原色与全部像素合成。

### Requirement: 卡通装饰克制且资源本地化

#### Scenario: 有限空间与不同业务状态

- Test/check:
  - [X] pandora_actions/test/field/style/cheerful_decoration_test.dart::装饰在窄屏大字和不同状态下让位且不参与语义命中
- Assertion scope: 首页保留真实姓名和头像首字、常规有一处简化问候图案与一处显式calendar图案，逐个检查 IgnorePointer/ExcludeSemantics 生效，320宽大字时装饰隐藏；正常空、加载、失败、权限状态组件渲染无异常，错误保留恢复文案，加载/失败/权限不显示卡通图案。
- Coverage note: 未逐一测量所有长姓名、错误文案和禁用原因的屏幕几何；共享状态组件用例不代表各业务页面的组合状态已验收。

#### Scenario: 离线与减少动画

- Test/check:
  - [X] pandora_actions/test/field/style/cheerful_decoration_test.dart::离线样式资源完整且减少动画无持续帧
- Assertion scope: 从本地资产加载中文与 MaterialIcons 字体，卡通图案 painter、导航图标和功能图标组件存在且有尺寸；样式渲染和按钮点击不创建网络客户端；正常/减少动画模式反馈结束后无待调度帧。
- Coverage note: 该组件测试未逐字形/逐图标比较像素，不代替浏览器禁外域及真机离线渲染验收；最终无持续帧不证明减少动画模式在反馈期间立即停用了有限时长动效，后者尚缺专项断言。

### Requirement: 风格变化保持现有业务合同

本组映射断言限于ed07cfef工作基线的业务实现；最新远端业务变更整合后的兼容仍为覆盖缺口，不能据此宣称已满足后续dev业务呈现。

#### Scenario: 首页与任务保持真实业务

- Test/check:
  - [X] pandora_actions/test/field/style/field_style_business_contract_test.dart::双风格首页任务保留真实栏目标签顺序状态与权限
- Assertion scope: 双风格首页有真实问候/公司两区/每日事项，无概念图今日安排及今日日志；请求保持 mine 和全状态，首标签顺序/HEX与待审核展示保持；详情创建者可编辑、其他人不可编辑/删除；目录不可查业务者保持灰底、不能进入业务且无无权限提示，可查看者仍可进入。
- Coverage note: 标签顺序/HEX读取断言取自测试端口，未把同一标签任务在全部视图的最终像素逐一比较；人员权限与任务动作是端口已投影事实的 UI 回归，不是后端权限矩阵集成验收。

#### Scenario: 通知读处理状态与左滑操作

- Test/check:
  - [X] pandora_actions/test/field/style/field_style_business_contract_test.dart::双风格通知保留后端读状态处理灰显与滑动动作
- Assertion scope: 双风格按后端快照验证未读、已读、他人处理本人未读的红点和处理灰显、相对时间及筛选；风格切换不新增读写；cheerful 下左滑后同底按钮与中间竖线存在，设未读后出现红点，删除后该用户列表移除且请求计数正确。
- Coverage note: 未模拟真实审批动作和数据库持久化，仅消费处理后快照；通知与动作区左侧分隔线未单独像素断言；classic 下的左滑、同底、分隔和两项写动作未由此 locator 专项断言。

### Requirement: 员工端页面装饰覆盖适宜留白

#### Scenario: 多页面适宜位置有图案
- Test/check:
  - [X] pandora_actions/test/field/style/cheerful_page_art_test.dart::共享页眉图案不占用业务触点且按空间隐藏
  - [X] pandora_actions/test/field/style/cheerful_page_art_test.dart::多页面图案与例外清单浅深窄屏实际截图
- Assertion scope: 在未关闭装饰的共享PageHeader普通宽度有装饰、返回及动作可点击，复杂contextWidget/长上下文动作/窄屏/大字隐藏；20个真实路由按浅深窄屏渲染无异常并生成截图，10个代表路由在普通宽度断言存在任意CheerfulArt，窄屏下页眉/身份卡/月标题三个新增key均不存在；临时弹窗、周日拥挤日历、原生页面及未接入占位页为明确例外。
- Coverage note: 两项测试已建立断言映射；具体图案位置、按功能差异与首页登录原图案身份需人工截图核对，不由任意CheerfulArt存在断言证明；截图人工审阅不能替代全部状态/真机操作；不逐像素证明所有图案不重叠，不覆盖最新origin/dev未整合业务。

#### Scenario: 拥挤布局让位且旧风格隔离
- Test/check:
  - [X] pandora_actions/test/field/style/cheerful_page_art_test.dart::共享页眉图案不占用业务触点且按空间隐藏
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::classic代表页与已确认的视觉基线一致
  - [X] pandora_actions/test/field/style/field_style_isolation_test.dart::员工风格配置不改变管理端主题和布局
- Assertion scope: 新测试验证页眉宽度/字号/上下文排除规则、classic无装饰且高度相同、常规返回/保存48触点与图案不相交并可点击及窄屏保存可点击；既有classic代表页golden及AdminApp隔离断言继续使用。
- Coverage note: 大字/复杂上下文隐藏分支未逐个点击操作，超过两个动作的排除分支未单独断言；全路由各式弹窗和所有系统字号未逐项验收；管理端通过主题隔离保护，非全页面截图覆盖。


### Requirement: 页面图案差异化并进入内容区

#### Scenario: 功能图案各异且内容区域有装饰
- Test/check:
  - [X] pandora_actions/test/field/style/cheerful_stationery_test.dart::不同功能图案与内容区手账槽位
  - [X] pandora_actions/test/field/style/cheerful_stationery_test.dart::内容装饰适配与业务触点不相交
  - [X] pandora_actions/test/field/style/cheerful_stationery_test.dart::多图案代表页浅深窄屏实际截图
- Assertion scope: 七种motif在浅深本地绘制无异常且浅色RGBA七组不同，scope读取与注入一致；CheerfulIllustratedRow常规槽位图案与TextField矩形不相交、常规及窄屏输入回调生效，窄屏/大字/classic隐藏并保留输入；PaperCard默认padding/无显式颜色有trim，显式业务色/零padding/classic不加且业务色保持；九个真实代表路由（含首页、六类主页面及任务/通知详情）按浅深/窄屏生成截图，检查存在匹配motif的Scope；通知列表/详情及AI内容行有实例且普通宽度有content-art key、窄屏无该key，三页均无页眉art key；任务列表按新场景验证页眉与全宽搜索，日志普通宽度有纸页组件。
- Coverage note: 三项现有断言已核对；第三项任务页仅检查motif作用域，页眉/全宽另由light_gallery定位验证。图案差异审美、胶带/荧光笔与日志纸页最终像素需人工审阅，不以存在性断言证明每页都完整可读。未逐一检验所有正文/弹窗/真机；远端未整合和人员视图fixture缺口保留。

#### Scenario: 小空间隐藏并保留交互和旧风格
- Test/check:
  - [X] pandora_actions/test/field/style/cheerful_stationery_test.dart::内容装饰适配与业务触点不相交
  - [X] pandora_actions/test/field/style/field_style_state_test.dart::双向切换保留日志草稿日期会话路由与请求计数
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::classic代表页与已确认的视觉基线一致
  - [X] pandora_actions/test/field/style/field_style_isolation_test.dart::员工风格配置不改变管理端主题和布局
- Assertion scope: 新增组件检查覆盖装饰隐藏和常规/窄屏搜索点击输入，大字与classic只断言隐藏及保留输入；既有状态测试验证双向切换草稿/会话/路由/请求计数，classic截图和管理端隔离继续复用。
- Coverage note: 不代表每个实际图案都逐像素正确，也未逐个断言所有路由图片位置、每张胶带/标记；不代表所有页面操作均逐个点击；正文可读性和所有实际合成像素未完全自动断言。保持原测试范围与缺口，不将静态验证当真机联调。


### Requirement: 任务搜索完整宽度与浅色总图册

#### Scenario: 任务图案归位且搜索全宽
- Test/check:
  - [X] pandora_actions/test/field/style/cheerful_light_gallery_test.dart::任务图案归页眉且搜索保留原宽度
- Assertion scope: 用实际任务页比较cheerful与classic搜索矩形宽度，检查图案在返回同排靠右、搜索旁无content-art；原输入controller与筛选继续由既有业务用例验证。
- Coverage note: 该定位已建立断言映射；不以矩形对比代替所有输入/筛选业务状态或全部屏幕尺寸验收。

#### Scenario: 余白装饰与浅色完整展示
- Test/check:
  - [X] pandora_actions/test/field/style/cheerful_light_gallery_test.dart::小装饰无命中且旧版和窄屏隔离
  - [X] pandora_actions/test/field/style/cheerful_light_gallery_test.dart::总图册浅色主次页面与正常人员样例
  - [X] Mechanical check: `python outputs/style-review/verify_light_gallery.py --manifest outputs/style-review/light-gallery-manifest.json --pdf output/pdf/员工端卡通主题_浅色完整图册_20261113.pdf`
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::classic代表页与已确认的视觉基线一致
- Assertion scope: 检查新分隔装饰包装IgnorePointer/ExcludeSemantics及常规高度12、classic和320/1.5倍字高度0，默认PaperCard正文距离左上边>=16，常规业务按钮可点击；20主路由与7次级和共享选择器逐个截图无异常，人员使用77目标、两个正常端口均有调用且失败标题消失；AI/我的/任务详情/任务创建及适用日志编辑补图下半页，通知通过左滑、公司与员工视图通过月周日入口生成补图，记录manifest与无法进入时的gaps。PDF机械检查以manifest为清单：至少包含20主路由+7次级+共享人员选择器，条目id唯一、variant均为light、源图存在且为780×1688；重开PDF检查页数、每条页名可提取、每图页嵌入图片数量与分配条目一致；所有页可渲染，目录文字含全部条目名称。任一不符则脚本非零退出；最终排版另人工看渲染图。不作为运行测试结果写回此侧车。
- Coverage note: 两项新组件/截图定位与PDF机械检查脚本断言均已核对；勾选仅表示映射，不表示全部业务场景验收。小图的美感与最终像素仍需人工看图，未逐张证明每个图案均不重叠。额外入口以实际可达为准，无法进入则记录缺口，不能把首屏当作长页全部内容；不代表所有组合状态/真机/最新dev已整合。


### Requirement: 手绘主题鲜明且同页装饰有层次

以下均为未来检查计划；本轮允许实现代码但不执行运行时检查。[ ] 不因前版截图或检查而改为已核对。

#### Scenario: 同页插画与装饰配色避免机械重复
- Test/check:
  - [ ] pandora_actions/test/field/style/cheerful_distinctive_style_test.dart::同页预设稳定且AI板块图区分
- Assertion scope: 计划枚举分区预设并检查AI五区主illustrationId不同、相邻accent不同，页面主插画ID不重复/大色块与小花星星数量预算；刷新、排序/滚动构建与重建同slot视觉预设不变。内容空态与页眉计入同页清单，业务图标/语义颜色从装饰预算排除。
- Coverage note: 尚未创建；预设ID不同不证明画面造型实质不同，镜像/换色变体是否同款及最终美感仍需看完整长页人工审阅，不能仅按首屏计算预算。

#### Scenario: 工作区边缘装饰保留数据几何
- Test/check:
  - [ ] pandora_actions/test/field/style/cheerful_distinctive_style_test.dart::工作区边饰与表格数据命中隔离
  - [X] pandora_actions/test/field/style/cheerful_light_gallery_test.dart::任务图案归页眉且搜索保留原宽度
- Assertion scope: 新测试计划对表格/日历边饰检查IgnorePointer/ExcludeSemantics、数据矩形不相交、点击/横向滚动仍达到原目标；余白不足省图，不把装饰写成业务行；原定位仅验证当前任务搜索宽度与图案位置，不能证明未来新边饰通过。
- Coverage note: 新定位未创建；不是每种表格/日期格/拖动路径的穷举，不逐像素覆盖所有边缘；任务标签与权限色还需沿用业务回归而不能按美术换色。

#### Scenario: 纸纹背景静态离线且内容可读
- Test/check:
  - [ ] pandora_actions/test/field/style/cheerful_distinctive_style_test.dart::手绘背景静态离线且合成对比达标
- Assertion scope: 计划检查本地固定seed/纹理alpha与间距参数、重建绘制稳定、样式无网络客户端及持续帧；正文/数据/输入表面不透明；以实际背景合成与代表像素组合检查必要文字4.5和操作/焦点3，不以旧主题常量检查替代。
- Coverage note: 未创建；参数和代表像素不代表全部字体抗锯齿/设备GPU/任意业务标签颜色与屏幕像素都达标，真实可读性还需浅深与长内容截图审阅。

#### Scenario: 微圆角框不改变档位和触点
- Test/check:
  - [ ] pandora_actions/test/field/style/cheerful_distinctive_style_test.dart::微圆角容器保留几何触点和旧版
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::classic代表页与已确认的视觉基线一致
- Assertion scope: 计划对cheerful卡片20/字段与工作框12/状态签8及原胶囊形、外表格圆角与数据区/触点进行检查；保持搜索宽、48dp页眉动作、不裁剪首尾文字和滚动。已有classic基线定位只证明其既有断言，不代表未来改造后执行结果。
- Coverage note: 新定位未创建；不证明每种表格样式/所有字体尺度和子控件都已验收，classic既有截图只覆盖代表页。

#### Scenario: 卡通功能图标保持识别与语义
- Test/check:
  - [ ] pandora_actions/test/field/style/cheerful_distinctive_style_test.dart::卡通图标保留语义动作尺寸与状态
- Assertion scope: 计划枚举全部PaperGlyph及已盘点Material映射，检查cheerful对应画法/24或28视觉档位和48页眉触点，tooltip/semanticLabel/回调仍一致，选中/禁用/危险取原状态色，未知图标回退不误映射，classic/admin用原形且不触发新业务动作。
- Coverage note: 尚未创建Material调用清单及测试；类型/语义断言不证明图案对人一眼可辨，锁/警告等识别、全部功能页中的实际图标尺寸与对比仍须人工看图；纯装饰与业务图标不能共用排除语义规则。

#### Scenario: 风格变更不改变业务与交付阶段
- Test/check:
  - [ ] pandora_actions/test/field/style/cheerful_distinctive_style_test.dart::鲜明主题代表页实际渲染
  - [X] pandora_actions/test/field/style/field_style_state_test.dart::双向切换保留日志草稿日期会话路由与请求计数
  - [X] pandora_actions/test/field/style/field_style_isolation_test.dart::员工风格配置不改变管理端主题和布局
- Assertion scope: 未来代表页计划涵盖AI五区、任务表格、日志、通知、我的、日历/人员与登录，内部浅深/320大字渲染无异常，并生成浅色审阅图；复用既有状态与admin隔离定位的真实断言。当前实现已获授权，但用户要求不运行这些检查；用户截图审核尚待完成。
- Coverage note: 所有新locator均未创建；前版374项回归与37张截图为历史证据，未证明新要求通过。远端未整合/真机/全部组合状态缺口保留。未来PDF继续用原light-gallery流程，但它的机械图数/目录检查不证明新插画、背景、图标的审美或像素正确。


### Requirement: 纸片卡通强化保持返回与内容清晰

#### Scenario: 个人十大返回位于左侧
- Test/check:
  - [ ] pandora_actions/test/field/style/cheerful_paper_cards_test.dart::十大任务唯一左返回保留原动作
- Assertion scope: 未来检查普通/选择模式leading图标在页眉左侧、48dp命中、仅一个返回、语义与原动作一致，旧独立日志面回退、系统返回/取消及未保存草稿保留。
- Coverage note: 未来locator未创建，用户要求本次不运行测试；静态分析不证明路由或交互通过。

#### Scenario: 工作卡片有层次而数据区保持清楚
- Test/check:
  - [ ] pandora_actions/test/field/style/cheerful_paper_cards_test.dart::纸片卡片差异与业务颜色隔离
- Assertion scope: 未来检查不透明中性纸面/显式预设边饰不同、80×60槽位小空间降级、全页主图预算、整页正常空态一图与局部/错误无新增插图；输入/表格/日期/通知、真实标签色/灰色隔离，合成对比及classic/admin保持。
- Coverage note: 未创建未执行；不覆盖所有页面业务组合与审美，人眼识别和实际遮挡仍需完整长页截图。

#### Scenario: 背景纸纹在实际留白可辨
- Test/check:
  - [ ] pandora_actions/test/field/style/cheerful_paper_cards_test.dart::实际背景留白纸纹可见且内容面不透纹
- Assertion scope: 未来检查纹理真实渲染像素与无纹基线不同、8至12dp线段/间距/alpha限制、本地稳定、输入数据面不透明及浅深classic/admin隔离。
- Coverage note: 未创建未执行；纤维参数与独立卡通场景分层检查，场景范围另见后续映射；静态参数不替代最终像素，缩放后主观清晰度和真机效果须后续审阅；本次不运行截图脚本或测试。


### Requirement: 中性工作区与卡通背景边框

#### Scenario: 普通工作面不染色
- Test/check:
  - [ ] pandora_actions/test/field/style/cheerful_scene_style_test.dart::工作面中性不透明且真实业务颜色保持
- Assertion scope: 未来检查不同preset的PaperCard与输入框都使用surface、显式业务widget.color/真实标签及错误/选择/禁用/灰色不被覆盖；卡片不透明，场景不透入正文数据。
- Coverage note: 未创建未执行；用户本次不要求运行测试；静态分析不证明全状态颜色或像素对比。

#### Scenario: 单幅场景在页面留白展示
- Test/check:
  - [ ] pandora_actions/test/field/style/cheerful_scene_style_test.dart::单幅功能背景可见且无命中语义及外部资源
- Assertion scope: 未来核对frame/登录各只有一scene实例、固定语义映射、实际留白像素与无scene基线不同，主体不重复、无命中/语义和持续帧/网络；窄屏大字降级、classic/admin隔离、状态/草稿/请求保持。纤维alpha约束与独立场景不同，实际合成文字4.5/动作3。
- Coverage note: 未创建未执行；本次不运行截图脚本，后续完整长页审阅才可判断被遮挡/审美/全部对比，不能将先前37图当新效果。

#### Scenario: 双线圆角边框保持几何和状态
- Test/check:
  - [ ] pandora_actions/test/field/style/cheerful_scene_style_test.dart::手绘边框仅改画法保留尺寸触点和状态
- Assertion scope: 未来对卡片/表格工作框检查20/12dp布局基线与固定绘制；主造型和内缩限度由后续花样映射检查，不强制普通双线圆角、布局/48dp触点/列宽未变、hairline=false无强制框及重点/错误/焦点/选中语义、classic/admin保持；字段保留Material浮动标签gap。
- Coverage note: 未创建未执行；实际触点、文字裁切、框线像素仍需未来测试和截图，边框参数不能替代验收。


### Requirement: 造型卡通边框保持中性与交互

#### Scenario: 语义分区固定使用不同造型
- Test/check:
  - [ ] pandora_actions/test/field/style/cheerful_fancy_frame_test.dart::五种造型和语义预设稳定且不叠重复边饰
- Assertion scope: 未来检查五种真实轮廓路径差异、AI五区映射不同、刷新和重排不换样式，装饰仅一个主造型、未恢复整面彩底，旧场景/插图合同保持。
- Coverage note: 未创建未执行；enum名称不同不能证明形状差异/审美，需未来真实浅色长页截图。

#### Scenario: 花样只使用原边缘留白
- Test/check:
  - [ ] pandora_actions/test/field/style/cheerful_fancy_frame_test.dart::造型轮廓不侵入内容且命中几何保持
- Assertion scope: 未来检查侧边3.5/折角18限度、原border占位和内容矩形不透明、无子clip及命中变化，显式业务颜色/重点/hairline=false保持；padding不足、小尺寸/窄屏大字回退，classic/admin隔离及全页状态保留。
- Coverage note: 未创建未执行；路径边界断言不代表全部字体/动态表格/实际点击均验收，不运行截图脚本也不能判断真实遮挡。

#### Scenario: 字段与数据面保留功能线条
- Test/check:
  - [ ] pandora_actions/test/field/style/cheerful_fancy_frame_test.dart::花边字段保留标签开口状态与表格数据格
- Assertion scope: 未来检查输入顶部gap、侧/底<=2、复制/插值仍保留错误/聚焦/禁用颜色与宽度、原字段几何和编辑状态；工作外框不修改单元格和日期/任务条触点、按钮标签胶囊保持。
- Coverage note: 未创建未执行；最终标签/对比/滚动拖动须后续测试与截图。本轮仅静态检查，不将既有截图或测试记为新效果通过。


## frontend--client-entrypoints

### Requirement: 员工端登录表单下移并预留上方品牌区域

#### Scenario: 常规竖屏上方留白

- Test/check:
  - [X] pandora_actions/test/core/auth/shared_login_page_test.dart::classic登录仍保留上方连续留白
- Assertion scope: 显式 classic 时常规竖屏品牌区和卡片下移均大于200逻辑像素，不出现卡通图案或Logo占位文字。

#### Scenario: 键盘与小屏适配

- Test/check:
  - [X] pandora_actions/test/core/auth/shared_login_page_test.dart::双风格小屏大字键盘下字段错误和提交均可达
- Assertion scope: 两风格在320宽、1.5/2倍字和模拟键盘下可滚动访问账号、密码与提交，空表单错误明确，装饰隐藏且无渲染异常。

#### Scenario: 新风格登录装饰与共享逻辑

- Test/check:
  - [X] pandora_actions/test/core/auth/shared_login_page_test.dart::cheerful员工登录装饰与管理端隔离且失败关闭
- Assertion scope: cheerful 员工登录显示卡通图案并仍为 SharedLoginPage；认证失败只保留错误，无成功回调。管理端同一登录类不出现卡通图案，品牌区域保持紧凑位置。
- Coverage note: 管理端具体组件外观另由隔离用例核验，未执行两套独立原生产物登录。
