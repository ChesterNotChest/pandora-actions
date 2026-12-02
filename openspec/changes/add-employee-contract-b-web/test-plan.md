# Test Plan

本计划为实施待办；定位按现有测试正文/断言核对，复选框保持未勾，执行结果以 Jenkins 为准。Assertion scope 列明输入与可观察结果；实施时逐个核对真实测试正文后才能确认映射。

## frontend--admin-personnel

### Requirement: 劳动合同在员工右栏原位管理

#### Scenario: 合同与资料原位切换
- Test/check:
  - [ ] pandora_actions/test/admin/personnel/employee_contract_pane_test.dart::详情视图展示选中合同与历史表，可切回资料
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::命中提醒的员工行显示到期 chip；详情提供合同入口
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::返回资料保存并离开：创建成功后重查该员工提醒
- Assertion scope: 输入：从选中员工资料进入管理合同，选择历史后返回资料。断言：左栏搜索排序筛选及所选员工不变；历史事实附件对应所选行，不产生写请求。
- Coverage note: 现有用例覆盖页面进入合同窗格、窗格展示/返回回调、历史选择及返回后排序入口仍在；左栏筛选值和所选员工的完整状态未单独断言。

#### Scenario: 权限与空失败分开
- Test/check:
  - [ ] pandora_actions/test/admin/personnel/employee_contract_pane_test.dart::空历史显示暂无合同，提供新建入口
  - [ ] pandora_actions/test/admin/personnel/employee_contract_pane_test.dart::列表失败显示错误与重试，不把失败当空表
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::非管理员看不到任何写入口与合同入口，详情只读
  - [ ] pandora_actions/test/admin/personnel/employee_contract_reminder_test.dart::非管理员零请求
- Assertion scope: 输入：非管理员看同页，或管理员员工无合同、读取失败。断言：非管理员无合同入口/请求；成功无记录显示空状态，失败有可重试提示且不伪装无合同。
- Coverage note: 窗格用例验证空态与失败态分开；页面非管理员用例验证人员写入口与“管理合同”入口均不可见，并断言合同列表与提醒 repository 零请求。

### Requirement: 完整表单与附件成功后提交

#### Scenario: 静态校验和上传门槛
- Test/check:
  - [ ] pandora_actions/test/admin/personnel/employee_contract_pane_test.dart::新建表单：静态校验未过时提交不发请求，附件门槛独立
  - [ ] pandora_actions/test/admin/personnel/employee_contract_controller_test.dart::非 PDF、空文件、超 20MiB、坏文件头都被前置拒绝
  - [ ] pandora_actions/test/admin/personnel/employee_contract_controller_test.dart::静态校验覆盖 64 码点与 FIXED 结束日期
- Assertion scope: 输入：输入超限编号、缺必填、反向日期、无固定期限结束值或文件尚未上传成功。断言：字段旁就近提示且不调用创建；合法日期和成功凭据齐全后才可提交。

#### Scenario: 上传失败替换与迟到
- Test/check:
  - [ ] pandora_actions/test/admin/personnel/employee_contract_controller_test.dart::上传失败后凭据不落地，提交保持关闭
  - [ ] pandora_actions/test/admin/personnel/employee_contract_controller_test.dart::重新选择文件使旧上传响应失效
  - [ ] pandora_actions/test/admin/personnel/employee_contract_controller_test.dart::切员工保留各自草稿，列表重新加载
  - [ ] pandora_actions/test/admin/personnel/employee_contract_controller_test.dart::切员工后旧上传成功不得写入新员工
  - [ ] pandora_actions/test/admin/personnel/employee_contract_controller_test.dart::选择合法文件即自动上传，成功后 canSubmit 才打开
- Assertion scope: 输入：上传失败后重试，期间换文件或切员工，再收到旧上传成功。断言：草稿可恢复，旧响应被丢弃，不提交错误员工/文件；有效成功才解锁提交。
- Coverage note: 换文件迟到由“重新选择文件”用例按文件代数覆盖；切员工后的旧上传成功由“切员工后旧上传成功不得写入新员工”用例覆盖，切员工草稿保留由“切员工保留各自草稿”用例覆盖。

