# frontend--field-customer-detail Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 客户详情新增对接记录

#### Scenario: 新增成功刷新列表

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_liaison_test.dart::新增对接：能查看客户者均可见入口、静态校验并成功刷新
  - [ ] `pandora_actions/test/field/customers/customer_liaison_status_test.dart::非创始人新增进入待审仅作者与创始人可见`
  - [ ] `pandora_actions/test/api_field/customer_api_repository_test.dart::客户对接响应解析状态与审核字段`
- Assertion scope: 员工提交合法正文不发送作者字段，成功后关表单读第一页，新记录以 PENDING 状态与真实作者展示在作者与创始人视图，另一关联人员视图不出现；投影解析 status/reviewerUserId/reviewedAt/reviewComment。
- Coverage note: 两测试均未创建；Dart `CustomerLiaison` record 扩展后，`customer_liaison_test.dart::_liaison`、`customer_api_repository_test.dart` JSON fixture、`customer_detail_page_test.dart`/`customer_navigation_test.dart`/`customer_visual_preview_test.dart`/`style_preview_support.dart` 的 fake 返回必须补四字段；`CustomerRepository` 新增单条读取/审核方法后，上述 fake 均需实现新方法，未迁移前旧测试不可编译。

#### Scenario: 校验与失败保留

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_liaison_test.dart::新增对接：能查看客户者均可见入口、静态校验并成功刷新
  - [X] pandora_actions/test/field/customers/customer_liaison_test.dart::新增对接失败保留草稿并提示
  - [X] `pandora_actions/test/field/customers/customer_liaison_test.dart::新增对接：能查看客户者均可见入口、静态校验并成功刷新`
  - [X] `pandora_actions/test/field/customers/customer_liaison_test.dart::新增对接失败保留草稿并提示`
- Assertion scope: 行为未变（空白/超长正文前端拒绝、失败保留草稿），沿用既有断言。
- Coverage note: 断言不变，但 `CustomerLiaison` record 扩展后 `_liaison` fixture 必须补 status/reviewerUserId/reviewedAt/reviewComment，否则测试不能编译；fixture 迁移不算行为变化。

#### Scenario: 失权或切换隔离

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_liaison_test.dart::新增对接失权后关闭弹窗并标记权限失效
  - [X] pandora_actions/test/field/customers/customer_liaison_test.dart::新增对接同客户换账号后弹窗失效且迟到结果不污染
  - [X] `pandora_actions/test/field/customers/customer_liaison_test.dart::新增对接失权后关闭弹窗并标记权限失效`
  - [X] `pandora_actions/test/field/customers/customer_liaison_test.dart::新增对接同客户换账号后弹窗失效且迟到结果不污染`
- Assertion scope: 行为未变（失权关闭弹窗、切换账号隔离迟到结果），沿用既有断言。
- Coverage note: 断言不变，但引用同一 `_liaison` fixture，需同步补新字段；不新增第二套权限机制。

