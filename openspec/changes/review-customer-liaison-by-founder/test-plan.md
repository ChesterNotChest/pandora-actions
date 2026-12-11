# Test Plan

<!-- 映射说明：本变更为规划态，下列测试/检查均为待建或待确认，映射一律未勾选 [ ]。
     MODIFIED 中行为未变的任务类场景沿用主规格侧车，标注「沿用既有」，不另列新映射。 -->

## backend--customer-liaison

### Requirement: 可查看客户的人员新增对接记录

#### Scenario: 有效关联人员新增并读取

- Test/check:
  - [ ] `CustomerLiaisonMysqlTest.java::新增进入待审并发布请求通知`
  - [ ] `CustomerLiaisonHttpTest.java::新增返回待审且他人不可见`
- Assertion scope: 创始人/有效关联员工新增后记录 status=PENDING、作者与创始人可读、另一关联人员不可见；发布一条 CUSTOMER_LIAISON_REQUESTED 给全部合资格创始人；仅一条 CUSTOMER_LIAISON_CREATE 审计。

#### Scenario: 失权拒绝与认证作者

- Test/check:
  - [ ] `CustomerLiaisonMysqlTest.java::失权拒绝与认证作者`
- Assertion scope: 无授权/撤销/到期提交拒绝且不新增；夹带 authorUserId 等未知字段按既有语义处理，作者始终取认证身份，不因曾是作者取得权限。

#### Scenario: 正文与时间校验

- Test/check:
  - [ ] `CustomerLiaisonHttpTest.java::正文与时间校验`
- Assertion scope: 空白/超 4000 码点/liaisonAt 缺失或非有效时刻返回 VALIDATION_FAILED 并定位字段、整条不写；合法多行与 4000 码点正文完整保存。

### Requirement: 对接记录读取沿用客户详情授权

#### Scenario: 创始人与普通关联读取

- Test/check:
  - [ ] `CustomerLiaisonMysqlTest.java::创始人与普通关联按状态读取`
- Assertion scope: 创始人读全状态；管理员只读其有效关联客户的 APPROVED 及本人 PENDING/REJECTED；不因管理范围/层级/审核资格/书写身份扩大。

#### Scenario: 授权撤销或到期即时拒绝

- Test/check:
  - [ ] `CustomerLiaisonHttpTest.java::授权撤销或到期即时拒绝`
- Assertion scope: 撤销/到期后读取按客户详情失权语义拒绝，不返回记录/总数/摘要，清理任务是否运行不影响结果，作者身份不放行。

#### Scenario: 越权与不存在不泄露

- Test/check:
  - [ ] `CustomerLiaisonHttpTest.java::越权与不存在不泄露`
- Assertion scope: 无关联员工在查客户前被拒；创始人请求不存在客户得不存在错误；不泄露客户存在性/隐藏名称/跨客户条目。

#### Scenario: 作者身份不授予额外权限

- Test/check:
  - [ ] `CustomerLiaisonMysqlTest.java::作者身份不授予额外权限`
- Assertion scope: 书写人无有效 customer_user 且非 mng 时读取仍按客户详情语义拒绝，不返回记录/总数/摘要，待审作者身份不放行。

### Requirement: 对接记录最小字段与稳定排序

#### Scenario: 最小字段往返

- Test/check:
  - [ ] `CustomerLiaisonMysqlTest.java::最小字段与审核字段往返`
- Assertion scope: 响应含 id/customerId/authorUserId/authorName/liaisonAt/content/status/reviewerUserId/reviewedAt；待审时 reviewer 字段空、审核后为审核人与时刻；无作者姓名快照/附件/历史/通知/createdAt 等列。

#### Scenario: 作者投影与历史可见性

- Test/check:
  - [ ] `CustomerLiaisonMysqlTest.java::作者投影与历史可见性`
- Assertion scope: 离职作者仍显示姓名、历史不过滤；空白名回退 authorUserId；姓名变化即时反映，不读快照、不逐条查用户。

#### Scenario: 同毫秒排序

- Test/check:
  - [ ] `CustomerLiaisonMysqlTest.java::同毫秒排序`
- Assertion scope: 同 liaisonAt 按 id DESC 稳定排序，翻页不重不漏。

#### Scenario: 正文完整返回

- Test/check:
  - [ ] `CustomerLiaisonMysqlTest.java::正文完整返回`
- Assertion scope: 近 4000 码点含换行正文完整返回，不截断、不转义 HTML。

### Requirement: 客户对接记录只读分页

#### Scenario: 分页与排序

- Test/check:
  - [ ] `CustomerLiaisonHttpTest.java::分页与排序`
