# Test Plan

## backend--notification

### Requirement: 通知事件与个人收件关系独立保存

#### Scenario: 同一事件投递多人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationServiceTest.java::requestRecipientsUseSharedEventAndIndependentRelations
- Assertion scope: 计划断言：仅保存一个通知事件和三条不重复的收件关系；三人经各自请求读取同一事件及共享处理结果，各有独立已读时间，不向终端推送事件副本
- Coverage note: 计划方法，尚未实现；一个事件三条去重关系和三份独立读态，请求读取共享事件，无终端推送副本。

#### Scenario: 处理人信息留存

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::processingSnapshotRequiresCurrentRecipientEligibility
- Assertion scope: 计划断言：请求事件保存处理人的稳定标识、处理时显示名、处理时间及同意/驳回结果；只有通过资源查看、事件细筛及本人有效收件关系校验的收件人才能在详情查看这些信息，不依赖处理人后来是否改名
- Coverage note: 计划方法，尚未实现；处理快照不随处理人改名改变，当前无权用户不得读取处理快照。

### Requirement: 请求按处理权限投递而结果按任务相关性投递

#### Scenario: 部门老总与团队长共同收到请求

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::requestRecipientCurrentReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationServiceTest.java::resultRecipientsResponsibleAndAssignees
- Assertion scope: 计划断言：只有团队长（当前唯一审核人）建立请求收件关系；部门老总、同部门其他负责人、历史创建人及仅有查看权的关联人不因可见或更高层级收到请求

#### Scenario: 结果接收者去重

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::requestRecipientCurrentReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationServiceTest.java::resultRecipientsResponsibleAndAssignees
- Assertion scope: 计划断言：当前负责人仅有一条结果收件关系，仍可见的有效关联人可请求读取；失去查看权者不建立本次新增关系，其既有历史行保留但不提供列表条目、详情或未读资格

#### Scenario: 没有合法处理人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::requestRecipientCurrentReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationServiceTest.java::resultRecipientsResponsibleAndAssignees
- Assertion scope: 计划断言：按当前任务负责人/创始人兜底继续解析，不自动通过、不新建审核轮次，也不为无权人员制造通知

#### Scenario: 创始人经部门锚点收到管理员任务的审核请求

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::requestRecipientCurrentReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationServiceTest.java::resultRecipientsResponsibleAndAssignees
- Assertion scope: 计划断言：创始人经任务所属部门组织锚点可查看该任务，并按“查看通过后的事件候选”建立审核请求关系；不新增多审核人

#### Scenario: 负责人顺延后请求改投新审核人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::requestRecipientCurrentReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationServiceTest.java::resultRecipientsResponsibleAndAssignees
- Assertion scope: 计划断言：现有开放请求的当前收件资格切换到新审核人，旧审核人移出当前集合；不新增审核轮次、不自动处理、不改任务状态

#### Scenario: 历史创建人不是结果收件人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::requestRecipientCurrentReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationServiceTest.java::resultRecipientsResponsibleAndAssignees
- Assertion scope: 计划断言：结果通知不投给该历史创建人；只有其按当前查看锚点重新成为有效关系时才可能因当前身份获得资格

#### Scenario: 自审结果包含本人且不生成请求

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::requestRecipientCurrentReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationServiceTest.java::resultRecipientsResponsibleAndAssignees
- Assertion scope: 计划断言：不生成待处理审核/验收请求；审核/验收结果集合仍包含当前负责人本人（即使其是实际操作者）和有效关联人，去重后各一条

### Requirement: 历史通知收件关系按当前权限刷新

#### Scenario: 调离团队后历史通知仍存在

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::historyDeliveryActiveRefresh
- Assertion scope: 计划断言：历史关系行与读态保留，当前事件细筛不通过而退出列表、未读与处理入口；不写资格字段或个人删除时间，不返回任务正文、名称、人员或目标入口

- Coverage note: 计划方法与本轮修正规则对应，尚未实现；实现时核对完整前置与断言。

