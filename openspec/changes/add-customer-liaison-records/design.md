# Design

## Context

- 客户详情由 `FieldCustomerDetailPage` 展示，创始人管理区由 `CustomerDetailRoute.buildManagement` 注入；普通人只看服务端投影。对接记录初版只有客户、时间、正文，本次修订增加书写人身份与姓名投影。
- 客户可见性由 `CustomerOperations.requireView/get` 与 `CustomerRepository` 的 `customer_user` 谓词决定；非 `mng` 人员必须存在本人有效授权。
- `standard--backend-data-model-common` 只允许 `customer_membership` 的窄物理删除，禁止其它业务实体任意删除。本轮不讨论对接记录删除，故不修改该主规格。
- `customer.id` 当前为 `BIGINT`；`refactor-resource-uuid-identifiers` 尚未实现，不能提前把本变更改成 UUID 或绑定其迁移版本。
- 当前 `customer_user` 仍只有 `disabled_at`，没有 `revoke_at`；本变更不实现到期字段，原到期联验保留给 `add-customer-authorization-expiry`。

## Goals / Non-Goals

**Goals:**

- 用最小表结构保存客户、书写人、对接时间、对接正文四项业务事实。
- 在每条对接记录上显示当前书写人姓名；作者离职/调动后历史记录仍可见。
- 提供只读、稳定排序、可分页的客户详情底部列表。
- 在 APP 行内展开/收起全文，不新增页面或弹窗。
- 复用现有客户详情授权边界，不新增权限资源，也不让作者身份成为授权依据。
- 把写入/导入/删除留到维护权限确定之后，避免提前假定 CRUD。

**Non-Goals:**

- 不新增创建、编辑、删除、导入、导出接口或界面。
- 不添加作者姓名快照、作者维护/筛选入口、附件、历史版本、通知、导入批次、审计字段。
- 不修改 `standard--backend-data-model-common` 的删除约束。
- 不解决全库 UUID；不固定迁移版本号。
- 不做旧数据兼容迁移、回填、双读或备份表。

## Decisions

### D-A1：`liaison` 最小事实表

拟采用（表名按需求固定为 `liaison`）：

```sql
CREATE TABLE liaison (
  id             BIGINT      NOT NULL AUTO_INCREMENT,
  customer_id    BIGINT      NOT NULL,
  author_user_id BIGINT      NOT NULL,
  liaison_at     DATETIME(3) NOT NULL,
  content        TEXT        NOT NULL,
  PRIMARY KEY (id),
  KEY idx_liaison_customer_time (customer_id, liaison_at, id),
  KEY idx_liaison_author (author_user_id),
  CONSTRAINT fk_liaison_customer FOREIGN KEY (customer_id)
    REFERENCES customer (id) ON DELETE RESTRICT ON UPDATE RESTRICT,
  CONSTRAINT fk_liaison_author FOREIGN KEY (author_user_id)
    REFERENCES app_user (user_id) ON DELETE RESTRICT ON UPDATE RESTRICT,
  CONSTRAINT ck_liaison_content CHECK (CHAR_LENGTH(content) BETWEEN 1 AND 4000)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
```

- `id` 只是技术主键，不承载业务序号；稳定排序用 `(liaison_at DESC, id DESC)`，同毫秒时以 id 倒序兜底。
- `author_user_id` 是写这条记录的用户；`app_user.user_id` 外键为 `RESTRICT`，作者离职/停用仍保留历史记录。
- 不保存作者姓名快照列：`authorName` 只在读取时对当前 `app_user.real_name` 投影；作者改名会反映到列表。作者离职/调动不按 `status`、部门或团队过滤历史记录。
- 姓名未设置或空白时，读取回退为 `authorUserId` 的十进制字符串，不伪造姓名、不取客户端文本。
- `customer_id` 不级联删除：客户即使被逻辑停用，记录仍保留；不新增历史表或备份。
- `content` 只用 `TEXT` 存储，不在客户表复制摘要或附件；应用层未来写入必须 `strip()` 后非空且不超过 4000 个 Unicode 码点。数据库 `CHECK` 只兜底长度/空串，不替代未来写接口的字段错误定位。
- 不增加 `created_at/updated_at`：本轮没有创建时间排序需求，`liaison_at` 是业务对接时间，不能用服务端生命周期时间替代。
- 不给 `content` 建全文索引；读取只需按客户和时间分页。

