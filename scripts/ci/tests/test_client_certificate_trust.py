"""Static checks for the browser/native certificate-trust split.

The runtime TLS behaviour is covered by certificate_transport_integration_test.dart.
These checks keep the conditional transport wiring and the documentation from
claiming native pinning on the Web.
"""
import re
import unittest
from pathlib import Path


ROOT = Path(__file__).resolve().parents[3]
ACTION = ROOT / "pandora_actions"


def source(relative):
    return (ACTION / relative).read_text(encoding="utf-8")


class ClientCertificateTrustSourceTest(unittest.TestCase):
    def test_web_transport_uses_browser_default_trust(self):
        conditional = source("lib/core/api/transport_client.dart")
        self.assertIn("if (dart.library.io) 'transport_client_io.dart'", conditional)

        default = source("lib/core/api/transport_client_default.dart")
        self.assertIn("http.Client()", default)
        self.assertNotIn("badCertificateCallback", default)
        self.assertNotIn("CertificatePin", default)

    def test_io_fallback_is_guarded_and_not_a_blanket_accept(self):
        io = source("lib/core/api/transport_client_io.dart")
        self.assertIn("if (pin.isConfigured)", io)
        self.assertIn("client.badCertificateCallback", io)
        self.assertIn("pin.accepts(", io)
        self.assertIsNone(
            re.search(
                r"badCertificateCallback\s*=\s*\([^)]*\)\s*=>\s*true",
                io,
                flags=re.S,
            ),
            "a callback that accepts every certificate must not be installed",
        )

    def test_readme_documents_native_pin_and_browser_trust(self):
        readme = source("README.md")
        self.assertIn("仅对指定主机、匹配指纹且处于有效期内的", readme)
        self.assertIn("Web 仍由浏览器处理信任", readme)
        self.assertIn("此检查不替代客户端的 TLS 信任校验", readme)


if __name__ == "__main__":
    unittest.main()
