# Test Plan

## backend--customer-liaison

### Requirement: 对接记录读取沿用客户详情授权

#### Scenario: 创始人与普通关联读取

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonHttpTest.java::创始人与普通关联读取
- Assertion scope: `mng` 创始人无个人关联也可读任意存在客户；普通人员只读本人有效 `customer_user` 客户的记录；不因组织层级、任务审核、客户管理范围或作者身份扩大；响应带 `customerId`、`authorUserId`、`authorName`，且每项作者与记录正确对应。

#### Scenario: 授权撤销或到期即时拒绝

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonHttpTest.java::授权撤销或到期即时拒绝
- Assertion scope: 人工撤销 `disabled_at` 或到达 `revoke_at` 后，普通人员读取对接记录按客户详情失权语义拒绝；不返回 items/total/客户摘要；清理未运行也相同。
- Coverage note: 当前 `customer_user` 还没有 `revoke_at`，实际断言只覆盖人工撤销（`disabled_at`）；到期后联验待 `add-customer-authorization-expiry` 落地，联验前保持本行未勾选，不削弱本场景原 THEN 的到期分支。

#### Scenario: 越权与不存在不泄露

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonHttpTest.java::越权与不存在不泄露
- Assertion scope: 无关联员工在客户存在性检查前被拒；创始人请求不存在客户得到不存在错误；两者均不泄露客户存在性、名称或其它客户记录。

#### Scenario: 作者身份不授予额外权限

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonHttpTest.java::创始人与普通关联读取
- Assertion scope: 某在职人员是记录作者但没有该客户有效 `customer_user` 关系且不是 `mng` 时，读取仍为 403；作者身份不参与授权，不返回 items/total/客户摘要；作者有客户关系时只按该关系范围读取。

### Requirement: 对接记录最小字段与稳定排序

#### Scenario: 最小字段往返

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonMysqlTest.java::最小字段往返
- Assertion scope: 写入并读取一条记录，只返回 id/customerId/authorUserId/authorName/liaisonAt/content；`authorName` 等于当前 `app_user.real_name`；数据库列含 `author_user_id` 但没有作者姓名快照列；不存在附件、历史、通知、createdAt/updatedAt/deletedAt 字段或列；liaisonAt 为 UTC `Z` 毫秒。

#### Scenario: 作者投影与历史可见性

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonMysqlTest.java::最小字段往返
- Assertion scope: 同页多条记录分别由不同作者书写时，每项 `authorUserId`/`authorName` 正确对应；作者 `status=DISABLED`（离职/停用）仍返回姓名且历史记录不被过滤；写入后修改 `app_user.real_name`，列表按当前姓名投影而非快照；`real_name` 空白时回退为 `authorUserId` 十进制字符串；不逐条查询用户。

#### Scenario: 同毫秒排序

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonMysqlTest.java::同毫秒排序
- Assertion scope: 同一客户多条相同 liaisonAt 按 id DESC 返回；两页之间不重复、不跳过；不同客户记录不混入。

#### Scenario: 正文完整返回

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonMysqlTest.java::正文完整返回
- Assertion scope: 接近 4000 码点、含内部换行的正文原样返回，不截断、不转 HTML；空串或超过 4000 码点不能落库。

### Requirement: 客户对接记录只读分页

#### Scenario: 分页与排序

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonHttpTest.java::分页与排序
  - [X] pandora_actions/test/api_field/customer_api_repository_test.dart::liaison 路径与 customerId 映射
- Assertion scope: GET `/api/customers/{id}/liaisons` 返回 items/page/size/total/last；默认 20、最大 100；第 0/1 页按 liaisonAt DESC、id DESC 连续，total 正确；每项携带作者字段；APP 仓储调用该路径并把每项 `customerId`、`authorUserId`、`authorName` 写入模型。

#### Scenario: 空集合与末页

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonHttpTest.java::空集合与末页
- Assertion scope: 无记录时 items 为空数组；page*size>=total 时返回空页；page/size 回显实际值，last 正确；不跨客户返回。

#### Scenario: 只读查询

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonMysqlTest.java::只读查询
- Assertion scope: 成功、空集合和失败重试均不新增/修改/删除 liaison、customer_user、customer 行；不补建授权关系；失败后重试仍只读。

## frontend--field-customer-detail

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