### D-A2：只读分页 API

`GET /api/customers/{id}/liaisons?page={page}&size={size}`

- 参数与结果沿用 `standard--backend-api-contract`：`page` 从 0，`size` 默认 20、范围 1–100；结果含 `items/page/size/total/last`。
- `items` 元素为 `{ id, customerId, authorUserId, authorName, liaisonAt, content }`；`customerId` 和 `authorUserId` 是持久化事实，APP 模型、生成契约和映射必须同时携带；`liaisonAt` 输出 UTC `Z`、固定 3 位毫秒。
- `authorName` 是只读投影：分页列表查询一次 `left join app_user` 带出 `real_name`，同一页多条记录不逐条请求用户，不产生 N+1；不是 `liaison` 的持久化列。空姓名在服务层回退为 `authorUserId` 字符串。
- 排序固定 `liaison_at DESC, id DESC`；先 count 再按页取，`page*size >= total` 时直接返回空页。
- 列表数据一次 count + 一次带作者 join 的分页查询，批量返回，不逐行查客户或用户。
- 返回完整 `content`，不在服务端截断；客户端折叠只是展示状态。这样点击展开无需第二个请求，也不需要 `contentId`/详情接口。
- 日期时间轴由客户端按已加载记录与设备本地日期计算，API 不增加日期分组字段、额外请求或自动全量预读。
- 只读事务；查询过程不写库、不补建关系、不改任何客户/授权事实。

### D-A3：读取授权复用客户详情

- 在 `CustomerOperations` 增加公共只读入口 `requireVisibleCustomer(actor, customerId)`：
  - `cust view` 必须是 `mng` 或 `slf`；
  - `mng` 只校验客户存在（不存在 404）；
  - 非 `mng` 先按本人当前有效 `customer_user` 关系校验，无关系返回 403，再查客户（避免泄露存在性）；
  - 客户详情的 `get` 改为复用该方法，保持既有响应与错误顺序不变。
- `CustomerLiaisonService` 调用该入口后直接查 `liaison`，不复制客户字段裁剪逻辑，也不引入新的权限资源。
- `author_user_id` 只用于展示和事实归属，MUST NOT 参与客户可见性判断；某人是记录作者但没有当前有效 `customer_user` 关系时，仍按客户详情语义拒绝。
- 拒绝必须与客户详情一致：`mng` 看不存在客户为 404；非 `mng` 无关系为 403；授权撤销/到期后下一次读取即拒绝；不返回隐藏客户名、总数或跨客户摘要。
- 当前 `customer_user` 尚无 `revoke_at`：测试实际只覆盖人工撤销 `disabled_at`；到期后联验待 `add-customer-authorization-expiry`，不削弱原 Requirement 的到期 THEN。
- 该继承规则已确定为正式 Requirement，不再作为待用户回答的问题；本轮也不新增维护/导入/删除权限。

### D-A4：后端文件与最小拆分

| 位置 | 改动 |
|---|---|
| `pandora_server/src/resources/db/migration/V63__customer_liaison.sql` | 新建 `liaison` 表，含 `author_user_id`/`app_user(user_id)` 外键与作者外键支撑索引；保留 dev 已合入的 `V62__single_admin_account.sql`，本变更使用 V63 |
| `pandora_server/src/com/pandora/server/schema/Liaison.java` | 只读实体映射，含 `customerId`、`authorUserId`、`liaisonAt`、`content`；仅构造/getter，不提供修改方法 |
| `pandora_server/src/com/pandora/server/repositories/CustomerLiaisonRepository/CustomerLiaisonRepository.java` | 继承 `Repository`；以一次 `left join User` 的 `findPageWithAuthorName` 替换旧无姓名分页方法，不保留旧方法；只暴露 `countByCustomerId` 和该带作者分页查询；不暴露 save/delete/update |
| `pandora_server/src/com/pandora/server/services/CustomerLiaisonService.java` | 只读分页、授权入口、作者姓名回退、DTO 映射 |
| `pandora_server/src/com/pandora/server/requests/CustomerDtos.java` | 增加 `LiaisonItem` 记录（含 `authorUserId`/`authorName`），不新建平行 DTO 文件 |
| `pandora_server/src/com/pandora/server/controller/CustomerController.java` | 注入服务并增加 GET 子资源端点 |
| `pandora_server/src/com/pandora/server/services/CustomerModule/CustomerOperations.java` | 抽取 `requireVisibleCustomer` 并让 `get` 复用 |
| OpenAPI/共享生成客户端 | 重新导出契约、重新生成客户端；不手写第二份 DTO |

