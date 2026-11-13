# standard--backend-api-contract Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 契约导出

#### Scenario: 导出契约

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/BackendApiContractPlanTest.java::test_导出契约`
- Assertion scope: 计划验证生成符合 OpenAPI 规范的契约文件，内容覆盖当前已实现的全部接口。
- Coverage note: 测试位置为计划项，尚未创建或确认；尚无已核对的断言。

#### Scenario: 契约变更可见

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/BackendApiContractPlanTest.java::test_契约变更可见`
- Assertion scope: 计划验证契约文件在版本控制中出现可见差异，接口变更可被评审。
- Coverage note: 测试位置为计划项，尚未创建或确认；尚无已核对的断言。

#### Scenario: 契约与服务端实现同源

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/BackendApiContractPlanTest.java::test_契约与服务端实现同源`
- Assertion scope: 计划验证契约内容由服务端实现直接派生，而非手工维护的第二份定义。
- Coverage note: 测试位置为计划项，尚未创建或确认；尚无已核对的断言。

#### Scenario: 端点与字段细节不重复维护

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/BackendApiContractPlanTest.java::test_端点与字段细节不重复维护`
- Assertion scope: 计划验证以提交的 OpenAPI 为唯一细节来源，规格只保留资源路径与分页的共同约定，不复制端点或字段清单。
- Coverage note: 测试位置为计划项，尚未创建或确认；尚无已核对的断言。

### Requirement: 对外集合资源路径使用英文复数

#### Scenario: 集合资源使用复数

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/BackendApiContractPlanTest.java::test_集合资源使用复数`
- Assertion scope: 计划验证其资源段为英文复数，例如 `/api/tasks`、`/api/teams/{teamId}/members`。
- Coverage note: 测试位置为计划项，尚未创建或确认；尚无已核对的断言。

#### Scenario: 非集合端点不套复数

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/BackendApiContractPlanTest.java::test_非集合端点不套复数`
- Assertion scope: 计划验证路径不因本条改成复数，也不为此新增改名工程。
- Coverage note: 测试位置为计划项，尚未创建或确认；尚无已核对的断言。

#### Scenario: 既有路径不批量重命名

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/BackendApiContractPlanTest.java::test_既有路径不批量重命名`
- Assertion scope: 计划验证不因本约定批量重命名；个别纠正按独立变更处理。
- Coverage note: 测试位置为计划项，尚未创建或确认；尚无已核对的断言。

### Requirement: 分页读取使用统一参数与结果

#### Scenario: 省略分页参数

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/BackendApiContractPlanTest.java::test_省略分页参数`
- Assertion scope: 计划验证按 page=0、size=20 读取，响应回显实际采用的 page 与 size。
- Coverage note: 测试位置为计划项，尚未创建或确认；尚无已核对的断言。

#### Scenario: 合法页大小边界

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/BackendApiContractPlanTest.java::test_合法页大小边界`
- Assertion scope: 计划验证按给定页大小读取，属于 1–100 的合法范围。
- Coverage note: 测试位置为计划项，尚未创建或确认；尚无已核对的断言。

#### Scenario: 分页结果字段

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/BackendApiContractPlanTest.java::test_分页结果字段`
- Assertion scope: 计划验证结果含 items、page、size、total、last；无匹配时 items 为空数组，last 显式表示当前页之后是否还有条目。
- Coverage note: 测试位置为计划项，尚未创建或确认；尚无已核对的断言。

#### Scenario: 非分页读取不新增分页

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/BackendApiContractPlanTest.java::test_非分页读取不新增分页`
- Assertion scope: 计划验证不因本条添加 page/size，也不改成分页结果。
- Coverage note: 测试位置为计划项，尚未创建或确认；尚无已核对的断言。

### Requirement: 时刻使用显式偏移输入与 UTC Z 毫秒输出

#### Scenario: 带偏移输入归一为 UTC

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/BackendApiContractPlanTest.java::test_带偏移输入归一为_UTC`
- Assertion scope: 计划验证服务端按同一瞬时接受，并在响应中输出 `2026-10-01T00:00:00.123Z`。
- Coverage note: 测试位置为计划项，尚未创建或确认；尚无已核对的断言。

#### Scenario: 缺少偏移被拒绝

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/BackendApiContractPlanTest.java::test_缺少偏移被拒绝`
- Assertion scope: 计划验证返回 `VALIDATION_FAILED` 并定位该字段，不按 JVM 或数据库会话时区猜测。
- Coverage note: 测试位置为计划项，尚未创建或确认；尚无已核对的断言。

#### Scenario: 响应统一为 UTC 毫秒

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/BackendApiContractPlanTest.java::test_响应统一为_UTC_毫秒`
- Assertion scope: 计划验证值以 `Z` 结尾且小数秒固定 3 位，不使用本地无偏移时间。
- Coverage note: 测试位置为计划项，尚未创建或确认；尚无已核对的断言。

