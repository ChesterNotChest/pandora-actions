"""Self-contained build checks that do not require a Flutter or Android build.

The executable build-time checks live in scripts/build-admin-web.sh,
scripts/build-field-apk.py and scripts/ci/run_checks.py. These tests lock the
policy and the distributed font coverage so a later edit cannot silently drop
the local engine, the embedded glyphs or the CI gate.
"""
import bisect
import re
import struct
import unittest
from xml.etree import ElementTree
from pathlib import Path


ROOT = Path(__file__).resolve().parents[3]
ACTION = ROOT / "pandora_actions"
SERVER = ROOT / "pandora_server/src/com/pandora/server"
FONT = ACTION / "assets/fonts/NotoSansSC-VF.ttf"


def without_comments(source):
    source = re.sub(r"/\*.*?\*/", "", source, flags=re.S)
    return re.sub(r"//[^\n]*", "", source)


def table_directory(data):
    if len(data) < 12:
        raise ValueError("font file is too short")
    count = struct.unpack_from(">H", data, 4)[0]
    tables = {}
    for index in range(count):
        record = 12 + index * 16
        if record + 16 > len(data):
            raise ValueError("truncated table directory")
        tag, _checksum, offset, length = struct.unpack_from(">4sIII", data, record)
        tables[tag.decode("latin1")] = (offset, length)
    return tables


def cmap_ranges(data, tables):
    if "cmap" not in tables:
        raise ValueError("font has no cmap table")
    cmap_offset, _ = tables["cmap"]
    _version, count = struct.unpack_from(">HH", data, cmap_offset)
    ranges = []
    for index in range(count):
        record = cmap_offset + 4 + index * 8
        _platform, _encoding, relative = struct.unpack_from(">HHI", data, record)
        subtable = cmap_offset + relative
        fmt = struct.unpack_from(">H", data, subtable)[0]
        if fmt == 12:
            groups = struct.unpack_from(">I", data, subtable + 12)[0]
            for group in range(groups):
                start, end, _glyph = struct.unpack_from(
                    ">III", data, subtable + 16 + group * 12
                )
                ranges.append((start, end))
        elif fmt == 4:
            seg_count = struct.unpack_from(">H", data, subtable + 6)[0] // 2
            end_offset = subtable + 14
            start_offset = end_offset + seg_count * 2 + 2
            for segment in range(seg_count):
                end = struct.unpack_from(">H", data, end_offset + segment * 2)[0]
                start = struct.unpack_from(">H", data, start_offset + segment * 2)[0]
                if start == 0xFFFF and end == 0xFFFF:
                    continue
                ranges.append((start, end))
    ranges.sort()
    merged = []
    for start, end in ranges:
        if start > end:
            continue
        if merged and start <= merged[-1][1] + 1:
            merged[-1] = (merged[-1][0], max(merged[-1][1], end))
        else:
            merged.append((start, end))
    return merged


def contains(ranges, codepoint):
    index = bisect.bisect_right(ranges, (codepoint, 0x10FFFF)) - 1
    return index >= 0 and ranges[index][0] <= codepoint <= ranges[index][1]


def fvar_axes(data, tables):
    if "fvar" not in tables:
        return {}
    offset, _length = tables["fvar"]
    axes_offset, _reserved, axis_count, axis_size = struct.unpack_from(
        ">HHHH", data, offset + 4
    )
    axes = {}
    for index in range(axis_count):
        record = offset + axes_offset + index * axis_size
        tag = data[record : record + 4].decode("latin1")
        minimum, default, maximum = struct.unpack_from(">iii", data, record + 4)
        axes[tag] = (minimum / 65536.0, default / 65536.0, maximum / 65536.0)
    return axes