具体读取落点：将 `CustomerLiaisonRepository` 现有的 `findByCustomerIdOrderByLiaisonAtDescIdDesc` 替换为与现有 `CustomerUserRepository.findActiveRowsByCustomerId` 同型的 `findPageWithAuthorName`，不保留无姓名旧方法；仓储只暴露 `countByCustomerId` 和该带作者分页 query：

```java
@Query("select l, u.realName from Liaison l "
        + "left join User u on u.id=l.authorUserId "
        + "where l.customerId=:customerId "
        + "order by l.liaisonAt desc, l.id desc")
List<Object[]> findPageWithAuthorName(@Param("customerId") long customerId,
                                      Pageable pageable);
```

该查询与 count 同事务执行；Service 将 `l` 映射为 DTO，`u.realName` 为空/空白时使用 `String.valueOf(l.getAuthorUserId())`。不调用 `UserNamesAdapter.realNamesOf`：它按 `status=ENABLED` 过滤，会隐藏已离职作者，不符合历史记录展示要求。

不新建 `CustomerLiaisonModule` 包：本轮只有一个只读服务和一个仓储，拆 Module 只会增加空层。若后续出现写路径/导入，再按 `backend--customer-liaison` 增加模块边界。

### D-A5：APP 底部列表与行内展开

- `pandora_actions/lib/field/features/customer/customer_models.dart` 将模型改为
  `typedef CustomerLiaison = ({int id, int customerId, int authorUserId, String authorName, DateTime liaisonAt, String content});`