#### Scenario: 新任负责人不补发历史

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::historyDeliveryActiveRefresh
- Assertion scope: 计划断言：除部门归档外，现有相关事件可按当前规则为其增补有效收件关系；旧审核人移出有效集合；不得新建事件、重置旧读态/个人删除或伪造处理结果；归档任务不补投

- Coverage note: 计划方法与本轮修正规则对应，尚未实现；实现时核对完整前置与断言。

#### Scenario: 目标已删除或不存在

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::historyDeliveryActiveRefresh
- Assertion scope: 计划断言：保留历史行与读态，当前请求的资源权限判断不通过即排除列表、total 与未读，详情与标读拒绝；不返回通知详情或本人读态，不以历史行或旧内容替代权限判断

- Coverage note: 计划方法与本轮修正规则对应，尚未实现；实现时核对完整前置与断言。

### Requirement: 查看型事件仅投递给相关且当前可见的人

#### Scenario: 多种身份重叠与跨资源同号

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::commentRecipientUnion
- Assertion scope: 计划断言：同一事件只投递一条关系，排除本次作者和失权/离职人员，参与者仅从匹配 targetType 与 targetId 的有效评论获取

#### Scenario: 只读目标产生评论通知

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::commentRecipientUnion
- Assertion scope: 计划断言：评论与查看型通知同事务保存，不要求原文可编辑，不改变原文、任务状态或 AI 报告；归档任务只读，不产生新评论通知

#### Scenario: 任务评论收件人按当前负责人与评论者

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::commentRecipientUnion
- Assertion scope: 计划断言：收件候选为当前负责人、有效关联人和历史有效评论作者（去重、排除本次作者），失效关联人不新增；三人均须通过当前查看/在职/个人删除过滤

#### Scenario: 日志评论只取作者与历史评论者

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::commentRecipientUnion
- Assertion scope: 计划断言：日志作者及仍满足查看/在职的历史评论者获得候选，失权者不新增；不把任务负责人规则套到日志

### Requirement: 自审通过产生即时审核通过结果

#### Scenario: 免审创建即时通过

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskAutomaticApprovalNotificationTest.java::selfReviewAtomicEvents
- Assertion scope: 计划断言：任务进入进行中，当前负责人与有效关联人中仍在职且可查看者各收到一条审核通过通知；不产生审核申请

#### Scenario: 免审实际编辑即时通过

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskAutomaticApprovalNotificationTest.java::selfReviewAtomicEvents
- Assertion scope: 计划断言：每次实际业务变更产生一条审核通过结果，按变更后当前负责人与有效关联人投递；不产生内容更新或审核申请事件

#### Scenario: 无变化保存不通知

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskAutomaticApprovalNotificationTest.java::selfReviewAtomicEvents
- Assertion scope: 计划断言：不新增审核通过、审核申请或内容更新通知

#### Scenario: 免审重新提交隔离旧轮次

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskAutomaticApprovalNotificationTest.java::selfReviewAtomicEvents
- Assertion scope: 计划断言：任务进入进行中并仅产生一次新的通过结果，旧请求不能再次处理，不制造等待人工处理的新请求

#### Scenario: 即时通过通知失败回滚

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskAutomaticApprovalNotificationTest.java::selfReviewAtomicEvents
- Assertion scope: 计划断言：创建、实际编辑或重新提交连同通知整体回滚，不保留已变更业务或半条结果

#### Scenario: 最高层本人验收即时完成

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskAutomaticApprovalNotificationTest.java::selfReviewAtomicEvents
- Assertion scope: 计划断言：同事务生成一条 `TASK_CLOSED` 自动结果，向当前负责人与有效关联人中可查看者投递，不生成 `TASK_CLOSE_REQUESTED`；旧开放请求失效，失败整体回滚

#### Scenario: 最高层实际编辑待审核任务即时通过

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskAutomaticApprovalNotificationTest.java::selfReviewAtomicEvents
- Assertion scope: 计划断言：原子发布一次 `TASK_REVIEW_APPROVED` 自动结果并失效旧请求；不是当前审核人时保持待审核

