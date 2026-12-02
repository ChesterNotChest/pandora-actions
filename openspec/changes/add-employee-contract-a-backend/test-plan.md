# Test Plan

本计划为实施待办；每个定位为拟新增或扩展的具体测试，未执行前不勾选。Assertion scope 列明输入与可观察结果；实施时逐个核对真实测试正文后才能确认映射。

## backend--employee-contract

### Requirement: 合同事实日期与永久停用

#### Scenario: 固定与无固定期限入库
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractMysqlTest.java::固定与无固定期限入库
- Assertion scope: 输入：管理员提交有结束日期的固定合同和无结束日期的无固定合同。断言：分别保存真实 DATE 与可空结束；无派生状态列、无本地文件引用。

#### Scenario: 非法字段整单拒绝
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractMysqlTest.java::非法字段整单拒绝
- Assertion scope: 输入：缺附件、空编号、65 码点编号、反向期间或无固定期限带结束日期。断言：返回字段校验错误且不新增合同，上传对象保持未引用供清理。

#### Scenario: 停用末态与历史保留
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractMysqlTest.java::停用末态与历史保留
- Assertion scope: 输入：管理员停用任一未停用合同后日期跨越开始与结束，并重复停用。断言：一直为已停用，disabled_at 首次时刻不变；事实和附件保留，不能改回其它状态。

### Requirement: 统一纯函数派生状态

#### Scenario: 日期边界与开放结束
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractStatusTest.java::日期边界与开放结束
- Assertion scope: 输入：在开始前一天、开始当天、结束当天、次日及无固定期限远期读取。断言：依次未生效、生效中、生效中、已到期；无固定期限始终按开始及停用判定；无状态写入。

#### Scenario: 签订日期和时区不歧义
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractStatusTest.java::签订日期和时区不歧义
- Assertion scope: 输入：签订早于开始并在业务午夜两侧读取。断言：尚未开始仍未生效；只按 BusinessDate 的今天切换，不按浏览器日期或 UTC 日期误切。

### Requirement: 同员工未停用期间互斥

#### Scenario: 相交相邻与不同员工
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractMysqlTest.java::相交相邻与不同员工
- Assertion scope: 输入：同员工录入包含、交叉、同日端点及前合同结束次日开始的合同，并为另一员工录相同期间。断言：前三类冲突，次日相邻合法；不同员工不互相阻挡。

#### Scenario: 停用释放与无期限
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractMysqlTest.java::停用释放与无期限
- Assertion scope: 输入：停用原合同后录覆盖原日期的新合同，或在未停用无期限合同之后录新合同。断言：停用后允许且旧事实保留；未停用无期限仍阻挡后续重叠合同。

#### Scenario: 并发新增和停用
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractMysqlTest.java::并发新增和停用
- Assertion scope: 输入：两个重叠新增请求或停用与新增请求并发。断言：同员工锁串行判断，最多一个重叠合同成功；先停用则按最新事实放行，无部分写入。

### Requirement: 管理员专属受控附件

#### Scenario: 上传准入与提交前提
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::上传准入与提交前提
- Assertion scope: 输入：上传 20 MiB 和超一字节 PDF、伪装非 PDF，并用未完成或他人的上传凭据提交。断言：合法上限成功；超限或伪装文件拒绝，未确认/过期/换员工/换操作者凭据不创建合同。

#### Scenario: 角色与附件隔离
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::角色与附件隔离
- Assertion scope: 输入：员工、创始人、部门负责人或另一员工请求合同详情、提醒、上传与下载。断言：非管理员全部拒绝，不返回合同编号、Key、附件、天数或存在性；管理员读取指定合同的附件。

#### Scenario: 失败与未知提交不误删
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractOssTest.java::失败与未知提交不误删
- Assertion scope: 输入：上传确认但创建回滚、数据库提交结果不明或清理删除失败。断言：不留下已提交的无附件合同；只在确认无引用后清理对象，未知结果不删除可能已引用附件，原错误保持。

### Requirement: 到期提醒按页面人员批量读取

#### Scenario: 提醒边界和批量范围
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractMysqlTest.java::提醒边界和批量范围
- Assertion scope: 输入：读取剩余 31、30、1、0、负一天及未生效、已停用、无期限合同的本页员工。断言：仅 30、1、0 返回准确天数；结果只含本页合法员工且查询次数不随人数线性增加。

