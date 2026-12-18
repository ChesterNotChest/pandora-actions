#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""``manifest_store`` 离线单元测试：轻量清单的持久化、结构、覆盖、规模期望与冻结基线。

覆盖三类关键回归：

* 持久清单：仓库提交的 ``openspec/codearts/manifest.json`` 必须能被读回，并保持**结构契约**
  （真实 ID 唯一、层级闭合、模块↔Epic、每级齐全）与**当前 SPEC inventory 完整覆盖**；
  规模只在显式传入期望/冻结基线时才比对 —— 初始化快照（12 模块 / 205 项 / 12-56-137 /
  44 SPEC / 243 Requirement）作为**历史下限**仍可验证，但不再是永久上限。
* 规模演进：默认校验不因条目增减而失败；显式期望与冻结基线必须能拒绝缺失/重复/漂移。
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

REVISION = "43ab430caab7581a6404d875cc646d751836ee6d"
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


def two_module_manifest() -> dict:
    """两模块、层级完整、SPEC 覆盖完整的清单：用于跨模块挂父/多 Epic 回归。"""
    data = sample_manifest()
    data["modules"].append({"key": "task", "id": 2, "name": "任务", "epic_id": 200})
    data["items"] = [
        {"key": "user.epic", "id": 100, "tracker_id": 5, "module": "user",
         "parent_id": None, "name": "用户业务表模块", "sources": []},
        {"key": "user.feature.identity", "id": 101, "tracker_id": 6, "module": "user",
         "parent_id": 100, "name": "身份", "sources": []},
        {"key": "user.story.roster", "id": 102, "tracker_id": 7, "module": "user",
         "parent_id": 101, "name": "人员录入",
         "sources": [{"spec": "spec--a", "requirements": [R1, R2]}]},
        {"key": "task.epic", "id": 200, "tracker_id": 5, "module": "task",
         "parent_id": None, "name": "任务业务表模块", "sources": []},
        {"key": "task.feature.assign", "id": 201, "tracker_id": 6, "module": "task",
         "parent_id": 200, "name": "指派", "sources": []},
        {"key": "task.story.queue", "id": 202, "tracker_id": 7, "module": "task",
         "parent_id": 201, "name": "队列",
         "sources": [{"spec": "spec--b", "requirements": [R3]}]},
    ]
    return data