#### Scenario: 非负责人审核人不能编辑触发自审

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskAutomaticApprovalNotificationTest.java::nonOwnerReviewerCannotEdit
- Assertion scope: 计划断言：返回 `FORBIDDEN`，内容、状态、轮次和通知均不改变；只能通过审核动作接受或驳回，不以审核身份取得编辑权或触发自审

#### Scenario: 顺延不产生自审结果

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskAutomaticApprovalNotificationTest.java::selfReviewAtomicEvents
- Assertion scope: 计划断言：不产生审核通过/驳回/完成结果，不新建轮次，只刷新现有事件收件资格

### Requirement: 接收规则复用权威权限与关系事实

#### Scenario: 权限规则变化与候选完整性

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::candidateRulesReuseAuthoritativeFacts
- Assertion scope: 计划断言：新事件与刷新按当前判断投递，不被通知层复制的角色名单覆盖；历史事件保留读态，归档不补投

#### Scenario: 四类事件分别细筛且不扩大查看权

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationServiceTest.java::twoStageEventCandidateMatrix
- Assertion scope: 计划断言：先逐人执行对应资源的纯查看权限判断；通过者再按表中规则建立请求、结果、任务评论或日志评论收件集合，评论去重并排除本次作者，结果保留自审负责人本人；仅有查看权者不因可见收到全部事件，失权/离职候选不进入集合，历史创建人不凭历史身份成为任务结果候选，日志评论不套用任务负责人候选
- Coverage note: 计划方法，尚未实现；四类事件参数化覆盖审核人、负责人、关联人、评论者与旁观者；共享权限先于细筛，评论排除作者，结果保留自审本人。

### Requirement: 同一请求的处理结果对全部收件人共享

#### Scenario: 两名审核人并发提交

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::sameReviewerConcurrentResolutionOnce
- Assertion scope: 计划断言：只有当前唯一审核人的合法请求能提交，旧审核人按当前资格拒绝；同一审核人重复并发处理也至多成功一次，不重复结案或产生矛盾结果，失败请求不增加通知读取资格
- Coverage note: 计划方法，尚未实现；同一审核人并发相反决策仅一项提交，结果原子一致，冲突不增加通知资格。

#### Scenario: 从普通任务入口处理

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::taskEntryProcessingDoesNotBypassInboxEligibility
- Assertion scope: 计划断言：该轮请求保存真实处理人、时间及结果，按现行两步模式刷新相关事件收件关系；通知列表和详情仍需本人有效关系，不因任务处理资格产生单独读取旁路
- Coverage note: 计划方法，尚未实现；普通任务入口处理与关系修正按现行合同执行，处理能力不产生通知旁路，不补造历史处理事实。

### Requirement: 通知访问统一校验资源权限与本人有效收件关系

#### Scenario: 无关系即不显示

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::activeRecipientListDetailParity
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationInboxContractTest.java::inactiveHistoryNotInCurrentInbox
- Assertion scope: 计划断言：列表不含该通知；知道通知标识也不能读取其详情或标为已读，不以目标权限代替收件关系

#### Scenario: 稳定分页和默认顺序

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::activeRecipientListDetailParity
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationInboxContractTest.java::inactiveHistoryNotInCurrentInbox
- Assertion scope: 计划断言：按通知标识倒序稳定排列，分页 total 与列表使用相同的有效收件谓词，处理状态不改变默认排序

### Requirement: 每人已读独立且未读统计不排除已处理

#### Scenario: 甲处理但乙未读

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::unreadOnlyActiveUnread
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::markReadIdempotentAndProcessedUnread
- Assertion scope: 计划断言：乙仍有未读计数；甲的处理不会替乙清除红点或写入已读时间

#### Scenario: 已处理但资格仍有效仍计未读

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::unreadOnlyActiveUnread
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::markReadIdempotentAndProcessedUnread
- Assertion scope: 计划断言：该通知继续计入未读与 UNREAD 集合，不因处理状态自动失效或自动标读

