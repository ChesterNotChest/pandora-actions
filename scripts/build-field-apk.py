#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""按受支持顺序构建员工端 APK，并在构建前后强制校验插件注册。

顺序固定为：

1. `flutter pub get`：由 Flutter 官方生成 `GeneratedPluginRegistrant.java`；
2. 校验注册表包含所有原生 Android 插件；
3. `flutter build apk --no-pub`：注册表已存在时才允许跳过 pub；
4. 校验实际 APK 的 dex 保留插件注册与 image_picker Pigeon 通道。

用法：
    python scripts/build-field-apk.py
    python scripts/build-field-apk.py --build-name 1.0.1-dev.20261103 --build-number 31 \\
        --dart-define-from-file .cache/dev-defines.json

Windows 若 `flutter pub get` 报 symlink 错误，请开启开发者模式，或临时执行
`flutter config --no-enable-windows-desktop` 后重跑本脚本，构建完成再恢复设置。
"""

from __future__ import annotations

import argparse
import hashlib
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PROJECT = ROOT / "pandora_actions"
CHECKER = ROOT / "scripts/ci/check_android_plugin_registrant.py"
APK = PROJECT / "build/app/outputs/flutter-apk/app-release.apk"


def run(args, cwd):
    print("+ " + " ".join(str(arg) for arg in args), flush=True)
    subprocess.run([str(arg) for arg in args], cwd=cwd, check=True)


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--build-name")
    parser.add_argument("--build-number")
    parser.add_argument(
        "--dart-define-from-file",
        help="传给 flutter build 的构建参数 JSON 路径",
    )
    args = parser.parse_args(argv)

    flutter = shutil.which("flutter")
    if not flutter:
        print("ERROR: flutter 不在 PATH 中", file=sys.stderr)
        return 1

    try:
        run([flutter, "pub", "get", "--enforce-lockfile"], PROJECT)
    except subprocess.CalledProcessError:
        print(
            "ERROR: flutter pub get 失败。Windows 若提示 symlink 支持，请开启开发者模式，"
            "或临时执行 `flutter config --no-enable-windows-desktop` 后重跑本脚本，"
            "完成构建再恢复设置。不要改用 --no-pub 作为第一条命令。",
            file=sys.stderr,
        )
        return 1

    run(
        [sys.executable, CHECKER, "--project", PROJECT],
        ROOT,
    )

    build = [
        flutter,
        "build",
        "apk",
        "--release",
        "--no-pub",
        "-t",
        "lib/main_field.dart",
        "--android-project-arg=kotlin.incremental=false",
    ]
    if args.build_name:
        build.append(f"--build-name={args.build_name}")
    if args.build_number:
        build.append(f"--build-number={args.build_number}")
    if args.dart_define_from_file:
        build.append(f"--dart-define-from-file={args.dart_define_from_file}")
    run(build, PROJECT)

    if not APK.is_file():
        print(f"ERROR: 构建结束但找不到 APK：{APK}", file=sys.stderr)
        return 1
    run(
        [sys.executable, CHECKER, "--project", PROJECT, "--apk", APK],
        ROOT,
    )
    digest = hashlib.sha256(APK.read_bytes()).hexdigest()
    print(f"APK: {APK}")
    print(f"SIZE: {APK.stat().st_size}")
    print(f"SHA256: {digest}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
