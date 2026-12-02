"""上传凭据密钥首次初始化：真实执行部署脚本，不读取脚本文本。

只在具备 bash、openssl 与 flock 的 Linux 环境执行；Windows 本地跳过。
"""
import base64
import shutil
import stat
import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
SCRIPT = ROOT / "deploy/ensure-employee-contract-signing-key.sh"
KEY = "EMPLOYEE_CONTRACT_UPLOAD_SIGNING_KEY"


def available():
    return all(shutil.which(tool) for tool in ("bash", "openssl", "flock"))


@unittest.skipUnless(available(), "requires bash, openssl and flock")
class SigningKeyInitializationTest(unittest.TestCase):
    def run_script(self, env_file):
        return subprocess.run(
            ["bash", str(SCRIPT), str(env_file)],
            capture_output=True,
            text=True,
            check=False,
        )

    def key_of(self, env_file):
        for line in env_file.read_text(encoding="utf-8").splitlines():
            if line.startswith(KEY + "="):
                return line[len(KEY) + 1:]
        return ""

    def test_generates_and_reuses(self):
        with tempfile.TemporaryDirectory() as tmp:
            env_file = Path(tmp) / "dev.env"
            env_file.write_text("DB_NAME=pandora_test\n", encoding="utf-8")

            first = self.run_script(env_file)
            self.assertEqual(0, first.returncode, first.stderr)
            key = self.key_of(env_file)
            self.assertGreaterEqual(len(key), 32)
            self.assertEqual(32, len(base64.b64decode(key)))
            self.assertNotIn(key, first.stderr)
            self.assertNotIn(key, first.stdout)
            self.assertIn("DB_NAME=pandora_test", env_file.read_text(encoding="utf-8"))
            self.assertEqual(0o600, stat.S_IMODE(env_file.stat().st_mode))

            second = self.run_script(env_file)
            self.assertEqual(0, second.returncode, second.stderr)
            self.assertEqual(key, self.key_of(env_file))
            self.assertEqual(1, env_file.read_text(encoding="utf-8").count(KEY + "="))

    def test_rejects_invalid_without_overwrite(self):
        with tempfile.TemporaryDirectory() as tmp:
            env_file = Path(tmp) / "dev.env"
            env_file.write_text(KEY + "=short\nOTHER=1\n", encoding="utf-8")
            result = self.run_script(env_file)
            self.assertNotEqual(0, result.returncode)
            self.assertEqual("short", self.key_of(env_file))
            self.assertIn("OTHER=1", env_file.read_text(encoding="utf-8"))

    def test_missing_env_file_fails(self):
        result = self.run_script(Path(tempfile.gettempdir()) / "does-not-exist.env")
        self.assertNotEqual(0, result.returncode)
        self.assertIn("env file not found", result.stderr)


    def test_empty_value_replaced_in_place(self):
        with tempfile.TemporaryDirectory() as tmp:
            env_file = Path(tmp) / "dev.env"
            env_file.write_text("DB_NAME=pandora_test\n" + KEY + "=\nOTHER=1\n",
                                encoding="utf-8")
            first = self.run_script(env_file)
            self.assertEqual(0, first.returncode, first.stderr)
            lines = env_file.read_text(encoding="utf-8").splitlines()
            self.assertEqual(1, sum(1 for line in lines if line.startswith(KEY + "=")))
            self.assertIn("OTHER=1", lines)
            key = self.key_of(env_file)
            self.assertGreaterEqual(len(key), 32)

            second = self.run_script(env_file)
            self.assertEqual(0, second.returncode, second.stderr)
            self.assertEqual(key, self.key_of(env_file))
            self.assertEqual(1, sum(1 for line in env_file.read_text(
                encoding="utf-8").splitlines() if line.startswith(KEY + "=")))

    def test_concurrent_initialization_keeps_one_value(self):
        with tempfile.TemporaryDirectory() as tmp:
            env_file = Path(tmp) / "dev.env"
            env_file.write_text("DB_NAME=pandora_test\n", encoding="utf-8")
            procs = [
                subprocess.Popen(["bash", str(SCRIPT), str(env_file)],
                                 stdout=subprocess.PIPE, stderr=subprocess.PIPE)
                for _ in range(2)
            ]
            for proc in procs:
                self.assertEqual(0, proc.wait(timeout=30))
            self.assertEqual(1, env_file.read_text(encoding="utf-8").count(KEY + "="))
            self.assertEqual(32, len(base64.b64decode(self.key_of(env_file))))
            self.assertIn("DB_NAME=pandora_test", env_file.read_text(encoding="utf-8"))


if __name__ == "__main__":
    unittest.main()
