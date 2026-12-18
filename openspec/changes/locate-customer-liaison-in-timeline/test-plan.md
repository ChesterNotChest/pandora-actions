# Test Plan

## backend--customer-liaison

### Requirement: 对接记录单条读取定位

#### Scenario: 单条定位与状态可见

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonPositionHttpTest.java::singleVisibility
- Assertion scope: 创始人请求任意记录，作者请求本人待审/拒绝记录，或另一关联人员请求他人待审/拒绝记录；创始人得到任意记录；作者得到本人待审/拒绝记录；另一关联人员按状态可见性拒绝；返回字段与列表元素一致
- Coverage note: 计划新增或扩展上述用例，具体断言待实现核对。

#### Scenario: 越权或不存在不泄露

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonPositionHttpTest.java::deniedAndMissing
- Assertion scope: 无关联人员请求记录，或请求不存在的记录；无关联人员按客户详情语义拒绝，不存在记录得不存在错误，不泄露记录存在性或隐藏内容
- Coverage note: 计划新增或扩展上述用例，具体断言待实现核对。

#### Scenario: 跨客户记录标识按不存在处理

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonPositionHttpTest.java::wrongCustomer
- Assertion scope: 有权读取客户 A 的人员请求 `GET /api/customers/A/liaisons/{客户 B 的记录 id}`；按不存在处理，不返回该记录任何字段、正文或作者信息；不能因为 A 可见或 B 记录存在而放行，也不泄露 B 记录或客户存在性
- Coverage note: 计划新增或扩展上述用例，具体断言待实现核对。

#### Scenario: 可见位置与分页一致

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonPositionHttpTest.java::visibleRankMatchesPage
- Assertion scope: 按 liaisonAt DESC、id DESC 排序后，目标前有 41 条可见记录，另有当前用户不可见的他人待审记录，positionSize=20；返回 positionPage=2、positionIndex=1，同时间按较大 id 在前；隐藏项不计入，目标不可见或客户不匹配时沿用单条错误且不返回位置；用真实隔离 MySQL 比较同一数据集下创始人、作者及其他被授权人员的位置和分页结果，检查只读及首尾边界
- Coverage note: 计划新增或扩展上述用例，具体断言待实现核对。

#### Scenario: 定位参数与旧客户端

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonPositionHttpTest.java::sizeContract
- Assertion scope: 省略 positionSize，或传 1、100、0、101、非整数；省略时保持原响应且无位置字段，1 和 100 分别按该大小定位，其余返回 VALIDATION_FAILED 指向 positionSize
- Coverage note: 计划新增或扩展上述用例，具体断言待实现核对。

## frontend--field-customer-detail

### Requirement: 客户详情底部对接记录列表

#### Scenario: 列表折叠与行内展开

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_liaison_test.dart::时间轴定位 列表折叠与行内展开
- Assertion scope: 客户详情加载出多条由不同作者书写的对接记录，用户点击其中一条的折叠正文；该行在原位置展开完整正文，再次点击收起；时间旁的书写人姓名在折叠态和展开态都保持显示；其它行状态不被误改；页面不跳转、不弹窗，也不出现维护动作
- Coverage note: 计划新增或扩展上述用例，具体断言待实现核对。

#### Scenario: 作者姓名与历史作者展示

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_liaison_test.dart::时间轴定位 作者姓名与历史作者展示
- Assertion scope: 同一页记录包含多个作者，其中一个作者已离职/停用，且某条记录的书写人姓名达到合法 64 字符上限；每行在时间旁显示自己的 authorName；64 字符合法姓名在时间旁换行显示、不横向溢出、不截断；已离职作者的历史记录和姓名仍显示，不按作者状态过滤；作者姓名不授予或改变客户访问权限，也不出现按作者维护、筛选或删除的入口
- Coverage note: 计划新增或扩展上述用例，具体断言待实现核对。

