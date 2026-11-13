# standard--backend-server-foundation Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 分层目录结构

#### Scenario: 目录层级符合约定

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/BackendFoundationContractPlanTest.java::test_目录层级符合约定`
- Assertion scope: 计划验证`controller`、`services`、`repositories`、`schema`、`requests`、`tests` 位于同一层级之下。
- Coverage note: 测试位置为计划项，尚未创建或确认；尚无已核对的断言。

#### Scenario: 构建工具能定位源码

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/BackendFoundationContractPlanTest.java::test_构建工具能定位源码`
- Assertion scope: 计划验证主源码与测试源码均被正确编译，不出现「找不到源文件」或「测试未被发现」的错误。
- Coverage note: 测试位置为计划项，尚未创建或确认；尚无已核对的断言。

#### Scenario: 分层职责清晰

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/BackendFoundationContractPlanTest.java::test_分层职责清晰`
- Assertion scope: 计划验证`controller` 只负责请求接入与响应组装，`services` 承载业务逻辑，`repositories` 只负责数据访问。
- Coverage note: 测试位置为计划项，尚未创建或确认；尚无已核对的断言。

### Requirement: 服务层分为门面与模块

#### Scenario: 门面是 controller 的唯一入口

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/BackendFoundationContractPlanTest.java::test_门面是_controller_的唯一入口`
- Assertion scope: 计划验证它只调用 `Service`，不直接调用 `Module` 或 `repositories`。
- Coverage note: 测试位置为计划项，尚未创建或确认；尚无已核对的断言。

#### Scenario: 拆分后对外行为不变

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/BackendFoundationContractPlanTest.java::test_拆分后对外行为不变`
- Assertion scope: 计划验证其对外方法签名与行为不变，`controller` 无需改动。
- Coverage note: 测试位置为计划项，尚未创建或确认；尚无已核对的断言。

#### Scenario: 事务边界在门面

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/BackendFoundationContractPlanTest.java::test_事务边界在门面`
- Assertion scope: 计划验证它标在 `Service` 的公开方法上，`Module` 不自行开启事务。
- Coverage note: 测试位置为计划项，尚未创建或确认；尚无已核对的断言。

### Requirement: 跨领域调用走实现层

#### Scenario: 调用已拆分的领域

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/BackendFoundationContractPlanTest.java::test_调用已拆分的领域`
- Assertion scope: 计划验证它注入并调用对方的 `Module`。
- Coverage note: 测试位置为计划项，尚未创建或确认；尚无已核对的断言。

#### Scenario: 调用未拆分的领域

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/BackendFoundationContractPlanTest.java::test_调用未拆分的领域`
- Assertion scope: 计划验证它注入并调用对方的 `Service`（该领域没有 `Module`）。
- Coverage note: 测试位置为计划项，尚未创建或确认；尚无已核对的断言。

### Requirement: 统一响应体

#### Scenario: 成功响应

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/ApiResponseTest.java::okCarriesDataAndNoError`
  - [ ] `pandora_server/src/com/pandora/server/tests/BackendFoundationContractPlanTest.java::test_成功响应`
- Assertion scope: 已确认：ApiResponse 成功时 success 为真、data 为 payload、error 为空；HTTP 层状态尚待验证。 计划验证响应体为统一结构，数据位于约定的数据字段中。
- Coverage note: 其余测试位置为计划项，尚未创建或确认；未覆盖部分仍需检查。

#### Scenario: 失败响应

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/ApiResponseTest.java::failCarriesErrorAndNoData`
  - [X] `pandora_server/src/com/pandora/server/tests/ApiResponseTest.java::successAndFailureAreIsomorphic`
  - [ ] `pandora_server/src/com/pandora/server/tests/BackendFoundationContractPlanTest.java::test_失败响应`
- Assertion scope: 已确认：失败响应对象含错误且 data 为空，成功和失败使用同一类型；HTTP 状态语义需另行核对。 计划验证响应体为统一结构且与成功响应同构，错误信息位于约定的错误字段中，同时 HTTP 状态码语义正确。
- Coverage note: 其余测试位置为计划项，尚未创建或确认；未覆盖部分仍需检查。

