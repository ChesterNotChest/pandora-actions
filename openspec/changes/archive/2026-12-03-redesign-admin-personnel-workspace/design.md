# Design

## Context

`AdminPersonnelPage._openDetailById` 当前以 `_openingDetail` 包围弹窗→组织页 push→返回循环；侧栏 go 与显式 pop 的结束路径不同。现有 router flow 测试只覆盖显式返回。`PersonnelQuery` 当前只有 keyword/status，服务器人员查询不支持列排序/组合筛选。页面改版需同时补齐这条窄查询能力，不能在前端过滤当前页。

本 change 独立实施分支建议 `feat/admin-personnel-workspace`。`preview.html` 的顶部动作、原位编辑和两栏方向已获用户确认；样例 HTML 不作为 Flutter 运行代码。

## Goals / Non-Goals

**Goals:** 常驻双栏、表头筛选排序、正确服务端集合、原位编辑与可靠返回，为合同窗格提供一个右栏扩展点。

**Non-Goals:** 改人员权限、人事命令、密码规则或身份字段边界；实现劳动合同后端；添加新的人员路由或第二套用户接口。

## Decisions

### D1. 组件改造和明确退役

- `pages/admin_personnel_page.dart` 保留列表控制器，新增 selectedUserId 和右栏模式 detail/contracts 的唯一状态；首次无外部 userId 时选第一条，空表右栏显示选择提示。外部 userId 可不在当前分页，直接读该 id，不篡改列表筛选。
- `personnel_detail_dialog.dart` 的真实资料、归属、人事动作整体移为 `widgets/personnel_detail_pane.dart`，不复制第二套。删除 showPersonnelDetailDialog、PersonnelOrganizationTarget 和 `_openDetailById` 的弹窗 while/`_openingDetail`。`OpenOrganizationForPersonnel` 类型移回 personnel_models.dart 或页面端口既有模型位置；生产绑定继续携带 userId/deptId/teamId。
- `personnel_list_view.dart` 变为固定列的人员表：姓名、职位、登录名、电话、状态；移除 MBTI 列、宽窄卡片切换和行内“查看/查看资料”。整行可点击、Enter/Space 选择，选中有背景/左侧标识，语义含选中态。
- `PersonnelRootSection` 整块改为单行流，不按每个根用户独占行。根人员仍来自原授权目录，点击同样选择右栏，不提供角色编辑。
- 左栏上方移除旧 header/toolbar 卡片；根用户行下复用 organization_assignment_board.dart 的 memberSearch 视觉参数：无边框、12号字、14号搜索图标、窄内边距。新建加号 28–32 高同行，不新增一条大按钮区。
- 保留 `personnel_form_dialog.dart` 给新建及重复身份证/一次性凭据流程；既有资料编辑不再调用它。confirm/credential 弹窗保持，只有“员工详情及资料编辑”退役为常驻区。

### D2. 两栏与原位编辑状态

宽视口左表约58%、右详情约42%，最小可读宽度左480右360，间距沿主题。窄窗以工作区横向滚动保留两栏，不把右栏叠成弹窗；独立纵向滚动，上方动作固定可见。顶部常驻条可横向滚动，不压小字体。1200/960/800宽及2倍字级都要实际测试。

右栏上方为人员名、在职状态及动作：资料编辑、合同插槽、密码重置、离职/复职（按原权限）。编辑状态保留原字段网格，仅姓名/证件/电话/邮箱/MBTI等现有可写字段替换为对应输入。登录名、由证件推导生日、职位、部门和团队只读。保存/取消占同一上方动作位置；有草稿切人、进组织或离页前确认保存/放弃/取消，不静默丢弃。取消还原服务端快照，保存成功更新列表及详情。空可选字段按原契约提交空文本，不额外增加清空按钮。

姓名32码点且现有汉字/间隔号规则，身份证18位和现有日期/校验位，电话可空或11位大陆号，邮箱128及原形状，MBTI闭集；新建和编辑都在提交前静态校验，字段旁提示并保留草稿。后端仍复核；计数使用码点而非 UTF-16 单元。合同 B 仅注入真实可用且授权的 pane builder/入口，不以占位按钮冒充已实现。

### D3. 表头模型与用户 API

扩展 `PersonnelQuery`：保留 keyword、增加 nameContains/usernameContains/phoneContains、positions 集合、statuses 集合、sortBy/sortDirection。filters copyWith 只改目标列；query equality/hash 包含归一化后完整条件和排序，以驱动 PagedList 状态更新。每列漏斗打开当前值、应用、清除此列；其它条件不动。枚举列多选同列 OR，其余列及 keyword AND。轻搜索128、姓名32、登录名64、电话32码点，均trim后静态校验；超限在对应输入框旁提示、不发查询，保留原已生效条件。单列小三角依次 ASC→DESC→默认；更换列保留所有筛选。

BackendPersonnelRepository 映射到 GET /api/users 的 realName/username/phone、重复 positions/statuses 查询参数以及 sortBy/sortDirection；statuses 非空时不再发送旧 status，空时传 status=ALL 保持本页面默认。缺省排序仍 userId ASC，当前旧调用无新参行为保持。列文本最大 realName32、username64、phone32，keyword128；只 trim、字面不区分大小写包含，`%/_` 转义。