#### Scenario: 详情成功后标已读

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::unreadOnlyActiveUnread
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::markReadIdempotentAndProcessedUnread
- Assertion scope: 计划断言：仅本人首次已读时间写入，重复提交不再次减数；详情或写入失败时保留真实未读状态

#### Scenario: 已建立未读快照的并发标读

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::unreadOnlyActiveUnread
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::markReadIdempotentAndProcessedUnread
- Assertion scope: 计划断言：两次返回同一个非空首次已读时间，后者未读数反映已提交读态；其他收件人的读态保持独立，不返回更新前快照中的空时间

### Requirement: 公共发布与业务变更原子且去重

#### Scenario: 通知写入失败

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::publishAtomicAndRefreshExistingEvent
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationServiceTest.java::sameEventIdempotentRecipientRefresh
- Assertion scope: 计划断言：整次事务回滚，任务、请求结案、结果事件和关系均不留下半成功记录

#### Scenario: 重试已存在事件

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::publishAtomicAndRefreshExistingEvent
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationServiceTest.java::sameEventIdempotentRecipientRefresh
- Assertion scope: 计划断言：返回原事件，按当前规则补齐新合格者的缺失关系，不再合格者退出当前可见集合但历史行不改；不重复关系、不重置读态/个人删除/处理结果、不改变原发生时间

### Requirement: 查看型通知沿用原子发布和当前目标权限

#### Scenario: 日志或评论不可用与失权

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::viewEventReplayRefresh
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationJournalMaskingMysqlTest.java::viewEventMaskingAndReplay
- Assertion scope: 计划断言：历史关系行与读态保留，当前资源权限或事件条件不通过而退出列表/详情入口；详情与标读按同一权限条件拒绝，不返回通知详情、读态或目标内容

- Coverage note: 计划方法与本轮修正规则对应，尚未实现；实现时核对完整前置与断言。

### Requirement: 通知组合筛选在分页前执行

#### Scenario: 未读与评论跨页组合

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::filterBeforePagingWithActivePredicate
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::activeFilterTotalAndUnread
- Assertion scope: 计划断言：只返回本人当前有效、未读的评论，total/last 为该交集，重复时间仍按 id 倒序，无漏项或其他收件人内容

#### Scenario: 当前处理权被撤销

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::filterBeforePagingWithActivePredicate
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::activeFilterTotalAndUnread
- Assertion scope: 计划断言：当前权限或事件细筛不通过的通知退出 ALL/UNREAD/PENDING 及未读计数；历史行与 readAt 保留，不写资格字段、不自动减少历史处理记录；若仅请求已处理但收件资格未变，仍保留当前可见关系与读态

### Requirement: 通知采用请求式权限与收件关系模型

#### Scenario: 没有有效收件关系不能请求读取

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::requestRequiresCurrentRecipientRelation
- Assertion scope: 计划断言：既有通知接口的列表、total 和未读均排除该条，详情与标读拒绝；不因请求而建立或恢复关系，不返回脱敏详情或历史读态
- Coverage note: 计划方法，尚未实现；参数化覆盖无关系、个人删除；各集合和单项一致，请求前后关系行及读态不变。

#### Scenario: 资源失权时历史关系不提供回退

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::resourceDenialHasNoMaskedDetailFallback
- Assertion scope: 计划断言：第一阶段即排除该用户，不以事件候选、旧收件行、通知快照或缓存恢复详情；列表、total、未读、详情和标读结果一致，查询不改写关系与读态
- Coverage note: 计划方法，尚未实现；任务与日志保留旧关系但撤销查看权；不返回成功脱敏详情、读态或快照内容，查询无副作用。