- Assertion scope: 21 条本人可见记录分两页，每页≤20，顺序 liaisonAt DESC、id DESC，total=21、last 正确，每项保留 authorUserId/authorName。

#### Scenario: 空集合与末页

- Test/check:
  - [ ] `CustomerLiaisonHttpTest.java::空集合与末页`
- Assertion scope: 无可见记录或 page*size≥total 返回空 items、回显 page/size、total/last 正确，不返回他人可见状态记录。

#### Scenario: 只读查询

- Test/check:
  - [ ] `CustomerLiaisonMysqlTest.java::只读查询不写库`
- Assertion scope: 读取成功/失败/重复不新增修改删除任何行，不补建授权/客户关系，失败可重试无部分数据。

#### Scenario: 状态可见过滤同源

- Test/check:
  - [ ] `CustomerLiaisonMysqlTest.java::状态可见过滤同源`
- Assertion scope: 创始人读全三类；作者读 APPROVED 及本人 PENDING/REJECTED；他人只读 APPROVED；total 与 items 同源，不泄漏他人待审/驳回记录或总数。

### Requirement: 创始人审核对接记录

#### Scenario: 创始人接受与驳回

- Test/check:
  - [ ] `CustomerLiaisonMysqlTest.java::创始人接受与驳回`
  - [ ] `CustomerLiaisonHttpTest.java::审核接口契约`
- Assertion scope: ACCEPT/REJECT 转 APPROVED/REJECTED 并写 reviewerUserId/reviewedAt（可选 reviewComment）；请求通知结案、作者收到结果通知；仅一条 CUSTOMER_LIAISON_REVIEW 成功审计。

#### Scenario: 非创始人被拒

- Test/check:
  - [ ] `CustomerLiaisonHttpTest.java::非创始人审核被拒`
- Assertion scope: 管理员/员工/仅查看者返回 FORBIDDEN，状态/通知不变，沿既有失败审计追加一条 success=false 的 CUSTOMER_LIAISON_REVIEW，不泄露记录存在性。

#### Scenario: 重复与并发审核至多一次

- Test/check:
  - [ ] `CustomerLiaisonMysqlTest.java::重复与并发审核至多一次`
- Assertion scope: 至多一次成功、成功审计至多一条，不重复结案/结果通知；每个失败请求仍追加 success=false 失败审计，状态唯一。

#### Scenario: 作者撤权不再收结果

- Test/check:
  - [ ] `CustomerLiaisonMysqlTest.java::作者撤权不再收结果`
- Assertion scope: 作者待审期间失权后创始人审核，状态与审计正常写，作者不建结果收件关系、不收结果通知，历史请求关系保留不授当前权。

### Requirement: 对接记录单条读取定位

#### Scenario: 单条定位与状态可见

- Test/check:
  - [ ] `CustomerLiaisonHttpTest.java::单条读取定位与状态可见`
- Assertion scope: 创始人得任意记录、作者得本人待审/拒绝记录、他人按状态可见性拒绝；返回字段与列表元素一致。

#### Scenario: 越权或不存在不泄露

- Test/check:
  - [ ] `CustomerLiaisonHttpTest.java::单条读取越权或不存在不泄露`
- Assertion scope: 无关联人员按客户详情语义拒绝、不存在记录得不存在错误，不泄露记录存在性或隐藏内容；只读不写库。

## backend--notification

### Requirement: 任务审核与查看型事件具有明确分类

#### Scenario: 请求与结果配对

- Test/check:
  - [ ] `CustomerLiaisonReviewNotificationTest.java::对接请求与结果配对`
- Assertion scope: 对接新增产生一条 CUSTOMER_LIAISON_REQUESTED，审核后结案并产生一条 APPROVED/REJECTED，结果引用该请求事件（requestNotificationId），不套任务审核/验收/交接轮次。

#### Scenario: 结果无需再次处理

- Test/check:
  - [ ] `CustomerLiaisonReviewNotificationTest.java::对接结果无需再次处理`
- Assertion scope: 打开通过/驳回结果可读并访问可见客户，无同意/驳回动作。

### Requirement: 接收规则复用权威权限与关系事实

#### Scenario: 权限规则变化与候选完整性

- Test/check:
  - [ ] `NotificationDeliveryRulesTest.java::客户编辑资格变化与候选完整性`
- Assertion scope: 客户编辑资格或查看资格变化后，新事件与刷新按当前判断投递；历史事件保留读态，不被通知层复制的角色名单覆盖。

#### Scenario: 四类事件分别细筛且不扩大查看权

