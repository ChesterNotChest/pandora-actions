"""Execute generate-clients.sh against isolated fake Flutter SDKs.

The fake flutter/dart programs are test fixtures, not API mocks. They record
each invocation so the test can prove which executable the script selected.
"""

import json
import os
import shlex
import shutil
import subprocess
import sys
import tempfile
import textwrap
import unittest
from pathlib import Path


REPO_ROOT = Path(__file__).resolve().parents[3]
SCRIPT = REPO_ROOT / "scripts" / "generate-clients.sh"
TEMPLATE_PATH = (
    REPO_ROOT / "pandora_actions" / "tool" / "templates" / "generated_analysis_options.yaml"
)
GENERATED_ANALYSIS_PATH = (
    REPO_ROOT / "pandora_actions" / "lib" / "core" / "api" / "generated" / "analysis_options.yaml"
)


def find_bash():
    candidates = []
    configured = os.environ.get("GIT_BASH")
    if configured:
        candidates.append(configured)
    if os.name == "nt":
        candidates.extend([
            r"E:\Program Files\Git\bin\bash.exe",
            r"C:\Program Files\Git\bin\bash.exe",
        ])
    candidates.append(shutil.which("bash"))
    for candidate in candidates:
        if candidate and Path(candidate).is_file():
            return str(candidate)
    return None


BASH = find_bash()