在现有 `UserController` 与 `UserService` 新增列表重载/形状参数，原重载委托默认查询；`UserModule/UserOperations` 集中解析白名单和参数冲突。在 `repositories/UserRepository/UserTableQuery.java` 新增一个无删除方法的具体查询仓储，以 EntityManager Criteria 统一构建列表与 count 谓词；UserOperations 的旧/新列表重载均委托此类。现有 UserRepository 保留窄实体读取，不扩展带物理删除能力的 JpaSpecificationExecutor；不把客户端列名拼进 SQL。谓词保留原用户权限、pool/组织归属条件；新参缺省不改变共享 people lookup。职位按枚举名词典序、其它文本按现有不区分大小写口径排序；对 realName/position/username/phone/status 排序时追加 userId ASC，不重复主排序键。非法 sort/status/重复冲突参数 400，分页前组合所有条件。OpenAPI 和生成客户端由本 change 同步。

### D4. 路由返回及测试

`admin_page_bindings.dart` 的组织跳转只执行导航，员工选择由页面状态管理，不持详情打开 Future。从组织显式 pop、侧栏 go('/personnel')、浏览器返回/前进恢复时，以当前 selectedUserId 或 URL userId 刷新右栏；旧请求代数失效。右栏 dispose 只销毁自己的 controller，不释放仍被新目标使用的控制器。移除旧对话框导入和测试，不保留兼容空函数。

扩展 `personnel_membership_flow_test.dart` 与 `organization/admin_membership_router_flow_test.dart`：三种返回路径后再点同一个、不同员工；无权限、人事确认及一次性凭据照旧。新增 `personnel_table_query_test.dart` 测静态筛选/排序指纹和组合驻留，`personnel_inline_edit_test.dart` 测原位输入、边界、草稿切人和上方动作；`UserTest/UserTableQueryMysqlTest.java` 测实际 count/分页/白名单，复用原 LiteralKeywordMysqlTest 不削弱原搜索测试。

### D5. 用户追加：准备完成前隐藏导航

用户本轮明确追加：显示“正在准备工作区”时，左侧栏目也不得提前显示。将既有 preparation gate 同时置于 ShellRoute 外层，只在同一 preparation.isReady 后构建外壳；原页面 gate 保留业务构建边界。失败和重试完成前保持栏目不可见；未知深链同样门控。复用现有准备状态、重试和路由，不改变字体资源、下载队列、启动配置或后端。

## Risks / Trade-offs

- 本工作有必要的窄后端查询改动，不能用 UI 排序当前页完成全局排序需求。
- 合同 B 只在本两栏改版后叠加 ADDED 要求，不复制或覆盖本 change 的 MODIFIED 大块；两个 change 实施合入顺序固定。
- 浏览器真实返回由独立 personnel_browser_history_app.dart 测试入口和 personnel_browser_history_test.py 在原生 Chrome 验证；production bindings/GoRouter 复用生产实现，只有仓储使用合成夹具，入口不接入生产构建。Widget 测试和截图继续负责交互行为及视觉可达性。

### D6. 用户标注图追加的视觉调整

仅调整四页展示和共用标题高度；后端、查询契约、权限、数据与字体资源保持。人员表头纳入白卡内边距，与数据行对齐；右栏标题、资料及动作统一留白。绿墙增大日格并在桌面保留固定工作区高度，统计范围在右侧区域居中。日志筛选缩减字段与按钮高度，九项同处一行，窄屏横向滚动，错误提示仍显示；放大字体时行高随字号增长，避免裁切。日志姓名职位合并为括号文字，目标及触发标签同行，有关联对象的次行保留。组织分区只变背景，不动拖拽命中或折叠规则。复用现有本机服务与合成数据刷新前端，调整先交付本机审核；用户后续明确授权提交、推送并更新 PR #110。

用户后续补充要求：日志宽表目标文字使用统一列宽，触发标记从相同列起点左对齐，不随目标编号长度移动；保持窄屏原有堆叠展示及原分隔线，不新增表格框线。

### D7. 用户后续追加：首屏分页与独立统计

用户明确要求取消日志条目滚动翻页与按钮翻页并存。日志工作区外层滚动仅用于进入下方独立统计卡；首屏记录卡按视口分配固定高度，记录采用统一行高及水平列布局，窄屏仅横向滚动。根据真实可用高度计算服务端size，复用既有1至100契约，不改变服务端；页数用total与size向上取整，页码输入校验后读取指定页。窗口缩放按原首条逻辑偏移换算新页码，保留已应用条件。详情使用独立可滚动对话框，避免展开撑高当前记录页。首屏预留统计卡标题露出高度，统计直接展示在自己的圆角卡内。动作表对齐现有Java动作枚举并维持未知值回退；品牌仅改文字，人员仅补列表分隔线。

### D8. 用户追加：两处统计内容放大

仅调整首页绿墙与日志统计汇总展示。首页在宽屏且高度有界时，给数据区域剩余高度，以960逻辑宽度的完整网格、图例及日期范围整体适配放大；窄屏、无界布局仍保留原内容排布。异步读取和刷新反馈继续复用原区域，不改口径。日志统计将标题/绿墙与右侧312宽、最小208高的汇总卡并排，汇总从统计卡内容顶部对齐，窄屏上下排列；字号及内边距适当放大。