- `pandora_actions/lib/field/features/customer/api/customer_projection_codec.dart` 的 `liaison(...)` 读取 `authorUserId`/`authorName`，不手写第二份 JSON 键；`customer_repository.dart` 的 `listCustomerLiaisons` 返回带作者字段的模型。
- `pandora_actions/lib/field/features/customer/api/customer_api_repository.dart` 继续用生成客户端的 `apiCustomersIdLiaisonsGet`（生成物落地后的实际方法名）接 GET；沿用 `_decode` 对原始 envelope 解码，映射 `customerId`、`authorUserId`、`authorName`。
- 真实页面落点是 `pandora_actions/lib/field/pages/field_customer_detail_page.dart` 的 `FieldCustomerDetailPage`（路由 `customer_route_pages.dart` 已 import 该文件），不是另建平行页面。在该页 `ListView` 现有内容之后（创始人管理区/普通人会员投影之后）增加私有 `_LiaisonSection`，仅 `!editing` 时显示；不新增页面或路由。
- `_LiaisonRow` 的头部把时间和作者姓名放在同一区域：正常长度姓名紧邻时间；时间保持现有 `yyyy-MM-dd HH:mm` 本地显示；作者姓名作为时间旁的次要文本（同一 `labelMedium`/`onSurfaceVariant` 风格），使用独立 key `liaison-author-{id}`。姓名合法上限 64 字符，布局使用 `Wrap`/可换行约束，长姓名可在时间旁换行，不横向溢出、不截断；折叠态和展开态都渲染这一头部，因此作者姓名始终可见。
- `_LiaisonSection` 只在当前 `_page.items` 上按 `item.liaisonAt.toLocal()` 的 `yyyy-MM-dd` 分组（与 `_liaisonTime` 同一本地转换，不用 UTC 日期），顺序沿用服务端 `liaisonAt DESC, id DESC`，因此日期最近到最久远。对当前列表逐项计算 `isLastOfLocalDay`：下一项不存在或下一项本地日期不同即为 true；仅 true 的项把日期文字本身作为唯一日期节点渲染，其他同日记录只画竖线；空列表不渲染任何节点或日期文本。
- `_LiaisonTimelineRow` 从当前“外框 `border-left` + 负偏移定位圆点/日期”改为自然高度的行布局：
  - `IntrinsicHeight` 包裹 `Row(crossAxisAlignment: stretch)`：左侧 `SizedBox(width: 64)` 时间轴栏、4px 间距、右侧 `Expanded(_LiaisonRow)`；总左占位 68px，较当前 8px 外边距 + 1px 边框 + 84px 内边距约 93px 收窄约 25px，右侧卡片至少增宽 20px。
  - 左栏 `Stack` 以 x=32 为轴心画 1px `outlineVariant` 竖线。非节点行用 `Positioned(left: 31.5, top: 0, bottom: 0, width: 1)` 画整段；节点行把线拆成 `0..10` 与 `32..rowHeight` 两段，`10..32` 是真实缺口，缺口内不绘制任何线或遮罩。日期 `Text` 放在 `top: 12,height: 18` 的带内并居中，水平中心即 x=32；字号 9.5、`letterSpacing: 0`、`outlineVariant`，在 64px 栏内完整显示 `yyyy-MM-dd`，不截断、不覆盖卡片；不再绘制独立 4–6px 圆点。
  - 日期文字带顶部与卡片内容顶部（12）一致，节点中心与同日最下方一条记录的时间/作者首行头部保持相对对齐；折叠/展开只改变 `_LiaisonRow` 的自然高度，前序记录展开时该行及日期节点随布局移动，不要求绝对 Y 不变。
  - 竖线分段和日期文字都用局部 `Positioned`/`Stack`，`IntrinsicHeight` 只用于行内自然高度；不引入全局测量、observer、滚动同步器、timeline 框架或额外请求。
- 对接卡片票券缺口（本次修订）：
  - 现状是 `pandora_actions/lib/core/ui/cheerful_sketch_border.dart` 的 `_framePath` 在 `CheerfulFrameStyle.ticket` 用 `r.center.dy` 同时画左右缺口；`CheerfulCardShape.paint` 没有 offset，所以主题内所有 Card 的缺口都随卡片高度居中。
  - 给 `CheerfulCardShape` 增加可选 `final double? gapOffset`（默认 `null`，保持当前居中）。构造参数可省略；`copyWith` 增加可选 `gapOffset` 并在未传时保留现值；`scale(t)` 对非 null 值乘 `t`；`lerpFrom/lerpTo` 两端都是 `CheerfulCardShape` 且都有具体 offset 时线性插值，任一端为 null 时保留非 null 侧/默认居中；`==`/`hashCode` 纳入 `gapOffset`。`paint` 把 `gapOffset` 传给 `paintCheerfulSketch`。
  - `paintCheerfulSketch` 增加可选 `double? gapOffset`（默认 null）。先算 `painted = bounds.deflate(.7)`，再由私有 `_ticketGapY(bounds, painted, gapOffset)` 得到绝对缺口中心 y：非 null 为 `bounds.top + gapOffset`，null 为 `painted.center.dy`，并 clamp 在 `painted.top + 4 .. painted.bottom - 4`。`_framePath` 增加私有可选缺口 y，ticket 风格使用该值（缺省仍为 `r.center.dy`）。`CheerfulSketchFramePainter` 不新增参数，`paintCheerfulSketch` 的默认 null 保持原行为；主题和其他 Card 不传 offset。不得为测试新增 public shape 方法，也不得改 `getOuterPath`（继承的 RoundedRectangleBorder outer path 不是实际绘制的票券描边）。
  - 仅 `_LiaisonRow`：读取 `Theme.of(context).cardTheme.shape`，只有当它是 `CheerfulCardShape` 时 `copyWith(gapOffset: 21)` 并传给 `Card(shape: ..., key: ValueKey('liaison-card-{id}'))`；非 cheerful theme 的 shape 不覆盖。21 与日期节点中心 `12 + 18 / 2 = 21` 一致；卡片折叠/展开/长姓名增高只增加底部高度，缺口保持 `cardTop + 21`；不全局改主题、不新增边框类型。
