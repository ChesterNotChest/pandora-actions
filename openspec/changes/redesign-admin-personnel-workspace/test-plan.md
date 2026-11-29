# Test Plan

本计划为实施待办；每个定位为拟新增或扩展的具体测试，未执行前不勾选。Assertion scope 列明输入与可观察结果；实施时逐个核对真实测试正文后才能确认映射。

## backend--user

### Requirement: 人员列表支持内容关键词搜索

#### Scenario: 姓名、登录名、电话分别命中
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/UserTableQueryMysqlTest.java::姓名登录名电话分别命中
- Assertion scope: 输入：同一个关键词分别只出现在一名人员的姓名、登录名或电话号码中。断言：三类人员都出现在结果中，任一字面命中即可。

#### Scenario: 同一人员多字段命中只返回一次
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/UserTableQueryMysqlTest.java::同一人员多字段命中只返回一次
- Assertion scope: 输入：同一人员的姓名和登录名都包含关键词。断言：该人员按 `userId` 去重后只出现一次。

#### Scenario: 关键词与状态和权限 AND
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/UserTableQueryMysqlTest.java::关键词与状态和权限AND
- Assertion scope: 输入：请求同时给出关键词与状态，或操作者没有用户查看权限。断言：只返回同时满足状态与权限条件的人员；无查看权限时按既有权限失败处理，不从搜索接口泄露对象。

#### Scenario: 分页和 total 使用同一最终集合
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/UserTableQueryMysqlTest.java::分页和total使用同一最终集合
- Assertion scope: 输入：同一关键词匹配多个人员并分页读取。断言：各页按既有稳定排序且不重不漏，`total` 等于最终集合数量，而不是某个字段的命中次数。

#### Scenario: 空关键词不限制内容
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/UserTableQueryMysqlTest.java::空关键词不限制内容
- Assertion scope: 输入：`keyword` 缺省、为空串或仅含空白。断言：不施加内容限制，状态、权限与逻辑删除条件照常生效。

#### Scenario: 特殊字符按字面匹配
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/UserTableQueryMysqlTest.java::特殊字符按字面匹配
- Assertion scope: 输入：`keyword` 包含 `%`、`_` 等字符。断言：只有字段中真实包含该字面字符的人员命中，不展开为通配符或正则。

#### Scenario: 不搜索密码、散列、认证信息与职位枚举
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/UserTableQueryMysqlTest.java::不搜索密码散列认证信息与职位枚举
- Assertion scope: 输入：关键词只命中密码散列、令牌/认证信息或职位名，而姓名、登录名、电话均不含该词。断言：不返回任何人员，搜索字段不因这些未声明属性扩大。

### Requirement: 人员列表状态 ALL 使用统一查询

#### Scenario: 缺省仍只看在岗
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/UserTableQueryMysqlTest.java::缺省仍只看在岗
- Assertion scope: 输入：请求未给出 `status` 或给出空白。断言：按 `ENABLED` 读取，不因新增 `ALL` 改变既有默认。

#### Scenario: ALL 一次查询包含两种状态
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/UserTableQueryMysqlTest.java::ALL一次查询包含两种状态
- Assertion scope: 输入：请求 `status=ALL` 且同一关键词同时命中在岗与离职人员。断言：两类人员出现在同一分页结果中，按 `userId` 去重并统一排序，`total` 是该最终集合的数量。

#### Scenario: 非法状态被拒
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/UserTableQueryMysqlTest.java::非法状态被拒
- Assertion scope: 输入：请求 `status=ARCHIVED` 等未声明取值。断言：返回 `VALIDATION_FAILED` 并定位 `status`，不执行搜索、不返回部分结果。

### Requirement: 人员表格查询支持列筛选排序

#### Scenario: 组合过滤与稳定分页
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/UserTableQueryMysqlTest.java::组合过滤与稳定分页
- Assertion scope: 输入：同名同职位人员跨页，叠加列条件与 keyword 后按姓名排序。断言：结果为所有条件交集，页间不重不漏，count 同谓词且姓名同值按 userId 升序。

#### Scenario: 白名单与字面筛选
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/UserTableQueryMysqlTest.java::白名单与字面筛选
- Assertion scope: 输入：提交非法排序列、status 与 statuses 并存，或含百分号下划线的列筛选。断言：非法参数整次拒绝不拼 SQL；合法文本按字面处理，既有调用无新参仍 userId ASC。

## frontend--admin-personnel

### Requirement: 人员管理以列表形式呈现

#### Scenario: 列表形态
- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_workspace_test.dart::列表形态
- Assertion scope: 输入：管理员进入人员管理。断言：人员以左表右详情呈现，点击不同员工行替换右栏；MBTI 只在详情出现。

### Requirement: 人员表单登记身份证号邮箱与生日