#### Scenario: 并发冲突和凭据过期
- Test/check:
  - [ ] pandora_actions/test/admin/personnel/employee_contract_controller_test.dart::服务器字段错误映射到对应输入
  - [ ] pandora_actions/test/admin/personnel/employee_contract_controller_test.dart::凭据过期时提交被拦截并要求重传，其它输入保留
  - [ ] pandora_actions/test/admin/personnel/employee_contract_controller_test.dart::服务端判定凭据过期时提交进入重传流程，不续用旧凭据
  - [ ] pandora_actions/test/api_admin/personnel/backend_employee_contract_repository_test.dart::端到端：选人→上传→冲突重试→创建→下载→停用→提醒→切人草稿
- Assertion scope: 输入：后端因合同重叠、过期凭据或网络结果不明拒绝创建。断言：显示实际原因，保留输入；重叠刷新历史，过期引导重传；未知结果先核对同一附件提交结果，不盲目重复创建。
- Coverage note: 端到端适配器用例覆盖 409 后保留同 receipt 重试并成功；服务器字段错误映射覆盖字段错误落到对应输入；本地/服务端过期分别覆盖清旧凭据并保留其它输入。

### Requirement: 停用下载和列表到期提示

#### Scenario: 到期边界与停用刷新
- Test/check:
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::返回资料保存并离开：创建成功后重查该员工提醒
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::切员工保存并离开：创建成功后共用写后提醒刷新
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::路由离开保存并离开：创建成功后共用写后提醒刷新
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::页面刷新自动核对服务端业务日并更新行提醒
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::服务端返回 0 天时人员行显示合同 0 天后到期
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::实际人员页停用先显示不可恢复确认，成功后行提醒消失
  - [ ] pandora_actions/test/admin/personnel/employee_contract_reminder_test.dart::写成功 refreshUser 作废在途响应并单查该员工
  - [ ] pandora_actions/test/admin/personnel/employee_contract_reminder_test.dart::refreshUser 补齐仍可见的在途员工，旧批晚返回不覆盖且不重查缓存
- Assertion scope: 输入：本页员工返回 30、1、0 或无提醒，停用该合同后刷新。断言：按返回显示准确文案，无提醒不占空提示位；停用后提示消失且历史可查，无恢复动作。
- Coverage note: 页面用例按服务端天数显示 30/5/3/1/29 与 0 天，并覆盖停用成功后的行提醒消失；31/负值的服务端排除由 A `reminderWindow`/`reminders` 覆盖。页面测试覆盖停用确认与调用，窗格测试覆盖历史选择与下载，不可恢复仅由确认文案断言。

#### Scenario: 下载按所选历史合同
- Test/check:
  - [ ] pandora_actions/test/admin/personnel/employee_contract_pane_test.dart::选择历史合同改变上方展示；下载按所选执行
  - [ ] pandora_actions/test/admin/personnel/employee_contract_controller_test.dart::下载按所选合同执行，返回受控附件
  - [ ] pandora_actions/test/admin/personnel/employee_contract_controller_test.dart::下载结果与所选合同不一致时报失败而非成功
- Assertion scope: 输入：先选历史行再点击下载，或下载时资格已变化。断言：下载请求绑定所选合同，失败不导向公开 OSS；失权收束，不泄露附件地址。