#### Scenario: 创始人新增按免审查通过

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_liaison_status_test.dart::创始人新增按免审查通过`
- Assertion scope: 创始人提交合法正文不发送作者字段，成功后关表单读第一页，新记录以 APPROVED 状态、reviewerUserId=作者、reviewedAt 非空与真实作者展示在全部有客户查看权者视图，不出现待审操作。
- Coverage note: 测试未创建；fixture 迁移同上，免审查记录不能复用 reviewer 为空的旧 APPROVED fixture。

### Requirement: 客户详情原位编辑且非创始人只读

#### Scenario: 原位编辑和只读身份

- Test/check:
  - [x] `pandora_actions/test/field/customers/customer_detail_page_test.dart::客户会员日期返利统计原位编辑与只读`
- Assertion scope: 创始人可编辑新客户字段并保存；普通用户只按投影看到授权字段；过期日期显示且无自动副作用。

#### Scenario: 失权和切换不串数据

- Test/check:
  - [x] `pandora_actions/test/field/customers/customer_detail_page_test.dart::失权和切客户不串新字段`
- Assertion scope: 迟到响应不覆盖新客户；失权关闭操作内容，返回来源筛选/位置保持。

### Requirement: 客户详情底部对接记录列表

#### Scenario: 列表折叠与行内展开

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_liaison_test.dart::时间轴定位 列表折叠与行内展开
- Assertion scope: 客户详情底部显示“对接记录”；每项模型含 `customerId`、`authorUserId`、`authorName`；每行在时间旁显示自己的作者姓名，折叠态和展开态都保持可见；默认折叠正文；点击某行在原位置展开完整正文，再点收起；其它行状态不变；无弹窗/跳转/维护动作。

#### Scenario: 作者姓名与历史作者展示

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_liaison_test.dart::时间轴定位 作者姓名与历史作者展示
  - [X] pandora_actions/test/field/customers/customer_liaison_test.dart::时间轴定位 列表折叠与行内展开
- Assertion scope: 同页多条记录由不同作者书写时，每行显示自己的 `authorName`；64 字符合法长姓名在时间旁换行显示、不横向溢出、不截断；已离职/停用作者的历史记录和姓名仍显示，不按作者状态过滤；作者姓名不改变客户访问权限，也不出现按作者维护、筛选或删除入口。

#### Scenario: 左侧日期时间轴与同日合并

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_liaison_test.dart::本地日期分组与最近到最久远、跨 UTC 日边界
  - [X] pandora_actions/test/field/customers/customer_liaison_test.dart::空日期不补节点
  - [X] pandora_actions/test/field/customers/customer_liaison_test.dart::同日跨页合并且失败与展开不错位
  - [X] pandora_actions/test/field/customers/customer_liaison_test.dart::真实中文字体下完整日期不截断
  - [X] pandora_actions/test/field/customers/customer_liaison_test.dart::时间轴浅色细线与深色主题
  - [X] pandora_actions/test/field/customers/customer_liaison_test.dart::时间轴定位 左侧日期时间轴与同日合并
- Assertion scope: 记录按时间倒序加载，包含设备本地日期与 UTC 日期不同的时刻、没有记录的日期、同日多条记录、分页追加同一天及加载新日期；用户折叠/展开某条记录或下一页请求失败；左侧仅对已有记录的本地日期显示一个日期节点，按最近到最久远排列；日期文字本身即节点，其水平中心与竖轴中心重合，节点行竖线在日期文字上方/下方分段、文字区域真实留空，不出现独立圆点，也不靠不透明矩形遮挡；左栏约 64 logical px，`yyyy-MM-dd` 用小于正文的字号完整显示且不覆盖正文卡片，右侧正文因此获得更多宽度；每个日期节点对齐当天已加载记录中最上方一条的时间/书写人头部；同一天其它记录不重复日期节点；同日向下追加旧记录时节点不动，向上补入更新记录时移到新的首条，加载新日期才新增节点，失败保留已加载分组节点；折叠/展开及切客户/失权后节点不错位、不串入；空列表无节点；时间轴使用浅色低对比、1 逻辑像素细线，日期字号不大于正文，适配深色主题，无鲜艳强调色、发光、动画或粗线，正文卡片保持主视觉；日期分组不新增服务端日期字段、额外请求或自动全量预读
- Coverage note: 计划新增或扩展上述用例，具体断言待实现核对。 旧末条断言待替换，已有日期分组和空日期用例只覆盖部分行为。

#### Scenario: 对接卡片缺口固定顶部

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_liaison_test.dart::时间轴定位 对接卡片缺口固定顶部
- Assertion scope: 在 cheerful theme 下取 `liaison-card-{id}` 的 `Card.shape`；测试文件内定义 `RecordingCanvas implements Canvas`（`noSuchMethod` 兜底未用方法），覆盖 `drawPath` 捕获 `shape.paint` 真正绘制的票券 `Path`；用 `Path.computeMetrics()` 采样，在日期文字带范围内分别取左边缘最大 x、右边缘最小 x 的内凹顶点，断言左右顶点 y 均距 `cardRect.top` 约 21、且与 `liaison-date-label-{date}` 垂直中心相差不超过 1 logical px；折叠、展开或 64 字长姓名导致卡片高度变化后重复采样，左右缺口距顶仍约 21、日期中心仍对齐，且不等于卡片高度中心；默认 `CheerfulCardShape`（无 offset）以同一绘制方式采样应仍为卡片垂直中心，其他卡片/主题不被覆盖；`copyWith`/`scale(1)` 的绘制 path 缺口 y 保持不变。不得只断言 `gapOffset` 参数值，不调用 `getOuterPath`，不新增生产测试专用 API。

#### Scenario: 分页、空态与失败

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_liaison_test.dart::时间轴定位 分页、空态与失败
- Assertion scope: 超过 20 条后“加载更多”追加下一页且 total 正确；空列表显示“暂无对接记录”；失败显示重试并保留已加载内容和当前客户。

#### Scenario: 切换客户与失权隔离

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_liaison_test.dart::时间轴定位 切换客户与失权隔离
- Assertion scope: 请求在途时切换客户，旧响应不追加到新客户；失权关闭可操作内容并按既有详情失权处理，不显示旧客户记录。

#### Scenario: 正文完整展示

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_liaison_test.dart::时间轴定位 正文完整展示
- Assertion scope: 含多行或接近上限的正文在展开态完整可滚动阅读，不截断、不按 HTML 渲染；折叠态只做视觉摘要，作者姓名在两种状态都保持显示。

### Requirement: 授权维护显示收回时刻并只展示有效关系

#### Scenario: picker 分钟向上取整与立即收回

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::picker 分钟向上取整：恰整分钟取该分钟，带秒/毫秒进到下一分钟
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::picker 分钟下界跨小时与跨日
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::统一配置多人共用六项开关与同一收回时刻
  - [X] pandora_actions/test/api_field/customer_api_repository_test.dart::新增走创建 POST 且请求体带收回时间三态
  - [X] pandora_actions/test/api_field/customer_api_repository_test.dart::编辑走 PUT：缺键保持、显式 null 清空、非空 UTC 设置
- Assertion scope: 前两项断言 earliestRevokeMinute 恰整分钟取该分钟、带秒/毫秒及跨小时/跨日进到下一分钟；批量配置测试断言选择器下界为当前分钟向上取整、提交时间秒/毫秒归零且不早于下界；API 测试断言创建/编辑提交非空收回时间按 UTC、清空为显式 null。
- Coverage note: 单人编辑 UI 的下界置灰、合法过去时刻“保存后立即收回”提示及提交精确值不早于 created_at 当前无直接测试断言；批量下界由上述组件测试覆盖。

#### Scenario: 已有收回时刻完整编辑与取消

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::共用选择器完整初始化日期时分且取消保持原值
- Assertion scope: 日历和滚轮均初始化为现有值；只改小时不改日期和分钟；确认后整体写回，取消/遮罩/返回保持原草稿

#### Scenario: 清空收回时刻长期有效

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::清空收回时间发送显式 null 且长期有效
- Assertion scope: 单人编辑清空收回时间发送显式 revokeAt=null，保存后列表显示长期有效。
- Coverage note: 已收回或到期关系不能清空恢复、404 提示重新添加并刷新由“创建、更新与冲突分流”映射的失效编辑测试覆盖；本行仅断言清空与长期有效展示。

#### Scenario: 创建、更新与冲突分流

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::六项授权与真实姓名
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::编辑有效行走更新：未动收回时间缺键保持
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::404/409 关闭失效编辑并刷新提示，400 保留草稿
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::批量提交无关系先创建且409转更新显式覆盖
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::批量部分失败明示成功与失败并仅重试剩余
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::批量零成功400可改配置后重试
- Assertion scope: 批量入口仅选一人时六项默认关闭并 POST，名单显示长期有效、真实姓名与未知人员；单人编辑已有行走 PUT 且未触碰收回时间缺键保持，404/409 关闭失效编辑并提示刷新，400 显示“收回时间无效”并保留草稿；批量逐人先 POST，409 转 PUT 显式覆盖整组六项开关与收回时刻（含 revokeAt=null）并保留原创建时刻，PUT 404 记失败不自动重建，400 显示“收回时间无效”；尚无成功人员时可改草稿，首次产生成功结果后本批配置固定，仅重试未成功人员。
- Coverage note: 既有单人“新增授权”弹窗入口已由多选批量入口（含仅选一人）替代，当前无独立单人新增入口可触发“单人新增 409 提示已有授权”；单人编辑三态与 404/409/400 仍由既有测试覆盖。

#### Scenario: 人工与定时收回后名单消失

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::名单只展示有效关系且按钮统一为收回
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::到期后刷新名单即时消失且不阻挡再次授权
- Assertion scope: 相应人员不再展示，不存在历史分组或重授；再次添加走新建，后台尚未清理的到期行也不阻挡新建

#### Scenario: 到期刷新与当前用户失权

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::本人失权时沿 handleFailure 清草稿并标记 accessLost
- Assertion scope: 立即按当前有效集合更新；本人失权时清草稿并关闭可操作内容，不保留旧权限

### Requirement: 六项授权由创始人维护

#### Scenario: 六项授权与姓名

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::六项授权与真实姓名
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::名单显示真实姓名与未知人员
- Assertion scope: 统一配置弹窗六项开关默认关闭，保留联系方式、地址、备注、会员权益与活动参与次数、未中奖次数两个统计开关；选中一人确认后保存，名单显示长期有效与真实姓名，缺失引用显示“未知人员”且不伪造“员工{id}”。
- Coverage note: 停用用户保留真实姓名由后端投影约束及既有后端用例覆盖，本前端映射未单独断言；人员选择入口已改由多选批量弹窗承担。

#### Scenario: 两个统计开关独立且不显示隐藏占位

- Test/check:
  - [x] `pandora_actions/test/field/customers/customer_user_access_test.dart::两个统计开关独立且默认关闭`
  - [x] `pandora_actions/test/field/customers/customer_detail_page_test.dart::两个统计分别按授权显隐`
- Assertion scope: 原授权弹窗仅补两个统计开关；四种组合各只显示对应字段，隐藏项无标题/数值/占位，切换不改变其它开关，会员权益仍共同控制到期日与已返金额。

### Requirement: 移动端多选授权人员与统一配置

#### Scenario: 选择初始为空并支持多选移除

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::多选选择器初始为空显示本次选择且叉除生效
  - [X] pandora_actions/test/shared/people_lookup_page_test.dart::人员路径为纯文字链接并保留选择与焦点语义
- Assertion scope: 已有有效授权人员不被预选或标记；选择页初始“已选 0 人”且无标签，选择两名人员后叉除一人标签与勾选同步仅剩一人；确认后弹窗仅包含剩余一人；取消不改名单且不写库，确认空选择不打开配置弹窗；共享选择器路径测试断言选择模式下逐级进入/返回保留已选标签。
- Coverage note: 新组件测试未直接覆盖跨部门/搜索选择后的多选保留；共享选择器测试仅覆盖选择模式跨层级导航与已选标签，未覆盖与本弹窗联动的搜索/跨部门多选。

#### Scenario: 选择期间切换客户或账号

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::选择返回校验详情代次并丢弃旧结果
- Assertion scope: 打开选择器后切换客户使 customerId/generation 变化，返回确认丢弃选择、不打开配置弹窗、不调用写接口且不加载新客户名单。
- Coverage note: 测试仅直接覆盖切换客户导致代次/客户变化；实现另在选择器返回、打开弹窗、弹窗写入前后与刷新前校验 generation/customerId/canManage，但同客户换账号、失权及刷新前竞态未单列测试。

#### Scenario: 统一六项开关与同一收回时刻

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::统一配置多人共用六项开关与同一收回时刻
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::编辑有效行走更新：未动收回时间缺键保持
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::清空收回时间发送显式 null 且长期有效
  - [X] pandora_actions/test/api_field/customer_api_repository_test.dart::新增走创建 POST 且请求体带收回时间三态
  - [X] pandora_actions/test/api_field/customer_api_repository_test.dart::编辑走 PUT：缺键保持、显式 null 清空、非空 UTC 设置
- Assertion scope: 多人弹窗只有一组六项开关（初始全 false）与一个收回时刻（初始长期有效），点击遮罩不关闭；时刻选择器下界为当前分钟向上取整，确认后两名员工提交相同整组开关与同一非空 UTC 时刻（秒/毫秒归零且不早于下界）；既有单人编辑保持未触碰收回时间缺键保持、清空显式 null；API 契约测试断言创建/编辑请求体显式 null 与 UTC 写法。
- Coverage note: 批量弹窗内点击“长期有效”清除图标清空已选时刻的交互未单独断言；组件测试覆盖初始长期有效与选择非空时刻，显式 null 请求体由 API 测试覆盖。批量弹窗编辑态系统返回等同取消未单独断言；提交中系统返回阻断见“部分失败明确结果且仅重试剩余”映射。

### Requirement: 批量弹窗内调整授权名单

#### Scenario: 叉除标签不收回旧授权并同步提交名单

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::批量弹窗叉除标签不收回旧授权且同步提交名单
- Assertion scope: 批量弹窗移除已有有效授权员工标签后标题人数与标签同步减少，不调用收回接口且原授权关系、权限和收回时间保留；保存只提交剩余人员，不提交被移除人员。

#### Scenario: 继续选人回显本批当前选择并保留配置

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::批量弹窗继续选人回显当前选择并保留配置
- Assertion scope: 弹窗内继续选人进入共享选择器时顶部仅回显本批已选一人、不出现历史授权人员标签；增选确认后标题人数与标签同步为两人，原会员权益开关与收回时刻保持，保存只提交当前两人并沿用相同配置。
- Coverage note: 测试通过已选标签与保存请求间接验证本批 LookupPerson 保留；未单独断言 username/position 等元数据字段。

#### Scenario: 继续选人取消无变化

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::批量弹窗继续选人取消无变化
- Assertion scope: 弹窗内修改联系方式开关后进入选择器增选并取消返回，标题人数、标签名单与已填开关保持进入前状态，保存只提交原名单且带原开关值。
- Coverage note: 收回时刻在取消后的保持未在该测试单独断言；实现取消路径直接返回不修改草稿。

#### Scenario: 移除全部禁用保存且可继续加人

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::批量弹窗移除全部禁用保存且可继续加人
- Assertion scope: 移除全部标签后标题为 0 人且保存按钮禁用，继续选人入口可用；重新选择一人确认后标题为 1 人、保存恢复可用且只提交该人员。

#### Scenario: 零成功可改名单后保存

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::批量零成功可改名单后保存
- Assertion scope: 两人均返回 400（零成功）后移除一人并继续选人增选另一人，标题人数与标签同步为调整后的两人；保存只提交调整后的名单，不提交被移除人员。
- Coverage note: 测试未直接断言调整名单后“失败：…”结果文案消失；实现替换名单时清空失败结果并回到可编辑状态。

### Requirement: 逐人员创建更新与部分结果重试

#### Scenario: 无关系先创建且 409 转更新覆盖原组

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::批量提交无关系先创建且409转更新显式覆盖
- Assertion scope: 甲无关系仅调用一次 POST 成功；乙 POST 返回 409 后调用 PUT，显式提交整组六项开关与 revokeAt=null，覆盖乙原组并清空原收回时间，原创建时刻与姓名保留；全程只调用既有创建/更新接口。
- Coverage note: 409 与 PUT 整组覆盖/显式 null/保留原创建时刻的后端语义由既有后端 CustomerUserService 约束与后端用例覆盖，本计划未新增后端映射。

#### Scenario: 部分失败明确结果且仅重试剩余

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::批量部分失败明示成功与失败并仅重试剩余
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::系统返回关闭部分成功结果并刷新授权名单
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::提交中途系统返回不退出且完成后保留结果刷新
- Assertion scope: 三人员提交中出现成功、400 失败与 PUT 404 失败时，界面列出成功人员、失败人员及原因（400 为“收回时间无效”，PUT 404 为“授权状态已变化，重试将重新创建”），成功者不回滚、开关锁定，重试只提交未成功人员且沿用首次成功时的配置；部分结果态系统返回与关闭一致并触发名单刷新；提交中系统返回被忽略，完成后保留结果，再返回才关闭刷新。
- Coverage note: 部分失败重试用例首次成功时收回时刻为长期有效，未单独断言非空收回时刻跨重试固定；结果态“关闭”按钮未单独点击断言（系统返回路径已覆盖同一返回成功标记与刷新）；部分成功后标签/继续选人按钮禁用未直接断言。

#### Scenario: 零成功时 400 可改配置后重试

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::批量零成功400可改配置后重试
- Assertion scope: 全选人员均失败（含 400“收回时间无效”）时弹窗保持开关与收回时刻可编辑；修改联系方式与收回时刻后重试只提交未成功人员，提交使用修改后的开关与同一新非空时刻，成功关闭弹窗。
- Coverage note: 成功后列表刷新未在该测试单独断言页数变化；代码关闭时返回成功标记触发刷新。

#### Scenario: 失权、切换与迟到结果隔离

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::批量提交失权中止与切换隔离迟到结果
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::批量POST收到401立即停止并清理
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::批量409转PUT收到401立即停止并清理
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::批量失权提示包含此前失败人员及原因
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::本人失权时沿 handleFailure 清草稿并标记 accessLost
- Assertion scope: 第一人成功后第二人返回 403 或 401（POST 路径）或 409 转 PUT 收到 401 时立即停止后续请求，已成功结果保留、此前失败人员及原因和未提交人员一次性显示于 SnackBar，随后沿 handleFailure 标记 accessLost 并关闭弹窗；请求在途切换客户后旧结果不更新新客户名单、不重开弹窗；既有单人失权清草稿断言保持。
- Coverage note: 测试直接覆盖 403(POST)、401(POST/409→PUT)、此前失败随失权反馈及切换客户隔离；未单列同客户换账号、退出或失权发生于选择器/刷新阶段；代码在写入前后校验 generation/customerId/canManage。

#### Scenario: 批量提交前或写入间收回时刻过期

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::批量提交收回时刻过期时零成功可重选后重试
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::批量提交中途收回时刻过期停止写入并保留成功结果
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::批量提交409转PUT前收回时刻过期停止更新
- Assertion scope: 保存前、每名员工下一请求前与 409 转 PUT 前重新校验收回时刻；零成功过期时不发送请求、提示“收回时刻已过期，请重新选择”并保持草稿可重选，重选后重试只提交剩余人员；首人成功后中途过期停止后续写入，提示“本批收回时刻已过期，请关闭后重新发起”，保留成功结果且不提供重试；409 转 PUT 前过期不发送 PUT。
- Coverage note: 测试覆盖保存前、循环下一人前与 409→PUT 前三个校验点；已有成功同时发生 409→PUT 前过期的组合未单独构造（现有两测试分别覆盖零成功 409 过期与有成功循环中途过期）。

### Requirement: 会员日期与已返金额按 bool 可见

#### Scenario: 有会员权益 bool

- Test/check:
  - [x] `pandora_actions/test/field/customers/customer_detail_page_test.dart::有会员bool显示日期返利无关系列表`
  - [x] `pandora_actions/test/field/customers/customer_detail_page_test.dart::会员身份只按固定业务日派生`
- Assertion scope: 显示会员日期/返利，无关系列表、目录、合同/资格/权益正文；页面断言会员日期/返利按权限显示；同文件内固定 clock，使用统一 BusinessTime 得到业务日期并调用模型 isMemberOn，覆盖空日期、昨日、今日、明日，断言前两者非会员、后两者会员，不新增身份展示行；过期日期及返利仍显示，授权开关不变，不出现独立会员身份编辑开关。

#### Scenario: 无会员权益 bool

- Test/check:
  - [x] `pandora_actions/test/field/customers/customer_detail_page_test.dart::无会员bool不构建会员字段`
- Assertion scope: 两个会员字段键完全不存在，无维护控件或隐藏数量；无客户关系时详情拒绝。

### Requirement: 对接记录状态展示与待审可见

#### Scenario: 状态与可见集合

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_liaison_status_test.dart::状态与可见集合`
- Assertion scope: 创始人见全部记录及状态，普通关联人员只看到 APPROVED 与本人 PENDING/REJECTED，不出现他人待审/驳回或隐藏数量。
- Coverage note: 测试未创建；空状态/未知状态不能静默当 APPROVED。

