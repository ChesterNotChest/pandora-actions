# frontend--field-customer-detail Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 客户详情原位编辑且非创始人只读

#### Scenario: 原位编辑和只读身份

- Test/check:
  - [x] pandora_actions/test/field/customers/customer_detail_page_test.dart::founder edits in place and cancelling restores read mode
- Assertion scope: 创始人在原位置编辑类型/资料；员工/管理员无编辑入口和隐藏字段占位；取消还原读态。

#### Scenario: 失权和切换不串数据

- Test/check:
  - [x] pandora_actions/test/field/customers/customer_detail_page_test.dart::失权后清空资料和编辑草稿
  - [x] pandora_actions/test/field/customers/customer_detail_page_test.dart::失权和切换不串数据：迟到的详情响应无法覆盖新目标
- Assertion scope: 失权关闭可操作内容；迟到响应不覆盖新客户；返回来源保持筛选/位置。

### Requirement: 当前会员关系与四项授权由创始人维护

#### Scenario: 多会员新增与移除

- Test/check:
  - [x] pandora_actions/test/field/customers/customer_membership_test.dart::当前会员多选、移除与重新添加
- Assertion scope: 同一客户可同时显示甲/乙；从目录新增不产生重复；移除后列表与总数更新；重新加入形成新关系；界面没有合同编号、日期或资格输入。

#### Scenario: 四项授权与姓名

- Test/check:
  - [x] pandora_actions/test/field/customers/customer_user_access_test.dart::新增授权默认四项关闭，单独授权会员权益并可撤销
  - [x] pandora_actions/test/field/customers/customer_user_access_test.dart::名单显示真实姓名与未知人员
- Assertion scope: 新增默认四项 false；开关只有联系方式/地址/备注/会员权益；名单显示真实 name；停用用户不丢姓名；缺失显示“未知人员”而非“员工{id}”；无合同开关。

### Requirement: 普通人员可见当前会员关系不被管理入口隐藏

#### Scenario: 仅会员 bool 与无 bool

- Test/check:
  - [x] pandora_actions/test/field/customers/customer_detail_page_test.dart::三种授权投影中的仅会员/无会员两态
  - [x] pandora_actions/test/field/customers/customer_detail_page_test.dart::卡通客户权益正文像素不被卡片前景覆盖
- Assertion scope: can_view_membership=true 只出现当前会员只读列表，浅深色的权益正文实际绘制可见；无 bool 时不构建权益组或“暂无记录”占位；无合同组、维护动作或隐藏数量。

#### Scenario: 第二页与切客户不串数据

- Test/check:
  - [x] pandora_actions/test/field/customers/customer_detail_page_test.dart::切换客户后旧第二页不会追加
  - [x] pandora_actions/test/field/customers/customer_membership_test.dart::只读当前会员加载第21条
- Assertion scope: 第二页按服务端顺序追加且 total 正确；切客户后旧第二页不写入新客户；无会员 bool 不发列表请求。

### Requirement: 客户详情底部对接记录列表

#### Scenario: 列表折叠与行内展开

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_liaison_test.dart::列表折叠与行内展开
- Assertion scope: 客户详情底部显示“对接记录”；每项模型含 `customerId`、`authorUserId`、`authorName`；每行在时间旁显示自己的作者姓名，折叠态和展开态都保持可见；默认折叠正文；点击某行在原位置展开完整正文，再点收起；其它行状态不变；无弹窗/跳转/维护动作。

#### Scenario: 作者姓名与历史作者展示

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_liaison_test.dart::作者姓名与历史作者展示
  - [X] pandora_actions/test/field/customers/customer_liaison_test.dart::列表折叠与行内展开
- Assertion scope: 同页多条记录由不同作者书写时，每行显示自己的 `authorName`；64 字符合法长姓名在时间旁换行显示、不横向溢出、不截断；已离职/停用作者的历史记录和姓名仍显示，不按作者状态过滤；作者姓名不改变客户访问权限，也不出现按作者维护、筛选或删除入口。

#### Scenario: 左侧日期时间轴与同日合并

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_liaison_test.dart::本地日期分组与最近到最久远、跨 UTC 日边界
  - [X] pandora_actions/test/field/customers/customer_liaison_test.dart::空日期不补节点
  - [X] pandora_actions/test/field/customers/customer_liaison_test.dart::一日多条仅一个节点且对齐最末
  - [X] pandora_actions/test/field/customers/customer_liaison_test.dart::同日跨页合并且失败与展开不错位
  - [X] pandora_actions/test/field/customers/customer_liaison_test.dart::真实中文字体下完整日期不截断
  - [X] pandora_actions/test/field/customers/customer_liaison_test.dart::时间轴浅色细线与深色主题
