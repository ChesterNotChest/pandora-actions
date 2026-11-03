#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""校验 Flutter 官方 Android 插件注册表（以及可选的实际 APK）。

这是一个**只读**门禁：脚本绝不生成、补写或改写 `GeneratedPluginRegistrant.java`。
唯一受支持的生成方式是 Flutter 工具自己执行 `flutter pub get`（它会走
`FlutterProject.regeneratePlatformSpecificTooling` → `injectPlugins`），或执行不带
`--no-pub` 的 `flutter build`。`flutter build --no-pub` 会跳过注册表生成；如果
注册表缺失，release R8 会把所有插件类裁掉，Dart 侧随后得到
`PlatformException(channel-error, ...)`。

用法：
    python scripts/ci/check_android_plugin_registrant.py --project pandora_actions
    python scripts/ci/check_android_plugin_registrant.py --project pandora_actions \\
        --apk pandora_actions/build/app/outputs/flutter-apk/app-release.apk

退出码：0 通过；1 注册表/APK 不合格；2 参数错误。
"""

from __future__ import annotations

import argparse
import json
import sys
import zipfile
from pathlib import Path

IMAGE_PICKER_CHANNEL = b"dev.flutter.pigeon.image_picker_android.ImagePickerApi.pickImages"
REGISTRANT_RELATIVE = Path(
    "android/app/src/main/java/io/flutter/plugins/GeneratedPluginRegistrant.java"
)
FLUTTER_PLUGINS_RELATIVE = Path(".flutter-plugins-dependencies")


class CheckError(RuntimeError):
    """配置或输入不可用；与“检查不通过”分开，便于输出可操作提示。"""


def _read_android_plugin_pubspec(pubspec: Path) -> str | None:
    """从插件 pubspec 的 android 平台块读取 `package.Class`。

    仅用于生成**期望集合**；不参与注册表生成。只有声明 `pluginClass` 的插件
    才属于原生注册；`dartPluginClass`（如 path_provider_android）不需要。
    """
    if not pubspec.is_file():
        return None
    lines = pubspec.read_text(encoding="utf-8").splitlines()
    for index, line in enumerate(lines):
        if line.strip() != "android:":
            continue
        base_indent = len(line) - len(line.lstrip())
        package = None
        plugin_class = None
        for next_line in lines[index + 1 :]:
            if not next_line.strip():
                continue
            indent = len(next_line) - len(next_line.lstrip())
            if indent <= base_indent:
                break
            value = next_line.strip()
            if value.startswith("package:"):
                package = value.split(":", 1)[1].strip().strip("'\"")
            elif value.startswith("pluginClass:"):
                plugin_class = value.split(":", 1)[1].strip().strip("'\"")
        if package and plugin_class:
            return f"{package}.{plugin_class}"
    return None


def expected_plugins(project: Path) -> list[tuple[str, str]]:
    """返回 [(插件名, package.Class)]；只包含声明了原生 pluginClass 的 Android 插件。"""
    manifest = project / FLUTTER_PLUGINS_RELATIVE
    if not manifest.is_file():
        raise CheckError(
            f"缺少 {manifest}。请先在 {project} 执行 `flutter pub get`；"
            "Windows 若报 symlink 错误，先开启开发者模式，或临时执行 "
            "`flutter config --no-enable-windows-desktop` 后再 pub get（完成后恢复）。"
        )
    try:
        data = json.loads(manifest.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as error:
        raise CheckError(f"无法解析 {manifest}: {error}") from error

    plugins = data.get("plugins", {}).get("android", [])
    expected: list[tuple[str, str]] = []
    for entry in plugins:
        if entry.get("dev_dependency"):
            continue
        name = entry.get("name")
        path = entry.get("path")
        if not name or not path:
            continue
        plugin_class = _read_android_plugin_pubspec(Path(path) / "pubspec.yaml")
        if plugin_class:
            expected.append((name, plugin_class))
    if not expected:
        raise CheckError(
            f"{manifest} 中没有任何声明了原生 pluginClass 的 Android 插件；"
            "请确认依赖解析结果，而不是接受空注册表。"
        )
    return sorted(expected)


def check_registrant(project: Path, expected: list[tuple[str, str]]) -> list[str]:
    """校验官方生成的注册表存在且包含每个原生 Android 插件。"""
    registrant = project / REGISTRANT_RELATIVE
    if not registrant.is_file():
        return [
            f"缺少 Flutter 官方插件注册表 {registrant}。",
            "请使用受支持的方式生成：在 pandora_actions 执行 `flutter pub get`，"
            "或执行不带 `--no-pub` 的 `flutter build`。",
            "Windows 缺少 symlink 权限时：开启开发者模式，或临时执行 "
            "`flutter config --no-enable-windows-desktop` 后 `flutter pub get`，"
            "完成构建后再恢复设置。",
            "不要用 `flutter build --no-pub` 作为全新工作区的第一条构建命令。",
        ]
    text = registrant.read_text(encoding="utf-8", errors="replace")
    errors: list[str] = []
    for name, plugin_class in expected:
        if f"new {plugin_class}()" not in text:
            errors.append(f"注册表缺少插件 {name}（{plugin_class}）")
    if "class GeneratedPluginRegistrant" not in text:
        errors.append("注册表不是 GeneratedPluginRegistrant 结构，拒绝放行")
    return errors


def check_apk(apk: Path, expected: list[tuple[str, str]]) -> list[str]:
    """校验实际 APK 的 dex 中仍保留插件注册信息与 image_picker 通道。"""
    if not apk.is_file():
        return [f"APK 不存在：{apk}"]
    errors: list[str] = []
    try:
        with zipfile.ZipFile(apk) as archive:
            dex_names = sorted(
                name
                for name in archive.namelist()
                if name.startswith("classes") and name.endswith(".dex")
            )
            if not dex_names:
                return [f"APK 中没有 classes*.dex：{apk}"]
            blob = b"".join(archive.read(name) for name in dex_names)
    except (OSError, zipfile.BadZipFile) as error:
        return [f"无法读取 APK {apk}: {error}"]

    for name, plugin_class in expected:
        # 注册表在 @Keep 下保留时，这条日志字符串会带着 Flutter 的原始插件名和
        # 完整类名进入 dex；R8 若把整个注册表/插件裁掉，它们就都不在。
        registration_marker = f"Error registering plugin {name},".encode("utf-8")
        class_marker = plugin_class.encode("utf-8")
        if registration_marker not in blob and class_marker not in blob:
            errors.append(
                f"APK dex 中找不到插件 {name} 的注册记录；插件可能被 R8 裁掉。"
                "请确认构建前已生成官方注册表。"
            )
    if IMAGE_PICKER_CHANNEL not in blob:
        errors.append(
            "APK dex 中找不到 image_picker Pigeon 通道 "
            "dev.flutter.pigeon.image_picker_android.ImagePickerApi.pickImages；"
            "头像选图在真机上会报 channel-error。"
        )
    return errors


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument(
        "--project",
        default="pandora_actions",
        help="Flutter 项目目录（默认 pandora_actions）",
    )
    parser.add_argument(
        "--apk",
        help="可选：构建后的 APK 路径；提供时额外校验实际 dex",
    )
    args = parser.parse_args(argv)

    project = Path(args.project).resolve()
    try:
        expected = expected_plugins(project)
        errors = check_registrant(project, expected)
        if args.apk:
            errors.extend(check_apk(Path(args.apk).resolve(), expected))
    except CheckError as error:
        print(f"ERROR: {error}", file=sys.stderr)
        return 1

    if errors:
        for error in errors:
            print(f"ERROR: {error}", file=sys.stderr)
        return 1

    print(
        "OK: Flutter 官方插件注册表完整；"
        f"{len(expected)} 个原生 Android 插件均存在"
        + ("，实际 APK dex 校验通过" if args.apk else "")
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
