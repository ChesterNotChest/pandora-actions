import contextlib
import hashlib
import io
from pathlib import Path
import shutil
import socket
import ssl
import subprocess
import sys
import tempfile
import threading
import time
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import check_certificate_pin as check


@unittest.skipUnless(shutil.which('openssl'), 'openssl is needed for a local TLS fixture')
class CertificateTrustCheckTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.temp = tempfile.TemporaryDirectory()
        cls.addClassCleanup(cls.temp.cleanup)
        cls.cert = Path(cls.temp.name) / 'cert.pem'
        cls.key = Path(cls.temp.name) / 'key.pem'
        config = Path(cls.temp.name) / 'openssl.cnf'
        config.write_text('[req]\ndistinguished_name=req_dn\n[req_dn]\n', encoding='ascii')
        subprocess.run([
            'openssl', 'req', '-x509', '-newkey', 'rsa:2048', '-nodes',
            '-config', str(config),
            '-keyout', str(cls.key), '-out', str(cls.cert), '-days', '1',
            '-subj', '/CN=localhost', '-addext', 'subjectAltName=DNS:localhost',
        ], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        cls.der = ssl.PEM_cert_to_DER_cert(cls.cert.read_text(encoding='ascii'))
        cls.fingerprint = hashlib.sha256(cls.der).hexdigest()

    def run_server_check(self, fingerprint):
        context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
        # TLS 1.2 completes the server handshake before the client returns;
        # the diagnostic then closes immediately after reading the certificate.
        context.maximum_version = ssl.TLSVersion.TLSv1_2
        context.load_cert_chain(self.cert, self.key)
        with socket.socket() as listener:
            listener.bind(('127.0.0.1', 0))
            listener.listen(1)
            listener.settimeout(5)
            port = listener.getsockname()[1]
            failures = []

            def serve():
                try:
                    with listener.accept()[0] as client:
                        with context.wrap_socket(client, server_side=True):
                            pass
                except Exception as exc:
                    failures.append(exc)

            worker = threading.Thread(target=serve)
            worker.start()
            output, errors = io.StringIO(), io.StringIO()
            with contextlib.redirect_stdout(output), contextlib.redirect_stderr(errors):
                result = check.main(['--host', 'localhost', '--port', str(port),
                                     '--fingerprint', fingerprint])
            worker.join(timeout=5)
            self.assertFalse(worker.is_alive())
            self.assertEqual(failures, [])
            return result, output.getvalue(), errors.getvalue()

    def test_matching_certificate_succeeds(self):
        result, output, _ = self.run_server_check(self.fingerprint)
        self.assertEqual(result, 0)
        self.assertIn('一致', output)

    def test_wrong_fingerprint_fails_with_rebuild_guidance(self):
        result, output, error = self.run_server_check('0' * 64)
        self.assertEqual(result, 1)
        self.assertNotIn('一致', output)
        self.assertIn('重新构建', error)

    def test_unreachable_has_distinct_failure(self):
        error = io.StringIO()
        with patch.object(check, 'fetch_certificate', side_effect=OSError('unreachable')):
            with contextlib.redirect_stderr(error):
                result = check.main(['--host', 'localhost', '--fingerprint', self.fingerprint])
        self.assertEqual(result, 2)
        self.assertIn('无法连接', error.getvalue())

    def test_wrong_host_or_expired_certificate_is_rejected(self):
        with self.assertRaises(ValueError):
            check.compare(self.der, 'other.example', self.fingerprint)
        with self.assertRaisesRegex(ValueError, '有效期'):
            check.compare(self.der, 'localhost', self.fingerprint, now=time.time() + 3 * 86400)

    def test_expired_certificate_fails_at_entrypoint(self):
        error = io.StringIO()
        with patch.object(check, 'fetch_certificate', return_value=self.der):
            with patch.object(check.time, 'time', return_value=time.time() + 3 * 86400):
                with contextlib.redirect_stderr(error):
                    result = check.main(['--host', 'localhost', '--fingerprint', self.fingerprint])
        self.assertEqual(result, 1)
        self.assertIn('有效期', error.getvalue())
        self.assertIn('重新构建', error.getvalue())

    def test_not_yet_valid_certificate_fails_at_entrypoint(self):
        error = io.StringIO()
        with patch.object(check, 'fetch_certificate', return_value=self.der):
            with patch.object(check.time, 'time', return_value=time.time() - 3 * 86400):
                with contextlib.redirect_stderr(error):
                    result = check.main(['--host', 'localhost', '--fingerprint', self.fingerprint])
        self.assertEqual(result, 1)
        self.assertIn('有效期', error.getvalue())
        self.assertIn('重新构建', error.getvalue())

    def test_wrong_host_fails_at_entrypoint(self):
        error = io.StringIO()
        with patch.object(check, 'fetch_certificate', return_value=self.der):
            with contextlib.redirect_stderr(error):
                result = check.main(['--host', 'other.example', '--fingerprint', self.fingerprint])
        self.assertEqual(result, 1)
        self.assertIn('重新构建', error.getvalue())

    def test_host_match_rejects_invalid_wildcards_and_san_fallback(self):
        certificate = {'subjectAltName': (('DNS', '*.example.com'),),
                       'subject': ((('commonName', 'ignored.example.net'),),)}
        check.match_certificate_host(certificate, 'app.example.com')
        for name in ('example.com', 'a.b.example.com', 'ignored.example.net'):
            with self.subTest(name=name), self.assertRaises(ValueError):
                check.match_certificate_host(certificate, name)
        with self.assertRaises(ValueError):
            check.match_certificate_host({'subjectAltName': (('DNS', 'f*.example.com'),)},
                                         'foo.example.com')
        check.match_certificate_host({'subject': ((('commonName', 'legacy.example.com'),),)},
                                     'legacy.example.com')
        with self.assertRaises(ValueError):
            check.match_certificate_host({'subjectAltName': (('IP Address', '127.0.0.1'),),
                                          'subject': ((('commonName', 'legacy.example.com'),),)},
                                         'legacy.example.com')

    def test_host_match_ip_requires_ip_san(self):
        check.match_certificate_host({'subjectAltName': (('IP Address', '::1'),)},
                                     '0:0:0:0:0:0:0:1')
        with self.assertRaises(ValueError):
            check.match_certificate_host({'subjectAltName': (('DNS', '127.0.0.1'),)},
                                         '127.0.0.1')

    def test_malformed_fingerprint_is_rejected(self):
        with self.assertRaisesRegex(ValueError, '指纹格式'):
            check.compare(self.der, 'localhost', 'invalid')


if __name__ == '__main__':
    unittest.main()
