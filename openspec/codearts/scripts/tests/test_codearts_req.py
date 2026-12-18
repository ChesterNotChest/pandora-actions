#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""``codearts_req`` 离线单元测试。

响应样例采用**官方真实形状**（CreateProjectModule 200 示例、ListIssuesV4 / ShowIssueV4
的 ListIssueItemResponse 字段），用于证明：
* 模块 id 取顶层 ``module_id``，不会被 ``owner.user_num_id`` 冒充；
* 工作项 id 取顶层 ``id``，不会被 ``creator.id`` / ``assigned_user.id`` 冒充；
* source key 必须解析 description 后精确相等，引用他人 key 不会误命中；
* 复用/回读 verified 需逐项比对 tracker/parent/module/name/description。

**全部使用假 runner，绝不触网、绝不写远端。**
"""

import json
import re
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

import codearts_req as cr  # noqa: E402

# --------------------------------------------------------------------------- #
# 官方真实形状样例
# --------------------------------------------------------------------------- #

OWNER = {"user_id": "e7db896178df43ae802c585376b2a7f9", "user_num_id": 4091,
         "user_name": "ChesterNotChest", "nick_name": "卫煜文"}

CREATE_MODULE_RESP = {"description": "module demo", "module_name": "user",
                      "module_id": 46691, "owner": OWNER}

MODULE_ITEM = {"module_id": 46691, "module_name": "user", "owner": OWNER,
               "description": "module demo", "parent_module_id": 0}


def issue(issue_id=1234, name="人员录入", source_key="user.story.create",
          tracker=cr.TRACKER_STORY, parent_id=1200, module_id=46691, extra=""):
    return {
        "id": issue_id, "name": name,
        "description": f"<p>来源标识：{source_key}</p>{extra}",
        "tracker": {"id": tracker, "name": cr.TRACKER_NAMES[tracker]},
        "status": {"id": 1, "name": "新建"},
        "priority": {"id": 2, "name": "中"},
        "severity": {"id": 12, "name": "一般"},
        "module": {"id": module_id, "name": "user"} if module_id else None,
        "parent_issue": {"id": parent_id, "name": "身份"} if parent_id else None,
        "creator": {"id": 999, "user_id": "a" * 32, "user_num_id": 1667266, "name": "creator"},
        "assigned_user": {"id": 888, "name": "developer"},
    }


def list_item(**kwargs):
    """真实 ``ListIssuesV4`` 列表对象：**不含 description**（实测只有 id/name/tracker/…）。"""
    item = issue(**kwargs)
    item.pop("description", None)
    return item


def ok(operation, parsed):
    return cr.CallResult(operation, 0, parsed=parsed, raw=json.dumps(parsed, ensure_ascii=False))


def ambiguous(operation):
    result = cr.CallResult(operation, 1, parsed=None, raw="unmarked failure", error="")
    cr.HcloudClient._classify(result, write=True)
    return result


def use_error(operation):
    result = cr.CallResult(operation, 1, parsed=None,
                           raw="[USE_ERROR]不正确的参数:cli-profile", error="")
    cr.HcloudClient._classify(result, write=True)
    return result


class ScriptedRunner:
    def __init__(self):
        self.queues = {}
        self.calls = []
        self.raise_on = set()

    def push(self, operation, *results):
        self.queues.setdefault(operation, []).extend(results)

    def count(self, operation, write=None):
        return len([c for c in self.calls
                    if c[0] == operation and (write is None or c[2] is write)])

    def __call__(self, operation, request, write):
        self.calls.append((operation, request, write))
        if operation in self.raise_on:
            raise RuntimeError(f"interrupted: {operation}")
        queue = self.queues.get(operation)
        if not queue:
            return ok(operation, {})
        return queue.pop(0)


def make_client(runner):
    return cr.HcloudClient(exe="X:/nonexistent/hcloud.exe", runner=runner)


class BaseCase(unittest.TestCase):
    def setUp(self):
        self._tmp = tempfile.TemporaryDirectory()
        self.tmp = Path(self._tmp.name)
        self.runner = ScriptedRunner()
        self.client = make_client(self.runner)
        self.cp = cr.Checkpoint(self.tmp / "remote.json", module_key="user", project_id="P")

    def tearDown(self):
        self._tmp.cleanup()


# --------------------------------------------------------------------------- #
# 1. 严格响应字段（不递归任取 id）
# --------------------------------------------------------------------------- #


class TestStrictFields(unittest.TestCase):
    def test_module_id_is_top_level_not_owner(self):
        self.assertEqual(cr.module_id_of(CREATE_MODULE_RESP), 46691)
        self.assertNotEqual(cr.module_id_of(CREATE_MODULE_RESP), OWNER["user_num_id"])
        self.assertEqual(cr.module_name_of(CREATE_MODULE_RESP), "user")

    def test_module_id_missing_is_none(self):
        self.assertIsNone(cr.module_id_of({"owner": OWNER}))
        self.assertIsNone(cr.module_id_of({"module": {"module_id": 1}}))

    def test_issue_id_is_top_level_not_creator(self):
        obj = issue()
        self.assertEqual(cr.issue_id_of(obj), 1234)
        self.assertNotIn(cr.issue_id_of(obj), (999, 888, 1667266))

    def test_nested_ids_are_explicit_paths(self):
        obj = issue()
        self.assertEqual(cr.nested_id_of(obj, "tracker"), cr.TRACKER_STORY)
        self.assertEqual(cr.nested_id_of(obj, "parent_issue"), 1200)
        self.assertEqual(cr.nested_id_of(obj, "module"), 46691)
        self.assertEqual(cr.nested_id_of(obj, "status"), 1)
        self.assertIsNone(cr.nested_id_of(obj, "owner"))
        # 具名路径当然能读到干扰项，但工作项 id 只走顶层 issue_id_of，绝不会取到它们
        self.assertEqual(cr.nested_id_of(obj, "creator"), 999)
        self.assertEqual(cr.issue_id_of(obj), 1234)

    def test_issue_object_accepts_both_shells(self):
        self.assertEqual(cr.issue_object_of(issue())["id"], 1234)
        self.assertEqual(cr.issue_object_of({"issue": issue()})["id"], 1234)
        self.assertIsNone(cr.issue_object_of({"total": 0, "issues": []}))
        self.assertIsNone(cr.issue_object_of({"creator": {"id": 999}}))


# --------------------------------------------------------------------------- #
# 2/3. 查重精度与验证
# --------------------------------------------------------------------------- #


class TestDedupe(BaseCase):
    def test_source_key_exact_match_ignores_referencing_item(self):
        other = issue(issue_id=2001, name="别的 Story", source_key="user.story.other",
                      extra="<p>依赖：user.story.create</p>")
        target = issue(issue_id=1234)
        self.runner.push("ListIssuesV4", ok("ListIssuesV4", {"total": 2, "issues": [other, target]}))
        found = cr.match_issue_by_source_key([other, target], "user.story.create")
        self.assertEqual(cr.issue_id_of(found), 1234)

    def test_source_key_referenced_only_in_dependencies_is_not_a_match(self):
        other = issue(issue_id=2001, source_key="user.story.other",
                      extra="<p>依赖：user.story.create</p>")
        self.assertIsNone(cr.match_issue_by_source_key([other], "user.story.create"))

    def test_module_match_uses_top_level_module_name_only(self):
        decoy = {"module_id": 1, "owner": {"name": "user"}, "description": "user"}
        self.assertIsNone(cr.match_module_by_name([decoy], "user"))
        self.assertEqual(cr.module_id_of(cr.match_module_by_name([MODULE_ITEM], "user")), 46691)

    def test_duplicate_module_names_are_refused(self):
        with self.assertRaises(cr.PreconditionError):
            cr.match_module_by_name([MODULE_ITEM, dict(MODULE_ITEM)], "user")

    def test_ambiguous_issue_names_are_refused(self):
        with self.assertRaises(cr.PreconditionError):
            cr.match_issue_by_name([issue(1234), issue(1235)], "人员录入", cr.TRACKER_STORY)

    def test_ensure_module_reuses_and_reads_top_level_id(self):
        self.runner.push("ListProjectModules",
                         ok("ListProjectModules", {"total": 1, "modules": [MODULE_ITEM]}))
        entry = cr.ensure_module(self.client, self.cp, "P", display_name="user",
                                 module_key="user", apply=True)
        self.assertEqual(entry["module_id"], 46691)
        self.assertEqual(entry["display_name"], "user")
        self.assertEqual(self.runner.count("CreateProjectModule"), 0)

    def test_chinese_module_name_is_reused_by_name(self):
        chinese = dict(MODULE_ITEM, module_name="用户", module_id=52001)
        self.runner.push("ListProjectModules",
                         ok("ListProjectModules", {"total": 1, "modules": [chinese]}))
        entry = cr.ensure_module(self.client, self.cp, "P", display_name="用户",
                                 module_key="user", apply=True)
        self.assertEqual(entry["module_id"], 52001)
        self.assertEqual(entry["remote_name"], "用户")
        self.assertEqual(self.runner.count("CreateProjectModule"), 0)


FEATURE_KEY = "user.feature.identity"


class TestVerification(BaseCase):
    def _create_story(self, detail, description=None):
        self.runner.push("ListProjectModules",
                         ok("ListProjectModules", {"total": 1, "modules": [MODULE_ITEM]}))
        cr.ensure_module(self.client, self.cp, "P", display_name="user", module_key="user",
                         apply=True)
        self.cp.record_item(FEATURE_KEY, state="verified", issue_id=1200,
                            tracker_id=cr.TRACKER_FEATURE, name="身份")
        self.runner.push("ListIssuesV4", ok("ListIssuesV4", {"total": 0, "issues": []}))
        self.runner.push("CreateIssueV4", ok("CreateIssueV4", issue()))
        self.runner.push("ShowIssueV4", ok("ShowIssueV4", detail))
        return cr.ensure_issue(
            self.client, self.cp, "P", source_key="user.story.create", name="人员录入",
            tracker_id=cr.TRACKER_STORY, parent_source_key=FEATURE_KEY,
            module_remote_name="user",
            description=issue()["description"] if description is None else description,
            apply=True)

    def test_verified_only_when_every_field_matches(self):
        entry = self._create_story(issue())
        self.assertEqual(entry["state"], "verified")
        self.assertEqual(entry["issue_id"], 1234)
        self.assertEqual(entry["problems"], [])
        self.assertEqual(entry["response"]["creator"]["id"], 999)

    def test_wrong_parent_blocks_verified(self):
        entry = self._create_story(issue(parent_id=7777))
        self.assertEqual(entry["state"], "created_unverified")
        self.assertTrue(any("parent_issue.id" in p for p in entry["problems"]))

    def test_wrong_module_blocks_verified(self):
        entry = self._create_story(issue(module_id=5))
        self.assertEqual(entry["state"], "created_unverified")
        self.assertTrue(any("module.id" in p for p in entry["problems"]))

    def test_wrong_tracker_blocks_verified(self):
        entry = self._create_story(issue(tracker=cr.TRACKER_FEATURE))
        self.assertEqual(entry["state"], "created_unverified")
        self.assertTrue(any("tracker.id" in p for p in entry["problems"]))

    def test_description_mismatch_blocks_verified(self):
        entry = self._create_story(issue(), description="<p>不同的描述</p>")
        self.assertEqual(entry["state"], "created_unverified")
        self.assertTrue(any("description" in p for p in entry["problems"]))

    def test_created_unverified_cannot_be_parent(self):
        self.cp.record_item("user.epic", state="created_unverified", issue_id=10,
                            tracker_id=cr.TRACKER_EPIC, name="E")
        with self.assertRaises(cr.PreconditionError):
            cr.ensure_issue(self.client, self.cp, "P", source_key="user.feature.x", name="F",
                            tracker_id=cr.TRACKER_FEATURE, parent_source_key="user.epic",
                            apply=True)

    def test_missing_module_blocks_issue_creation(self):
        self.runner.push("ListIssuesV4", ok("ListIssuesV4", {"total": 0, "issues": []}))
        with self.assertRaises(cr.PreconditionError):
            cr.ensure_issue(self.client, self.cp, "P", source_key="user.epic", name="E",
                            tracker_id=cr.TRACKER_EPIC, module_remote_name="user", apply=True)
        self.assertEqual(self.runner.count("CreateIssueV4"), 0)


# --------------------------------------------------------------------------- #
# 4. 不明结果 / intent / 分页完整性 / JSON 解析
# --------------------------------------------------------------------------- #


class TestRecovery(BaseCase):
    def test_unknown_outcome_blocks_blind_recreation(self):
        self.cp.record_item("user.epic", state="unknown_outcome", name="E",
                            tracker_id=cr.TRACKER_EPIC, error="timeout")
        self.runner.push("ListIssuesV4", ok("ListIssuesV4", {"total": 0, "issues": []}))
        with self.assertRaises(cr.PreconditionError):
            cr.ensure_issue(self.client, self.cp, "P", source_key="user.epic", name="E",
                            tracker_id=cr.TRACKER_EPIC, apply=True)
        self.assertEqual(self.runner.count("CreateIssueV4"), 0, "禁止盲目重建")

    def test_unknown_outcome_recovers_when_remote_has_it(self):
        self.cp.record_item("user.epic", state="unknown_outcome", name="人员录入",
                            tracker_id=cr.TRACKER_EPIC)
        detail = issue(source_key="user.epic", tracker=cr.TRACKER_EPIC,
                       parent_id=None, module_id=None)
        self.runner.push("ListIssuesV4", ok("ListIssuesV4", {"total": 1, "issues": [
            list_item(source_key="user.epic", tracker=cr.TRACKER_EPIC,
                      parent_id=None, module_id=None)]}))
        self.runner.push("ShowIssueV4", ok("ShowIssueV4", detail))
        entry = cr.ensure_issue(self.client, self.cp, "P", source_key="user.epic",
                                name="人员录入", tracker_id=cr.TRACKER_EPIC,
                                module_remote_name=None,
                                description=detail["description"], apply=True)
        self.assertEqual(entry["state"], "verified")
        self.assertEqual(entry["issue_id"], 1234)
        self.assertEqual(entry["recovered_from"], "recovered")
        self.assertEqual(self.runner.count("CreateIssueV4"), 0)

    def test_intent_recorded_before_write(self):
        self.runner.push("ListIssuesV4", ok("ListIssuesV4", {"total": 0, "issues": []}),
                         ok("ListIssuesV4", {"total": 0, "issues": []}))
        self.runner.push("CreateIssueV4", ambiguous("CreateIssueV4"))
        with self.assertRaises(cr.UnknownOutcome):
            cr.ensure_issue(self.client, self.cp, "P", source_key="user.epic", name="E",
                            tracker_id=cr.TRACKER_EPIC, apply=True)
        self.assertEqual(self.runner.count("CreateIssueV4"), 1)
        entry = self.cp.item_entry("user.epic")
        self.assertEqual(entry["state"], "unknown_outcome")
        self.assertEqual(entry["intent"]["operation"], "CreateIssueV4")
        self.assertIn("intent_at", entry)

    def test_real_id_is_persisted_before_show_issue(self):
        """创建响应已含真实 id：ShowIssueV4 中断也必须先落盘 id。"""
        self.runner.push("ListIssuesV4", ok("ListIssuesV4", {"total": 0, "issues": []}))
        self.runner.push("CreateIssueV4", ok("CreateIssueV4", issue()))
        self.runner.raise_on.add("ShowIssueV4")
        with self.assertRaises(RuntimeError):
            cr.ensure_issue(self.client, self.cp, "P", source_key="user.epic", name="人员录入",
                            tracker_id=cr.TRACKER_EPIC, apply=True)
        on_disk = json.loads(self.cp.path.read_text(encoding="utf-8"))
        entry = on_disk["items"]["user.epic"]
        self.assertEqual(entry["issue_id"], 1234)
        self.assertEqual(entry["state"], "created_unverified")
        self.assertEqual(entry["expected_description"], None)
        self.assertEqual(self.runner.count("CreateIssueV4"), 1)

    def test_use_error_is_definitive_and_not_retried(self):
        self.runner.push("CreateIssueV4", use_error("CreateIssueV4"))
        with self.assertRaises(cr.HcloudError):
            self.client.create_issue("P", tracker_id=cr.TRACKER_EPIC, name="E")
        self.assertEqual(self.runner.count("CreateIssueV4"), 1)

    def test_incomplete_scan_raises_at_max_pages(self):
        for _ in range(1):
            self.runner.push("ListIssuesV4",
                             ok("ListIssuesV4", {"total": 500, "issues": [issue()]}))
        with self.assertRaises(cr.IncompleteScan):
            self.client.all_pages("ListIssuesV4", path={"project_id": "P"},
                                  page_in="body", limit=1, max_pages=1)

    def test_incomplete_scan_raises_on_early_empty_page(self):
        self.runner.push("ListIssuesV4",
                         ok("ListIssuesV4", {"total": 500, "issues": []}))
        with self.assertRaises(cr.IncompleteScan):
            self.client.all_pages("ListIssuesV4", path={"project_id": "P"},
                                  page_in="body", limit=100, max_pages=5)

    def test_complete_scan_returns_items(self):
        self.runner.push("ListIssuesV4",
                         ok("ListIssuesV4", {"total": 2, "issues": [issue(1), issue(2)]}))
        items = self.client.all_pages("ListIssuesV4", path={"project_id": "P"},
                                      page_in="body", limit=100)
        self.assertEqual(len(items), 2)

    def test_parse_json_survives_prompt_prefix(self):
        self.assertEqual(cr.parse_json_blob('[NOTICE] hello\n{"a": 1}'), {"a": 1})
        self.assertEqual(cr.parse_json_blob('warn: x\n[1, 2]'), [1, 2])
        self.assertIsNone(cr.parse_json_blob("[USE_ERROR] bad param"))


class TestCheckpointGuards(BaseCase):
    def test_project_mismatch_refused(self):
        cr.Checkpoint(self.cp.path, module_key="user", project_id="P").save()
        with self.assertRaises(cr.CheckpointConflict):
            cr.Checkpoint(self.cp.path, module_key="user", project_id="OTHER")

    def test_module_description_limit(self):
        with self.assertRaises(cr.PreconditionError):
            cr.validate_module_description("x" * (cr.MAX_MODULE_DESCRIPTION_CHARS + 1))
        self.assertEqual(cr.validate_module_description("ok"), "ok")

    def test_source_key_validation(self):
        self.assertEqual(cr.validate_source_key("user.story.create"), "user.story.create")
        for bad in ("", "用户.story", "a" * (cr.MAX_SOURCE_KEY_CHARS + 1)):
            with self.assertRaises(cr.PreconditionError):
                cr.validate_source_key(bad)


# --------------------------------------------------------------------------- #
# 5/6. 命名规范与 draft 完整消费
# --------------------------------------------------------------------------- #


class TestNamingAndDraft(BaseCase):
    def test_module_name_follows_official_rules(self):
        # 官方 module_name：中英文/数字/-/_，长度 1..30；只把 Unicode 破折号换成 ASCII '-'
        self.assertEqual(cr.normalize_module_name("用户", "user"), "用户")
        self.assertEqual(cr.normalize_module_name("用户—部门关系", "user-department"),
                         "用户-部门关系")
        self.assertEqual(cr.normalize_module_name("user-department", None), "user-department")
        self.assertEqual(cr.normalize_module_name("用户_团队-1", None), "用户_团队-1")
        self.assertEqual(len(cr.normalize_module_name("表" * 30, None)), 30)
        self.assertEqual(len(cr.normalize_module_name("用户", None)), 2)
        for bad in ("", "表" * 31, "user.team", "用户 team", "user/team"):
            with self.assertRaises(cr.PreconditionError, msg=f"应拒绝：{bad!r}"):
                cr.normalize_module_name(bad, "user")

    def _draft(self):
        return {
            "module_key": "user", "module_name": "用户", "specs": ["backend--user"],
            "dependencies": ["role-permission"],
            "epic": {"key": "user.epic", "name": "用户业务表模块", "summary": "模块职责",
                     "features": [{"key": "user.feature.identity", "name": "身份与生命周期",
                                   "description": "能力边界",
                                   "stories": [{"key": "user.story.create", "name": "管理员录入人员",
                                                "description": "已确认行为",
                                                "acceptance": ["可核验的结果 A", "可核验的结果 B"],
                                                "sources": [
                                                    {"spec": "backend--user",
                                                     "requirements": ["人员增删仅限管理员"]},
                                                    {"spec": "frontend--org",
                                                     "requirements": ["组织页展示人员"]}],
                                                "pending_questions": ["Q-42 统计口径"],
                                                "dependencies": ["role-permission"]}]}]},
        }

    def test_dry_run_consumes_all_readme_fields_without_writing(self):
        self.runner.push("ListProjectModules",
                         ok("ListProjectModules", {"total": 0, "modules": []}))
        self.runner.push("ListIssuesV4", ok("ListIssuesV4", {"total": 0, "issues": []}))
        result = cr.ensure_draft(self.client, self.cp, "P", self._draft(), apply=False)

        self.assertTrue(all(call[2] is False for call in self.runner.calls), "dry-run 不得写")
        self.assertEqual(result["module"]["remote_name"], "用户")
        plans = {item["source_key"]: item["plan"] for item in result["items"]}
        epic_plan, feature_plan, story_plan = (plans["user.epic"],
                                               plans["user.feature.identity"],
                                               plans["user.story.create"])
        self.assertEqual(epic_plan["tracker_id"], cr.TRACKER_EPIC)
        self.assertEqual(feature_plan["tracker_id"], cr.TRACKER_FEATURE)
        self.assertEqual(story_plan["tracker_id"], cr.TRACKER_STORY)
        self.assertEqual(feature_plan["parent_source_key"], "user.epic")
        self.assertEqual(story_plan["parent_source_key"], "user.feature.identity")
        self.assertFalse(feature_plan["parent_resolved"])
        self.assertFalse(story_plan["module_resolved"])

        desc = story_plan["description"]
        self.assertIn("来源标识：user.story.create", desc)
        self.assertIn("openspec/specs/backend--user/spec.md", desc)
        self.assertIn("openspec/specs/frontend--org/spec.md", desc)
        self.assertIn(cr.DEFAULT_REPO_URL, desc)
        # Requirement 必须与自己所属的 spec 关联，而不是平铺同名条目
        self.assertIn("backend--user :: 人员增删仅限管理员", desc)
        self.assertIn("frontend--org :: 组织页展示人员", desc)
        # 链接必须是真的可点击 <a href>，不能被二次转义成字面 &lt;a&gt;
        self.assertIn(f'<a href="{cr.DEFAULT_REPO_URL}/openspec/specs/backend--user/spec.md"', desc)
        self.assertIn("</a>", desc)
        self.assertNotIn("&lt;a", desc)
        self.assertIn("人员增删仅限管理员", desc)
        self.assertIn("组织页展示人员", desc)
        self.assertIn("可核验的结果 B", desc)
        self.assertIn("Q-42 统计口径", desc)
        self.assertIn("role-permission", desc)
        self.assertIn("已确认行为", desc)

    def test_default_repo_url_follows_manifest_revision(self) -> None:
        """反向引用必须固定到 40 位提交；基址从 manifest.source_revision 解析，不写死。"""
        url = cr.current_repo_url()
        match = re.fullmatch(
            r"https://github\.com/[^/\s]+/[^/\s]+/blob/([0-9a-fA-F]{40})", url)
        self.assertIsNotNone(match, f"必须固定 40 位提交：{url!r}")
        manifest = json.loads(cr.DEFAULT_MANIFEST_PATH.read_text(encoding="utf-8"))
        self.assertEqual(match.group(1), manifest["source_revision"])
        self.assertEqual(cr.DEFAULT_REPO_URL, url, "旧常量名必须动态解析、不写死")

    def test_explicit_repo_url_wins_and_bad_manifest_is_rejected(self) -> None:
        explicit = "https://github.com/ChesterNotChest/pandora-actions/blob/" + "a" * 40
        desc = cr.build_description(source_key="user.story.create", specs=["backend--user"],
                                    repo_url=explicit)
        self.assertIn(f'<a href="{explicit}/openspec/specs/backend--user/spec.md"', desc)
        with tempfile.TemporaryDirectory() as tmp:
            broken = Path(tmp) / "manifest.json"
            broken.write_text('{"source_revision": "spec-qna-astra"}\n', encoding="utf-8")
            with self.assertRaises(cr.PreconditionError):
                cr.current_repo_url(broken)
            with self.assertRaises(cr.PreconditionError):
                cr.current_repo_url(Path(tmp) / "missing.json")

    def test_acceptance_is_escaped_html(self):
        desc = cr.build_description(source_key="user.story.create", acceptance=["<script>x</script>"])
        self.assertNotIn("<script>", desc)
        self.assertIn("&lt;script&gt;", desc)
        self.assertEqual(cr.extract_source_key(desc), "user.story.create")

    def test_readback_accepts_only_quote_entity_normalization(self):
        acceptance = ['字段 "name" 和 \'值\' 必须存在']
        desc = cr.build_description(source_key="user.story.create", acceptance=acceptance)
        obj = {"name": "创建", "tracker": {"id": 7}, "parent_issue": {"id": 1},
               "module": {"id": 2}, "description": desc.replace("&quot;", '"').replace("&#x27;", "'")}
        args = dict(name="创建", tracker_id=7, parent_issue_id=1, module_id=2,
                    description=desc, source_key="user.story.create", acceptance=acceptance)
        self.assertEqual(cr.compare_issue(obj, **args), [])
        obj["description"] = obj["description"].replace("必须存在", "可以缺失")
        self.assertTrue(cr.compare_issue(obj, **args), "实际内容漂移仍必须失败")


# --------------------------------------------------------------------------- #
# 8. 详情链接：无路由证据则拒绝构造
# --------------------------------------------------------------------------- #


class TestReuseConflictAndVerify(BaseCase):
    def _remote(self):
        return issue(source_key="user.epic", tracker=cr.TRACKER_EPIC,
                     parent_id=None, module_id=None)

    def _remote_listed(self):
        """列表里看到的那一条：没有 description，来源标识只能靠 Show 取。"""
        return list_item(source_key="user.epic", tracker=cr.TRACKER_EPIC,
                         parent_id=None, module_id=None)

    def test_reuse_conflict_stops_and_is_not_overwritten(self):
        remote = self._remote()
        self.runner.push("ListIssuesV4",
                         ok("ListIssuesV4", {"total": 1, "issues": [self._remote_listed()]}))
        self.runner.push("ShowIssueV4", ok("ShowIssueV4", remote))
        with self.assertRaises(cr.PreconditionError):
            cr.ensure_issue(self.client, self.cp, "P", source_key="user.epic", name="人员录入",
                            tracker_id=cr.TRACKER_EPIC, apply=True,
                            description="<p>本模块期望的描述</p>")
        entry = self.cp.item_entry("user.epic")
        self.assertEqual(entry["state"], "conflict")
        self.assertTrue(any("description" in p for p in entry["problems"]))
        self.assertEqual(self.runner.count("CreateIssueV4"), 0, "冲突时不得新建")

    def test_reused_item_is_still_checked_without_description_param(self):
        """prior_state=reused 不得用 description=None 跳过核对。"""
        remote = self._remote()
        self.runner.push("ListIssuesV4",
                         ok("ListIssuesV4", {"total": 1, "issues": [self._remote_listed()]}))
        self.runner.push("ShowIssueV4", ok("ShowIssueV4", remote))
        with self.assertRaises(cr.PreconditionError):
            cr.ensure_issue(self.client, self.cp, "P", source_key="user.epic", name="人员录入",
                            tracker_id=cr.TRACKER_EPIC, apply=True)
        self.assertEqual(self.cp.item_entry("user.epic")["state"], "conflict")

    def test_verify_checkpoint_passes_then_fails_on_description_drift(self):
        remote = self._remote()
        self.runner.push("ShowIssueV4", ok("ShowIssueV4", remote), ok("ShowIssueV4", remote))
        self.cp.record_item("user.epic", state="verified", issue_id=1234, name="人员录入",
                            tracker_id=cr.TRACKER_EPIC,
                            expected_description=remote["description"])
        out, failed = cr.verify_checkpoint(self.client, self.cp, "P")
        self.assertFalse(failed, out)

        self.cp.record_item("user.epic", expected_description="<p>已经漂移</p>")
        out, failed = cr.verify_checkpoint(self.client, self.cp, "P")
        self.assertTrue(failed)
        self.assertTrue(any("description" in p for p in out[0]["problems"]))

    def test_verify_checkpoint_fails_when_state_not_verified(self):
        remote = self._remote()
        self.runner.push("ShowIssueV4", ok("ShowIssueV4", remote))
        self.cp.record_item("user.epic", state="created_unverified", issue_id=1234,
                            name="人员录入", tracker_id=cr.TRACKER_EPIC,
                            expected_description=remote["description"])
        out, failed = cr.verify_checkpoint(self.client, self.cp, "P")
        self.assertTrue(failed)
        self.assertTrue(any("非 verified" in p for p in out[0]["problems"]))


class FakeProc:
    def __init__(self, stdout=b"", stderr=b"", returncode=0):
        self.stdout, self.stderr, self.returncode = stdout, stderr, returncode


class TestRealRunner(unittest.TestCase):
    """针对真实 ``_subprocess_runner`` 的离线测试：patch ``subprocess.run``，不触网、不执行外部程序。"""

    def setUp(self):
        self._tmp = tempfile.TemporaryDirectory()
        self.tmp = Path(self._tmp.name)
        self.exe = self.tmp / "hcloud.exe"
        self.exe.write_bytes(b"stub")            # 仅通过存在性检查
        self.seen = []
        self._real_run = cr.subprocess.run

    def tearDown(self):
        cr.subprocess.run = self._real_run
        self._tmp.cleanup()

    @staticmethod
    def _json_arg(argv):
        for arg in argv:
            if arg.startswith("--cli-jsonInput="):
                return arg.split("=", 1)[1]
        return None

    def _patch(self, *procs):
        queue = list(procs)

        def fake_run(argv, capture_output=True, timeout=None):
            path = self._json_arg(argv)
            self.seen.append({
                "argv": list(argv), "json": path,
                "exists": Path(path).exists() if path else None,
                "text": Path(path).read_text(encoding="utf-8") if path else None,
            })
            return queue.pop(0) if queue else FakeProc()

        cr.subprocess.run = fake_run
        return cr.HcloudClient(exe=str(self.exe))

    # -- argv / 临时文件 ---------------------------------------------------- #

    def test_empty_request_omits_cli_json_input(self):
        """无 path/query/body 的操作不能带 --cli-jsonInput（否则 KooCLI 报位置不能为空）。"""
        client = self._patch(FakeProc(stdout=b'{"user_id": "x"}'))
        result = client.call("ShowCurUserInfo")
        argv = self.seen[0]["argv"]
        self.assertEqual(argv[:3], [str(self.exe), "ProjectMan", "ShowCurUserInfo"])
        self.assertFalse([a for a in argv if a.startswith("--cli-jsonInput")], argv)
        self.assertIn("--cli-profile=default", argv)
        self.assertIn("--cli-region=cn-north-4", argv)
        self.assertIsNone(self.seen[0]["json"])
        self.assertTrue(result.ok)

    def test_nonempty_request_uses_utf8_temp_file_then_removes_it(self):
        client = self._patch(FakeProc(stdout=b'{"project": {"name": "x"}}'))
        result = client.call("ShowProjectInfoV4", path={"project_id": "P"})
        seen = self.seen[0]
        self.assertIsNotNone(seen["json"])
        self.assertTrue(seen["exists"], "调用期间临时 JSON 文件应存在")
        self.assertEqual(json.loads(seen["text"]), {"path": {"project_id": "P"}})
        self.assertFalse(Path(seen["json"]).exists(), "调用后应清理临时文件")
        self.assertTrue(result.ok)

    # -- 退出码 / 失败文本 -------------------------------------------------- #

    def test_exit_zero_with_use_error_is_a_failure(self):
        """复现试点 bug：exit 0 + [USE_ERROR] 不得当作成功空响应。"""
        client = self._patch(FakeProc(
            stdout="[USE_ERROR] cli-jsonInput中位置不能为空\n".encode("utf-8")))
        with self.assertRaises(cr.HcloudError) as ctx:
            client.call("ShowCurUserInfo")
        message = str(ctx.exception)
        self.assertIn("USE_ERROR", message)
        self.assertNotIn("位置不能为空", message, "错误信息不得回显原始输出")

    def test_nonzero_exit_with_use_error_is_definitive_and_not_retried(self):
        client = self._patch(FakeProc(stderr="[USE_ERROR]不正确的参数".encode("utf-8"),
                                      returncode=255))
        with self.assertRaises(cr.HcloudError):
            client.call("ShowCurUserInfo", attempts=3)
        self.assertEqual(len(self.seen), 1)

    def test_exit_zero_without_json_is_a_failure(self):
        client = self._patch(FakeProc(stdout=b"just human readable text\n"))
        with self.assertRaises(cr.HcloudError):
            client.call("ShowCurUserInfo")
        self.assertEqual(len(self.seen), 1)

    def test_notice_prefix_with_valid_json_succeeds(self):
        payload = {"user_id": "0" * 32}
        stdout = ("[NOTICE] 使用默认 profile\n" + json.dumps(payload)).encode("utf-8")
        client = self._patch(FakeProc(stdout=stdout))
        result = client.call("ShowCurUserInfo")
        self.assertTrue(result.ok, result.error)
        self.assertEqual(result.parsed, payload)

    def test_error_marker_inside_json_body_is_not_a_failure(self):
        payload = {"id": 1, "name": "x", "description": "[API_ERROR] 只是正文里的字样"}
        client = self._patch(FakeProc(stdout=json.dumps(payload, ensure_ascii=False).encode("utf-8")))
        result = client.call("ShowIssueV4", path={"project_id": "P", "issue_id": 1})
        self.assertTrue(result.ok, result.error)
        self.assertEqual(result.parsed, payload)

    def test_api_error_reports_category_without_raw_text(self):
        client = self._patch(FakeProc(stderr=b"[API_ERROR] status=404, not found", returncode=1))
        with self.assertRaises(cr.HcloudError) as ctx:
            client.call("ShowIssueV4", path={"project_id": "P", "issue_id": 1})
        self.assertIn("API_ERROR", str(ctx.exception))
        self.assertNotIn("not found", str(ctx.exception))

    # -- 写请求：绝不自动重试 ----------------------------------------------- #

    def test_network_error_on_write_is_unknown_and_not_retried(self):
        client = self._patch(FakeProc(stderr=b"[NETWORK_ERROR] connection reset", returncode=1))
        with self.assertRaises(cr.UnknownOutcome):
            client.create_issue("P", tracker_id=cr.TRACKER_EPIC, name="E")
        self.assertEqual(len(self.seen), 1, "写请求不得重试")

    def test_write_exit_zero_without_json_is_unknown_not_success(self):
        client = self._patch(FakeProc(stdout=b""))
        with self.assertRaises(cr.UnknownOutcome):
            client.create_issue("P", tracker_id=cr.TRACKER_EPIC, name="E")
        self.assertEqual(len(self.seen), 1)

    def test_server_side_api_error_on_write_is_unknown(self):
        client = self._patch(FakeProc(stderr=b"[API_ERROR] status=500 internal error", returncode=1))
        with self.assertRaises(cr.UnknownOutcome):
            client.create_issue("P", tracker_id=cr.TRACKER_EPIC, name="E")
        self.assertEqual(len(self.seen), 1)


class TestHydratedRecovery(BaseCase):
    """真实 ListIssuesV4 **不含 description**：来源标识只能靠 ShowIssueV4 详情判定。"""

    def _detail(self, issue_id=1234, name="人员录入", source_key="user.epic"):
        return issue(issue_id=issue_id, name=name, source_key=source_key,
                     tracker=cr.TRACKER_EPIC, parent_id=None, module_id=None)

    def _listed(self, issue_id=1234, name="人员录入"):
        return list_item(issue_id=issue_id, name=name, tracker=cr.TRACKER_EPIC,
                         parent_id=None, module_id=None)

    def test_list_object_really_has_no_description(self):
        self.assertNotIn("description", self._listed())
        self.assertNotIn("description", cr.issue_object_of(self._listed()))

    def test_renamed_item_with_known_id_is_not_recreated(self):
        self.cp.record_item("user.epic", state="verified", issue_id=1234, name="人员录入",
                            tracker_id=cr.TRACKER_EPIC,
                            expected_description=self._detail()["description"])
        self.runner.push("ShowIssueV4", ok("ShowIssueV4", self._detail(name="远端已改名")))
        with self.assertRaises(cr.PreconditionError):
            cr.ensure_issue(self.client, self.cp, "P", source_key="user.epic", name="人员录入",
                            tracker_id=cr.TRACKER_EPIC, apply=True,
                            description=self._detail()["description"])
        self.assertEqual(self.cp.item_entry("user.epic")["state"], "conflict")
        self.assertEqual(self.runner.count("CreateIssueV4"), 0, "改名不得触发新建")
        self.assertEqual(self.runner.count("ListIssuesV4"), 0, "已有真实 id 时无需列表")

    def test_known_id_recovers_after_interrupted_show(self):
        self.cp.record_item("user.epic", state="created_unverified", issue_id=1234,
                            name="人员录入", tracker_id=cr.TRACKER_EPIC,
                            expected_description=self._detail()["description"])
        self.runner.push("ShowIssueV4", ok("ShowIssueV4", self._detail()))
        entry = cr.ensure_issue(self.client, self.cp, "P", source_key="user.epic",
                                name="人员录入", tracker_id=cr.TRACKER_EPIC, apply=True,
                                description=self._detail()["description"])
        self.assertEqual(entry["state"], "verified")
        self.assertEqual(entry["recovered_from"], "known_id")
        self.assertEqual(self.runner.count("CreateIssueV4"), 0)
        self.assertEqual(self.runner.count("ListIssuesV4"), 0, "优先 Show 已知真实 ID")

    def test_same_name_candidate_without_detail_stops(self):
        """同名候选取不到详情 → 无法判定来源标识 → 停止，不新建。"""
        self.runner.push("ListIssuesV4", ok("ListIssuesV4", {"total": 1, "issues": [self._listed()]}))
        self.runner.push("ShowIssueV4", ok("ShowIssueV4", {}))
        with self.assertRaises(cr.PreconditionError):
            cr.ensure_issue(self.client, self.cp, "P", source_key="user.epic", name="人员录入",
                            tracker_id=cr.TRACKER_EPIC, apply=True, description="<p>d</p>")
        self.assertEqual(self.runner.count("CreateIssueV4"), 0)

    def test_unhydratable_item_blocks_creation(self):
        """非同名条目也取不到详情 → 无法证明来源标识不存在 → 停止，不新建。"""
        self.runner.push("ListIssuesV4", ok("ListIssuesV4", {"total": 1, "issues": [
            self._listed(issue_id=22, name="别的条目")]}))
        self.runner.push("ShowIssueV4", ok("ShowIssueV4", {}))
        with self.assertRaises(cr.PreconditionError):
            cr.ensure_issue(self.client, self.cp, "P", source_key="user.epic", name="人员录入",
                            tracker_id=cr.TRACKER_EPIC, apply=True, description="<p>d</p>")
        self.assertEqual(self.runner.count("CreateIssueV4"), 0)

    def test_duplicate_source_key_is_refused(self):
        self.runner.push("ListIssuesV4", ok("ListIssuesV4", {"total": 2, "issues": [
            self._listed(issue_id=11, name="甲"), self._listed(issue_id=22, name="乙")]}))
        self.runner.push("ShowIssueV4",
                         ok("ShowIssueV4", self._detail(issue_id=11, name="甲")),
                         ok("ShowIssueV4", self._detail(issue_id=22, name="乙")))
        with self.assertRaises(cr.PreconditionError):
            cr.ensure_issue(self.client, self.cp, "P", source_key="user.epic", name="人员录入",
                            tracker_id=cr.TRACKER_EPIC, apply=True, description="<p>d</p>")
        self.assertEqual(self.runner.count("CreateIssueV4"), 0)

    def test_unknown_outcome_with_new_id_is_recovered(self):
        """写结果未知后刷新真实列表，用**新出现的 id** 经 Show 判定并恢复。"""
        self.cp.record_item("user.epic", state="unknown_outcome", name="人员录入",
                            tracker_id=cr.TRACKER_EPIC)
        self.runner.push("ListIssuesV4", ok("ListIssuesV4", {"total": 1, "issues": [
            self._listed(issue_id=4242)]}))
        self.runner.push("ShowIssueV4", ok("ShowIssueV4", self._detail(issue_id=4242)))
        entry = cr.ensure_issue(self.client, self.cp, "P", source_key="user.epic",
                                name="人员录入", tracker_id=cr.TRACKER_EPIC, apply=True,
                                description=self._detail()["description"])
        self.assertEqual(entry["state"], "verified")
        self.assertEqual(entry["issue_id"], 4242)
        self.assertEqual(entry["recovered_from"], "recovered")
        self.assertEqual(self.runner.count("CreateIssueV4"), 0)

    def test_name_candidate_match_does_not_hide_second_same_key(self):
        """首个同名候选 key 相同也不能立刻宣称唯一：另有一项同 key 必须拒绝。"""
        self.runner.push("ListIssuesV4", ok("ListIssuesV4", {"total": 2, "issues": [
            self._listed(issue_id=11, name="人员录入"), self._listed(issue_id=22, name="别的条目")]}))
        self.runner.push("ShowIssueV4",
                         ok("ShowIssueV4", self._detail(issue_id=11, name="人员录入")),
                         ok("ShowIssueV4", self._detail(issue_id=22, name="别的条目")))
        with self.assertRaises(cr.PreconditionError):
            cr.ensure_issue(self.client, self.cp, "P", source_key="user.epic", name="人员录入",
                            tracker_id=cr.TRACKER_EPIC, apply=True, description="<p>d</p>")
        self.assertEqual(self.runner.count("CreateIssueV4"), 0)

    def test_each_id_is_hydrated_at_most_once_per_process(self):
        """一次进程内共用缓存：n 条扫描共 hydrate 每个 ID 一次，不做 n²。"""
        items = [self._listed(issue_id=11, name="甲"), self._listed(issue_id=22, name="乙")]
        self.runner.push("ListIssuesV4", ok("ListIssuesV4", {"total": 2, "issues": items}),
                         ok("ListIssuesV4", {"total": 2, "issues": items}))
        self.runner.push("ShowIssueV4",
                         ok("ShowIssueV4", self._detail(issue_id=11, name="甲", source_key="a.one")),
                         ok("ShowIssueV4", self._detail(issue_id=22, name="乙", source_key="b.two")))
        index = cr.IssueIndex(self.client, "P")
        for source_key in ("user.epic", "user.feature"):
            cr.ensure_issue(self.client, self.cp, "P", source_key=source_key, name="无同名条目",
                            tracker_id=cr.TRACKER_EPIC, apply=False, description="<p>d</p>",
                            index=index)
        self.assertEqual(self.runner.count("ShowIssueV4"), 2, "每个 ID 只 hydrate 一次")
        self.assertEqual(self.runner.count("ListIssuesV4"), 1, "列表也只取一次")
        self.assertEqual(self.runner.count("CreateIssueV4"), 0)


class TestModuleRecovery(BaseCase):
    """模块侧的恢复边界：绝不因改名/结果不明而重复创建。"""

    OWNER = "a" * 32

    def test_unknown_outcome_without_id_is_not_recreated(self):
        self.cp.record_module("user", state="unknown_outcome", display_name="用户")
        self.runner.push("ListProjectModules",
                         ok("ListProjectModules", {"total": 0, "modules": []}))
        with self.assertRaises(cr.PreconditionError):
            cr.ensure_module(self.client, self.cp, "P", display_name="user", module_key="user",
                             owner_user_id=self.OWNER, apply=True)
        self.assertEqual(self.runner.count("CreateProjectModule"), 0)

    def test_creating_without_id_and_empty_remote_is_not_recreated(self):
        self.cp.record_module("user", state="creating", display_name="用户")
        self.runner.push("ListProjectModules",
                         ok("ListProjectModules", {"total": 0, "modules": []}))
        with self.assertRaises(cr.PreconditionError):
            cr.ensure_module(self.client, self.cp, "P", display_name="user", module_key="user",
                             owner_user_id=self.OWNER, apply=True)
        self.assertEqual(self.runner.count("CreateProjectModule"), 0)

    def test_renamed_module_with_known_id_is_not_recreated(self):
        self.cp.record_module("user", state="verified", module_id=46691, display_name="用户")
        renamed = dict(MODULE_ITEM, module_name="用户")
        self.runner.push("ListProjectModules",
                         ok("ListProjectModules", {"total": 1, "modules": [renamed]}))
        with self.assertRaises(cr.PreconditionError):
            cr.ensure_module(self.client, self.cp, "P", display_name="user", module_key="user",
                             owner_user_id=self.OWNER, apply=True)
        self.assertEqual(self.cp.module_entry("user")["state"], "conflict")
        self.assertEqual(self.runner.count("CreateProjectModule"), 0)

    def test_known_module_id_missing_from_list_is_not_recreated(self):
        self.cp.record_module("user", state="verified", module_id=46691, display_name="用户")
        self.runner.push("ListProjectModules",
                         ok("ListProjectModules", {"total": 0, "modules": []}))
        with self.assertRaises(cr.PreconditionError):
            cr.ensure_module(self.client, self.cp, "P", display_name="user", module_key="user",
                             owner_user_id=self.OWNER, apply=True)
        self.assertEqual(self.cp.module_entry("user")["state"], "conflict")
        self.assertEqual(self.runner.count("CreateProjectModule"), 0)

    def test_module_id_is_persisted_before_list_readback(self):
        """创建响应已含 module_id：列表回读失败也必须先落盘 ID。"""
        self.runner.push("ListProjectModules",
                         ok("ListProjectModules", {"total": 0, "modules": []}),
                         use_error("ListProjectModules"))
        self.runner.push("CreateProjectModule", ok("CreateProjectModule", CREATE_MODULE_RESP))
        with self.assertRaises(cr.HcloudError):
            cr.ensure_module(self.client, self.cp, "P", display_name="user", module_key="user",
                             owner_user_id=self.OWNER, apply=True)
        on_disk = json.loads(self.cp.path.read_text(encoding="utf-8"))
        entry = on_disk["modules"]["user"]
        self.assertEqual(entry["module_id"], 46691)
        self.assertEqual(entry["state"], "created_unverified")
        self.assertEqual(self.runner.count("CreateProjectModule"), 1)


class TestDetailUrl(BaseCase):
    """详情路由已由用户真实样本确证（Story 71163314）。"""

    PID = cr.DEFAULT_PROJECT_ID
    SAMPLE = cr.ROUTE_EVIDENCE_URL

    def _url(self, issue_id=71163314, project_id=None, host=None, view="task"):
        return (f"https://{host or cr.CONSOLE_HOST}/projectman/scrum/"
                f"{project_id or self.PID}/{view}/detail/{issue_id}")

    def test_confirmed_route_template_matches_user_sample(self):
        self.assertEqual(cr.DETAIL_ROUTE_TEMPLATE,
                         "projectman/scrum/{project_id}/task/detail/{issue_id}")
        self.assertEqual(self.SAMPLE, self._url())
        self.assertEqual(cr.derive_detail_url(self.PID, cr.ROUTE_EVIDENCE_ISSUE_ID), self.SAMPLE)

    def test_derive_refuses_without_route_evidence(self):
        """显式传 template=None 表示无证据：仍必须拒绝构造。"""
        with self.assertRaises(cr.PreconditionError):
            cr.derive_detail_url(self.PID, 71163314, template=None)
        with self.assertRaises(cr.PreconditionError):
            cr.derive_detail_url(self.PID, 71163314, template="")

    def test_sample_validates_with_project_and_issue_id(self):
        check = cr.validate_detail_url(self.SAMPLE, project_id=self.PID,
                                       issue_id=cr.ROUTE_EVIDENCE_ISSUE_ID)
        self.assertTrue(check["ok"], check["problems"])
        # 未确证的其它路由不能冒充有效详情链接。
        self.assertFalse(cr.validate_detail_url(self._url(view="workitem"),
                                               project_id=self.PID, issue_id=71163314)["ok"])

    def test_issue_id_must_be_a_complete_path_segment(self):
        for bad in ("711633141", "171163314"):
            check = cr.validate_detail_url(self._url(issue_id=bad), project_id=self.PID,
                                           issue_id=71163314)
            self.assertFalse(check["ok"], bad)
            self.assertTrue(any("完整" in p for p in check["problems"]), check["problems"])

    def test_other_hosts_are_rejected(self):
        for host in ("devcloud.cn-north-1.huaweicloud.com", "devcloud.cn-north-4.huaweicloud.com.evil.io",
                     "console.huaweicloud.com"):
            self.assertFalse(cr.validate_detail_url(self._url(host=host), project_id=self.PID,
                                                    issue_id=71163314)["ok"], host)
        self.assertFalse(cr.validate_detail_url(self._url().replace("https://", "http://"),
                                                project_id=self.PID)["ok"])

    def test_wrong_project_is_rejected(self):
        other = "0" * 32
        check = cr.validate_detail_url(self._url(), project_id=other, issue_id=71163314)
        self.assertFalse(check["ok"])
        self.assertTrue(any("projectman/scrum" in p for p in check["problems"]))

    def test_list_entry_url_is_rejected_for_detail_recording(self):
        listing = f"https://{cr.CONSOLE_HOST}/projectman/scrum/{self.PID}/workitem/list"
        check = cr.validate_detail_url(listing, project_id=self.PID, issue_id=71163314)
        self.assertFalse(check["ok"])
        self.assertFalse(cr.validate_detail_url(listing, project_id=self.PID)["ok"])

    def test_id_elsewhere_cannot_impersonate_detail_id(self):
        for suffix in ("/71163314", "#71163314"):
            self.assertFalse(cr.validate_detail_url(self._url(issue_id=71163315) + suffix,
                                                    project_id=self.PID, issue_id=71163314)["ok"])
        self.assertFalse(cr.validate_detail_url(self._url().replace("/projectman/", "/prefix/projectman/"),
                                                project_id=self.PID, issue_id=71163314)["ok"])

    def test_sensitive_parameters_are_rejected(self):
        for query in ("?access_token=abc", "?token=abc", "&signature=xyz"):
            check = cr.validate_detail_url(self._url() + query, project_id=self.PID,
                                           issue_id=71163314)
            self.assertFalse(check["ok"], query)
        self.assertFalse(cr.validate_detail_url(
            self._url().replace("https://", "https://user:pw@"), project_id=self.PID)["ok"])

    def test_record_requires_known_issue_id_and_exact_match(self):
        cp = cr.Checkpoint(self.tmp / "remote-real.json", module_key="user", project_id=self.PID)
        with self.assertRaises(cr.PreconditionError):          # 未知 key
            cp.record_detail_url("user.unknown", self._url())

        cp.record_item("user.epic", state="verified", issue_id=71163314, name="E",
                       tracker_id=cr.TRACKER_EPIC)
        with self.assertRaises(cr.PreconditionError):          # ID 冲突
            cp.record_detail_url("user.epic", self._url(issue_id=71163315))
        with self.assertRaises(cr.PreconditionError):          # 子串冒充
            cp.record_detail_url("user.epic", self._url(issue_id=711633141))
        self.assertIsNone(cp.item_entry("user.epic").get("detail_url"))

        entry = cp.record_detail_url("user.epic", self._url())
        self.assertEqual(entry["detail_url"], self._url())
        self.assertEqual(entry["detail_url_issue_id"], 71163314)
        on_disk = json.loads(cp.path.read_text(encoding="utf-8"))
        self.assertEqual(on_disk["items"]["user.epic"]["detail_url"], self._url())

    def test_record_refuses_item_without_issue_id(self):
        cp = cr.Checkpoint(self.tmp / "remote-real.json", module_key="user", project_id=self.PID)
        cp.record_item("user.epic", state="planned", name="E")
        with self.assertRaises(cr.PreconditionError):
            cp.record_detail_url("user.epic", self._url())


if __name__ == "__main__":
    unittest.main(verbosity=2)