#### Scenario: 查看通过后仍须事件细筛

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::visibleResourceStillRequiresEventCandidate
- Assertion scope: 计划断言：第二阶段排除该请求通知，历史关系不放行，列表、total、未读、详情和标读均不可见；同一人作为有效关联人仍可依结果或评论事件的各自候选规则读取对应通知
- Coverage note: 计划方法，尚未实现；保持资源可见和有效关联，撤销审核资格；请求通知不可见，结果和评论按各自候选仍可见。

#### Scenario: 归档后历史有效未读关系仍不进入查询集合

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::archivedUnreadRelationsExcludedWithoutWrites
- Assertion scope: 计划断言：普通任务 getter 无法取得目标，以上列表与计数均排除该通知，详情和标读拒绝；不调用管理员归档 getter，不新增事件或刷新收件关系，原关系、`readAt`、个人删除及共享处理结果全部不变
- Coverage note: 计划方法，尚未实现；预置审核及评论有效未读关系后归档；验收 ALL/UNREAD/PENDING、total、未读数、详情和标读，比较数据库快照保证关系、读态与处理字段不变，不调用归档 getter。

### Requirement: 人事与任务变化刷新收件关系并保留读态

#### Scenario: 人事变化新增合格收件人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::deliveryActiveIntersection
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationInboxContractTest.java::refreshInboxWithoutReset
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::journalPersonnelChangesRefreshRecipients
- Assertion scope: 计划断言：该任务相关既有通知按事件类型为其增补收件关系，已读与处理状态不被重置

#### Scenario: 任务变化刷新关联通知

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::deliveryActiveIntersection
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationInboxContractTest.java::refreshInboxWithoutReset
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::journalPersonnelChangesRefreshRecipients
- Assertion scope: 计划断言：相关通知的当前可见收件集合按当前事实和事件类型有增有减，新合格者补齐缺失关系，不再合格者在请求时排除；重复触发不产生重复关系

#### Scenario: 旧审核人移出有效集合

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::deliveryActiveIntersection
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationInboxContractTest.java::refreshInboxWithoutReset
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::journalPersonnelChangesRefreshRecipients
- Assertion scope: 计划断言：其当前请求事件细筛不通过，不再出现在列表、未读与处理入口；历史关系行、`readAt`、个人删除及处理结果不改写

#### Scenario: 负责人顺延切换现有请求收件资格

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::deliveryActiveIntersection
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationInboxContractTest.java::refreshInboxWithoutReset
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::journalPersonnelChangesRefreshRecipients
- Assertion scope: 计划断言：同一开放请求按当前查看和当前唯一审核人筛选，新审核人未个人删除时获有效关系，旧审核人退出；不新建审核轮次、不改状态、不因新审核人同时是关联人而自动处理

#### Scenario: 通知交集条件逐项生效

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::deliveryActiveIntersection
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationInboxContractTest.java::refreshInboxWithoutReset
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::journalPersonnelChangesRefreshRecipients
- Assertion scope: 计划断言：该用户不进入当前可见集合；只有查看、事件候选、在职和本人存在且未删除的关系同时满足才可请求读取，不写入派生资格状态

#### Scenario: 个人删除不被刷新复活

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::deliveryActiveIntersection
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationInboxContractTest.java::refreshInboxWithoutReset
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::journalPersonnelChangesRefreshRecipients
- Assertion scope: 计划断言：`deletedAt` 保留，不因重新具备资格而恢复可见；其他收件人不受影响

#### Scenario: 幂等重放

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::deliveryActiveIntersection
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationInboxContractTest.java::refreshInboxWithoutReset
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::journalPersonnelChangesRefreshRecipients
- Assertion scope: 计划断言：每个通知与用户至多一条关系，当前可见集合按同一权限与事件规则幂等收敛，不改变已读时间、个人删除或结案结果

#### Scenario: 归档免补投

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::deliveryActiveIntersection
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationInboxContractTest.java::refreshInboxWithoutReset
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::journalPersonnelChangesRefreshRecipients
- Assertion scope: 计划断言：归档不触发新通知或历史补投，不触发普通负责人顺延；所有人读取既有通知均沿用资源查看与事件候选判断，不额外返回归档通知脱敏详情