@unittest.skipUnless(BASH, "Git Bash or bash is required")
class GenerateClientsTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix="pandora-generate-")
        self.root = Path(self.temp.name)
        self.script = self.root / "scripts" / "generate-clients.sh"
        self.script.parent.mkdir(parents=True)
        shutil.copyfile(SCRIPT, self.script)

        (self.root / "pandora_server").mkdir()
        (self.root / "pandora_actions").mkdir()
        self.template = (
            self.root
            / "pandora_actions"
            / "tool"
            / "templates"
            / "generated_analysis_options.yaml"
        )
        self.template.parent.mkdir(parents=True)
        self.template.write_text(
            "# test generated analysis options\n"
            "include: ../../../../analysis_options.yaml\n\n"
            "analyzer:\n"
            "  errors:\n"
            "    unused_import: ignore\n",
            encoding="utf-8",
        )
        self.contract = self.root / "pandora_server" / "openapi.json"
        self.contract.write_text(
            json.dumps({"openapi": "3.1.0", "paths": {"/ping": {"get": {}}}}),
            encoding="utf-8",
        )

        self.log = self.root / "calls.log"
        self.decoy_dir = self.root / "decoy"
        self.decoy_dir.mkdir()
        self._write_decoy(self.decoy_dir / "dart")

        self.env = os.environ.copy()
        for name in (
            "FLUTTER_BIN",
            "FAIL_FLUTTER",
            "FAIL_DART",
            "FAIL_DART_VERSION",
            "DART_WRONG_OUTPUT",
            "DART_ANALYSIS_DIR",
        ):
            self.env.pop(name, None)
        path_parts = [self.decoy_dir.as_posix()]
        if BASH:
            bash_dir = Path(BASH).resolve().parent
            path_parts.append(bash_dir.as_posix())
            path_parts.append((bash_dir.parent / "usr" / "bin").as_posix())
        path_parts.append(self.env.get("PATH", ""))
        self.env["PATH"] = os.pathsep.join(path_parts)
        self.env["PYTHON_BIN"] = Path(sys.executable).as_posix()
        self.env["SDK_LOG"] = self.log.as_posix()
        self.env["PYTHONDONTWRITEBYTECODE"] = "1"

    def tearDown(self):
        self.temp.cleanup()

    def _write_shim(self, path, content):
        path.write_bytes(textwrap.dedent(content).lstrip("\n").encode("utf-8"))
        path.chmod(0o755)
        if os.name == "nt" and BASH:
            # Python chmod does not set Git Bash's executable bit on Windows.
            subprocess.run(
                [BASH, "-c", f"chmod +x {shlex.quote(path.as_posix())}"],
                check=False,
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
            )

    def _write_decoy(self, path):
        self._write_shim(path, """\
            #!/bin/bash
            set -euo pipefail
            printf 'decoy\\t%s\\t%s\\n' "$0" "$*" >> "${SDK_LOG:?}"
            exit 0
        """)

    def _make_flutter(self, path):
        self._write_shim(path, """\
            #!/bin/bash
            set -euo pipefail
            printf 'flutter\\t%s\\t%s\\n' "$0" "$*" >> "${SDK_LOG:?}"
            if [ "${1:-}" = "--version" ]; then
              echo "Flutter 3.47.5 fake"
              exit 0
            fi
            if [ "${1:-}" = "pub" ]; then
              if [ "${FAIL_FLUTTER:-0}" = "1" ]; then
                echo "fake pub failure" >&2
                exit 7
              fi
              exit 0
            fi
            exit 0
        """)

    def _make_dart(self, path):
        self._write_shim(path, """\
            #!/bin/bash
            set -euo pipefail
            printf 'dart\\t%s\\t%s\\n' "$0" "$*" >> "${SDK_LOG:?}"
            if [ "${1:-}" = "--version" ]; then
              if [ "${FAIL_DART_VERSION:-0}" = "1" ]; then
                echo "fake dart version failure" >&2
                exit 8
              fi
              echo "Dart SDK version: 3.13.4 fake"
              exit 0
            fi
            if [ "${1:-}" = "run" ]; then
              if [ "${FAIL_DART:-0}" = "1" ]; then
                echo "fake dart failure" >&2
                exit 9
              fi
              if [ "${DART_WRONG_OUTPUT:-0}" = "1" ]; then
                mkdir -p lib/core/api/generated
                printf 'not dart\\n' > lib/core/api/generated/not-dart.txt
                exit 0
              fi
              mkdir -p lib/core/api/generated
              if [ "${DART_ANALYSIS_DIR:-0}" = "1" ]; then
                mkdir -p lib/core/api/generated/analysis_options.yaml
              fi
              printf '// generated by fake dart\\n' > lib/core/api/generated/fake.dart
              exit 0
            fi
            exit 0
        """)

    def _make_sdk(self, name="sdk", dart=True):
        sdk = self.root / name
        bin_dir = sdk / "bin"
        bin_dir.mkdir(parents=True)
        self._make_flutter(bin_dir / "flutter")
        if dart:
            self._make_dart(bin_dir / "dart")
        return sdk

    def _link_directory(self, link, target):
        try:
            link.symlink_to(target, target_is_directory=True)
            return "symlink"
        except OSError as exc:
            if os.name != "nt":
                self.skipTest(f"directory symlink unavailable: {exc}")
            # Windows without Developer Mode cannot create symlinks. A junction
            # is still a real filesystem reparse point that Path.resolve follows.
            completed = subprocess.run(
                [os.environ.get("COMSPEC", "cmd.exe"), "/c", "mklink", "/J", str(link), str(target)],
                text=True,
                encoding="utf-8",
                errors="replace",
                capture_output=True,
            )
            if completed.returncode != 0:
                self.skipTest(f"directory link unavailable: {exc}; {completed.stderr}")
            return "junction"

    def _run(self, flutter_bin, extra_env=None):
        env = self.env.copy()
        if extra_env:
            env.update(extra_env)
        if isinstance(flutter_bin, Path):
            value = flutter_bin.as_posix()
        else:
            value = flutter_bin
        env["FLUTTER_BIN"] = value
        return subprocess.run(
            [BASH, self.script.as_posix()],
            cwd=self.root.as_posix(),
            env=env,
            text=True,
            encoding="utf-8",
            errors="replace",
            capture_output=True,
            timeout=60,
        )

    def _calls(self):
        if not self.log.exists():
            return []
        return [line for line in self.log.read_text(encoding="utf-8").splitlines() if line]

    def _assert_path_in_output(self, path, output):
        expected = Path(path).resolve().as_posix().lower()
        self.assertIn(expected, output.lower())

    def test_uses_same_sdk_dart_and_ignores_path_decoy(self):
        sdk = self._make_sdk("sdk")
        result = self._run(sdk / "bin" / "flutter")
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)

        calls = self._calls()
        self.assertTrue(
            any(c.startswith("flutter\t") and "--version" in c for c in calls),
            calls,
        )
        self.assertTrue(
            any(c.startswith("dart\t") and "--version" in c for c in calls),
            calls,
        )
        self.assertTrue(
            any(c.startswith("flutter\t") and "pub get --enforce-lockfile" in c for c in calls),
            calls,
        )
        builds = [
            c for c in calls
            if c.startswith("dart\t") and "run build_runner build" in c
        ]
        self.assertEqual(len(builds), 1, calls)
        self.assertIn("sdk", builds[0].lower())
        self.assertNotIn("decoy", "\n".join(calls).lower())

        self.assertIn("Flutter 3.47.5 fake", result.stdout)
        self.assertIn("Dart SDK version: 3.13.4 fake", result.stdout)
        self._assert_path_in_output(sdk / "bin" / "flutter", result.stdout)
        self._assert_path_in_output(sdk / "bin" / "dart", result.stdout)

        copied = self.root / "pandora_actions" / "openapi" / "openapi.json"
        self.assertEqual(copied.read_text(encoding="utf-8"), self.contract.read_text(encoding="utf-8"))
        self.assertTrue(
            (self.root / "pandora_actions" / "lib" / "core" / "api" / "generated" / "fake.dart").is_file()
        )

    def test_copies_generated_analysis_options_into_empty_output_dir(self):
        sdk = self._make_sdk("sdk")
        result = self._run(sdk / "bin" / "flutter")
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)

        generated = self.root / "pandora_actions" / "lib" / "core" / "api" / "generated"
        self.assertTrue((generated / "fake.dart").is_file())
        self.assertEqual(
            (generated / "analysis_options.yaml").read_text(encoding="utf-8"),
            self.template.read_text(encoding="utf-8"),
        )
        self.assertIn("analysis_options.yaml", result.stdout)

    def test_analysis_options_copy_failure_is_not_success(self):
        sdk = self._make_sdk("sdk")
        result = self._run(sdk / "bin" / "flutter", {"DART_ANALYSIS_DIR": "1"})
        self.assertNotEqual(result.returncode, 0)
        self.assertNotIn("==> 完成", result.stdout)
        self.assertIn("analysis_options", result.stderr)

    def test_missing_generated_analysis_options_template_fails_without_side_effects(self):
        self.template.unlink()
        sdk = self._make_sdk("sdk")
        result = self._run(sdk / "bin" / "flutter")

        self.assertNotEqual(result.returncode, 0)
        self.assertIn("analysis_options", result.stderr)
        self.assertEqual(self._calls(), [])
        self.assertFalse((self.root / "pandora_actions" / "openapi" / "openapi.json").exists())
        self.assertFalse(
            (
                self.root
                / "pandora_actions"
                / "lib"
                / "core"
                / "api"
                / "generated"
                / "analysis_options.yaml"
            ).exists()
        )

    def test_sdk_path_with_spaces(self):
        sdk = self._make_sdk("sdk with space")
        result = self._run(sdk / "bin" / "flutter")
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertNotIn("decoy", "\n".join(self._calls()).lower())
        self._assert_path_in_output(sdk / "bin" / "dart", result.stdout)
        self.assertTrue(
            (self.root / "pandora_actions" / "lib" / "core" / "api" / "generated" / "fake.dart").is_file()
        )

    def test_symlinked_flutter_path_uses_real_sdk_dart(self):
        sdk = self._make_sdk("real sdk")
        link = self.root / "linked sdk"
        self._link_directory(link, sdk)

        result = self._run(link / "bin" / "flutter")
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertNotIn("decoy", "\n".join(self._calls()).lower())
        self._assert_path_in_output(sdk / "bin" / "dart", result.stdout)
        self.assertTrue(
            (self.root / "pandora_actions" / "lib" / "core" / "api" / "generated" / "fake.dart").is_file()
        )

    @unittest.skipUnless(os.name == "nt", "Windows shim preference is Windows-specific")
    def test_bat_selector_prefers_extensionless_shell_shim(self):
        sdk = self._make_sdk("sdk")
        bat = sdk / "bin" / "flutter.bat"
        bat.write_bytes(b"@echo off\r\nexit /b 99\r\n")

        result = self._run(bat)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        calls = self._calls()
        self.assertFalse(any("flutter.bat" in c.lower() for c in calls), calls)
        self.assertTrue(
            any(c.startswith("flutter\t") and "--version" in c for c in calls),
            calls,
        )

    @unittest.skipUnless(os.name == "nt", "MSYS drive paths are Windows-specific")
    def test_msys_style_flutter_path_on_windows(self):
        sdk = self._make_sdk("msys sdk")
        resolved = (sdk / "bin" / "flutter").resolve().as_posix()
        if ":" not in resolved:
            self.skipTest("temporary directory has no drive letter")
        drive, rest = resolved.split(":", 1)
        msys_path = f"/{drive.lower()}{rest}"

        result = self._run(msys_path)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self._assert_path_in_output(sdk / "bin" / "dart", result.stdout)

    def test_uses_dart_from_same_sdk_cache(self):
        sdk = self._make_sdk("cache sdk", dart=False)
        cache_bin = sdk / "bin" / "cache" / "dart-sdk" / "bin"
        cache_bin.mkdir(parents=True)
        self._make_dart(cache_bin / "dart")

        result = self._run(sdk / "bin" / "flutter")
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertNotIn("decoy", "\n".join(self._calls()).lower())
        self._assert_path_in_output(cache_bin / "dart", result.stdout)
        self.assertTrue(
            (self.root / "pandora_actions" / "lib" / "core" / "api" / "generated" / "fake.dart").is_file()
        )

    def test_missing_paired_dart_fails_without_path_fallback(self):
        sdk = self._make_sdk("no-dart", dart=False)
        result = self._run(sdk / "bin" / "flutter")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("Dart", result.stderr)
        self.assertIn("PATH", result.stderr)
        self.assertEqual(self._calls(), [])
        self.assertFalse((self.root / "pandora_actions" / "openapi" / "openapi.json").exists())

    def test_default_python_discovery_skips_broken_alias(self):
        sdk = self._make_sdk("sdk")
        self._write_shim(self.decoy_dir / "python", "#!/bin/bash\nexit 76\n")
        self._write_shim(self.decoy_dir / "python3", '''\
            #!/bin/bash
            exec "${FIXTURE_PYTHON:?}" "$@"
        ''')
        result = self._run(sdk / "bin" / "flutter", {
            "PYTHON_BIN": "", "FIXTURE_PYTHON": Path(sys.executable).as_posix(),
        })
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertTrue(any("run build_runner build" in c for c in self._calls()))

    def test_explicit_broken_python_fails_before_copy(self):
        sdk = self._make_sdk("sdk")
        broken = self.decoy_dir / "python"
        self._write_shim(broken, "#!/bin/bash\nexit 76\n")
        result = self._run(sdk / "bin" / "flutter", {"PYTHON_BIN": broken.as_posix()})
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("Python 3.10+", result.stderr)
        self.assertEqual(self._calls(), [])
        self.assertFalse((self.root / "pandora_actions" / "openapi" / "openapi.json").exists())

    def test_default_uses_working_python_before_store_alias(self):
        sdk = self._make_sdk("sdk")
        self._write_shim(self.decoy_dir / "python3", "#!/bin/bash\nexit 76\n")
        result = self._run(sdk / "bin" / "flutter", {"PYTHON_BIN": ""})
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)

    def test_pub_get_failure_stops_before_dart_build(self):
        sdk = self._make_sdk("sdk")
        result = self._run(sdk / "bin" / "flutter", {"FAIL_FLUTTER": "1"})
        self.assertNotEqual(result.returncode, 0)
        calls = self._calls()
        self.assertTrue(any("pub get --enforce-lockfile" in c for c in calls), calls)
        self.assertFalse(
            any(c.startswith("dart\t") and "run build_runner build" in c for c in calls),
            calls,
        )
        self.assertFalse(
            (self.root / "pandora_actions" / "lib" / "core" / "api" / "generated" / "fake.dart").exists()
        )

    def test_dart_build_failure_is_not_success(self):
        sdk = self._make_sdk("sdk")
        result = self._run(sdk / "bin" / "flutter", {"FAIL_DART": "1"})
        self.assertNotEqual(result.returncode, 0)
        calls = self._calls()
        self.assertTrue(
            any(c.startswith("dart\t") and "run build_runner build" in c for c in calls),
            calls,
        )
        self.assertFalse(
            (self.root / "pandora_actions" / "lib" / "core" / "api" / "generated" / "fake.dart").exists()
        )

    def test_non_dart_output_is_not_success(self):
        sdk = self._make_sdk("sdk")
        result = self._run(sdk / "bin" / "flutter", {"DART_WRONG_OUTPUT": "1"})
        self.assertNotEqual(result.returncode, 0)
        self.assertNotIn("==> 完成", result.stdout)
        self.assertTrue(
            (self.root / "pandora_actions" / "lib" / "core" / "api" / "generated" / "not-dart.txt").is_file()
        )

    def test_dart_version_failure_stops_before_pub(self):
        sdk = self._make_sdk("sdk")
        result = self._run(sdk / "bin" / "flutter", {"FAIL_DART_VERSION": "1"})
        self.assertNotEqual(result.returncode, 0)
        calls = self._calls()
        self.assertFalse(any("pub get" in c for c in calls), calls)
        self.assertIn("Dart", result.stderr)


class GeneratedAnalysisOptionsTemplateTest(unittest.TestCase):
    def _normalized(self, path):
        return path.read_text(encoding="utf-8").replace("\r\n", "\n")

    def test_template_matches_checked_in_generated_analysis_options(self):
        self.assertTrue(TEMPLATE_PATH.is_file(), TEMPLATE_PATH)
        self.assertEqual(
            self._normalized(TEMPLATE_PATH),
            self._normalized(GENERATED_ANALYSIS_PATH),
        )

    def test_template_keeps_expected_analysis_rules(self):
        text = TEMPLATE_PATH.read_text(encoding="utf-8")
        self.assertIn("include: ../../../../analysis_options.yaml", text)
        self.assertIn("unused_import: ignore", text)


if __name__ == "__main__":
    unittest.main(verbosity=2)