- Test/check:
  - [ ] `NotificationDeliveryRulesTest.java::客户对接细筛且不扩大查看权`
- Assertion scope: 先逐人客户查看权判断，通过者再按事件候选（请求→在职且 cust edit=mng 创始人，结果→作者且仍看权）；仅有查看权者不因可见收到请求，失权/离职候选不进入集合。

### Requirement: 通知组合筛选在分页前执行

#### Scenario: 未读与评论跨页组合

- Test/check:
  - [ ] 沿用既有主规格侧车映射（行为未变）
- Assertion scope: 行为未变，覆盖由既有侧车承担，本变更不新增映射。

#### Scenario: 当前处理权被撤销

- Test/check:
  - [ ] 沿用既有主规格侧车映射（行为未变）
- Assertion scope: 行为未变，覆盖由既有侧车承担，本变更不新增映射。

### Requirement: 客户对接审核通知投递与处理

#### Scenario: 请求仅全部合资格创始人

- Test/check:
  - [ ] `NotificationDeliveryRulesTest.java::客户对接请求仅全部合资格创始人`
- Assertion scope: 员工新增后全部当前在职且 cust edit=mng 的创始人各建请求收件关系，作者/其他关联人员不因可见或书写身份收到，不广播。

#### Scenario: 结果仅作者且按当前查看权

- Test/check:
  - [ ] `NotificationDeliveryRulesTest.java::客户对接结果仅作者`
- Assertion scope: 审核后仅作者（仍看权）建结果收件关系，其他关联人员不收；作者读取结果及共享处理信息。

#### Scenario: 作者撤权不收结果

- Test/check:
  - [ ] `CustomerLiaisonReviewNotificationTest.java::作者撤权不收结果`
- Assertion scope: 作者失权后不建结果收件关系，历史请求关系保留但不进列表/未读/处理入口，不返回目标内容或处理详情。

#### Scenario: 普通详情可审不依赖通知关系

- Test/check:
  - [ ] `CustomerLiaisonMysqlTest.java::个人删请求后仍可详情审核`
- Assertion scope: 创始人个人删请求通知后仍从客户详情审核成功，状态与结果通知正确；个人删除不使详情审核入口失效。

#### Scenario: 处理后请求仍可见但不可处理

- Test/check:
  - [ ] `CustomerLiaisonReviewNotificationTest.java::处理后请求仍可见但不可处理`
- Assertion scope: 一名创始人处理后，另一名仍合资格创始人请求仍进列表/未读（按本人 readAt）、显示已处理结果，但 canProcess=false 不可再次处理。

#### Scenario: 评论与标签不接受对接目标

- Test/check:
  - [ ] `TagServiceTest.java::评论标签拒绝对接目标`
- Assertion scope: 以 CUSTOMER_LIAISON 作评论/标签目标被按 TASK/JOURNAL 合同拒绝，不写评论/标签关系、不把 liaison id 当任务/日志。

### Requirement: 客户对接审核通知沿用统一读取与筛选

#### Scenario: 列表与详情一致

- Test/check:
  - [ ] `TaskNotificationInboxContractTest.java::客户对接通知列表详情一致`
- Assertion scope: 请求进入 REVIEW 分类，列表/total/详情一致，未读按本人 readAt 计算，详情成功仅本人首次已读时间写入。

#### Scenario: 目标客户无权时排除

- Test/check:
  - [ ] `CustomerLiaisonReviewNotificationTest.java::目标客户无权时排除`
- Assertion scope: 失权后列表/total/未读排除该条，详情/标读按同一权限拒绝，不返回目标内容/处理详情/本人读态。

## backend--admin-audit-log

### Requirement: 客户对接审核动作审计

#### Scenario: 成功一次一条终态审计

- Test/check:
  - [ ] `AuditTrailMysqlTest.java::客户对接审核成功一条终态审计`
- Assertion scope: 一次成功审核只增一条 CUSTOMER_LIAISON_REVIEW，targetType=CUSTOMER、targetId=客户 id，详情含记录 id 与决定，不按通知/记录拆分。

#### Scenario: 每个失败请求各留痕

- Test/check:
  - [ ] `AuditFailureMysqlTest.java::客户对接审核失败各留痕`
- Assertion scope: 非创始人/已处理/并发冲突的每个失败请求各独立追加一条 success=false，安全错误码不被覆盖；不写成功记录，不因已有失败审计合并或省略后续。

## frontend--field-customer-detail

### Requirement: 客户详情新增对接记录

#### Scenario: 新增成功刷新列表

- Test/check:
  - [ ] `test/field/customer_detail/customer_liaison_status_test.dart::新增成功刷新列表`