#### Scenario: 只读推导生日
- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_workspace_test.dart::只读推导生日
- Assertion scope: 输入：管理员新建或编辑人员并填写合法身份证号。断言：表单显示推导生日，提交 payload 不包含 `birthday`，且没有独立日期控件。

#### Scenario: 留空提交
- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_workspace_test.dart::留空提交
- Assertion scope: 输入：邮箱留空、身份证号合法并提交。断言：请求成功，邮箱为空，请求不包含 `birthday` 或角色/归属，也没有可独立留空或清除的生日输入项。

#### Scenario: 不提交生日
- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_workspace_test.dart::不提交生日
- Assertion scope: 输入：管理员保存人员资料。断言：请求不携带 `birthday`，旧后端生日字段即使存在也不作为写入或展示依据。

#### Scenario: 列表不出现身份证号
- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_workspace_test.dart::列表不出现身份证号
- Assertion scope: 输入：打开人员列表。断言：列表行只有登录名、姓名、职位、电话与状态；MBTI 只在详情出现，不含身份证号；职位只读。

### Requirement: 人员页按用户上下文进入并刷新

#### Scenario: 从组织成员进入人员详情
- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_workspace_test.dart::从组织成员进入人员详情
- Assertion scope: 输入：组织页携带用户标识进入人员页。断言：人员页直接打开该用户详情，而不是默认选中列表首行。

#### Scenario: 返回刷新
- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_workspace_test.dart::返回刷新
- Assertion scope: 输入：从人员详情进入组织页维护后返回。断言：左表与右栏重新读取最新事实，保留当前所选员工、筛选与排序；此后仍能点击任意员工切换详情，不存在旧弹窗打开锁。

### Requirement: 表头排序与多列筛选共同作用

#### Scenario: 多个筛选驻留
- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_table_query_test.dart::多个筛选驻留
- Assertion scope: 输入：同时选择员工、在职、姓名包含顾，再切电话排序。断言：三项过滤继续共同生效；表头保留激活标识和已选值，total 与结果一致。

#### Scenario: 筛选空结果失败和字面字符
- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_table_query_test.dart::筛选空结果失败和字面字符
- Assertion scope: 输入：搜索或列筛选含百分号、下划线后为空或读取失败。断言：字符按字面；成功空结果与失败分开，失败可重试且条件保留，不筛当前页冒充完整结果。

#### Scenario: 每列排序循环和组合过滤
- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_table_query_test.dart::每列排序循环和组合过滤
- Assertion scope: 输入：依次对姓名、职位、登录名、电话、状态使用筛选和ASC→DESC→默认排序，同列选择两个职位或状态并叠加其它列。断言：五列均有可操作筛选及小三角；请求准确对应各列参数和三态排序，同列多选OR、跨列及搜索AND，切排序保留所有筛选，条件变化回第一页且total与服务端集合一致。

### Requirement: 上方动作与原字段编辑

#### Scenario: 资料原位切换与取消
- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_inline_edit_test.dart::资料原位切换与取消
- Assertion scope: 输入：点击资料编辑、填写后取消，再编辑保存。断言：仅合法可写字段原位置变化；取消恢复服务器事实；保存仍不提交生日、角色、部门、团队或密码。

#### Scenario: 输入边界不请求且动作靠上
- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_inline_edit_test.dart::输入边界不请求且动作靠上
- Assertion scope: 输入：姓名输入 33 码点、非法手机号或 129 码点邮箱后保存。断言：对应字段就近提示并阻止请求；资料编辑、管理合同插槽、密码和人事动作位于右栏上方。

### Requirement: 详情选择与跳转生命周期分离

#### Scenario: 三种返回后继续选人
- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_membership_router_flow_test.dart::三种返回后继续选人
- Assertion scope: 输入：从某员工详情进入组织页，分别用返回按钮、侧栏或浏览器返回，再点原员工和另一员工。断言：均正确显示相应右栏；不遗留浮层、防重标记或旧响应。

#### Scenario: 窄视口键盘与凭据保持
- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_workspace_test.dart::窄视口键盘与凭据保持
- Assertion scope: 输入：在窄窗、两倍字级下用键盘选行并新建人员或重置密码。断言：可滚动到达两栏内容及上方动作；一次性凭据流程仍独立，列不泄露身份证或密码。

### Requirement: 表顶常驻行与轻搜索布局

#### Scenario: 常驻同行和旧区块清退
- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_workspace_test.dart::常驻同行和旧区块清退
- Assertion scope: 输入：在1200、960、800宽及两倍字级查看多名根人员。断言：根人员同一行且溢出可横滚，轻搜索/加号同行，无旧筛选区、MBTI列或查看按钮。

#### Scenario: 查询输入上限不请求
- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_table_query_test.dart::查询输入上限不请求
- Assertion scope: 输入：分别输入搜索129、姓名33、登录名65、电话33码点并提交。断言：各字段旁提示上限，查询API调用次数不增加，已生效其它列过滤不清除。
