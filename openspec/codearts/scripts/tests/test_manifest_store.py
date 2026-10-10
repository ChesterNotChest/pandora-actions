#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""``manifest_store`` 离线单元测试：轻量清单的持久化、结构、覆盖与永久映射对照。

覆盖两类关键回归：

* 持久清单：仓库提交的 ``openspec/codearts/manifest.json`` 必须能被读回，并保持
  12 模块 / 205 工作项（12 Epic + 56 Feature + 137 Story）/ 44 SPEC / 243 Requirement；
  序列化保持「每项一行」，可 diff。
* 缓存丢失：本地镜像缺失时 ``build_from_cache`` 必须显式报错，绝不生成空清单冒充完成。

**全部只读本地文件，不触网、不写远端。**
"""

import json
import sys
import tempfile
import unittest
from pathlib import Path

_HERE = Path(__file__).resolve()
sys.path.insert(0, str(_HERE.parents[1]))          # openspec/codearts/scripts

import manifest_store as ms  # noqa: E402

REVISION = "90b0673acd9cb0b6306ea674bd905bccc2073d00"
R1, R2, R3 = "需求甲记录标识", "需求甲限制写入", "需求乙只读展示"


def write_specs(root: Path) -> Path:
    (root / "spec--a").mkdir(parents=True, exist_ok=True)
    (root / "spec--b").mkdir(parents=True, exist_ok=True)
    (root / "spec--a" / "spec.md").write_text(
        "# spec--a\n\n## Requirements\n\n"
        f"### Requirement: {R1}\n系统 SHALL 记录标识。\n\n"
        f"### Requirement: {R2}\n系统 SHALL 限制写入。\n",
        encoding="utf-8", newline="\n")
    (root / "spec--b" / "spec.md").write_text(
        "# spec--b\n\n## Requirements\n\n"
        f"### Requirement: {R3}\n系统 SHALL 只读展示。\n",
        encoding="utf-8", newline="\n")
    return root


def sample_manifest() -> dict:
    return {
        "schema_version": 1,
        "project": {"id": "P", "name": "示例项目"},
        "source_revision": REVISION,
        "modules": [{"key": "user", "id": 1, "name": "用户", "epic_id": 100}],
        "items": [
            {"key": "user.epic", "id": 100, "tracker_id": 5, "module": "user",
             "parent_id": None, "name": "用户业务表模块", "sources": []},
            {"key": "user.feature.identity", "id": 101, "tracker_id": 6, "module": "user",
             "parent_id": 100, "name": "身份", "sources": []},
            {"key": "user.story.roster", "id": 102, "tracker_id": 7, "module": "user",
             "parent_id": 101, "name": "人员录入",
             "sources": [{"spec": "spec--a", "requirements": [R1, R2]},
                         {"spec": "spec--b", "requirements": [R3]}]},
        ],
        "plans": [{"key": "plan.mind", "id": "plan-1", "type": "mind", "name": "项目需求总览"}],
    }


class ShapeTest(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp = Path(tempfile.mkdtemp(prefix="manifest-store-"))
        self.specs = write_specs(self.tmp / "specs")

    def tearDown(self) -> None:
        import shutil
        shutil.rmtree(self.tmp, ignore_errors=True)

    def check(self, data: dict, **kwargs) -> dict:
        return ms.validate(data, specs_dir=self.specs, strict_counts=False, **kwargs)

    def test_valid_manifest_passes_and_reports_counts(self) -> None:
        summary = self.check(sample_manifest())
        self.assertEqual(summary["modules"], 1)
        self.assertEqual(summary["items"], 3)
        self.assertEqual(summary["trackers"], {5: 1, 6: 1, 7: 1})
        self.assertEqual(summary["specs"], 2)
        self.assertEqual(summary["requirements"], 3)

    def test_schema_version_and_revision_are_enforced(self) -> None:
        data = sample_manifest()
        data["schema_version"] = 2
        with self.assertRaises(ms.ManifestError):
            self.check(data)
        data = sample_manifest()
        data["source_revision"] = "spec-codearts-init"
        with self.assertRaises(ms.ManifestError):
            self.check(data)

    def test_duplicate_ids_and_dangling_parent_are_rejected(self) -> None:
        data = sample_manifest()
        data["items"][1]["id"] = 100
        with self.assertRaises(ms.ManifestError):
            self.check(data)
        data = sample_manifest()
        data["items"][2]["parent_id"] = 999
        with self.assertRaises(ms.ManifestError):
            self.check(data)
        data = sample_manifest()
        data["items"][1]["tracker_id"] = 7          # Feature 冒充 Story
        with self.assertRaises(ms.ManifestError):
            self.check(data)

    def test_spec_and_requirement_must_exist_and_be_fully_covered(self) -> None:
        data = sample_manifest()
        data["items"][2]["sources"][0]["requirements"] = [R1, "不存在的需求"]
        with self.assertRaises(ms.ManifestError):
            self.check(data)
        data = sample_manifest()
        data["items"][2]["sources"] = [{"spec": "spec--a", "requirements": [R1, R2]},
                                       {"spec": "spec--b", "requirements": []}]
        with self.assertRaises(ms.ManifestError):   # spec--b 的 R3 未覆盖
            self.check(data)

    def test_strict_counts_reject_partial_manifest(self) -> None:
        with self.assertRaises(ms.ManifestError):
            ms.validate(sample_manifest(), specs_dir=self.specs, strict_counts=True)

    def test_dumps_keeps_one_line_per_entry_and_round_trips(self) -> None:
        data = sample_manifest()
        text = ms.dumps(data)
        item_lines = [line for line in text.splitlines() if '"tracker_id"' in line]
        self.assertEqual(len(item_lines), 3, "每个 item 必须独占一行")
        self.assertTrue(all(line.startswith('    {"key"') for line in item_lines))
        target = self.tmp / "manifest.json"
        ms.save(target, data)
        loaded = json.loads(target.read_text(encoding="utf-8"))
        self.assertEqual(loaded, data)
        self.assertEqual(ms.load(target, specs_dir=self.specs, strict_counts=False), data)


class CrossCheckTest(unittest.TestCase):
    def checkpoints_of(self, data: dict) -> dict:
        out = {}
        for module in data["modules"]:
            items = {e["key"]: {"issue_id": e["id"], "tracker_id": e["tracker_id"],
                                "parent_id": e["parent_id"], "name": e["name"]}
                     for e in data["items"] if e["module"] == module["key"]}
            out[module["key"]] = {"module_id": module["id"], "module_name": module["name"],
                                  "items": items}
        return out

    def test_identical_checkpoint_has_no_problems(self) -> None:
        data = sample_manifest()
        self.assertEqual(ms.cross_check_checkpoints(data, self.checkpoints_of(data)), [])

    def test_mapping_drift_is_reported(self) -> None:
        data = sample_manifest()
        checkpoints = self.checkpoints_of(data)
        checkpoints["user"]["items"]["user.story.roster"]["parent_id"] = 100
        checkpoints["user"]["items"]["user.feature.identity"]["tracker_id"] = 7
        checkpoints["user"]["items"]["user.epic"]["issue_id"] = 424242
        checkpoints["user"]["module_id"] = 99
        problems = ms.cross_check_checkpoints(data, checkpoints)
        self.assertTrue(any("user.epic" in p and "424242" in p for p in problems))
        self.assertTrue(any("tracker_id" in p for p in problems))
        self.assertTrue(any("parent_id" in p for p in problems))
        self.assertTrue(any("module_id" in p for p in problems))

    def test_missing_checkpoint_is_reported_not_ignored(self) -> None:
        data = sample_manifest()
        problems = ms.cross_check_checkpoints(data, {})
        self.assertTrue(any("缺少 checkpoint" in p for p in problems))


class CacheLossTest(unittest.TestCase):
    def test_build_from_cache_without_evidence_raises(self) -> None:
        with tempfile.TemporaryDirectory(prefix="manifest-cache-") as tmp:
            with self.assertRaises(ms.ManifestError) as ctx:
                ms.build_from_cache(Path(tmp) / "missing", source_revision=REVISION,
                                    project_id="P")
            self.assertIn("本地镜像缺少", str(ctx.exception))

    def test_build_from_cache_requires_plans_too(self) -> None:
        with tempfile.TemporaryDirectory(prefix="manifest-cache-") as tmp:
            root = Path(tmp)
            (root / "planning" / "api").mkdir(parents=True)
            with self.assertRaises(ms.ManifestError) as ctx:
                ms._plans_from_cache(root)
            self.assertIn("remote-plans.json", str(ctx.exception))


class CommittedManifestTest(unittest.TestCase):
    """仓库提交的持久清单必须可读回且规模不缩水（不依赖本地镜像）。"""

    def test_committed_manifest_keeps_full_permanent_mapping(self) -> None:
        data = ms.load(ms.DEFAULT_MANIFEST)
        summary = ms.validate(data, specs_dir=ms.DEFAULT_SPECS_DIR)
        self.assertEqual(summary["modules"], 12)
        self.assertEqual(summary["items"], 205)
        self.assertEqual(summary["trackers"], {5: 12, 6: 56, 7: 137})
        self.assertEqual(summary["plans"], 2)
        self.assertEqual(summary["specs"], 44)
        self.assertEqual(summary["requirements"], 243)
        self.assertEqual(data["source_revision"], REVISION)
        # 每个工作项都保存真实 ID、tracker、父级与来源 Requirement
        with_sources = [e for e in data["items"] if e["sources"]]
        self.assertTrue(with_sources, "至少要有带来源的条目")
        self.assertTrue(all(isinstance(e["id"], int) for e in data["items"]))
        self.assertTrue(all(e["tracker_id"] in (5, 6, 7) for e in data["items"]))


if __name__ == "__main__":
    unittest.main(verbosity=2)