### Requirement: 全局异常处理

#### Scenario: 未预期异常

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/GlobalExceptionHandlerTest.java::unexpectedExceptionIsWrappedAndSanitized`
  - [ ] `pandora_server/src/com/pandora/server/tests/BackendFoundationContractPlanTest.java::test_未预期异常`
- Assertion scope: 已确认：HTTP 500 的统一错误码及响应中不包含内部异常和类名；服务端完整堆栈日志未断言。 计划验证返回统一结构的失败响应，响应体中不含堆栈或异常类名，且服务端日志中记录了完整堆栈。
- Coverage note: 其余测试位置为计划项，尚未创建或确认；未覆盖部分仍需检查。

#### Scenario: 请求参数校验失败

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/GlobalExceptionHandlerTest.java::missingAndMalformedQueryParametersIdentifyTheirField`
  - [X] `pandora_server/src/com/pandora/server/tests/GlobalExceptionHandlerTest.java::malformedBodyDoesNotExposeParserDetails`
  - [ ] `pandora_server/src/com/pandora/server/tests/BackendFoundationContractPlanTest.java::test_请求参数校验失败`
- Assertion scope: 已确认：缺失或格式错误的参数及错误请求体返回 400 与字段错误，响应不包含私有输入。 计划验证返回统一结构的失败响应，并指明校验失败的具体字段。
- Coverage note: 其余测试位置为计划项，尚未创建或确认；未覆盖部分仍需检查。

#### Scenario: 请求的资源不存在

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/BackendFoundationContractPlanTest.java::test_请求的资源不存在`
- Assertion scope: 计划验证返回统一结构的失败响应，HTTP 状态码为 404 语义，且不暴露内部路径或查询细节。
- Coverage note: 测试位置为计划项，尚未创建或确认；尚无已核对的断言。

### Requirement: 健康检查端点

#### Scenario: 服务与依赖均正常

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/BackendFoundationContractPlanTest.java::test_服务与依赖均正常`
- Assertion scope: 计划验证返回表示健康的状态。
- Coverage note: 测试位置为计划项，尚未创建或确认；尚无已核对的断言。

#### Scenario: 数据库不可用

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/BackendFoundationContractPlanTest.java::test_数据库不可用`
- Assertion scope: 计划验证返回表示不健康的状态，并指明是哪一个依赖不可用。
- Coverage note: 测试位置为计划项，尚未创建或确认；尚无已核对的断言。

### Requirement: 分环境配置

#### Scenario: 切换环境

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/BackendFoundationContractPlanTest.java::test_切换环境`
- Assertion scope: 计划验证加载对应环境的配置，且未被覆盖的公共配置依然生效。
- Coverage note: 测试位置为计划项，尚未创建或确认；尚无已核对的断言。

#### Scenario: 敏感信息不落版本库

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/BackendFoundationContractPlanTest.java::test_敏感信息不落版本库`
- Assertion scope: 计划验证不存在明文的数据库口令、密钥或其他凭据，此类值均来自环境变量。
- Coverage note: 测试位置为计划项，尚未创建或确认；尚无已核对的断言。

### Requirement: 业务失败按统一错误族映射

#### Scenario: 稳定错误码按错误族统一

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/BackendFoundationContractPlanTest.java::test_稳定错误码按错误族统一`
- Assertion scope: 计划验证使用该族的固定 code 和 HTTP 语义；各表补充触发条件与事务效果，不以中文族名代替响应 code。
- Coverage note: 测试位置为计划项，尚未创建或确认；尚无已核对的断言。

#### Scenario: 不存在与无权限区分

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/BackendFoundationContractPlanTest.java::test_不存在与无权限区分`
- Assertion scope: 计划验证前者返回不存在语义，后者返回无权限语义，两者的 code 不同。
- Coverage note: 测试位置为计划项，尚未创建或确认；尚无已核对的断言。

#### Scenario: 集合与详情判据一致

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/BackendFoundationContractPlanTest.java::test_集合与详情判据一致`
- Assertion scope: 计划验证两处对权限与存在性的结论一致，不因入口不同而改变语义。
- Coverage note: 测试位置为计划项，尚未创建或确认；尚无已核对的断言。