- Assertion scope: 客户端按 `liaisonAt.toLocal()` 的 `yyyy-MM-dd` 分组，日期文字节点数等于已有记录的本地日期数且按最近到最久远排列；本地日期与 UTC 日期不同时仍归本地日期；没有记录的日期和空列表不出现节点；日期文字本身是唯一节点，`liaison-date-label-{date}` 的矩形中心 x 与 `liaison-axis-*` 竖线 x 重合，不存在独立圆点或圆点尺寸断言；节点行竖线拆成文字带上方/下方两段，两段矩形均不与日期文字矩形相交，缺口区为空（不以不透明遮罩伪造）；左栏 64px + 4px 间距，完整 `yyyy-MM-dd` 在 64px 内由真实中文字体完整排版，文字右边界不超过卡片左边界，右侧卡片宽度较旧布局至少增加 20px；日期文字节点对齐同日已加载记录最下方一条的时间/书写人头部，折叠/展开后仍保持相对对齐，前序记录高度改变时节点随该条自然布局移动，不要求全局坐标不变；同日跨页追加时节点移动到新的末条且不重复，加载新日期才新增，失败保留已加载节点；竖线约 1 logical px、日期字号不大于正文、使用浅色低对比中性色并适配深色，无鲜艳强调/发光/动画/粗线；不新增服务端日期字段、额外请求或自动全量预读。
- Coverage note: 定位分工：本地日期分组测试覆盖本地日期键与最近到最久远/跨 UTC 日边界；空日期测试覆盖无记录日期不补节点及空列表；一日多条测试覆盖日期文字单节点、中心与竖轴重合、同日最末头部几何对齐、缺口不穿文字及展开后相对对齐；跨页测试覆盖同日合并节点移动、失败保留与展开后节点位置；真实中文字体测试覆盖 64px 栏内完整日期实际排版不截断、不覆盖卡片；浅色/深色测试覆盖 1px 细线、日期字号、无圆点/无发光及主题对比。

#### Scenario: 对接卡片缺口固定顶部

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_liaison_test.dart::对接卡片缺口固定顶部并与日期对齐
- Assertion scope: 在 cheerful theme 下取 `liaison-card-{id}` 的 `Card.shape`；测试文件内定义 `RecordingCanvas implements Canvas`（`noSuchMethod` 兜底未用方法），覆盖 `drawPath` 捕获 `shape.paint` 真正绘制的票券 `Path`；用 `Path.computeMetrics()` 采样，在日期文字带范围内分别取左边缘最大 x、右边缘最小 x 的内凹顶点，断言左右顶点 y 均距 `cardRect.top` 约 21、且与 `liaison-date-label-{date}` 垂直中心相差不超过 1 logical px；折叠、展开或 64 字长姓名导致卡片高度变化后重复采样，左右缺口距顶仍约 21、日期中心仍对齐，且不等于卡片高度中心；默认 `CheerfulCardShape`（无 offset）以同一绘制方式采样应仍为卡片垂直中心，其他卡片/主题不被覆盖；`copyWith`/`scale(1)` 的绘制 path 缺口 y 保持不变。不得只断言 `gapOffset` 参数值，不调用 `getOuterPath`，不新增生产测试专用 API。

#### Scenario: 分页、空态与失败

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_liaison_test.dart::分页、空态与失败
- Assertion scope: 超过 20 条后“加载更多”追加下一页且 total 正确；空列表显示“暂无对接记录”；失败显示重试并保留已加载内容和当前客户。

#### Scenario: 切换客户与失权隔离

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_liaison_test.dart::切换客户与失权隔离
- Assertion scope: 请求在途时切换客户，旧响应不追加到新客户；失权关闭可操作内容并按既有详情失权处理，不显示旧客户记录。

#### Scenario: 正文完整展示

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_liaison_test.dart::正文完整展示
- Assertion scope: 含多行或接近上限的正文在展开态完整可滚动阅读，不截断、不按 HTML 渲染；折叠态只做视觉摘要，作者姓名在两种状态都保持显示。

### Requirement: 授权维护显示收回时刻并只展示有效关系

#### Scenario: picker 分钟向上取整与立即收回

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::picker 分钟向上取整：恰整分钟取该分钟，带秒/毫秒进到下一分钟
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::picker 分钟下界跨小时与跨日
- Assertion scope: 最早分别为10:23、10:24，仅早于下界的时分不可选，同日更晚仍可选；合法过去时刻提示立即收回；提交精确值不早于created_at

#### Scenario: 已有收回时刻完整编辑与取消

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::共用选择器完整初始化日期时分且取消保持原值
- Assertion scope: 日历和滚轮均初始化为现有值；只改小时不改日期和分钟；确认后整体写回，取消/遮罩/返回保持原草稿

#### Scenario: 清空收回时刻长期有效

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::清空收回时间发送显式 null 且长期有效
- Assertion scope: 发送显式revokeAt=null，列表显示长期有效；已收回或到期关系不能被旧编辑清空恢复，404后提示重新添加并刷新

#### Scenario: 创建、更新与冲突分流

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::新增授权默认四项关闭，单独授权会员权益并可收回
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::编辑有效行走更新：未动收回时间缺键保持
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::404/409 关闭失效编辑并刷新提示，400 保留草稿
- Assertion scope: 新增走POST、已有行走PUT；409提示已有授权并刷新，404提示授权已收回请重新添加并关闭失效编辑，400显示收回时间错误并保留草稿

#### Scenario: 人工与定时收回后名单消失

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::名单只展示有效关系且按钮统一为收回
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::到期后刷新名单即时消失且不阻挡再次授权
- Assertion scope: 相应人员不再展示，不存在历史分组或重授；再次添加走新建，后台尚未清理的到期行也不阻挡新建

#### Scenario: 到期刷新与当前用户失权

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::本人失权时沿 handleFailure 清草稿并标记 accessLost
- Assertion scope: 立即按当前有效集合更新；本人失权时清草稿并关闭可操作内容，不保留旧权限