#### Scenario: 左侧日期时间轴与同日合并

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_liaison_test.dart::时间轴定位 左侧日期时间轴与同日合并
- Assertion scope: 记录按时间倒序加载，包含设备本地日期与 UTC 日期不同的时刻、没有记录的日期、同日多条记录、分页追加同一天及加载新日期；用户折叠/展开某条记录或下一页请求失败；左侧仅对已有记录的本地日期显示一个日期节点，按最近到最久远排列；日期文字本身即节点，其水平中心与竖轴中心重合，节点行竖线在日期文字上方/下方分段、文字区域真实留空，不出现独立圆点，也不靠不透明矩形遮挡；左栏约 64 logical px，`yyyy-MM-dd` 用小于正文的字号完整显示且不覆盖正文卡片，右侧正文因此获得更多宽度；每个日期节点对齐当天已加载记录中最上方一条的时间/书写人头部；同一天其它记录不重复日期节点；同日向下追加旧记录时节点不动，向上补入更新记录时移到新的首条，加载新日期才新增节点，失败保留已加载分组节点；折叠/展开及切客户/失权后节点不错位、不串入；空列表无节点；时间轴使用浅色低对比、1 逻辑像素细线，日期字号不大于正文，适配深色主题，无鲜艳强调色、发光、动画或粗线，正文卡片保持主视觉；日期分组不新增服务端日期字段、额外请求或自动全量预读
- Coverage note: 计划新增或扩展上述用例，具体断言待实现核对。

#### Scenario: 对接卡片缺口固定顶部

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_liaison_test.dart::时间轴定位 对接卡片缺口固定顶部
- Assertion scope: 对接记录卡片处于折叠态、展开态，或作者姓名很长导致卡片高度变化；对接卡片两侧票券缺口中心固定在卡片顶部约 21 logical px，与日期文字节点/时间/作者头部同一 y；展开前后距顶值不变，不随卡片高度居中；其他卡片缺口仍为当前主题默认；缺口不遮挡日期文字，也不改变日期与正文的布局关系
- Coverage note: 计划新增或扩展上述用例，具体断言待实现核对。

#### Scenario: 分页、空态与失败

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_liaison_test.dart::时间轴定位 分页、空态与失败
- Assertion scope: 记录超过 20 条后加载下一页，或列表为空、请求失败；下一页按服务端顺序追加且 total 正确；空态显示“暂无对接记录”；失败显示可重试，保留已加载内容和当前客户
- Coverage note: 计划新增或扩展上述用例，具体断言待实现核对。

#### Scenario: 切换客户与失权隔离

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_liaison_test.dart::时间轴定位 切换客户与失权隔离
- Assertion scope: 列表请求在途时切换客户，或当前用户失去客户访问权；旧响应不追加到新客户；失权关闭可操作内容并按既有详情失权处理，不显示旧客户对接记录
- Coverage note: 计划新增或扩展上述用例，具体断言待实现核对。

#### Scenario: 正文完整展示

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_liaison_test.dart::时间轴定位 正文完整展示
- Assertion scope: 一条对接记录正文包含多行或接近长度上限；展开态显示完整正文并可滚动阅读，不截断、不把 HTML 当富文本渲染；折叠态只做视觉摘要，书写人姓名在两种状态都保持显示
- Coverage note: 计划新增或扩展上述用例，具体断言待实现核对。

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
- Assertion scope: 目标页返回时目标已移出该页、位置缺失、请求失败、用户切换或权限失效；同页以 id 为准，移出时最多重新定位一次；仍找不到或缺位置时提示无法定位，可返回最新页，网络失败允许手动重试；不可见时不展示目标内容或操作，客户失权时清空详情，切换后丢弃旧响应及延时动作
- Coverage note: 计划新增或扩展上述用例，具体断言待实现核对。

## frontend--field-notification

### Requirement: 客户对接通知定位历史记录

#### Scenario: 跳入不在第一页的旧记录

- Test/check:
  - [X] pandora_actions/test/field/notifications/customer_liaison_notification_test.dart::时间轴定位 跳入不在第一页的旧记录
- Assertion scope: 通知对应记录不在客户详情列表第一页，作者或创始人从通知进入；用 customerId+liaisonId 请求带位置的单条接口，随后只加载目标页（size=20），在时间轴原位展示目标一次，不另行置顶或预取第一页，不依赖逐页扫描，也不只打开客户而漏掉目标；分别覆盖请求、通过、驳回，核对请求顺序及 positionSize=20，模拟第 2 页下标 1
- Coverage note: 计划新增或扩展上述用例，具体断言待实现核对。

#### Scenario: 目标客户无权时收束

- Test/check:
  - [X] pandora_actions/test/field/notifications/customer_liaison_notification_test.dart::时间轴定位 目标客户无权时收束
- Assertion scope: 收件人已失去客户查看权后打开或刷新该通知，或定位接口返回不可见；按服务端共用权限结果移除或拒绝，不展示目标内容、处理详情或本人读态，不恢复旧缓存
- Coverage note: 计划新增或扩展上述用例，具体断言待实现核对。