class ShapeTest(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp = Path(tempfile.mkdtemp(prefix="manifest-store-"))
        self.specs = write_specs(self.tmp / "specs")

    def tearDown(self) -> None:
        import shutil
        shutil.rmtree(self.tmp, ignore_errors=True)

    def check(self, data: dict, **kwargs) -> dict:
        return ms.validate(data, specs_dir=self.specs, strict_counts=False, **kwargs)

    def test_retirement_marker_is_limited_to_the_recorded_historical_story(self):
        data = two_module_manifest()
        story = data["items"][-1]
        story.update(key="task.story.source-derivation", id=71163464,
                     sources=[], retired=True)
        ms.validate(data, specs_dir=None, strict_counts=False)
        story["sources"] = [{"spec": "spec--b", "requirements": [R3]}]
        with self.assertRaises(ms.ManifestError):
            ms.validate(data, specs_dir=None, strict_counts=False)
        story["sources"] = []
        story["id"] = 202
        with self.assertRaises(ms.ManifestError):
            ms.validate(data, specs_dir=None, strict_counts=False)

        draft = {"epic": {"key": "task.epic", "features": [{
            "key": "task.feature.record", "stories": [{
                "key": "task.story.source-derivation", "retired": True,
                "sources": [{"spec": "backend--task", "requirements": []}],
            }],
        }]}}
        self.assertTrue(ms._draft_nodes(draft)[-1]["retired"])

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

    def test_duplicate_module_ids_and_epic_ids_are_rejected(self) -> None:
        """module id 唯一性曾被写成 len(id)==len(id) 的恒真比较，这里锁死真实回归。"""
        data = two_module_manifest()
        self.check(data)                                          # 基线先确认可通过
        data["modules"][1]["id"] = data["modules"][0]["id"] = 1    # 两个模块共用 id
        with self.assertRaises(ms.ManifestError) as ctx:
            self.check(data)
        self.assertIn("重复 id", str(ctx.exception))

        data = two_module_manifest()
        data["modules"][1]["epic_id"] = 100                        # 两个模块登记同一 Epic
        with self.assertRaises(ms.ManifestError) as ctx:
            self.check(data)
        self.assertIn("被多个模块登记", str(ctx.exception))

    def test_cross_module_parent_is_rejected(self) -> None:
        """父级 tracker 类型对、但父级属于别的模块时必须拒绝（两模块互换父级）。"""
        data = two_module_manifest()
        self.check(data)
        # 互换 Feature/Story 的父子归属：层级仍闭合、类型仍正确、SPEC 覆盖不变。
        by_key = {e["key"]: e for e in data["items"]}
        by_key["user.story.roster"]["parent_id"] = 201
        by_key["task.story.queue"]["parent_id"] = 101
        by_key["user.feature.identity"]["parent_id"] = 200
        by_key["task.feature.assign"]["parent_id"] = 100
        with self.assertRaises(ms.ManifestError) as ctx:
            self.check(data)
        self.assertIn("属于其他模块", str(ctx.exception))

    def test_extra_epic_in_registered_module_is_rejected(self) -> None:
        """取消失例总数比对后，同模块的额外 Epic 仍必须拒绝（每模块恰好一个 Epic）。"""
        data = sample_manifest()
        self.check(data)
        data["items"].append({"key": "user.epic.extra", "id": 103, "tracker_id": 5,
                              "module": "user", "parent_id": None, "name": "同模块额外 Epic",
                              "sources": []})
        with self.assertRaises(ms.ManifestError) as ctx:
            self.check(data)
        self.assertIn("不是任何模块登记的 epic_id", str(ctx.exception))

    def test_requirement_covered_only_by_epic_or_feature_is_rejected(self) -> None:
        """覆盖必须落在 Story 上：把 Requirement 挪到 Epic/Feature 后仍必须 FAIL。

        此时所有来源依然引用真实的 SPEC/Requirement（旧校验会通过），只有"必须由 Story 承载"
        这条能拦住——不允许用祖先来源冒充覆盖。
        """
        data = sample_manifest()
        by_key = {e["key"]: e for e in data["items"]}
        by_key["user.epic"]["sources"] = [{"spec": "spec--a", "requirements": [R1, R2]}]
        by_key["user.feature.identity"]["sources"] = [{"spec": "spec--b", "requirements": [R3]}]
        by_key["user.story.roster"]["sources"] = []
        with self.assertRaises(ms.ManifestError) as ctx:
            self.check(data)
        self.assertIn("未被任何 Story 覆盖", str(ctx.exception))

    def test_strict_counts_reject_partial_manifest(self) -> None:
        # 兼容开关：显式要求初始化批次规模时才比对，且缺项/重复仍拒绝。
        with self.assertRaises(ms.ManifestError):
            ms.validate(sample_manifest(), specs_dir=self.specs, strict_counts=True)

    def test_default_does_not_pin_initialization_counts(self) -> None:
        """默认校验不把 12/205/44/243 当永久上限：小规模但完整的清单必须通过。"""
        summary = ms.validate(sample_manifest(), specs_dir=self.specs)
        self.assertEqual(summary["profile"]["modules"], 1)
        self.assertEqual(summary["profile"]["items"], 3)
        self.assertIsNone(summary["expectation"])
        self.assertTrue(ms.compare_profile(summary["profile"], ms.INITIALIZATION_ITEM_PROFILE),
                        "小规模清单与初始化快照本就不同，但默认不应据此失败")

    def test_explicit_expectation_accepts_matching_profile_and_rejects_other(self) -> None:
        ms.validate(sample_manifest(), specs_dir=self.specs,
                    expect={"modules": 1, "items": 3, "trackers": {5: 1, 6: 1, 7: 1}})
        with self.assertRaises(ms.ManifestError) as ctx:
            ms.validate(sample_manifest(), specs_dir=self.specs, expect="initialization-items")
        self.assertIn("规模与显式期望不一致", str(ctx.exception))

    def test_frozen_baseline_round_trip_and_drift_detection(self) -> None:
        data = sample_manifest()
        frozen = ms.freeze_baseline(data, specs_dir=self.specs, frozen_at="2026-10-11T00:00:00+00:00")
        path = ms.save_baseline(self.tmp / "baseline.json", frozen)
        loaded = ms.load_baseline(path)
        self.assertEqual(loaded["profile"]["items"], 3)
        self.assertEqual(ms.validate(data, specs_dir=self.specs, baseline=loaded)["baseline_checked"],
                         True)

        # 冻结基线里存在、当前清单缺失（结构仍合法）：必须报缺失，而不是静默通过。
        shrunk = json.loads(json.dumps(loaded))
        shrunk["items"]["9999"] = {"key": "user.story.gone", "tracker_id": 7, "module": "user",
                                   "parent_id": 101, "name": "已撤下的故事"}
        with self.assertRaises(ms.ManifestError) as ctx:
            ms.validate(data, specs_dir=self.specs, baseline=shrunk)
        self.assertIn("冻结基线", str(ctx.exception))
        self.assertIn("缺失", str(ctx.exception))

        # 当前清单新增条目（有意演进场景也要显式重新冻结，不能悄悄过）。
        grown = sample_manifest()
        grown["items"].append({"key": "user.story.extra", "id": 103, "tracker_id": 7,
                               "module": "user", "parent_id": 101, "name": "新增故事",
                               "sources": []})
        with self.assertRaises(ms.ManifestError) as ctx:
            ms.validate(grown, specs_dir=self.specs, baseline=loaded)
        self.assertIn("新增", str(ctx.exception))

        drifted = sample_manifest()
        drifted["items"][1]["name"] = "改过的名称"
        with self.assertRaises(ms.ManifestError) as ctx:
            ms.validate(drifted, specs_dir=self.specs, baseline=loaded)
        self.assertIn("name", str(ctx.exception))

    def test_every_current_spec_and_feature_must_be_covered(self) -> None:
        (self.specs / "spec--c").mkdir()
        (self.specs / "spec--c" / "spec.md").write_text(
            "### Requirement: 需求丙仍未录入\n系统 SHALL 保留待办。\n", encoding="utf-8",
            newline="\n")
        with self.assertRaises(ms.ManifestError) as ctx:
            self.check(sample_manifest())
        self.assertIn("未被任何 Story 覆盖", str(ctx.exception))

        data = sample_manifest()
        data["items"] = [e for e in data["items"] if e["tracker_id"] != 7]   # 去掉 Story
        with self.assertRaises(ms.ManifestError) as ctx:
            self.check(data)
        self.assertIn("下没有 Story", str(ctx.exception))

    def test_module_registry_is_enforced_only_when_given(self) -> None:
        data = sample_manifest()
        ms.validate(data, specs_dir=self.specs, module_registry=["user"])
        with self.assertRaises(ms.ManifestError) as ctx:
            ms.validate(data, specs_dir=self.specs, module_registry=["user", "task"])
        self.assertIn("登记表", str(ctx.exception))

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
    """仓库提交的持久清单必须可读回、结构完整，并且仍等于初始化冻结快照（记录性断言）。

    注意：这里**不读工作树 SPEC**（SPEC 正并行改动，``openspec/specs`` 与清单的覆盖关系
    由最终冻结阶段重新生成后核对），所以 ``specs_dir=None``：只校验与规模无关的结构契约。
    """

    def committed(self) -> dict:
        return ms.load(ms.DEFAULT_MANIFEST, specs_dir=None)

    def test_committed_manifest_keeps_structural_contracts(self) -> None:
        data = self.committed()
        summary = ms.validate(data, specs_dir=None, module_registry=ms.MODULE_ORDER)
        self.assertEqual(summary["modules"], len(ms.MODULE_ORDER))
        self.assertEqual(data["source_revision"], REVISION)
        self.assertEqual(summary["plans"], 2)
        with_sources = [e for e in data["items"] if e["sources"]]
        self.assertTrue(with_sources, "至少要有带来源的条目")
        self.assertTrue(all(isinstance(e["id"], int) for e in data["items"]))
        self.assertTrue(all(e["tracker_id"] in ms.MANIFEST_TRACKERS for e in data["items"]))
        self.assertEqual(len({e["key"] for e in data["items"]}), len(data["items"]),
                         "来源标识必须唯一")
        self.assertEqual(len({e["id"] for e in data["items"]}), len(data["items"]),
                         "真实 ID 必须唯一")

    def test_committed_manifest_evolves_beyond_initialization_snapshot(self) -> None:
        """历史快照是**下限**而不是永久上限：初始 12 Epic 与全部模块仍在，规模只增不减。

        同步后清单合法地大于初始化快照（新增 Feature/Story 补齐覆盖），因此显式按快照核对
        必须失败 —— 这正是「计数不是永久契约」的证据；结构契约仍由默认校验把住。
        """
        data = self.committed()
        summary = ms.validate(data, specs_dir=None, module_registry=ms.MODULE_ORDER)
        snapshot = ms.INITIALIZATION_ITEM_PROFILE
        self.assertEqual(summary["trackers"][5], summary["modules"],
                         "每个模块必须恰有一个 Epic")
        self.assertGreaterEqual(summary["trackers"][5], snapshot["trackers"][5])
        self.assertGreaterEqual(summary["items"], snapshot["items"])
        self.assertGreaterEqual(summary["modules"], snapshot["modules"])
        self.assertTrue(ms.compare_profile(summary["profile"], ms.INITIALIZATION_PROFILE),
                        "清单规模已随同步演进，不应再逐项等于初始化快照")
        self.assertEqual(ms.compare_profile(ms.INITIALIZATION_PROFILE,
                                           ms.INITIALIZATION_PROFILE), [])
        with self.assertRaises(ms.ManifestError) as ctx:
            ms.validate(data, specs_dir=None, expect="initialization-items")
        self.assertIn("规模与显式期望不一致", str(ctx.exception))

    def test_committed_manifest_passes_without_any_count_expectation(self) -> None:
        """默认校验不比对固定规模：未来清单增减不会因为「不再是 205」而失败。"""
        data = self.committed()
        summary = ms.validate(data, specs_dir=None, module_registry=ms.MODULE_ORDER)
        self.assertIsNone(summary["expectation"])
        self.assertGreater(summary["items"], 0)


class SpecMigrationBaselineTest(unittest.TestCase):
    """显式迁移映射下的冻结基线比对：改名/单条换挂不算漂移，真实漂移照旧失败。

    合成结构（全是临时 fixture，不读工作树、不触网）：

    * 当前 SPEC：``backend--user``（含从 data-access 换挂过来的 ``MOVED_TARGET``）与
      ``standard--backend-data-access``（``backend--data-access`` 改名而来）；
    * 冻结基线：冻结当时写的是旧名字 —— ``backend--user`` / ``backend--security`` /
      ``backend--data-access``；
    * 当前清单：来源已迁到当前名字。
    """

    MOVED_SOURCE = "密码的散列转换与持久化集中在一处"
    MOVED_TARGET = "密码散列与退出会话集中在一处"
    R_IDENTITY = "人员身份与生命周期"
    R_ADMIN = "人员增删仅限管理员"
    R_SESSION = "退出后会话失效"
    R_ACCESS = "数据访问边界"

    def setUp(self) -> None:
        self.tmp = Path(tempfile.mkdtemp(prefix="manifest-migrations-"))
        self.specs = self.tmp / "specs"
        (self.specs / "backend--user").mkdir(parents=True)
        (self.specs / "backend--user" / "spec.md").write_text(
            "".join(f"### Requirement: {title}\n系统 SHALL 满足该要求。\n\n"
                    for title in (self.R_IDENTITY, self.R_ADMIN, self.MOVED_TARGET, self.R_SESSION)),
            encoding="utf-8", newline="\n")
        (self.specs / "standard--backend-data-access").mkdir(parents=True)
        (self.specs / "standard--backend-data-access" / "spec.md").write_text(
            f"### Requirement: {self.R_ACCESS}\n系统 SHALL 约束数据访问边界。\n",
            encoding="utf-8", newline="\n")
        payload = {
            "schema_version": 1,
            "spec_aliases": {"backend--data-access": "standard--backend-data-access",
                             "backend--security": "backend--user"},
            "requirement_aliases": [
                {"source_spec": "backend--data-access",
                 "source_requirement": self.MOVED_SOURCE,
                 "target_spec": "backend--user",
                 "target_requirement": self.MOVED_TARGET},
            ],
        }
        self.migrations_path = self.tmp / "spec-migrations.json"
        self.migrations_path.write_text(json.dumps(payload, ensure_ascii=False),
                                        encoding="utf-8", newline="\n")
        self.migrations, problems = ms.load_migrations(self.migrations_path)
        self.assertEqual(problems, [])
        self.assertFalse(self.migrations.is_empty())

    def tearDown(self) -> None:
        import shutil
        shutil.rmtree(self.tmp, ignore_errors=True)

    def _items(self, sources: dict[str, dict[str, list[str]]]) -> list[dict]:
        """按 ``{item_key: {module: {spec: [Requirement]}}}`` 拼装三层结构。"""
        def source_list(key: str) -> list[dict]:
            out: list[dict] = []
            for module, specs in sources.get(key, {}).items():
                for spec, requirements in specs.items():
                    out.append({"spec": spec, "requirements": list(requirements)})
            return out

        return [
            {"key": "user.epic", "id": 100, "tracker_id": 5, "module": "user",
             "parent_id": None, "name": "用户业务表模块", "sources": source_list("user.epic")},
            {"key": "user.feature.identity", "id": 101, "tracker_id": 6, "module": "user",
             "parent_id": 100, "name": "身份", "sources": source_list("user.feature.identity")},
            {"key": "user.story.identity", "id": 102, "tracker_id": 7, "module": "user",
             "parent_id": 101, "name": "人员录入与增删",
             "sources": source_list("user.story.identity")},
            {"key": "user.story.session", "id": 103, "tracker_id": 7, "module": "user",
             "parent_id": 101, "name": "退出后会话失效",
             "sources": source_list("user.story.session")},
            {"key": "common.epic", "id": 200, "tracker_id": 5, "module": "common",
             "parent_id": None, "name": "公共能力", "sources": source_list("common.epic")},
            {"key": "common.feature.data", "id": 201, "tracker_id": 6, "module": "common",
             "parent_id": 200, "name": "数据访问", "sources": source_list("common.feature.data")},
            {"key": "common.story.password", "id": 202, "tracker_id": 7, "module": "common",
             "parent_id": 201, "name": "密码散列集中处理",
             "sources": source_list("common.story.password")},
            {"key": "common.story.boundary", "id": 203, "tracker_id": 7, "module": "common",
             "parent_id": 201, "name": "数据访问边界",
             "sources": source_list("common.story.boundary")},
        ]

    def legacy_manifest(self) -> dict:
        """迁移前写下的清单（冻结基线就是从这种形态冻结出来的）。"""
        return {
            "schema_version": 1,
            "project": {"id": "P", "name": "示例项目"},
            "source_revision": REVISION,
            "modules": [{"key": "user", "id": 1, "name": "用户", "epic_id": 100},
                        {"key": "common", "id": 2, "name": "公共能力", "epic_id": 200}],
            "items": self._items({
                "user.story.identity": {"user": {"backend--user": [self.R_IDENTITY, self.R_ADMIN]}},
                "user.story.session": {"user": {"backend--security": [self.R_SESSION]}},
                "common.story.password": {"common": {"backend--data-access": [self.MOVED_SOURCE]}},
                "common.story.boundary": {"common": {"backend--data-access": [self.R_ACCESS]}},
            }),
            "plans": [],
        }

    def current_manifest(self) -> dict:
        """父代理迁移后的清单：来源已是当前规格名，单条 Requirement 落在 user 上。"""
        data = self.legacy_manifest()
        data["items"] = self._items({
            "user.story.identity": {"user": {"backend--user": [self.R_IDENTITY, self.R_ADMIN]}},
            "user.story.session": {"user": {"backend--user": [self.R_SESSION]}},
            "common.story.password": {"common": {"backend--user": [self.MOVED_TARGET]}},
            "common.story.boundary": {"common": {"standard--backend-data-access": [self.R_ACCESS]}},
        })
        return data

    def baseline(self) -> dict:
        """冻结基线：冻结当时的旧名字（``specs_dir=None``，只取来源映射与画像）。"""
        return ms.freeze_baseline(self.legacy_manifest(), specs_dir=None,
                                  frozen_at="2026-10-11T00:00:00+00:00")

    def test_frozen_baseline_needs_the_mapping_to_see_renames(self) -> None:
        frozen = self.baseline()
        self.assertEqual(sorted(frozen["specs"]),
                         ["backend--data-access", "backend--security", "backend--user"])
        current = self.current_manifest()
        # 不给映射：改名被读成「已无覆盖 / Requirement 缺失」（本轮要消除的假失败）
        without = ms.compare_to_baseline(current, frozen, specs_dir=self.specs)
        self.assertTrue(any("backend--security" in p for p in without), without)
        self.assertTrue(any("backend--data-access" in p for p in without), without)
        # 给映射：改名与单条换挂都不算漂移
        self.assertEqual(ms.compare_to_baseline(current, frozen, specs_dir=self.specs,
                                                migrations=self.migrations), [])

    def test_validate_accepts_baseline_with_mapping(self) -> None:
        frozen = self.baseline()
        current = self.current_manifest()
        with self.assertRaises(ms.ManifestError):
            ms.validate(current, specs_dir=self.specs, baseline=frozen)
        summary = ms.validate(current, specs_dir=self.specs, baseline=frozen,
                              migrations=self.migrations)
        self.assertTrue(summary["baseline_checked"])

    def test_real_drift_still_fails_under_the_mapping(self) -> None:
        frozen = self.baseline()
        for field, value, fragment in (("parent_id", 100, "parent_id"),
                                       ("module", "common", "module"),
                                       ("name", "改过的名称", "name")):
            with self.subTest(field=field):
                data = self.current_manifest()
                by_key = {entry["key"]: entry for entry in data["items"]}
                by_key["user.story.identity"][field] = value
                problems = ms.compare_to_baseline(data, frozen, specs_dir=self.specs,
                                                  migrations=self.migrations)
                self.assertTrue(any(fragment in p for p in problems), problems)
        # 真缺失 / 真新增同样照旧失败，映射不能把它们糊过去
        shrunk = self.current_manifest()
        shrunk["items"] = [e for e in shrunk["items"] if e["id"] != 103]
        problems = ms.compare_to_baseline(shrunk, frozen, specs_dir=self.specs,
                                          migrations=self.migrations)
        self.assertTrue(any("缺失" in p for p in problems), problems)
        grown = self.current_manifest()
        grown["items"].append({"key": "user.story.extra", "id": 104, "tracker_id": 7,
                               "module": "user", "parent_id": 101, "name": "新增故事",
                               "sources": []})
        problems = ms.compare_to_baseline(grown, frozen, specs_dir=self.specs,
                                          migrations=self.migrations)
        self.assertTrue(any("新增" in p for p in problems), problems)

    def test_registered_legacy_names_are_normalised_unregistered_still_fail(self) -> None:
        legacy = self.legacy_manifest()
        with self.assertRaises(ms.ManifestError) as ctx:
            ms.validate(legacy, specs_dir=self.specs)
        self.assertIn("不存在的 SPEC", str(ctx.exception))
        # 已登记的旧名归一后仍要求目标真实存在：合法清单直接通过
        summary = ms.validate(legacy, specs_dir=self.specs, migrations=self.migrations)
        self.assertEqual(summary["specs"], 2)
        unknown = self.legacy_manifest()
        unknown["items"][6]["sources"] = [{"spec": "backend--未登记", "requirements": [self.R_ACCESS]}]
        with self.assertRaises(ms.ManifestError) as ctx:
            ms.validate(unknown, specs_dir=self.specs, migrations=self.migrations)
        self.assertIn("不存在的 SPEC", str(ctx.exception))

    def test_empty_requirement_source_still_checks_spec_existence(self) -> None:
        """``requirements`` 为空也要校验规格存在：不能因为列表为空就静默放过。"""
        data = self.legacy_manifest()
        data["items"][3]["sources"] = [{"spec": "backend--未登记", "requirements": []}]
        with self.assertRaises(ms.ManifestError) as ctx:
            ms.validate(data, specs_dir=self.specs, migrations=self.migrations)
        self.assertIn("不存在的 SPEC", str(ctx.exception))

    def test_build_from_cache_normalises_sources_into_current_names(self) -> None:
        merged = ms._normalise_sources(
            [{"spec": "backend--data-access", "requirements": [self.MOVED_SOURCE, self.R_ACCESS]},
             {"spec": "backend--security", "requirements": [self.R_SESSION]},
             {"spec": "backend--user", "requirements": [self.R_SESSION]}],
            {"backend--user", "standard--backend-data-access"}, self.migrations)
        self.assertEqual(merged, [
            {"spec": "backend--user", "requirements": [self.MOVED_TARGET, self.R_SESSION]},
            {"spec": "standard--backend-data-access", "requirements": [self.R_ACCESS]},
        ])
        with self.assertRaises(ms.ManifestError):
            ms._normalise_sources([{"spec": "backend--未登记", "requirements": [self.R_ACCESS]}],
                                  {"backend--user"}, self.migrations)


if __name__ == "__main__":
    unittest.main(verbosity=2)