#### Scenario: 日期字段不转时刻

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/BackendApiContractPlanTest.java::test_日期字段不转时刻`
- Assertion scope: 计划验证字段保持日期字符串，不附加时间或偏移。
- Coverage note: 测试位置为计划项，尚未创建或确认；尚无已核对的断言。

#### Scenario: 超过毫秒精度被拒绝

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/BackendApiContractPlanTest.java::test_超过毫秒精度被拒绝`
- Assertion scope: 计划验证返回 `VALIDATION_FAILED`，不静默截断为毫秒。
- Coverage note: 测试位置为计划项，尚未创建或确认；尚无已核对的断言。

### Requirement: 两端由契约生成 API 客户端

#### Scenario: 生成客户端

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/BackendApiContractPlanTest.java::test_生成客户端`
- Assertion scope: 计划验证产出一份与契约一致的 API 客户端代码，员工端与管理端共同引用。
- Coverage note: 测试位置为计划项，尚未创建或确认；尚无已核对的断言。

#### Scenario: 契约更新后未重新生成

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/BackendApiContractPlanTest.java::test_契约更新后未重新生成`
- Assertion scope: 计划验证两端的构建或契约校验失败，而非静默使用过期客户端。
- Coverage note: 测试位置为计划项，尚未创建或确认；尚无已核对的断言。

#### Scenario: 生成产物可重新生成

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/BackendApiContractPlanTest.java::test_生成产物可重新生成`
- Assertion scope: 计划验证得到等价结果，不存在只能手工维护的部分。
- Coverage note: 测试位置为计划项，尚未创建或确认；尚无已核对的断言。

### Requirement: 契约链路纳入持续集成

#### Scenario: 链路失败阻断构建

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/BackendApiContractPlanTest.java::test_链路失败阻断构建`
- Assertion scope: 计划验证持续集成任务失败，并给出可定位到具体原因的失败信息。
- Coverage note: 测试位置为计划项，尚未创建或确认；尚无已核对的断言。

#### Scenario: 骨架期链路完整

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/BackendApiContractPlanTest.java::test_骨架期链路完整`
- Assertion scope: 计划验证契约导出与客户端生成链路依然完整可用，不因端点稀少而跳过或降级。
- Coverage note: 测试位置为计划项，尚未创建或确认；尚无已核对的断言。

#### Scenario: 契约漂移被检出

- Test/check:
  - [X] `scripts/ci/tests/test_contract.py::ContractTest.test_real_contract_drift_rejected`
  - [ ] `pandora_server/src/com/pandora/server/tests/BackendApiContractPlanTest.java::test_契约漂移被检出`
- Assertion scope: 已确认：相同规范化契约通过比较，新增路径导致漂移错误；实际 CI 链路仍需确认。 计划验证持续集成任务失败，指出契约与实现不一致。
- Coverage note: 其余测试位置为计划项，尚未创建或确认；未覆盖部分仍需检查。

### Requirement: 生成工具链保持 SDK 一致

#### Scenario: PATH 中有另一份 Dart

- Test/check:
  - [X] `scripts/ci/tests/test_generate_clients.py::GenerateClientsTest.test_uses_same_sdk_dart_and_ignores_path_decoy`
  - [ ] `pandora_server/src/com/pandora/server/tests/BackendApiContractPlanTest.java::test_PATH_中有另一份_Dart`
- Assertion scope: 已确认：隔离环境中验证与 Flutter 同源的 Dart 被选用，忽略 PATH 中的替代程序。 计划验证生成器使用指定 Flutter SDK 自带的 Dart，依赖解析继续遵守锁文件。
- Coverage note: 其余测试位置为计划项，尚未创建或确认；未覆盖部分仍需检查。

#### Scenario: 缺少配对 Dart

- Test/check:
  - [X] `scripts/ci/tests/test_generate_clients.py::GenerateClientsTest.test_missing_paired_dart_fails_without_path_fallback`
  - [ ] `pandora_server/src/com/pandora/server/tests/BackendApiContractPlanTest.java::test_缺少配对_Dart`
- Assertion scope: 已确认：缺少配对 Dart 时脚本失败且不回退到 PATH 中的 Dart。 计划验证生成在修改客户端契约前失败，并给出所缺工具的定位信息。
- Coverage note: 其余测试位置为计划项，尚未创建或确认；未覆盖部分仍需检查。
