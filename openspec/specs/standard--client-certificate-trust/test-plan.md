# standard--client-certificate-trust Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 系统信任的正常证书链照常通过

#### Scenario: 受信证书正常连接

- Test/check:
  - [X] `pandora_actions/test/core/api/certificate_transport_integration_test.dart::trusted certificate succeeds even when configured pin does not match`
- Assertion scope: 本地证书加入测试信任库后，即使固定主机和指纹都不匹配，TLS 连接仍成功并返回响应。
- Coverage note: 测试使用独立信任库模拟系统信任行为，未修改或检查实际系统信任库。

#### Scenario: 不受信且非固定证书被拒

- Test/check:
  - [X] `pandora_actions/test/core/api/certificate_transport_integration_test.dart::wrong pin rejects untrusted certificate without sending request`
  - [X] `pandora_actions/test/core/api/certificate_transport_integration_test.dart::unconfigured pin does not accept an untrusted certificate`
- Assertion scope: 使用本地自签 TLS 服务，固定值不匹配或未配置时请求失败，服务端未收到 HTTP 请求。

#### Scenario: 不存在一律放行的回调

- Test/check:
  - [X] `pandora_actions/test/core/api/certificate_transport_integration_test.dart::wrong pin rejects untrusted certificate without sending request`
  - [X] `pandora_actions/test/core/api/certificate_transport_integration_test.dart::wrong host does not grant fallback trust`
  - [X] `pandora_actions/test/core/api/certificate_transport_integration_test.dart::unconfigured pin does not accept an untrusted certificate`
- Assertion scope: 自签证书的错误指纹、错误主机和未配置固定值均不放行；传输实现中回调委托 CertificatePin 按主机、有效期和指纹判定。
- Coverage note: 握手测试覆盖代表性拒绝分支；回调实现的路径由源码核对。

#### Scenario: 握手成功由两侧责任共同成立

- Test/check:
  - [X] `pandora_actions/test/core/api/certificate_transport_integration_test.dart::self-signed certificate succeeds only for matching host and pin`
  - [X] `pandora_actions/test/core/api/certificate_transport_integration_test.dart::wrong pin rejects untrusted certificate without sending request`
  - [X] `pandora_actions/test/core/api/certificate_transport_integration_test.dart::server without a TLS handshake cannot establish a secure connection`
- Assertion scope: 可握手且证书匹配时请求成功；指纹不匹配或服务端不提供 TLS 握手时连接失败。
- Coverage note: 本地测试覆盖代表性客户端与服务端失败，不替代部署环境的证书校验。

### Requirement: 固定主机按证书指纹校验

#### Scenario: 指纹一致时放行

- Test/check:
  - [X] `pandora_actions/test/core/api/certificate_transport_integration_test.dart::self-signed certificate succeeds only for matching host and pin`
- Assertion scope: 本地自签 TLS 服务与固定主机和证书指纹匹配时握手成功并返回响应。

#### Scenario: 指纹不一致时拒绝

- Test/check:
  - [X] `pandora_actions/test/core/api/certificate_transport_integration_test.dart::wrong pin rejects untrusted certificate without sending request`
- Assertion scope: 本地自签 TLS 服务证书指纹不匹配时请求失败且服务端未收到 HTTP 请求。

#### Scenario: 主机不匹配不放行

- Test/check:
  - [X] `pandora_actions/test/core/api/certificate_transport_integration_test.dart::wrong host does not grant fallback trust`
- Assertion scope: 本地自签 TLS 服务不属于配置的固定主机时请求失败且服务端未收到 HTTP 请求。

### Requirement: 非固定主机不额外放行自签证书

#### Scenario: 非固定主机的自签证书被拒

- Test/check:
  - [X] `pandora_actions/test/core/api/certificate_transport_integration_test.dart::wrong host does not grant fallback trust`
- Assertion scope: 非固定主机的本地自签证书被拒，服务端未收到 HTTP 请求。

#### Scenario: 非固定主机的受信证书正常

- Test/check:
  - [X] `pandora_actions/test/core/api/certificate_transport_integration_test.dart::trusted certificate succeeds even when configured pin does not match`
- Assertion scope: 本地证书加入测试信任库后，即使固定主机和指纹都不匹配，TLS 连接仍成功并返回响应。
- Coverage note: 测试使用独立信任库模拟系统信任行为，未修改或检查实际系统信任库。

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
  - [X] `scripts/ci/tests/test_certificate_trust_check.py::CertificateTrustCheckTest.test_matching_certificate_succeeds`
- Assertion scope: 本地 TLS 服务返回匹配证书时，入口核对指纹、主机和有效期并返回成功码。

#### Scenario: 指纹不一致

- Test/check:
  - [X] `scripts/ci/tests/test_certificate_trust_check.py::CertificateTrustCheckTest.test_wrong_fingerprint_fails_with_rebuild_guidance`
- Assertion scope: 本地 TLS 证书指纹不匹配时入口返回 1，提示更新固定值并重新构建。

#### Scenario: 无法连接

- Test/check:
  - [X] `scripts/ci/tests/test_certificate_trust_check.py::CertificateTrustCheckTest.test_unreachable_has_distinct_failure`
- Assertion scope: 模拟连接失败时入口返回 2 并报告无法连接，与不一致的退出码区分。

#### Scenario: 有效期不符

- Test/check:
  - [X] `scripts/ci/tests/test_certificate_trust_check.py::CertificateTrustCheckTest.test_expired_certificate_fails_at_entrypoint`
- Assertion scope: 模拟证书过期时入口返回非零并提示核对固定值和重新构建。
