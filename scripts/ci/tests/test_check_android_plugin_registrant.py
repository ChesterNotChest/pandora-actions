#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""check_android_plugin_registrant.py 的单元测试。

运行：python -m unittest discover -s scripts/ci/tests -p test_check_android_plugin_registrant.py
"""

from __future__ import annotations

import contextlib
import io
import json
import os
import sys
import tempfile
import unittest
import zipfile
from pathlib import Path

_TESTS_DIR = os.path.dirname(os.path.abspath(__file__))
_CI_DIR = os.path.dirname(_TESTS_DIR)
if _CI_DIR not in sys.path:
    sys.path.insert(0, _CI_DIR)

import check_android_plugin_registrant as checker  # noqa: E402


_PUBSPEC = """name: {name}
flutter:
  plugin:
    platforms:
      android:
        package: {package}
        pluginClass: {plugin_class}
"""


class CheckerTestBase(unittest.TestCase):
    def setUp(self):
        self._tmp = tempfile.TemporaryDirectory()
        self.project = Path(self._tmp.name)
        (self.project / "android/app/src/main/java/io/flutter/plugins").mkdir(
            parents=True
        )
        self.registrant = self.project / checker.REGISTRANT_RELATIVE

    def tearDown(self):
        self._tmp.cleanup()

    def add_plugin(self, name, package=None, plugin_class=None, dev=False):
        plugin_dir = self.project / "plugins" / name
        plugin_dir.mkdir(parents=True)
        if plugin_class:
            (plugin_dir / "pubspec.yaml").write_text(
                _PUBSPEC.format(
                    name=name, package=package, plugin_class=plugin_class
                ),
                encoding="utf-8",
            )
        else:
            (plugin_dir / "pubspec.yaml").write_text(
                "name: %s\nflutter:\n  plugin:\n    platforms:\n      android:\n"
                "        dartPluginClass: DartOnly\n" % name,
                encoding="utf-8",
            )
        entries = json.loads(
            (self.project / checker.FLUTTER_PLUGINS_RELATIVE).read_text(
                encoding="utf-8"
            )
        ) if (self.project / checker.FLUTTER_PLUGINS_RELATIVE).is_file() else {
            "plugins": {"android": []}
        }
        entries["plugins"]["android"].append(
            {
                "name": name,
                "path": str(plugin_dir),
                "dev_dependency": dev,
            }
        )
        (self.project / checker.FLUTTER_PLUGINS_RELATIVE).write_text(
            json.dumps(entries), encoding="utf-8"
        )

    def write_registrant(self, plugin_classes):
        body = "\n".join(
            "    try {\n"
            "      flutterEngine.getPlugins().add(new %s());\n"
            "    } catch (Exception e) {\n"
            "      Log.e(TAG, \"Error registering plugin %s\", e);\n"
            "    }" % (plugin_class, plugin_class)
            for plugin_class in plugin_classes
        )
        self.registrant.write_text(
            "package io.flutter.plugins;\n"
            "public final class GeneratedPluginRegistrant {\n"
            "  public static void registerWith(FlutterEngine flutterEngine) {\n"
            f"{body}\n"
            "  }\n"
            "}\n",
            encoding="utf-8",
        )

    def write_apk(self, dex_bytes):
        apk = self.project / "app-release.apk"
        with zipfile.ZipFile(apk, "w") as archive:
            archive.writestr("classes.dex", dex_bytes)
        return apk

    def run_main(self, argv):
        out, err = io.StringIO(), io.StringIO()
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
            code = checker.main(argv)
        return code, out.getvalue(), err.getvalue()


class RegistrantChecks(CheckerTestBase):
    def test_complete_registrant_passes(self):
        self.add_plugin(
            "image_picker_android",
            "io.flutter.plugins.imagepicker",
            "ImagePickerPlugin",
        )
        self.add_plugin(
            "path_provider_android"
        )  # Dart-only, must not be required.
        self.write_registrant(["io.flutter.plugins.imagepicker.ImagePickerPlugin"])
        code, out, err = self.run_main(["--project", str(self.project)])
        self.assertEqual(code, 0, err)
        self.assertIn("OK", out)
        self.assertIn("1 个原生 Android 插件", out)

    def test_missing_registrant_fails_with_official_instruction(self):
        self.add_plugin(
            "image_picker_android",
            "io.flutter.plugins.imagepicker",
            "ImagePickerPlugin",
        )
        code, _out, err = self.run_main(["--project", str(self.project)])
        self.assertEqual(code, 1)
        self.assertIn("GeneratedPluginRegistrant", err)
        self.assertIn("flutter pub get", err)
        self.assertIn("--no-pub", err)

    def test_registrant_missing_a_plugin_fails(self):
        self.add_plugin(
            "image_picker_android",
            "io.flutter.plugins.imagepicker",
            "ImagePickerPlugin",
        )
        self.add_plugin(
            "flutter_secure_storage",
            "com.it_nomads.fluttersecurestorage",
            "FlutterSecureStoragePlugin",
        )
        self.write_registrant(["io.flutter.plugins.imagepicker.ImagePickerPlugin"])
        code, _out, err = self.run_main(["--project", str(self.project)])
        self.assertEqual(code, 1)
        self.assertIn("flutter_secure_storage", err)

    def test_dev_dependency_is_ignored(self):
        self.add_plugin(
            "image_picker_android",
            "io.flutter.plugins.imagepicker",
            "ImagePickerPlugin",
        )
        self.add_plugin(
            "dev_only_plugin",
            "example.dev",
            "DevPlugin",
            dev=True,
        )
        self.write_registrant(["io.flutter.plugins.imagepicker.ImagePickerPlugin"])
        code, _out, err = self.run_main(["--project", str(self.project)])
        self.assertEqual(code, 0, err)


class ApkChecks(CheckerTestBase):
    def setUp(self):
        super().setUp()
        self.add_plugin(
            "image_picker_android",
            "io.flutter.plugins.imagepicker",
            "ImagePickerPlugin",
        )
        self.write_registrant(["io.flutter.plugins.imagepicker.ImagePickerPlugin"])

    def test_apk_with_registrant_and_picker_channel_passes(self):
        apk = self.write_apk(
            b"Error registering plugin image_picker_android, "
            b"io.flutter.plugins.imagepicker.ImagePickerPlugin "
            + checker.IMAGE_PICKER_CHANNEL
        )
        code, out, err = self.run_main(
            ["--project", str(self.project), "--apk", str(apk)]
        )
        self.assertEqual(code, 0, err)
        self.assertIn("APK", out)

    def test_apk_without_picker_channel_fails(self):
        apk = self.write_apk(
            b"Error registering plugin image_picker_android, "
            b"io.flutter.plugins.imagepicker.ImagePickerPlugin"
        )
        code, _out, err = self.run_main(
            ["--project", str(self.project), "--apk", str(apk)]
        )
        self.assertEqual(code, 1)
        self.assertIn("channel-error", err)

    def test_apk_without_plugin_registration_fails(self):
        # 只有 Dart 侧通道字符串、没有原生注册表日志：真机仍会 channel-error。
        apk = self.write_apk(checker.IMAGE_PICKER_CHANNEL)
        code, _out, err = self.run_main(
            ["--project", str(self.project), "--apk", str(apk)]
        )
        self.assertEqual(code, 1)
        self.assertIn("image_picker_android", err)
        self.assertIn("R8", err)


if __name__ == "__main__":
    unittest.main()
