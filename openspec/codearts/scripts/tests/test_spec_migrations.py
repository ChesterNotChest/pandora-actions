#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""``spec_migrations`` 离线单元测试：显式迁移映射的解析、优先级与 fail-closed 边界。

只读/只写临时目录，不触网、不改仓库任何文件、不改任何历史证据。

覆盖目标：
  1. 缺文件 = 未登记（不是错误；所有归一都是恒等，旧名字照旧失败）；
  2. 结构非法（版本/类型/重复/环）必须**报出问题**而不是静默当没登记；
  3. 正常改名：旧规格名 → 当前规格名；未登记名字原样返回；
  4. 单条 Requirement 迁移：``requirement_aliases`` 优先于 ``spec_aliases``；
  5. 合并后同一个 SPEC 的重复来源在 ``pairs()`` 里去重（保序）。
"""

import json
import sys
import tempfile
import unittest
from pathlib import Path

_HERE = Path(__file__).resolve()
sys.path.insert(0, str(_HERE.parents[1]))          # openspec/codearts/scripts

import spec_migrations as sm  # noqa: E402

MOVED_SOURCE = "密码的散列转换与持久化集中在一处"
MOVED_TARGET = "密码散列与退出会话集中在一处"
REQ_IDENTITY = "人员身份与生命周期"
REQ_ADMIN = "人员增删仅限管理员"
REQ_SESSION = "退出后会话失效"


def standard_payload() -> dict:
    """合成一份真实的迁移形态：7 份 backend-- 改 standard--backend-、security 并入 user、
    data-access 的一条 Requirement 换挂到 user 并更名。"""
    return {
        "schema_version": 1,
        "spec_aliases": {
            "backend--server-foundation": "standard--backend-server-foundation",
            "backend--data-access": "standard--backend-data-access",
            "backend--data-model-common": "standard--backend-data-model-common",
            "backend--api-contract": "standard--backend-api-contract",
            "backend--transport-security": "standard--backend-transport-security",
            "backend--containerized-deployment": "standard--backend-containerized-deployment",
            "backend--admin-web-hosting": "standard--backend-admin-web-hosting",
            "backend--security": "backend--user",
        },
        "requirement_aliases": [
            {"source_spec": "backend--data-access",
             "source_requirement": MOVED_SOURCE,
             "target_spec": "backend--user",
             "target_requirement": MOVED_TARGET},
        ],
    }


def write_migrations(root: Path, payload) -> Path:
    path = root / "spec-migrations.json"
    text = payload if isinstance(payload, str) else json.dumps(payload, ensure_ascii=False)
    path.write_text(text, encoding="utf-8", newline="\n")
    return path


class MissingFileTest(unittest.TestCase):
    """没有映射文件 = 没有登记任何映射：不是错误，也不能把旧名字自动当合法。"""

    def test_absent_file_reports_no_problem_and_is_identity(self) -> None:
        with tempfile.TemporaryDirectory(prefix="spec-migrations-") as tmp:
            migrations, problems = sm.load_or_report(Path(tmp) / "absent.json")
        self.assertEqual(problems, [])
        self.assertTrue(migrations.is_empty())
        self.assertEqual(migrations.spec("backend--data-access"), "backend--data-access")
        self.assertEqual(migrations.requirement("backend--user", REQ_IDENTITY),
                         ("backend--user", REQ_IDENTITY))
        self.assertFalse(migrations.is_spec_alias("backend--data-access"))
        self.assertEqual(migrations.pairs("backend--security", [REQ_SESSION]),
                         [("backend--security", REQ_SESSION)])

    def test_module_level_empty_instance_is_identity(self) -> None:
        """``EMPTY`` 是公开的恒等映射：显式「不做迁移兼容」时可直接注入。"""
        self.assertTrue(sm.EMPTY.is_empty())
        self.assertEqual(sm.EMPTY.spec("backend--security"), "backend--security")
        self.assertEqual(sm.EMPTY.requirement("backend--security", REQ_SESSION),
                         ("backend--security", REQ_SESSION))
        self.assertEqual(sm.EMPTY.pairs("backend--security", [REQ_SESSION]),
                         [("backend--security", REQ_SESSION)])
        self.assertFalse(sm.EMPTY.is_spec_alias("backend--security"))
        self.assertEqual(sm.EMPTY.spec_pairs(), [])

    def test_default_path_follows_env_override(self) -> None:
        """``CODEARTS_SPEC_MIGRATIONS`` 覆盖默认位置（调用的隔离手段）。"""
        import os
        previous = os.environ.get(sm.ENV_VAR)
        os.environ[sm.ENV_VAR] = str(Path(tempfile.gettempdir()) / "no-such-migrations.json")
        try:
            self.assertEqual(sm.default_path().name, "no-such-migrations.json")
            migrations, problems = sm.load_or_report()
            self.assertEqual(problems, [])
            self.assertTrue(migrations.is_empty())
        finally:
            if previous is None:
                os.environ.pop(sm.ENV_VAR, None)
            else:
                os.environ[sm.ENV_VAR] = previous


class MalformedTest(unittest.TestCase):
    """登记坏了必须报出来：静默退回「未登记」会把改名误报成假 source。"""

    def check(self, payload, fragment: str) -> None:
        with tempfile.TemporaryDirectory(prefix="spec-migrations-") as tmp:
            path = write_migrations(Path(tmp), payload)
            migrations, problems = sm.load_or_report(path)
        self.assertTrue(problems, f"必须报出问题：{fragment}")
        self.assertEqual(len(problems), 1, problems)
        self.assertIn(fragment, problems[0])
        self.assertTrue(migrations.is_empty(), "非法映射不得部分生效")

    def test_not_an_object(self) -> None:
        self.check([1, 2, 3], "必须是 JSON 对象")

    def test_unreadable_json(self) -> None:
        self.check("{ 不是 JSON", "无法读取")

    def test_wrong_schema_version(self) -> None:
        payload = standard_payload()
        payload["schema_version"] = 2
        self.check(payload, "schema_version")

    def test_spec_aliases_shape(self) -> None:
        payload = standard_payload()
        payload["spec_aliases"] = ["backend--user"]
        self.check(payload, "spec_aliases")
        payload = standard_payload()
        payload["spec_aliases"]["backend--task"] = ""
        self.check(payload, "新规格名非法")

    def test_requirement_aliases_shape(self) -> None:
        payload = standard_payload()
        payload["requirement_aliases"] = {"source_spec": "x"}
        self.check(payload, "requirement_aliases 必须是数组")
        payload = standard_payload()
        payload["requirement_aliases"][0].pop("target_requirement")
        self.check(payload, "target_requirement")

    def test_duplicate_requirement_alias_is_rejected(self) -> None:
        payload = standard_payload()
        payload["requirement_aliases"].append(dict(payload["requirement_aliases"][0]))
        self.check(payload, "重复登记")

    def test_cycle_is_rejected(self) -> None:
        payload = standard_payload()
        payload["spec_aliases"]["standard--backend-data-access"] = "backend--data-access"
        self.check(payload, "存在环")


class ResolutionTest(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp = Path(tempfile.mkdtemp(prefix="spec-migrations-"))
        self.path = write_migrations(self.tmp, standard_payload())
        self.migrations, problems = sm.load_or_report(self.path)
        self.assertEqual(problems, [])
        self.assertFalse(self.migrations.is_empty())

    def tearDown(self) -> None:
        import shutil
        shutil.rmtree(self.tmp, ignore_errors=True)

    def test_rename_maps_old_names_and_keeps_unregistered_untouched(self) -> None:
        self.assertEqual(self.migrations.spec("backend--data-access"),
                         "standard--backend-data-access")
        self.assertEqual(self.migrations.spec("backend--security"), "backend--user")
        self.assertEqual(self.migrations.spec("backend--user"), "backend--user")
        self.assertEqual(self.migrations.spec("backend--未登记"), "backend--未登记")
        self.assertEqual(self.migrations.spec(None), None)
        self.assertTrue(self.migrations.is_spec_alias("backend--security"))
        self.assertFalse(self.migrations.is_spec_alias("backend--user"))

    def test_requirement_alias_takes_priority_over_spec_alias(self) -> None:
        """单条 Requirement 换挂：目标规格由 requirement_aliases 说了算，不被规格映射改写。"""
        self.assertEqual(
            self.migrations.requirement("backend--data-access", MOVED_SOURCE),
            ("backend--user", MOVED_TARGET))
        # 同规格下的其它 Requirement 只改规格名
        self.assertEqual(
            self.migrations.requirement("backend--data-access", REQ_IDENTITY),
            ("standard--backend-data-access", REQ_IDENTITY))
        # security 整份并入 user：规格名改、Requirement 名不变
        self.assertEqual(self.migrations.requirement("backend--security", REQ_SESSION),
                         ("backend--user", REQ_SESSION))
        self.assertTrue(self.migrations.has_requirement_alias("backend--data-access", MOVED_SOURCE))
        self.assertFalse(self.migrations.has_requirement_alias("backend--data-access", REQ_IDENTITY))

    def test_requirement_alias_also_found_by_current_spec_name(self) -> None:
        """冻结时机不同（规格名已先归一）：按当前规格名也应查到同一条登记。"""
        self.assertEqual(self.migrations.requirement("standard--backend-data-access", MOVED_SOURCE),
                         ("backend--user", MOVED_TARGET))

    def test_chained_rename_resolves_to_the_end(self) -> None:
        chained = sm.parse_migrations({
            "schema_version": 1,
            "spec_aliases": {"backend--a": "backend--b", "backend--b": "standard--backend-b"},
            "requirement_aliases": [],
        })
        self.assertEqual(chained.spec("backend--a"), "standard--backend-b")
        self.assertEqual(chained.spec("backend--b"), "standard--backend-b")

    def test_pairs_dedupes_sources_merged_into_one_spec(self) -> None:
        """合并后同一个 SPEC 的重复来源合成一条（否则覆盖会被算成两个不同来源）。"""
        pairs = self.migrations.pairs("backend--security",
                                      [REQ_SESSION, REQ_SESSION, REQ_IDENTITY])
        self.assertEqual(pairs, [("backend--user", REQ_SESSION), ("backend--user", REQ_IDENTITY)])
        merged = []
        for spec, requirements in (("backend--security", [REQ_SESSION]),
                                   ("backend--user", [REQ_SESSION])):
            merged.extend(self.migrations.pairs(spec, requirements))
        self.assertEqual(merged, [("backend--user", REQ_SESSION), ("backend--user", REQ_SESSION)])
        # 去重发生在调用方按同一个当前规格聚合之后（见 verify.build_coverage）
        self.assertEqual(sorted(set(merged)), [("backend--user", REQ_SESSION)])

    def test_one_source_contract_can_preserve_multiple_target_obligations(self) -> None:
        payload = standard_payload()
        second = dict(payload["requirement_aliases"][0])
        second["target_requirement"] = "密码校验与参数升级"
        payload["requirement_aliases"].append(second)
        migrations = sm.parse_migrations(payload)
        expected = [("backend--user", MOVED_TARGET), ("backend--user", second["target_requirement"])]
        self.assertEqual(migrations.pairs("backend--data-access", [MOVED_SOURCE, MOVED_SOURCE]), expected)
        self.assertEqual(migrations.pairs("standard--backend-data-access", [MOVED_SOURCE]), expected)
        self.assertEqual(migrations.summary()["requirement_aliases"], 2)

    def test_registry_name_only_used_for_membership(self) -> None:
        self.assertEqual(self.migrations.registry_name("standard--backend-data-access"),
                         "backend--data-access")
        self.assertEqual(self.migrations.registry_name("backend--user"), "backend--security")
        self.assertEqual(self.migrations.registry_name("frontend--field-home"), "frontend--field-home")

    def test_summary_is_report_ready_and_states_the_scope(self) -> None:
        summary = self.migrations.summary()
        self.assertEqual(summary["spec_aliases"], 8)
        self.assertEqual(summary["requirement_aliases"], 1)
        self.assertIn("backend--security → backend--user", summary["spec_pairs"])
        self.assertTrue(any("仅离线历史兼容" in item for item in [summary["scope"]]), summary)
        self.assertEqual(len(self.migrations.requirement_pairs()), 1)


if __name__ == "__main__":
    unittest.main(verbosity=2)
