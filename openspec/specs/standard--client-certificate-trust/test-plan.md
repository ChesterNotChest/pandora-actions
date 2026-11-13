# standard--client-certificate-trust Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 系统信任的正常证书链照常通过

#### Scenario: 受信证书正常连接

- Test/check:
  - [ ] `pandora_actions/test/core/api/certificate_trust_integration_test.dart::受信证书正常连接`
- Assertion scope: 计划验证客户端照常完成握手，不额外要求其指纹命中固定值。
- Coverage note: 该测试位置为计划项，尚未创建或确认；尚无已核对的断言。

#### Scenario: 不受信且非固定证书被拒

- Test/check:
  - [ ] `pandora_actions/test/core/api/certificate_trust_integration_test.dart::不受信且非固定证书被拒`
- Assertion scope: 计划验证连接被拒绝，客户端不继续发送请求。
- Coverage note: 该测试位置为计划项，尚未创建或确认；尚无已核对的断言。

#### Scenario: 不存在一律放行的回调

- Test/check:
  - [ ] `pandora_actions/test/core/api/certificate_trust_integration_test.dart::不存在一律放行的回调`
- Assertion scope: 计划验证不存在对任意证书返回放行的证书校验回调。
- Coverage note: 该测试位置为计划项，尚未创建或确认；尚无已核对的断言。

#### Scenario: 握手成功由两侧责任共同成立

- Test/check:
  - [ ] `pandora_actions/test/core/api/certificate_trust_integration_test.dart::握手成功由两侧责任共同成立`
- Assertion scope: 计划验证握手成功；任一侧不满足时握手失败。
- Coverage note: 该测试位置为计划项，尚未创建或确认；尚无已核对的断言。

### Requirement: 固定主机按证书指纹校验

#### Scenario: 指纹一致时放行

- Test/check:
  - [X] `pandora_actions/test/core/api/certificate_pin_test.dart::matching host, exact DER fingerprint and validity are required`
- Assertion scope: 指纹与主机匹配且处于有效期时策略接受。
- Coverage note: 仅验证固定策略的返回值，未验证完整 TLS 握手和请求行为。

#### Scenario: 指纹不一致时拒绝

- Test/check:
  - [X] `pandora_actions/test/core/api/certificate_pin_test.dart::matching host, exact DER fingerprint and validity are required`
- Assertion scope: 证书 DER 指纹不匹配时策略拒绝。
- Coverage note: 仅验证固定策略的返回值，未验证完整 TLS 握手和请求行为。

#### Scenario: 主机不匹配不放行

- Test/check:
  - [X] `pandora_actions/test/core/api/certificate_pin_test.dart::matching host, exact DER fingerprint and validity are required`
- Assertion scope: 请求主机不匹配时策略拒绝。
- Coverage note: 仅验证固定策略的返回值，未验证完整 TLS 握手和请求行为。

### Requirement: 非固定主机不额外放行自签证书

#### Scenario: 非固定主机的自签证书被拒

- Test/check:
  - [X] `pandora_actions/test/core/api/certificate_pin_test.dart::matching host, exact DER fingerprint and validity are required`
- Assertion scope: 请求主机不匹配时策略拒绝回退。
- Coverage note: 仅验证固定策略的返回值，未验证完整 TLS 握手和请求行为。

#### Scenario: 非固定主机的受信证书正常

- Test/check:
  - [ ] `pandora_actions/test/core/api/certificate_trust_integration_test.dart::非固定主机的受信证书正常`
- Assertion scope: 计划验证连接照常成功。
- Coverage note: 该测试位置为计划项，尚未创建或确认；尚无已核对的断言。

### Requirement: Web 形态交由浏览器校验且不假称指纹固定

#### Scenario: Web 使用默认信任行为

- Test/check:
  - [ ] `pandora_actions/test/core/api/certificate_trust_integration_test.dart::Web 使用默认信任行为`
- Assertion scope: 计划验证不设置自定义证书校验，交由浏览器处理。
- Coverage note: 该测试位置为计划项，尚未创建或确认；尚无已核对的断言。

#### Scenario: 不把原生固定声称为 Web 已生效

- Test/check:
  - [ ] `pandora_actions/test/core/api/certificate_trust_integration_test.dart::不把原生固定声称为 Web 已生效`
- Assertion scope: 计划验证不声称指纹固定已在 Web 上生效。
- Coverage note: 该测试位置为计划项，尚未创建或确认；尚无已核对的断言。

### Requirement: 固定值随证书轮换联动发布

#### Scenario: 换证书须重新构建发布产物

- Test/check:
  - [ ] `pandora_actions/test/core/api/certificate_trust_integration_test.dart::换证书须重新构建发布产物`
- Assertion scope: 计划验证固定值被更新，且客户端产物被重新构建发布；未更新的客户端连不上，这是固定的固有代价。
- Coverage note: 该测试位置为计划项，尚未创建或确认；尚无已核对的断言。

#### Scenario: 不降级为明文或跳过校验

- Test/check:
  - [ ] `pandora_actions/test/core/api/certificate_trust_integration_test.dart::不降级为明文或跳过校验`
- Assertion scope: 计划验证连接失败并如实报告，不改为明文传输、不跳过校验。
- Coverage note: 该测试位置为计划项，尚未创建或确认；尚无已核对的断言。

### Requirement: 验证入口先比对指纹、主机与有效期

#### Scenario: 指纹一致

- Test/check:
  - [ ] `scripts/ci/tests/test_certificate_trust_check.py::test_指纹一致`
- Assertion scope: 计划验证入口报告一致并以成功码结束。
- Coverage note: 该测试位置为计划项，尚未创建或确认；尚无已核对的断言。

#### Scenario: 指纹不一致

- Test/check:
  - [ ] `scripts/ci/tests/test_certificate_trust_check.py::test_指纹不一致`
- Assertion scope: 计划验证入口报告不一致并以非零退出码结束，提示更新固定值并重新构建发布产物。
- Coverage note: 该测试位置为计划项，尚未创建或确认；尚无已核对的断言。

#### Scenario: 无法连接

- Test/check:
  - [ ] `scripts/ci/tests/test_certificate_trust_check.py::test_无法连接`
- Assertion scope: 计划验证入口以区别于「不一致」的失败结束，不报告为一致。
- Coverage note: 该测试位置为计划项，尚未创建或确认；尚无已核对的断言。

#### Scenario: 有效期不符

- Test/check:
  - [ ] `scripts/ci/tests/test_certificate_trust_check.py::test_有效期不符`
- Assertion scope: 计划验证入口不判定为一致。
- Coverage note: 该测试位置为计划项，尚未创建或确认；尚无已核对的断言。
