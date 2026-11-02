# frontend--people-lookup Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 搜索与范围遵循来源权限

#### Scenario: 按业务范围查找

- Test/check:
  - [X] pandora_actions/test/shared/people_lookup_page_test.dart::逐级进入返回、限定候选去重、最底层点击人员不执行操作
  - [X] pandora_actions/test/shared/people_lookup_api_repository_test.dart::真实请求逐级加载部门团队成员，按业务候选范围过滤并按id去重
  - [X] pandora_actions/test/shared/people_lookup_page_test.dart::迟到搜索响应不能覆盖新查询，失败不冒充空结果并可重试
- Assertion scope: 页面测试覆盖逐级进入/返回、`allowedPersonIds` 过滤、同 id 去重、点击人员不发新请求；API 测试覆盖姓名/账号大小写不敏感搜索、范围交集、分页响应与缓存；页面测试覆盖迟到响应不覆盖和失败重试。
- Coverage note: 真实后端授权边界未做端到端；现有证据到客户端过滤和请求路径层。

### Requirement: 会话切换清理人员查找

#### Scenario: 换账号

- Test/check:
  - [X] pandora_actions/test/field/calendar/field_calendar_page_test.dart::视图正式入口人员查找打开PeopleLookupPage，人员行进入目标视图并保留查找层级；退出/换账号关闭且不显示旧数据
  - [X] pandora_actions/test/field/journal/journal_calendar_page_test.dart::日志正式入口唯一人员查找打开PeopleLookupPage，返回保留月份；退出/换账号关闭，不调用旧下级
- Assertion scope: 两个正式入口都确认打开共享 `PeopleLookupPage`、使用注入的只读 repository 和当前 SessionController；logout 后页面关闭、旧行不可见、repository 被 invalidate。
- Coverage note: 两用例只实际覆盖 logout，未单独构造 A→B 换账号；测试名中的“换账号”不能当作已执行分支。当前 view 入口传 controller，`FieldApp` 按会话重建；token 正常刷新不强制关闭。

## frontend--field-calendar

## Current Mapping

### Requirement: 共享人员层级查找

#### Scenario: 部门直属成员

- Test/check:
  - [X] pandora_actions/test/shared/people_lookup_page_test.dart::departmentDirectMembersRemainVisible
- Assertion scope: 部门“全部人员”仍含未加入团队直属成员，层级和去重不变。

#### Scenario: 其他人员

- Test/check:
  - [X] pandora_actions/test/shared/people_lookup_api_repository_test.dart::其他人员只包含管理员创始人及无有效部门人员，部门关系失败不冒充无部门
- Assertion scope: 计划断言根层其他人员只出现管理员、创始人及无有效部门关系人员；部门关系读取失败显示可重试错误，不返回错误的无部门集合。

#### Scenario: 多组织与同页去重

- Test/check:
  - [X] pandora_actions/test/shared/people_lookup_page_test.dart::逐级进入返回、限定候选去重、最底层点击人员不执行操作
  - [X] pandora_actions/test/shared/people_lookup_api_repository_test.dart::真实请求逐级加载部门团队成员，按业务候选范围过滤并按id去重
- Assertion scope: 页面测试确认同一列表重复 id 只显示一行、候选范围过滤、人员行点击不新增请求；API 测试确认成员摘要重复 `userId` 合并、`allowedPersonIds` 收窄候选。
- Coverage note: 同一人跨组织/团队的真实归属展示仍缺用例；同页去重已覆盖。

#### Scenario: 未提供人员点击回调

- Test/check:
  - [X] pandora_actions/test/shared/people_lookup_page_test.dart::withoutOnPersonTapPersonRowsRemainReadOnlyNoFakeSemantics
- Assertion scope: 人员行无 onTap/选中态/占位提示/虚假可点击语义；部门/团队导航正常。

#### Scenario: 提供人员点击回调

- Test/check:
  - [X] pandora_actions/test/shared/people_lookup_page_test.dart::onPersonTapFiresOnceWithLookupPerson
- Assertion scope: 点击人员行只回调一次，参数 id/姓名/账号/职位正确；不弹选择结果、不改组织、页面位置保留。

#### Scenario: 回调不是授权范围

- Test/check:
  - [X] pandora_actions/test/shared/people_lookup_page_test.dart::allowedPersonIdsOnlyNarrowsCandidatesNotAuthorizes
  - [X] pandora_actions/test/field/person_calendar/person_calendar_permission_test.dart::callbackPayloadAloneCannotAuthorizeTargetData
- Assertion scope: 组件只把 allowedPersonIds 当候选过滤且回调不带授权；目标页在服务端 403 时整页拒绝，两个断言合起来覆盖“候选收窄不授予数据权限”。


## 人员业务权限灰显（2026-11-02）

- `pandora_actions/test/shared/people_lookup_page_test.dart::deniedPeopleAreGrayAndDisabledWithoutDialog`：无权人员文字、头像和背景置灰，不显示锁或“无权限”文字；点击无回调、无弹窗，有权人员仍正常回调。
- `pandora_actions/test/shared/people_lookup_api_repository_test.dart::Business access empty success, forbidden, revocation and errors`：空任务/日志集合仍允许，任一种明确 403 灰显，重复加载重新核验，401/服务错误不冒充无权。
- `pandora_actions/test/api_field/task_detail_api_test.dart::审核资格遵循当前组织范围且刷新不缓存`：部门老总和团队长按当前负责组织显示审核资格，创始人不受组织限制。

个人资料仍按 `user.view` 完全放行，灰色仅表达日志/任务查询受限。相关测试与样例截图已通过，实际后端身份联调限制见 `docs/validation/department-tree-permissions-20261102.md`。