- 分页追加同一天记录时重新计算 `isLastOfLocalDay`：原日期文字节点从旧末条消失，移动到该日新的末条，不重复；只有加载到新日期才新增日期节点。失败保留已加载 items，因此已加载分组节点保留；切客户/失权继续沿用 `collection` 的代际隔离。`liaison-date-node-{yyyy-MM-dd}` 保留在日期文字节点包装上，`liaison-date-label-{yyyy-MM-dd}` 保留在日期 `Text` 上；新增 `liaison-axis-full-{id}`、`liaison-axis-above-{id}`、`liaison-axis-below-{id}` 供竖线/缺口几何断言；现有 `liaison-row-{id}`/`liaison-author-{id}`/`liaison-time-{id}` 保留，新增 `liaison-card-{id}` 供 shape 几何断言。不新增 timeline 框架、滚动同步器、全局状态或 observer 体系。
- 列表行默认显示对接时间、作者姓名与最多两行正文；点击行切换该行展开状态，展开时显示完整 `content`，再次点击收起。多行各自独立，不弹窗、不跳转、不替换详情主内容。
- 加载：进入详情后由 section 首次 `loadNext()`；复用 `controller.collection`，自动受 `CustomerDetailController` 的 generation 约束，切客户/失权后的迟到响应不得追加。
- 空态“暂无对接记录”；失败“重试”；还有下一页时“加载更多（共 N 条）”；加载中显示局部进度，不遮挡资料区。
- 该 section 对所有能看详情的人显示，不提供新增/编辑/删除/导入按钮，也不提供按作者筛选或作者专属操作。

### D-A6：字段与输入边界

- `authorUserId`：正整数，引用 `app_user.user_id`；本轮没有写接口，读取测试用真实用户行构造作者，不提前规定后续导入/代录等作者产生政策。
- `authorName`：只读投影，不写入 `liaison`；姓名来源为当前 `app_user.real_name`，空/空白时回退为 `authorUserId` 字符串，不伪造姓名。
- `liaisonAt`：绝对时刻，未来写入必须接受带显式 UTC offset 的 ISO 8601，超过 3 位小数拒绝，统一归一为 UTC 毫秒；本轮没有“不得晚于现在”的业务规则，不能自行加未来限制。
- `content`：`strip()` 后必填，1–4000 个 Unicode 码点；保留内部换行与空白，不转 HTML、不截断存储；列表响应原样返回。
- `id`/`customerId`：正整数；路径参数非法或客户不存在按既有 400/404 语义。
- 分页参数非法按 `Paging.requireValid` 返回 `VALIDATION_FAILED(page/size)`。

### D-A7：迁移、ID 与 UUID 联动

- `liaison.customer_id` 的类型必须与 `customer.id` 一致，当前保持 `BIGINT`；`liaison.author_user_id` 的类型必须与 `app_user.user_id` 一致，当前保持 `BIGINT`。不在本变更中提前改成 `CHAR(36)`，也不新增 UUID 映射表。
- 若 `refactor-resource-uuid-identifiers` 先落地，本表迁移必须与该计划同一顺序执行：先改被引用主键，再以同类型建立 `liaison.customer_id`/`liaison.author_user_id` 外键；若本变更先落地，UUID 计划负责后续迁移。两边不得各自假定固定迁移版本。
- dev 已合入 `V62__single_admin_account.sql`；本变更迁移从旧 V62 重编号为当前可用的 `V63__customer_liaison.sql`，保留单管理员 V62。V63 尚未发布，已应用旧 V62 的局部测试库可重建，不新增兼容迁移、回填、双读或备份表。
- 迁移文件名在正式发布前按当前迁移目录下一个可用序号确定；本分支锁定 V63，未来发布如遇并行计划再按届时 head 重编号，不预设更后面的版本。
- 不建备份表、不双读、不做旧库兼容；`liaison` 是新表，没有存量数据。

### D-A8：权限与写入边界已确定

