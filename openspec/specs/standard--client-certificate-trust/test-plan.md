# standard--client-certificate-trust Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 系统信任的正常证书链照常通过

#### Scenario: 受信证书正常连接

- Test/check:
  - [X] `pandora_actions/test/core/api/certificate_transport_integration_test.dart::trusted certificate succeeds even when configured pin does not match`
- Assertion scope: 本地自签证书加入测试信任库后，即使固定主机和指纹都不匹配，TLS 连接仍成功并返回 200 响应。
- Coverage note: 使用独立测试信任库模拟系统信任库，未修改或检查真实操作系统信任库。

#### Scenario: 不受信且非固定证书被拒

- Test/check:
  - [X] `pandora_actions/test/core/api/certificate_transport_integration_test.dart::wrong pin rejects untrusted certificate without sending request`
  - [X] `pandora_actions/test/core/api/certificate_transport_integration_test.dart::unconfigured pin does not accept an untrusted certificate`
- Assertion scope: 本地自签 TLS 服务在固定值错误或未配置时请求失败，且服务端没有收到 HTTP 请求。

#### Scenario: 不存在一律放行的回调

- Test/check:
  - [X] `pandora_actions/test/core/api/certificate_pin_test.dart::matching host, exact DER fingerprint and validity are required`
  - [X] scripts/ci/tests/test_client_certificate_trust.py::ClientCertificateTrustSourceTest.test_io_fallback_is_guarded_and_not_a_blanket_accept
- Assertion scope: 固定策略拒绝主机、DER 字节或有效期任一不匹配；传输实现只在 `pin.isConfigured` 为真时安装回调，回调委托 `pin.accepts`，源码中没有恒返回真的证书回调。
- Coverage note: 策略用例验证判定结果，源码用例验证接线；二者合起来不能替代对每个部署构建的二进制检查。

#### Scenario: 握手成功由两侧责任共同成立

- Test/check:
  - [X] `pandora_actions/test/core/api/certificate_transport_integration_test.dart::self-signed certificate succeeds only for matching host and pin`
  - [X] `pandora_actions/test/core/api/certificate_transport_integration_test.dart::server without a TLS handshake cannot establish a secure connection`
- Assertion scope: 本地服务端提供可握手证书且主机、指纹匹配时请求成功；服务端不提供 TLS 握手时客户端连接失败。
- Coverage note: 使用本地 TLS fixture，不代表部署环境的证书链或代理行为。

### Requirement: 固定主机按证书指纹校验

#### Scenario: 指纹一致时放行

- Test/check:
  - [X] `pandora_actions/test/core/api/certificate_transport_integration_test.dart::self-signed certificate succeeds only for matching host and pin`
- Assertion scope: 固定主机与证书 SHA-256 指纹匹配时，系统信任库拒绝的自签证书获准握手并返回响应。

#### Scenario: 指纹不一致时拒绝

- Test/check:
  - [X] `pandora_actions/test/core/api/certificate_transport_integration_test.dart::wrong pin rejects untrusted certificate without sending request`
- Assertion scope: 固定主机匹配但指纹不匹配时请求失败，服务端未收到 HTTP 请求。

#### Scenario: 主机不匹配不放行

- Test/check:
  - [X] `pandora_actions/test/core/api/certificate_transport_integration_test.dart::wrong host does not grant fallback trust`
  - [X] `pandora_actions/test/core/api/certificate_pin_test.dart::matching host, exact DER fingerprint and validity are required`
- Assertion scope: 自签证书的主机不在固定清单内时请求失败；固定策略对错误主机返回 false。

### Requirement: 非固定主机不额外放行自签证书

#### Scenario: 非固定主机的自签证书被拒

- Test/check:
  - [X] `pandora_actions/test/core/api/certificate_transport_integration_test.dart::wrong host does not grant fallback trust`
- Assertion scope: 非固定主机的本地自签证书被拒绝，服务端未收到 HTTP 请求。

#### Scenario: 非固定主机的受信证书正常

- Test/check:
  - [X] `pandora_actions/test/core/api/certificate_transport_integration_test.dart::trusted certificate succeeds even when configured pin does not match`
- Assertion scope: 证书由测试信任库验证通过时，即使固定主机和指纹都不匹配，连接仍成功。
- Coverage note: 测试信任库替代系统信任库；未覆盖真实非固定主机部署。