- Assertion scope: 提交合法正文不发送作者字段，成功后关表单读第一页，新记录以待审状态与真实作者展示在作者与创始人视图，另一关联人员视图不出现。

#### Scenario: 校验与失败保留

- Test/check:
  - [ ] 沿用既有主规格侧车映射（行为未变）
- Assertion scope: 行为未变，覆盖由既有侧车承担，本变更不新增映射。

#### Scenario: 失权或切换隔离

- Test/check:
  - [ ] 沿用既有主规格侧车映射（行为未变）
- Assertion scope: 行为未变，覆盖由既有侧车承担，本变更不新增映射。

### Requirement: 对接记录状态展示与待审可见

#### Scenario: 状态与可见集合

- Test/check:
  - [ ] `test/field/customer_detail/customer_liaison_status_test.dart::状态与可见集合`
- Assertion scope: 创始人见全部记录及状态，普通关联人员只看到 APPROVED 与本人 PENDING/REJECTED，不出现他人待审/驳回或隐藏数量。

#### Scenario: 新增进入待审后仅作者可见

- Test/check:
  - [ ] `test/field/customer_detail/customer_liaison_status_test.dart::新增进入待审后仅作者可见`
- Assertion scope: 员工提交后记录以 PENDING 出现在作者与创始人列表，另一关联人员列表不出现该记录。

### Requirement: 创始人审核入口

#### Scenario: 创始人接受与驳回

- Test/check:
  - [ ] `test/field/customer_detail/customer_liaison_review_test.dart::创始人接受与驳回`
- Assertion scope: 创始人对待审记录接受/驳回（可带可选理由），不发送作者/状态/reviewer 字段，成功后刷新列表；非创始人不见审核操作。

#### Scenario: 失败保留与重复提交隔离

- Test/check:
  - [ ] `test/field/customer_detail/customer_liaison_review_test.dart::失败保留与重复提交隔离`
- Assertion scope: 失败/已处理/切客户时显示可重试或冲突提示并保留输入，忙时不重复提交，迟到结果不刷新到另一客户或新会话。

## frontend--field-notification

### Requirement: 详情下方快捷进入当前合法目标

#### Scenario: 从审核请求进入处理

- Test/check:
  - [ ] 沿用既有主规格侧车映射（行为未变）
- Assertion scope: 行为未变，覆盖由既有侧车承担，本变更不新增映射。

#### Scenario: 仅失去处理权

- Test/check:
  - [ ] 沿用既有主规格侧车映射（行为未变）
- Assertion scope: 行为未变，覆盖由既有侧车承担，本变更不新增映射。

#### Scenario: 客户对接请求进入处理

- Test/check:
  - [ ] `test/field/notifications/notification_detail_test.dart::客户对接请求进入处理`
- Assertion scope: 创始人打开仍有效请求点前往处理进入客户详情审核区，通知详情无一键审核或绕过确认的隐藏动作。

#### Scenario: 客户对接结果进入查看客户

- Test/check:
  - [ ] `test/field/notifications/notification_detail_test.dart::客户对接结果进入查看客户`
- Assertion scope: 作者打开通过/驳回结果进入客户详情查看对应记录，结果通知无审核动作。

### Requirement: 客户对接审核通知展示与分类

#### Scenario: 请求与结果分类展示

- Test/check:
  - [ ] `test/field/notifications/notification_repository_test.dart::客户对接请求与结果分类`
- Assertion scope: 请求归 REVIEW 且显示待处理，通过/驳回显示结果通知，不出现同意/驳回按钮或虚假待处理；已处理未读灰色+红点。

#### Scenario: 已处理未读仍计未读

- Test/check:
  - [ ] `test/field/notifications/notification_repository_test.dart::已处理未读仍计未读`
- Assertion scope: 另一创始人处理后当前创始人未读仍显示灰色+红点，标读后仅去红点不恢复原色。

### Requirement: 客户对接通知定位历史记录

#### Scenario: 跳入不在第一页的旧记录

- Test/check:
  - [ ] `test/field/notifications/notification_detail_test.dart::跳入不在第一页的旧记录`
- Assertion scope: 通知对应记录不在第一页时，用 customerId+liaisonId 请求单条接口定位展示，不依赖逐页扫描，也不只打开客户而漏掉目标。

#### Scenario: 目标客户无权时收束

- Test/check:
  - [ ] `test/field/notifications/notification_detail_test.dart::目标客户无权时收束`
- Assertion scope: 失权后打开/刷新或定位接口返回不可见，按服务端权限移除或拒绝，不展示目标内容/处理详情/本人读态，不恢复旧缓存。