### Requirement: 全局默认合同与分页一致

#### Scenario: 默认合同不在历史第一页
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractMysqlTest.java::默认合同不在历史第一页
- Assertion scope: 输入：员工有多页历史和一个不在首屏的生效中合同，或只有未来合同及历史。断言：分别返回真正生效中合同、最早未来合同的 id；客户端可按 id 读取，不受当前页影响，total 和历史排序保持。

### Requirement: 上传幂等重试与有界孤儿清理

#### Scenario: 响应丢失后的同凭据重试
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractOssTest.java::响应丢失后的同凭据重试
- Assertion scope: 输入：创建已提交但响应丢失后用同receipt同字段重试，再改变编号重试。断言：首次重试返回相同主键且无重复合同；改字段409，原合同及对象保持。

#### Scenario: 凭据时效和身份绑定
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::凭据时效和身份绑定
- Assertion scope: 输入：使用过期、伪造签名、其它员工或其它管理员的receipt提交新合同。断言：均拒绝且无记录，不能通过任意Key或旧成功状态绕过。

#### Scenario: 清理宽限与引用保护
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractOssTest.java::清理宽限与引用保护
- Assertion scope: 输入：分别扫描宽限内无引用、宽限外无引用、有引用已停用、提交未知及删除失败对象。断言：仅确定过宽限且无引用者删除；其余保护或延后重试，历史附件不丢失。

### Requirement: 上传凭据密钥首次生成并持久复用

#### Scenario: 首次初始化与并发复用
- Test/check:
  - [ ] scripts/ci/tests/test_deployment_contract.py::EmployeeContractSigningKeyInitializationTests
- Assertion scope: 输入：隔离的环境配置缺少或留空密钥，两个初始化调用并发执行、随后重复初始化，另测已有合法密钥及非空非法配置。断言：实际执行共用初始化逻辑，仅生成一份32字节强随机密钥并保存复用；已有合法值及其它配置原样保留，文件访问权限受限，日志不含密钥，非法配置或无法保存时明确失败而不覆盖。测试执行实际初始化逻辑，不以源码字符串匹配代替。

#### Scenario: 重启及多实例验证原凭据
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractOssTest.java::持久密钥重启与跨实例验签
- Assertion scope: 输入：实例A使用已持久化密钥签发凭据，再销毁并重新建立附件组件，实例B独立读取同一配置，分别提交原凭据。断言：未过期且身份/内容合法时验签成功，不需要重新上传；过期、篡改及换操作者/员工仍拒绝，原到期时刻不变。

### Requirement: 历史附件命名不依赖上传临时名称

#### Scenario: 历史下载命名与内容
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::历史下载命名与内容
- Assertion scope: 输入：上传原文件名任意的PDF，提交带中文或分隔符编号后刷新并选择历史下载。断言：attachmentName和下载头使用同一安全规范名，内容与所选历史附件一致，无路径或响应头注入。

## backend--role-permission

### Requirement: 资源后缀覆盖八类资源

#### Scenario: 后缀取值
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractMysqlTest.java::后缀取值
- Assertion scope: 输入：解析任一权限实体。断言：其后缀属于既有八类或本规格新增矩阵明确登记的业务资源；`audt` 只用于操作审计查看。

#### Scenario: 既有后缀含义不变
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractMysqlTest.java::既有后缀含义不变
- Assertion scope: 输入：解析 `hie:edit:task`、`slf:edit:jrnl` 或任一既有权限实体。断言：仍分别表示任务增改、本人日志增改等原语义，不因新增 `audt` 改变。

#### Scenario: 审计后缀可解析
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractMysqlTest.java::审计后缀可解析
- Assertion scope: 输入：解析 `mng:view:audt`。断言：得到完全放行、查看、操作审计三段语义，并仅用于只读审计读取。

### Requirement: 劳动合同权限矩阵增量

#### Scenario: 劳动合同五职位矩阵
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractMysqlTest.java::劳动合同五职位矩阵
- Assertion scope: 输入：逐职位请求合同读取、上传、新增、下载、停用及提醒。断言：仅管理员允许；创始人不因客户管理能力取得劳动合同权，其它职位本人合同也拒绝。