#### Scenario: 新增进入待审后仅作者可见

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_liaison_status_test.dart::新增进入待审后仅作者可见`
- Assertion scope: 员工提交后记录以 PENDING 出现在作者与创始人列表，另一关联人员列表不出现该记录。
- Coverage note: 测试未创建；需使用带状态字段的真实投影 fixture。

### Requirement: 创始人审核入口

#### Scenario: 创始人接受与驳回

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_liaison_review_test.dart::创始人接受与驳回`
  - [X] `pandora_actions/test/customer_api_contract_test.dart::客户对接单条读取与审核使用生成模型和路径`
- Assertion scope: 创始人对待审记录接受/驳回（可带可选理由），不发送作者/状态/reviewer 字段，成功后刷新列表；非创始人不见审核操作；契约测试走真实 Chopper/HTTP 传输边界，断言 `POST /api/customers/{customerId}/liaisons/{liaisonId}/review` 路径、`decision`/可选 `reviewComment` 请求体与生成模型响应解析。
- Coverage note: 两测试均未创建；理由为空时不发送键或发送 null 需与服务端 `reviewComment` 可选语义一致；契约测试同时覆盖生成客户端方法，不手写 URL 绕过 `CustomerRepository`。

#### Scenario: 失败保留与重复提交隔离

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_liaison_review_test.dart::失败保留与重复提交隔离`
- Assertion scope: 失败/已处理/切客户时显示可重试或冲突提示并保留输入，忙时不重复提交，迟到结果不刷新到另一客户或新会话。
- Coverage note: 测试未创建。

### Requirement: 通知目标在时间轴原位显示

#### Scenario: 定位只执行一次

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_liaison_test.dart::时间轴定位 定位只执行一次
- Assertion scope: 带目标进入，目标页已加载且包含对应 id；原位展开并将目标头部尽量居中（首尾受滚动边界限制），卡片静态高亮 2–3 秒后恢复，保持展开；用户可收起，重绘或审核后不再抢滚动，不重复显示；同时核对普通入口只加载第零页、无高亮，创始人仍可原位审核
- Coverage note: 计划新增或扩展上述用例，具体断言待实现核对。

#### Scenario: 双向浏览相邻页

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_liaison_test.dart::时间轴定位 双向浏览相邻页
- Assertion scope: 用户从中间页向上加载更新或向下加载更旧记录；每次只取相邻一页，按 id 去重且保持服务端倒序，向上补页后原可见锚点不跳动，首尾不越界，失败保留内容可重试
- Coverage note: 计划新增或扩展上述用例，具体断言待实现核对。

#### Scenario: 定位漂移与失效

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_liaison_test.dart::时间轴定位 定位漂移与失效
  - [X] pandora_actions/test/field/notifications/customer_liaison_notification_test.dart::时间轴定位 目标客户无权时收束定位结果
- Assertion scope: 目标页返回时目标已移出该页、位置缺失、请求失败、用户切换或权限失效；同页以 id 为准，移出时最多重新定位一次；仍找不到或缺位置时提示无法定位，可返回最新页，网络失败允许手动重试；不可见时不展示目标内容或操作，客户失权时清空详情，切换后丢弃旧响应及延时动作
- Coverage note: 计划新增或扩展上述用例，具体断言待实现核对。