#### Scenario: 批量提醒失败与分页更新
- Test/check:
  - [ ] pandora_actions/test/admin/personnel/employee_contract_reminder_test.dart::去重、按上限截断并只查一次
  - [ ] pandora_actions/test/admin/personnel/employee_contract_reminder_test.dart::批次未变化时不重复请求
  - [ ] pandora_actions/test/admin/personnel/employee_contract_reminder_test.dart::超过 batchSize 时分批请求，每批不超过上限
  - [ ] pandora_actions/test/admin/personnel/employee_contract_reminder_test.dart::失败独立可重试
  - [ ] pandora_actions/test/admin/personnel/employee_contract_reminder_test.dart::分页增长只请求新增去重 id，结果按人员 id 保留
  - [ ] pandora_actions/test/admin/personnel/employee_contract_reminder_test.dart::重复同步同一批在途请求只发一次
  - [ ] pandora_actions/test/admin/personnel/employee_contract_reminder_test.dart::旧批迟到失败不覆盖新批成功状态
  - [ ] pandora_actions/test/admin/personnel/employee_contract_reminder_test.dart::两个业务日响应倒序到达不回退日期与旧数据
  - [ ] pandora_actions/test/admin/personnel/employee_contract_reminder_test.dart::翻页发现业务日变化后自动为仍显示员工补齐本日结果
  - [ ] pandora_actions/test/admin/personnel/employee_contract_reminder_test.dart::被新批取代的旧批释放旧 id，后续同步可补查仍显示员工
  - [ ] pandora_actions/test/admin/personnel/employee_contract_reminder_test.dart::释放旧批不能误删新批持有的同 id
  - [ ] pandora_actions/test/admin/personnel/employee_contract_reminder_test.dart::多 chunk 首批失败释放后续 id，重试补齐所有员工
  - [ ] pandora_actions/test/admin/personnel/employee_contract_reminder_test.dart::refreshUser 补齐仍可见的在途员工，旧批晚返回不覆盖且不重查缓存
  - [ ] pandora_actions/test/admin/personnel/employee_contract_reminder_test.dart::refreshUser 新批失败后 retry 仍补齐原可见员工
  - [ ] pandora_actions/test/admin/personnel/employee_contract_reminder_test.dart::非管理员零请求
  - [ ] pandora_actions/test/admin/personnel/employee_contract_reminder_test.dart::提醒查询失权回调通知宿主清合同，幂等不循环
- Assertion scope: 输入：管理员翻页或改筛选后本批最多100名员工需要提醒，提醒请求失败再重试且旧页迟到；另以非管理员打开人员表。断言：每批只请求一次且仅携带本批去重id，失败独立显示可重试状态且不阻塞人员表；旧批响应不覆盖新批，非管理员提醒零请求；31天、负天数和无结果不提示，0、1、30使用服务端天数，停用或新增后失效对应提醒。
- Coverage note: 本组用例覆盖批量去重/上限、失败重试、多 chunk 释放、旧批迟到成功或失败不覆盖、业务日倒序、翻页补齐、旧批所有权释放、`refreshUser` 补齐仍可见员工且缓存去重、失权回调与零请求；31/负值的服务端排除由 A `reminderWindow`/`reminders` 覆盖，B 对服务端返回天数原样渲染，0 天由页面 0 天用例显式显示。停用后的提醒失效由实际人员页停用成功用例覆盖。

### Requirement: 默认合同跨页及规范文件名

#### Scenario: 跨页默认与历史下载名
- Test/check:
  - [ ] pandora_actions/test/admin/personnel/employee_contract_controller_test.dart::默认合同跨页时按 id 读取详情
  - [ ] pandora_actions/test/admin/personnel/employee_contract_pane_test.dart::选择历史合同改变上方展示；下载按所选执行
  - [ ] pandora_actions/test/api_admin/personnel/backend_employee_contract_repository_test.dart::列表请求携带员工 id 与分页参数，并映射领域模型与全局默认合同
  - [ ] pandora_actions/test/api_admin/personnel/backend_employee_contract_repository_test.dart::下载读取服务端 downloadPath 的原始 PDF 字节；空内容报失败
  - [ ] pandora_actions/test/api_admin/personnel/backend_employee_contract_repository_test.dart::端到端：选人→上传→冲突重试→创建→下载→停用→提醒→切人草稿
- Assertion scope: 输入：默认生效中合同在第二页以后，首次进入并再选另一历史合同下载。断言：先按defaultContractId读取正确详情；切历史后显示/下载绑定该id及其attachmentName，左表状态不变。适配器断言page/size及员工/合同id准确传给生成客户端，defaultContractId和attachmentName原样映射，下载失败保留错误且不拼公开地址。
- Coverage note: 控制器用例验证默认合同不在当前页时按 id 读取详情；窗格用例验证选择历史后的上方展示与下载绑定；适配器用例验证 page/size、defaultContractId/attachmentName 映射、原始 PDF 字节及空内容失败；端到端用例串联选人→上传→409 同 receipt 重试→创建→历史下载→停用→提醒→切人草稿。