#### Scenario: 内部 AI 错误被区分

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/BackendFoundationContractPlanTest.java::test_内部_AI_错误被区分`
- Assertion scope: 计划验证返回可识别的内部依赖或 AI 失败 code，不把它伪装成校验失败或对象不存在。
- Coverage note: 测试位置为计划项，尚未创建或确认；尚无已核对的断言。

#### Scenario: 校验失败带字段

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/ApiResponseTest.java::failCanCarryFieldErrors`
  - [ ] `pandora_server/src/com/pandora/server/tests/BackendFoundationContractPlanTest.java::test_校验失败带字段`
- Assertion scope: 已确认：错误响应对象的 fields 包含具体字段与信息。 计划验证返回统一结构并指明校验失败的具体字段。
- Coverage note: 其余测试位置为计划项，尚未创建或确认；未覆盖部分仍需检查。

### Requirement: 请求判定按字段格式、基准资格、引用存在性排序

#### Scenario: 字段格式先于授权

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/BackendFoundationContractPlanTest.java::test_字段格式先于授权`
- Assertion scope: 计划验证返回 `VALIDATION_FAILED`（400）并指明缺失字段，不先返回 `FORBIDDEN`。
- Coverage note: 测试位置为计划项，尚未创建或确认；尚无已核对的断言。

#### Scenario: 基准资格先于引用存在性

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/BackendFoundationContractPlanTest.java::test_基准资格先于引用存在性`
- Assertion scope: 计划验证返回 `FORBIDDEN`，不返回 `NOT_FOUND`，也不读取或泄露该部门是否存在。
- Coverage note: 测试位置为计划项，尚未创建或确认；尚无已核对的断言。

#### Scenario: 无目标依赖授权后的引用校验

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/BackendFoundationContractPlanTest.java::test_无目标依赖授权后的引用校验`
- Assertion scope: 计划验证目标不存在返回 `NOT_FOUND`，目标存在但业务约束不满足返回 `VALIDATION_FAILED`，均不写入。
- Coverage note: 测试位置为计划项，尚未创建或确认；尚无已核对的断言。

### Requirement: 目标依赖授权只窄读且不借不存在放行

#### Scenario: 无基准资格不读目标

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/BackendFoundationContractPlanTest.java::test_无基准资格不读目标`
- Assertion scope: 计划验证返回 `FORBIDDEN`，不读取或泄露该团队是否存在。
- Coverage note: 测试位置为计划项，尚未创建或确认；尚无已核对的断言。

#### Scenario: 目标依赖授权无法建立

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/BackendFoundationContractPlanTest.java::test_目标依赖授权无法建立`
- Assertion scope: 计划验证返回 `FORBIDDEN`，不写入；缺失负责人事实不得被解释为授权通过。
- Coverage note: 测试位置为计划项，尚未创建或确认；尚无已核对的断言。

#### Scenario: 目标存在但负责人不符

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/BackendFoundationContractPlanTest.java::test_目标存在但负责人不符`
- Assertion scope: 计划验证返回 `FORBIDDEN`，不写入，也不以目标不存在替代该结论。
- Coverage note: 测试位置为计划项，尚未创建或确认；尚无已核对的断言。

### Requirement: 身份校验、权限判定与事务在服务层完成

#### Scenario: 控制器不判权限

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/BackendFoundationContractPlanTest.java::test_控制器不判权限`
- Assertion scope: 计划验证它调用服务层方法，自身不含资源权限分支。
- Coverage note: 测试位置为计划项，尚未创建或确认；尚无已核对的断言。

#### Scenario: 事务在门面

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/BackendFoundationContractPlanTest.java::test_事务在门面`
- Assertion scope: 计划验证事务边界标在服务层的公开方法上。
- Coverage note: 测试位置为计划项，尚未创建或确认；尚无已核对的断言。

#### Scenario: 服务层不重复散列

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/BackendFoundationContractPlanTest.java::test_服务层不重复散列`
- Assertion scope: 计划验证它遵循 `backend--user` 的统一仓储转换入口约定，不自行叠加第二道散列。
- Coverage note: 测试位置为计划项，尚未创建或确认；尚无已核对的断言。