### Requirement: Web 形态交由浏览器校验且不假称指纹固定

#### Scenario: Web 使用默认信任行为

- Test/check:
  - [X] scripts/ci/tests/test_client_certificate_trust.py::ClientCertificateTrustSourceTest.test_web_transport_uses_browser_default_trust
- Assertion scope: 条件导出只在 `dart.library.io` 为真时选择原生传输；Web 默认实现直接返回 `http.Client()`，不引用 `CertificatePin`，也不设置 `badCertificateCallback`。
- Coverage note: 这是源码级分派检查，没有在真实浏览器中做 TLS 握手或证书错误验收。

#### Scenario: 不把原生固定声称为 Web 已生效

- Test/check:
  - [X] scripts/ci/tests/test_client_certificate_trust.py::ClientCertificateTrustSourceTest.test_readme_documents_native_pin_and_browser_trust
- Assertion scope: README 把固定限定为原生端的指定主机、匹配指纹、有效期内证书，并明确 Web 仍由浏览器处理信任；验证入口说明不替代客户端 TLS 校验。
- Coverage note: 只检查 README 的关键表述，不扫描全部文档或发布说明的措辞。

### Requirement: 固定值随证书轮换联动发布

#### Scenario: 换证书须重新构建发布产物

- Test/check:
  - [X] scripts/ci/tests/test_certificate_trust_check.py::CertificateTrustCheckTest.test_wrong_fingerprint_fails_with_rebuild_guidance
  - [ ] `manual release check: update PANDORA_TLS_PIN_SHA256, rebuild the APK, and verify an old build cannot connect`
- Assertion scope: 指纹不一致时验证入口返回 1，并提示更新固定值、重新构建发布客户端；人工检查计划覆盖更新固定值和重新发布 APK。
- Coverage note: 没有自动化测试覆盖发布流程、旧 APK 是否确实连不上，或构建期固定值是否进入产物；人工检查尚未执行。

#### Scenario: 不降级为明文或跳过校验

- Test/check:
  - [X] `pandora_actions/test/core/api/certificate_transport_integration_test.dart::wrong pin rejects untrusted certificate without sending request`
  - [X] `pandora_actions/test/core/api/certificate_transport_integration_test.dart::unconfigured pin does not accept an untrusted certificate`
- Assertion scope: 证书不匹配或未配置固定值时连接失败，且服务端没有收到 HTTP 请求，未观察到明文重试或跳过校验。
- Coverage note: 未审计所有调用路径是否存在静默重试；断言覆盖的是传输工厂的失败路径。

### Requirement: 验证入口先比对指纹、主机与有效期

#### Scenario: 指纹一致

- Test/check:
  - [X] scripts/ci/tests/test_certificate_trust_check.py::CertificateTrustCheckTest.test_matching_certificate_succeeds
- Assertion scope: 本地 TLS 服务返回匹配证书时，入口核对指纹、主机和有效期并返回 0。

#### Scenario: 指纹不一致

- Test/check:
  - [X] scripts/ci/tests/test_certificate_trust_check.py::CertificateTrustCheckTest.test_wrong_fingerprint_fails_with_rebuild_guidance
- Assertion scope: 本地 TLS 证书指纹不匹配时入口返回 1，并在 stderr 提示更新固定值并重新构建。
- Coverage note: 同一入口也覆盖主机不匹配（`test_wrong_host_fails_at_entrypoint`），但该用例属于主机比对，不重复列为本场景主证据。

#### Scenario: 无法连接

- Test/check:
  - [X] scripts/ci/tests/test_certificate_trust_check.py::CertificateTrustCheckTest.test_unreachable_has_distinct_failure
- Assertion scope: 模拟连接失败时入口返回 2 并报告无法连接，与指纹不一致的退出码 1 区分。

#### Scenario: 有效期不符

- Test/check:
  - [X] scripts/ci/tests/test_certificate_trust_check.py::CertificateTrustCheckTest.test_expired_certificate_fails_at_entrypoint
  - [X] scripts/ci/tests/test_certificate_trust_check.py::CertificateTrustCheckTest.test_not_yet_valid_certificate_fails_at_entrypoint
- Assertion scope: 证书已过期或尚未生效时入口返回 1，提示检查有效期与固定值并重新构建。