#### Scenario: 日志作者和评论者人事变化刷新收件关系

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::deliveryActiveIntersection
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationInboxContractTest.java::refreshInboxWithoutReset
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::journalPersonnelChangesRefreshRecipients
- Assertion scope: 计划断言：按日志当前查看、事件候选、在职与未个人删除重算收件关系，有增有减且保留读态、个人删除与共享处理历史；不新增事件或轮次，不修改同号任务，不对日志执行任务负责人顺延或部门锚点授权

### Requirement: 归档不触发通知且访问沿用现有权限

#### Scenario: 归档后不产生新通知

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::archiveNoRefreshAndNoBackfill
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationInboxContractTest.java::archiveInboxReadOnly
- Assertion scope: 计划断言：不调用该任务的通知刷新，不新建事件、轮次或收件投递，不伪造结案；原通知、收件关系与读态保持不变；读取走普通资源查看，不借用归档 getter 放行

- Coverage note: 计划方法与本轮修正规则对应，尚未实现；实现时核对完整前置与断言。

#### Scenario: 归档通知不增加权限例外

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::archiveNoRefreshAndNoBackfill
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationInboxContractTest.java::archiveInboxReadOnly
- Assertion scope: 计划断言：均按当前资源查看权限与事件候选范围判断；不满足则拒绝，既有关系和读态保留但不额外返回中性详情或本人读态

- Coverage note: 计划方法与本轮修正规则对应，尚未实现；实现时核对完整前置与断言。

### Requirement: 当前有效收件集合与单项访问一致

#### Scenario: 集合与单项一致

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::listDetailDeliveryActiveParity
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::readNotificationWithoutReviewEligibility
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::readProcessAuthorizationSeparation
- Assertion scope: 计划断言：只有当前有效关系同时出现在列表并允许读取详情；集合 total、详情与标读资格一致，未读额外按 `readAt` 统计；处理入口另按开放轮次与当前审核资格判断

#### Scenario: 旧收件关系不放行

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::listDetailDeliveryActiveParity
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::readNotificationWithoutReviewEligibility
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::readProcessAuthorizationSeparation
- Assertion scope: 计划断言：详情、标读和处理入口按现有权限拒绝，不凭历史行恢复当前资格，也不另提供脱敏详情

#### Scenario: 个人删除不复活且单项仍拒

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::listDetailDeliveryActiveParity
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::readNotificationWithoutReviewEligibility
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::readProcessAuthorizationSeparation
- Assertion scope: 计划断言：列表与详情均不恢复，`deletedAt` 保持；其他有效收件人与共享处理结果不变

#### Scenario: 任务和日志同号不混用

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::listDetailDeliveryActiveParity
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::readNotificationWithoutReviewEligibility
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::readProcessAuthorizationSeparation
- Assertion scope: 计划断言：以 targetType + targetId + 本人关系匹配，另一类不因同号或旧缓存放行

#### Scenario: 结果与日志通知读取不要求审核资格

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::listDetailDeliveryActiveParity
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::readNotificationWithoutReviewEligibility
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::readProcessAuthorizationSeparation
- Assertion scope: 计划断言：允许列表、详情与标读，未读只按本人 `readAt` 计算；不得仅因无审核资格拒绝读取，也不得因此获得处理开放请求的资格

## standard--backend-data-model-common

### Requirement: 通知收件关系保留历史且资格按当前事实派生

#### Scenario: 资格失效保留历史

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMigrationMysqlTest.java::deliveryActiveHistoryConstraint
- Assertion scope: 计划断言：其历史关系、`readAt` 与个人 `deletedAt` 不变，当前请求按资源权限或事件细筛排除该关系，不另写资格字段

#### Scenario: 资格恢复不复活个人删除

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMigrationMysqlTest.java::deliveryActiveHistoryConstraint
- Assertion scope: 计划断言：个人 `deletedAt` 保留，该关系不重新进入当前可见集合；不得清空删除时间或另插重复关系绕过个人删除