class SelfContainedBuildTest(unittest.TestCase):
    def test_web_build_disables_cdn_and_native_build_omits_the_web_only_flag(self):
        web = (ROOT / "scripts/build-admin-web.sh").read_text(encoding="utf-8")
        self.assertRegex(web, r'"\$\{FLUTTER_BIN\}"\s+build\s+web')
        self.assertIn("--no-web-resources-cdn", web)
        self.assertIn('useLocalCanvasKit":true', web)
        self.assertIn('prepare_web_fonts.py', web)
        self.assertIn('--web-dir build/web --check', web)
        self.assertIn('web-fonts.json', web)

        native = (ROOT / "scripts/build-field-apk.py").read_text(encoding="utf-8")
        apk_build = re.search(r'"build",\s*"apk"', native)
        self.assertIsNotNone(apk_build, "APK build command is missing")
        self.assertNotIn("--no-web-resources-cdn", native)
        self.assertIn('"pub", "get", "--enforce-lockfile"', native)
        self.assertIn('"--no-pub"', native)
        self.assertIn('APK = PROJECT / "build/app/outputs/flutter-apk/app-release.apk"', native)
        self.assertIn("shutil.move(str(APK), output_apk)", native)
        self.assertNotIn("pandoraBuildDirectory", native)
        self.assertLess(
            native.index('"pub", "get", "--enforce-lockfile"'),
            apk_build.start(),
            "official dependency resolution must run before the --no-pub build",
        )

    def test_ci_runs_the_self_contained_checks(self):
        workflow = (ROOT / ".github/workflows/ci.yml").read_text(encoding="utf-8")
        for command in (
            "run_checks.py frontend-build",
            "run_checks.py frontend-android-plugin",
            "run_checks.py contract",
            "run_checks.py contract-skeleton",
        ):
            with self.subTest(command=command):
                self.assertIn(command, workflow)
        self.assertIn(
            "needs: [specs, backend, frontend, contract, contract-skeleton]",
            workflow,
        )

    def test_server_external_http_is_confined_to_configured_integrations(self):
        hits = []
        for path in SERVER.rglob("*.java"):
            if "/tests/" in path.as_posix():
                continue
            source = without_comments(path.read_text(encoding="utf-8"))
            if any(
                token in source
                for token in (
                    "java.net.http",
                    "HttpClient",
                    "openConnection(",
                    "RestTemplate",
                    "WebClient",
                )
            ):
                hits.append(path.relative_to(SERVER).as_posix())
        self.assertEqual(sorted(hits), [
            "services/HolidayCalendarModule/JdkHolidayHttpTransport.java",
            "services/shared/ai/OpenAiCompatibleModelClient.java",
            "services/shared/messaging/MessageDelivery.java",
        ])

    def test_client_sources_do_not_embed_ai_endpoint_or_credentials(self):
        for path in (ACTION / "lib").rglob("*.dart"):
            source = path.read_text(encoding="utf-8")
            for token in ("AI_BASE_URL", "AI_API_KEY", "AI_MODEL", "api.openai.com"):
                with self.subTest(file=path.as_posix(), token=token):
                    self.assertNotIn(token, source)

    def test_android_manifest_keeps_image_picker_permissions_minimal(self):
        manifest = ElementTree.parse(ACTION / "android/app/src/main/AndroidManifest.xml")
        name = "{http://schemas.android.com/apk/res/android}name"
        node = "{http://schemas.android.com/tools}node"
        storage = {"android.permission.READ_EXTERNAL_STORAGE", "android.permission.WRITE_EXTERNAL_STORAGE"}
        removed = set()
        for entry in manifest.getroot():
            if not entry.tag.startswith("uses-permission"):
                continue
            permission = entry.get(name)
            self.assertNotEqual("android.permission.READ_MEDIA_IMAGES", permission)
            if permission in storage:
                self.assertEqual("uses-permission", entry.tag)
                self.assertEqual("remove", entry.get(node), permission)
                removed.add(permission)
        self.assertEqual(storage, removed, "必须在合并清单时移除 UTDID 引入的存储权限")

    def test_font_covers_assigned_cjk_and_keeps_the_weight_axis(self):
        data = FONT.read_bytes()
        tables = table_directory(data)
        ranges = cmap_ranges(data, tables)
        missing = [
            codepoint
            for codepoint in range(0x4E00, 0x9FF0)
            if not contains(ranges, codepoint)
        ]
        self.assertEqual(missing, [], "embedded font lost assigned CJK codepoints")

        axes = fvar_axes(data, tables)
        self.assertIn("wght", axes, "embedded font has no weight axis")
        minimum, _default, maximum = axes["wght"]
        self.assertLessEqual(minimum, 100)
        self.assertGreaterEqual(maximum, 900)


if __name__ == "__main__":
    unittest.main()