- 读取授权正式沿用客户详情授权，不再作为待用户回答的问题；规格与测试必须覆盖创始人全量、普通关联、撤销/到期失权、越权/不存在不泄露、作者身份不授予额外权限。
- 用户只要求建表、展示和书写人字段，未要求写、导入、修改或删除能力；本轮不设计这些接口，也不把“未来 CRUD”留成待问项。后续若提出维护需求，另起变更。
- 作者字段不新增维护、筛选、按作者授权或作者专属接口；历史记录不按作者状态过滤。

### D-A9：后续规格与测试落点

- `backend--customer-liaison` 拟写：记录字段与作者投影、稳定排序、只读分页、沿用客户详情的读取授权、作者不授予权限、空集合/分页边界。
- `frontend--field-customer-detail` 拟写：底部列表与作者姓名、正文展开、分页/空态/失败、切客户与失权隔离。
- 后端拟在既有 `tests/CustomerLiaisonTest/CustomerLiaisonMysqlTest.java` 的「最小字段往返」扩展六字段、作者正确对应、同页多作者、离职作者、空白姓名回退和姓名投影；在既有 `CustomerLiaisonHttpTest.java` 的「创始人与普通关联读取」扩展作者无关系仍 403 与响应作者字段；不新增平行测试文件。
- 前端拟在既有 `pandora_actions/test/field/customers/customer_liaison_test.dart` 的「列表折叠与行内展开」扩展作者姓名在折叠/展开均显示、多作者/离职作者展示；并扩展「左侧日期时间轴与同日合并」的具体测试：本地日期分组与最近到最久远、跨 UTC 日边界；空日期不补节点；一日多条仅一个日期文字节点、中心在轴上且对齐最末；同日跨页合并且失败与展开不错位；真实中文字体下完整日期不截断；时间轴浅色细线与深色主题。新增「对接卡片缺口固定顶部并与日期对齐」：测试文件内定义 `RecordingCanvas implements Canvas`（`noSuchMethod` 兜底未用方法），覆盖 `drawPath` 捕获 `CheerfulCardShape.paint` 真正画出的票券 `Path`；用 `Path.computeMetrics()` 采样左右边缘，取日期文字带范围内的左右内凹顶点，断言左右顶点 y 均等于 `cardTop + 21` 且与日期文字中心一致，展开/长姓名增高后重复采样仍为 `cardTop + 21`，并扫描默认 shape 的同一绘制 path 证明其他卡片仍居中。仅采用这一种真实绘制验证方法；不调用 `getOuterPath`，不新增生产测试专用 API。时间轴断言使用实际 Flutter 几何、颜色和节点数，重点验证日期文字中心与竖轴重合、竖线上下分段且与文字矩形不相交（缺口非遮罩）、无独立圆点、左栏 64+4 的占位与右侧卡片增宽，不以规格检查脚本代替。既有 `customer_api_repository_test.dart` 的「liaison 路径与 customerId 映射」保留 `authorUserId`/`authorName` 映射。具体 locator 在 test-plan 中逐场景落。

## Risks / Trade-offs

- 列表返回完整正文和作者姓名投影，单页最多 100 条时响应体可能较大；用默认 20 条和小正文上限 4000 码点约束，暂不引入预览/详情双接口。
- `authorName` 不是快照：作者当前姓名变化会改变历史记录的展示；这是“查询时投影、不保存作者姓名快照”的直接取舍，符合本次要求。
- 离职作者仍显示历史记录和当前姓名，但作者身份不授予任何客户查看权；这与客户详情授权边界一致，不引入独立作者权限模型。
- 只读先行的代价是表暂时没有写入来源；这是用户本轮未要求写/导入能力的有意边界，不能用一个猜测的 CRUD 填补。
- 表名 `liaison` 较通用，但这是需求明确指定的名称；未来若出现其它对接实体，应另起变更而不是在本表加多态列。
- 读取复用客户详情授权意味着一旦客户授权失效，对接记录同步不可见；这符合现有客户范围一致性，但不是独立权限模型。
- 不增加 `created_at` 会让“记录何时入库”不可追溯；当前没有该需求，`liaison_at` 不能被解释为入库时间。
