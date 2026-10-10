#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""``plan_tool`` 离线单元测试：**不触网、不写远端、不改本机 KooCLI 缓存**。

覆盖本阶段真正有风险的判据：
* ``ImportScrumIssueToPlan`` 的 **原始数组 body**（整数、去重、≤100、只允许 12 Epic 白名单）；
* 写操作单次尝试 + 未知结果落 ``unknown_outcome`` 并阻断盲目重建；
* 规划**先查后写**（同名唯一才复用；blocked 时拒绝）；
* 甘特日期：已存在其它起止值 → 停下报告；类型不是 Epic → 拒绝；payload 只含两个日期字段；
* 写后逐项比对**除日期外**的全部字段；漂移必须被发现；
* ``ListIssuesInPlanByCondition`` 节点提取不把 ``assigned_to`` / ``author`` / ``order`` 误当工作项；
* 本机 KooCLI 元数据缺口的登记/还原（用临时目录，不碰真实 ``~/.hcloud``）。
"""

import json
import sys
import tempfile
import unittest
from pathlib import Path

_API_DIR = Path(__file__).resolve().parents[1]
for _candidate in (_API_DIR, _API_DIR.parents[1] / "scripts"):
    if str(_candidate) not in sys.path:
        sys.path.insert(0, str(_candidate))

import plan_tool as pt  # noqa: E402
from plan_tool import cr  # noqa: E402


def ok(operation, parsed):
    return cr.CallResult(operation, 0, parsed=parsed, raw=json.dumps(parsed, ensure_ascii=False))


def unmarked_failure(operation):
    result = cr.CallResult(operation, 1, parsed=None, raw="socket hang up", error="")
    cr.HcloudClient._classify(result, write=True)
    return result


class ScriptedRunner:
    def __init__(self):
        self.queues = {}
        self.calls = []

    def push(self, operation, *results):
        self.queues.setdefault(operation, []).extend(results)

    def count(self, operation, write=None):
        return len([c for c in self.calls
                    if c[0] == operation and (write is None or c[2] is write)])

    def last_request(self, operation, write=None):
        for operation_name, request, is_write in reversed(self.calls):
            if operation_name == operation and (write is None or is_write is write):
                return request
        return None

    def __call__(self, operation, request, write):
        self.calls.append((operation, request, write))
        queue = self.queues.get(operation)
        if not queue:
            return ok(operation, {})
        return queue.pop(0)


def make_client(runner):
    return cr.HcloudClient(exe="X:/nonexistent/hcloud.exe", runner=runner)


def epic_snapshot(issue_id, *, begin=None, end=None, tracker=5, description="<p>来源标识：user.epic</p>",
                  name="用户业务表模块", **extra):
    node = {"id": issue_id, "name": name, "description": description,
            "tracker": {"id": tracker, "name": "Epic"},
            "status": {"id": 1, "name": "新建"},
            "priority": {"id": 2, "name": "中"},
            "severity": {"id": 12, "name": "一般"},
            "module": {"id": 6020448, "name": "用户"},
            "parent_issue": None,
            "assigned_user": {"id": 1667266, "name": "ChesterNotChest"},
            "begin_time": begin, "end_time": end,
            "updated_time": "2026-10-10 12:00:00"}
    node.update(extra)
    return {"issue": node}


def expected_tree(epics=(11, 12), features=(101, 102, 103), stories=(201, 202)):
    return {"epics": {f"epic{i}": {"issue_id": i, "module": f"m{i}", "name": f"Epic {i}"}
                      for i in epics},
            "epic_ids": sorted(epics),
            "feature_ids": sorted(features),
            "story_ids": sorted(stories),
            "all_ids": sorted(list(epics) + list(features) + list(stories))}


class BaseCase(unittest.TestCase):
    def setUp(self):
        self._tmp = tempfile.TemporaryDirectory()
        self.tmp = Path(self._tmp.name)
        self.runner = ScriptedRunner()
        self.client = make_client(self.runner)
        self.cp = cr.Checkpoint(self.tmp / "remote-plans.json", project_id=pt.PROJECT_ID)

    def tearDown(self):
        self._tmp.cleanup()


# --------------------------------------------------------------------------- #
# 1. ImportScrumIssueToPlan：原始数组 body
# --------------------------------------------------------------------------- #


class TestImportBody(BaseCase):
    def test_raw_integer_array_body_and_single_attempt(self):
        self.runner.push("ImportScrumIssueToPlan", ok("ImportScrumIssueToPlan", {"status": "success"}))
        result = pt.import_issues(self.client, "P", "PLAN", [71163316, 71163304, 71163316])
        self.assertEqual(result.parsed, {"status": "success"})
        request = self.runner.last_request("ImportScrumIssueToPlan", write=True)
        self.assertEqual(request["path"], {"project_id": "P", "plan_id": "PLAN"})
        self.assertEqual(request["body"], [71163316, 71163304])       # 去重且保持首现顺序
        self.assertTrue(all(isinstance(i, int) for i in request["body"]))
        self.assertNotIn("query", request)
        self.assertEqual(self.runner.count("ImportScrumIssueToPlan", write=True), 1)  # 写操作不重试

    def test_rejects_more_than_official_limit(self):
        ids = list(range(1000, 1000 + pt.MAX_IMPORT_ISSUES + 1))
        with self.assertRaises(cr.PreconditionError):
            pt.import_issues(self.client, "P", "PLAN", ids)
        self.assertEqual(self.runner.calls, [])

    def test_rejects_empty_and_non_integer(self):
        for bad in ([], ["71163316"], [71163316.5]):
            with self.assertRaises(cr.PreconditionError):
                pt.import_issues(self.client, "P", "PLAN", bad)
        self.assertEqual(self.runner.calls, [])

    def test_rejects_ids_outside_epic_whitelist(self):
        with self.assertRaises(cr.PreconditionError) as ctx:
            pt.import_issues(self.client, "P", "PLAN", [71163316, 99999999], allowed_ids=[71163316])
        self.assertIn("99999999", str(ctx.exception))
        self.assertEqual(self.runner.calls, [])

    def test_unknown_outcome_blocks_blind_retry(self):
        self.cp.record_item("plan.gantt", state="verified", plan_id="PLAN", name=pt.GANTT_NAME,
                            type="gantt")
        self.runner.push("ImportScrumIssueToPlan", unmarked_failure("ImportScrumIssueToPlan"))
        with self.assertRaises(cr.UnknownOutcome):
            pt.associate_epics(self.client, self.cp, expected_tree(), plan_key="plan.gantt", apply=True)
        self.assertEqual(self.runner.count("ImportScrumIssueToPlan", write=True), 1)
        with self.assertRaises(cr.PreconditionError):
            pt.associate_epics(self.client, self.cp, expected_tree(), plan_key="plan.gantt", apply=True)
        self.assertEqual(self.runner.count("ImportScrumIssueToPlan", write=True), 1)


# --------------------------------------------------------------------------- #
# 2. 先查后写：复用 / blocked / 恢复
# --------------------------------------------------------------------------- #


class TestEnsurePlan(BaseCase):
    def test_failed_list_must_not_create_a_duplicate_plan(self):
        self.runner.push("ShowScrumPlansByCondition", ok("ShowScrumPlansByCondition", {
            "status": "error", "error": {"code": "DENIED", "reason": "denied"}}))
        with self.assertRaises(cr.PreconditionError):
            pt.ensure_plan(self.client, self.cp, key="plan.mind", name=pt.MIND_NAME,
                           plan_type="mind", apply=True)
        self.assertEqual(self.runner.count("CreateScrumPlanToProject", write=True), 0)

    def test_reused_id_with_wrong_identity_is_not_verified(self):
        self.cp.record_item("plan.mind", state="created_unverified", plan_id="MIND1")
        self.runner.push("ListPlanInfo", ok("ListPlanInfo", {
            "result": {"id": "MIND1", "name": pt.MIND_NAME, "type": "gantt"}}))
        with self.assertRaises(cr.PreconditionError):
            pt.ensure_plan(self.client, self.cp, key="plan.mind", name=pt.MIND_NAME,
                           plan_type="mind", apply=True)
        self.assertNotEqual(self.cp.item_entry("plan.mind")["state"], "verified")

    def test_failed_plan_detail_is_not_verified(self):
        self.cp.record_item("plan.mind", state="created_unverified", plan_id="MIND1")
        self.runner.push("ListPlanInfo", ok("ListPlanInfo", {
            "status": "error", "error": {"reason": "plan deleted"}}))
        with self.assertRaises(cr.PreconditionError):
            pt.ensure_plan(self.client, self.cp, key="plan.mind", name=pt.MIND_NAME,
                           plan_type="mind", apply=True)
        self.assertNotEqual(self.cp.item_entry("plan.mind")["state"], "verified")

    def test_reuses_single_same_name_plan_without_writing(self):
        self.runner.push("ShowScrumPlansByCondition", ok("ShowScrumPlansByCondition", {
            "result": {"plans": [{"id": "MIND1", "name": pt.MIND_NAME, "type": "mind"}], "total": "1"},
            "status": "success"}))
        self.runner.push("ListPlanInfo", ok("ListPlanInfo", {
            "result": {"id": "MIND1", "name": pt.MIND_NAME, "type": "mind"}, "status": "success"}))
        result = pt.ensure_plan(self.client, self.cp, key="plan.mind", name=pt.MIND_NAME,
                                plan_type="mind", apply=True)
        self.assertEqual(result["action"], "reused_from_list")
        self.assertEqual(result["plan_id"], "MIND1")
        self.assertEqual(self.runner.count("CreateScrumPlanToProject", write=True), 0)

    def test_ambiguous_same_name_refuses_auto_reuse(self):
        self.runner.push("ShowScrumPlansByCondition", ok("ShowScrumPlansByCondition", {
            "result": {"plans": [{"id": "A", "name": pt.MIND_NAME, "type": "mind"},
                                 {"id": "B", "name": pt.MIND_NAME, "type": "mind"}]}}))
        with self.assertRaises(cr.PreconditionError):
            pt.ensure_plan(self.client, self.cp, key="plan.mind", name=pt.MIND_NAME,
                           plan_type="mind", apply=True)
        self.assertEqual(self.runner.count("CreateScrumPlanToProject", write=True), 0)

    def test_blocked_state_refuses_rebuild_when_not_in_list(self):
        self.cp.record_item("plan.gantt", state="unknown_outcome", name=pt.GANTT_NAME)
        self.runner.push("ShowScrumPlansByCondition", ok("ShowScrumPlansByCondition",
                                                         {"result": {"plans": []}}))
        with self.assertRaises(cr.PreconditionError):
            pt.ensure_plan(self.client, self.cp, key="plan.gantt", name=pt.GANTT_NAME,
                           plan_type="gantt", apply=True)
        self.assertEqual(self.runner.count("CreateScrumPlanToProject", write=True), 0)

    def test_recovers_plan_id_from_recorded_created_response(self):
        self.cp.record_item("plan.mind", state="created_unverified",
                            response={"result": {"id": "MIND9", "name": pt.MIND_NAME, "type": "mind"},
                                      "status": "success"})
        self.runner.push("ListPlanInfo", ok("ListPlanInfo", {
            "result": {"id": "MIND9", "name": pt.MIND_NAME, "type": "mind"}, "status": "success"}))
        result = pt.ensure_plan(self.client, self.cp, key="plan.mind", name=pt.MIND_NAME,
                                plan_type="mind", apply=True)
        self.assertEqual(result["action"], "reused_by_id")
        self.assertEqual(result["plan_id"], "MIND9")
        self.assertEqual(self.runner.count("CreateScrumPlanToProject", write=True), 0)

    def test_create_records_intent_before_write_and_verifies(self):
        self.runner.push("ShowScrumPlansByCondition", ok("ShowScrumPlansByCondition",
                                                         {"result": {"plans": []}}))
        self.runner.push("CreateScrumPlanToProject", ok("CreateScrumPlanToProject", {
            "result": {"id": "NEW1", "name": pt.GANTT_NAME, "type": "gantt"}, "status": "success"}))
        self.runner.push("ListPlanInfo", ok("ListPlanInfo", {
            "result": {"id": "NEW1", "name": pt.GANTT_NAME, "type": "gantt"}, "status": "success"}))
        result = pt.ensure_plan(self.client, self.cp, key="plan.gantt", name=pt.GANTT_NAME,
                                plan_type="gantt", apply=True)
        self.assertEqual(result["action"], "created")
        self.assertEqual(result["plan_id"], "NEW1")
        entry = self.cp.item_entry("plan.gantt")
        self.assertEqual(entry["state"], "verified")
        self.assertEqual(entry["intent"], "create_plan")

    def test_plan_object_of_handles_both_shapes(self):
        self.assertEqual(pt.plan_object_of({"result": {"id": "X", "name": "n", "type": "mind"}})["id"], "X")
        self.assertEqual(pt.plan_object_of(
            {"result": {"plans": [{"id": "Y", "name": "n", "type": "gantt"}]}})["id"], "Y")
        self.assertIsNone(pt.plan_object_of({"result": {"total": "0", "plans": []}}))


# --------------------------------------------------------------------------- #
# 3. 甘特日期：只写 12 Epic 的起止日期
# --------------------------------------------------------------------------- #


class TestDateWrites(BaseCase):
    def schedule(self, start="2026-10-12", end="2026-10-18"):
        return {"dates": {11: {"start_date": start, "end_date": end}}}

    def test_minimal_payload_and_post_verification(self):
        self.runner.push("ShowIssueV4", ok("ShowIssueV4", epic_snapshot(11)))
        self.runner.push("UpdateIssueV4", ok("UpdateIssueV4", {"status": "success"}))
        self.runner.push("ShowIssueV4", ok("ShowIssueV4", epic_snapshot(
            11, begin="2026-10-12", end="2026-10-18", updated_time="2026-10-10 13:00:00")))
        results = pt.apply_epic_dates(self.client, self.cp, expected_tree(epics=(11,)),
                                      self.schedule(), apply=True)
        self.assertEqual(results[0]["action"], "written")
        request = self.runner.last_request("UpdateIssueV4", write=True)
        self.assertEqual(request["body"], {"begin_time": "2026-10-12", "end_time": "2026-10-18"})
        self.assertEqual(sorted(request["body"]), ["begin_time", "end_time"])
        entry = self.cp.item_entry("dates.epic.11")
        self.assertEqual(entry["state"], "verified")
        self.assertEqual(entry["problems"], [])
        self.assertEqual(entry["before_non_date"]["description"],
                         entry["after_non_date"]["description"])

    def test_stops_when_other_dates_already_present(self):
        self.runner.push("ShowIssueV4", ok("ShowIssueV4", epic_snapshot(
            11, begin="2026-01-01", end="2026-01-02")))
        results = pt.apply_epic_dates(self.client, self.cp, expected_tree(epics=(11,)),
                                      self.schedule(), apply=True)
        self.assertEqual(results[0]["action"], "stop")
        self.assertEqual(self.runner.count("UpdateIssueV4", write=True), 0)
        self.assertEqual(self.cp.item_entry("dates.epic.11")["state"], "conflict")

    def test_skips_when_already_equal(self):
        self.runner.push("ShowIssueV4", ok("ShowIssueV4", epic_snapshot(
            11, begin="2026-10-12", end="2026-10-18")))
        results = pt.apply_epic_dates(self.client, self.cp, expected_tree(epics=(11,)),
                                      self.schedule(), apply=True)
        self.assertEqual(results[0]["action"], "skip")
        self.assertEqual(self.runner.count("UpdateIssueV4", write=True), 0)

    def test_refuses_non_epic_tracker(self):
        self.runner.push("ShowIssueV4", ok("ShowIssueV4", epic_snapshot(11, tracker=6)))
        results = pt.apply_epic_dates(self.client, self.cp, expected_tree(epics=(11,)),
                                      self.schedule(), apply=True)
        self.assertEqual(results[0]["action"], "stop")
        self.assertIn("不是 Epic", results[0]["reason"])
        self.assertEqual(self.runner.count("UpdateIssueV4", write=True), 0)

    def test_detects_non_date_field_drift(self):
        self.runner.push("ShowIssueV4", ok("ShowIssueV4", epic_snapshot(11)))
        self.runner.push("UpdateIssueV4", ok("UpdateIssueV4", {"status": "success"}))
        self.runner.push("ShowIssueV4", ok("ShowIssueV4", epic_snapshot(
            11, begin="2026-10-12", end="2026-10-18",
            description="<p>被覆盖的描述</p>", name="被改标题")))
        results = pt.apply_epic_dates(self.client, self.cp, expected_tree(epics=(11,)),
                                      self.schedule(), apply=True)
        self.assertEqual(results[0]["action"], "drift")
        joined = " ".join(results[0]["problems"])
        self.assertIn("description", joined)
        self.assertIn("name", joined)
        self.assertEqual(self.cp.item_entry("dates.epic.11")["state"], "conflict")

    def test_unknown_outcome_blocks_and_is_single_attempt(self):
        self.runner.push("ShowIssueV4", ok("ShowIssueV4", epic_snapshot(11)))
        self.runner.push("UpdateIssueV4", unmarked_failure("UpdateIssueV4"))
        results = pt.apply_epic_dates(self.client, self.cp, expected_tree(epics=(11,)),
                                      self.schedule(), apply=True)
        self.assertEqual(results[0]["action"], "unknown")
        self.assertEqual(self.runner.count("UpdateIssueV4", write=True), 1)
        self.assertEqual(self.cp.item_entry("dates.epic.11")["state"], "unknown_outcome")

    def test_dry_run_takes_snapshot_without_writing(self):
        self.runner.push("ShowIssueV4", ok("ShowIssueV4", epic_snapshot(11)))
        results = pt.apply_epic_dates(self.client, self.cp, expected_tree(epics=(11,)),
                                      self.schedule(), apply=False)
        self.assertEqual(results[0]["action"], "dry-run-write")
        self.assertEqual(self.runner.count("UpdateIssueV4"), 0)

    def test_date_decision_matrix(self):
        self.assertEqual(pt.plan_date_write({"begin_time": None, "end_time": None},
                                            start="S", end="E")["action"], "write")
        self.assertEqual(pt.plan_date_write({"begin_time": "S", "end_time": "E"},
                                            start="S", end="E")["action"], "skip")
        self.assertEqual(pt.plan_date_write({"begin_time": "X", "end_time": "E"},
                                            start="S", end="E")["action"], "stop")
        self.assertEqual(pt.plan_date_write({"begin_time": "S", "end_time": "X"},
                                            start="S", end="E")["action"], "stop")

    def test_diff_non_date_fields_ignores_only_dates_and_updated_time(self):
        before = {"begin_time": None, "end_time": None, "updated_time": "t1",
                  "description": "d", "status": {"id": 1}}
        after = {"begin_time": "S", "end_time": "E", "updated_time": "t2",
                 "description": "d", "status": {"id": 1}}
        self.assertEqual(pt.diff_non_date_fields(before, after), [])
        after["status"] = {"id": 5}
        self.assertEqual(pt.diff_non_date_fields(before, after),
                         ["status: {'id': 1} -> {'id': 5}"])


# --------------------------------------------------------------------------- #
# 4. 规划项提取：不把 assigned_to / author / order 当工作项
# --------------------------------------------------------------------------- #


class TestPlanIssueExtraction(unittest.TestCase):
    def test_ignores_decoys_and_reads_children(self):
        payload = {"result": {"issue_cur_count": 2, "issues": [
            {"id": 71163304, "subject": "目标", "tracker": {"id": 5},
             "assigned_to": {"id": 1667266, "name": "chester", "status": 1},
             "author": {"id": 1667266, "name": "chester"},
             "order": {"id": 1, "name": "1"},
             "children": [{"id": 71163305, "subject": "子", "tracker": {"id": 6}}]},
            {"id": 71163315, "subject": "权限", "tracker": {"id": 5}, "children": []},
        ]}, "status": "success"}
        nodes = pt.collect_issue_nodes(payload)
        self.assertEqual([pt.node_issue_id(n) for n in nodes], [71163304, 71163305, 71163315])
        self.assertEqual([pt.node_tracker_id(n) for n in nodes], [5, 6, 5])

    def test_returns_empty_for_unexpected_shape(self):
        self.assertEqual(pt.collect_issue_nodes({"result": {"total": "0"}}), [])
        self.assertEqual(pt.collect_issue_nodes(None), [])

    def test_business_error_envelope_is_a_failure(self):
        with self.assertRaises(cr.PreconditionError):
            pt._ensure_success({"status": "error",
                                "error": {"code": "DEV_21_401001", "reason": "参数错误"}},
                               "ListIssuesInPlanByCondition")

    def test_page_size_limit_is_enforced(self):
        with self.assertRaises(cr.PreconditionError):
            pt.list_issues_in_plan(make_client(ScriptedRunner()), "P", "PLAN", page_size=200)


# --------------------------------------------------------------------------- #
# 5. 期望树（12/56/137）与排期读取
# --------------------------------------------------------------------------- #


class TestExpectedTree(unittest.TestCase):
    def setUp(self):
        self._tmp = tempfile.TemporaryDirectory()
        self.root = Path(self._tmp.name)

    def tearDown(self):
        self._tmp.cleanup()

    def write_module(self, name, items):
        directory = self.root / name
        directory.mkdir(parents=True, exist_ok=True)
        (directory / "remote.json").write_text(
            json.dumps({"items": items}, ensure_ascii=False), encoding="utf-8")

    @staticmethod
    def item(source_key, issue_id, tracker_id, parent_id=None, state="verified"):
        return {source_key: {"source_key": source_key, "state": state, "issue_id": issue_id,
                             "tracker_id": tracker_id, "name": source_key,
                             "response": {"id": issue_id, "tracker": {"id": tracker_id},
                                          "parent_issue": {"id": parent_id} if parent_id else None}}}

    def test_builds_epic_feature_story_tree_and_skips_unverified(self):
        self.write_module("user", {
            **self.item("user.epic", 1, 5),
            **self.item("user.feature.a", 11, 6, 1),
            **self.item("user.story.a1", 111, 7, 11),
            **self.item("user.story.a2", 112, 7, 11),
        })
        self.write_module("task", {
            **self.item("task.epic", 2, 5),
            **self.item("task.feature.b", 21, 6, 2),
            **self.item("task.story.b1", 121, 7, 21),
            **self.item("task.story.ghost", 122, 7, 21, state="created_unverified"),
        })
        expected = pt.load_expected_tree(self.root)
        self.assertEqual(expected["epic_ids"], [1, 2])
        self.assertEqual(expected["feature_ids"], [11, 21])
        self.assertEqual(expected["story_ids"], [111, 112, 121])
        self.assertEqual(expected["features_by_epic"][1], [11])
        self.assertEqual(sorted(expected["stories_by_feature"][11]), [111, 112])
        self.assertEqual(expected["all_ids"], [1, 2, 11, 21, 111, 112, 121])

    def test_load_schedule_reads_per_epic_dates(self):
        path = self.root / "schedule-draft.json"
        path.write_text(json.dumps({
            "planning_window": {"start": "2026-10-12", "end": "2026-11-08", "weeks": 4},
            "epics": [{"epic_key": "user.epic", "issue_id": 1,
                       "start_date": "2026-10-12", "end_date": "2026-10-25"}]},
            ensure_ascii=False), encoding="utf-8")
        schedule = pt.load_schedule(path)
        self.assertEqual(schedule["window"]["end"], "2026-11-08")
        self.assertEqual(schedule["dates"][1]["start_date"], "2026-10-12")
        self.assertEqual(schedule["dates"][1]["end_date"], "2026-10-25")


# --------------------------------------------------------------------------- #
# 6. 本机 KooCLI 元数据缺口扩展（临时目录，不碰真实缓存）
# --------------------------------------------------------------------------- #


class TestLocalApiMetadata(unittest.TestCase):
    def setUp(self):
        self._tmp = tempfile.TemporaryDirectory()
        self.meta = Path(self._tmp.name)
        (self.meta / "apis_cn.json").write_text(
            json.dumps({"updateTime": 1, "isMultiple": False, "apiList": {
                "createscrumplantoproject": {"Name": "CreateScrumPlanToProject",
                                             "Versions": ["v4"], "Suggests": {"v4": "新增需求规划"}}}},
                ensure_ascii=False), encoding="utf-8")
        self._saved = (pt.META_DIR, pt.META_APIS, pt.META_BACKUP)
        pt.META_DIR = self.meta
        pt.META_APIS = self.meta / "apis_cn.json"
        pt.META_BACKUP = self.meta / "apis_cn.json.planning-backup"

    def tearDown(self):
        pt.META_DIR, pt.META_APIS, pt.META_BACKUP = self._saved
        self._tmp.cleanup()

    def test_ensure_registers_documented_ops_and_is_idempotent(self):
        first = pt.ensure_local_api_metadata()
        self.assertEqual(sorted(first["added"]), sorted(pt.CLI_GAP_OPERATIONS))
        api_list = json.loads(pt.META_APIS.read_text(encoding="utf-8"))["apiList"]
        self.assertIn("importscrumissuetoplan", api_list)
        self.assertIn("createscrumplantoproject", api_list)      # 原有条目保留
        for name, spec in pt.CLI_GAP_OPERATIONS.items():
            doc = json.loads((self.meta / f"{name}_cn.yaml").read_text(encoding="utf-8"))
            self.assertEqual(doc["Request"]["Path"], spec["path"])
            self.assertEqual(doc["Request"]["Method"], spec["method"])
        second = pt.ensure_local_api_metadata()
        self.assertEqual(second["added"], [])
        self.assertTrue(pt.META_BACKUP.exists())

    def test_revert_restores_original_metadata(self):
        pt.ensure_local_api_metadata()
        result = pt.revert_local_api_metadata()
        self.assertTrue(result["apis_restored"])
        self.assertEqual(sorted(result["removed"]), sorted(f"{n}_cn.yaml" for n in pt.CLI_GAP_OPERATIONS))
        api_list = json.loads(pt.META_APIS.read_text(encoding="utf-8"))["apiList"]
        self.assertNotIn("importscrumissuetoplan", api_list)
        self.assertFalse(pt.META_BACKUP.exists())


# --------------------------------------------------------------------------- #
# 7. 摘要与最终校验
# --------------------------------------------------------------------------- #


class TestSummary(BaseCase):
    def test_summary_records_zero_created_and_deleted_items(self):
        self.cp.record_item("plan.mind", state="verified", name=pt.MIND_NAME, type="mind",
                            plan_id="M1", verified_at="t")
        self.cp.record_item("readback.plan.mind", state="verified", plan_id="M1",
                            plan_item_ids=[11, 12], missing_epic_ids=[], unexpected_plan_ids=[],
                            hierarchy={"reachable_from_plan_epics": {"feature": 3, "story": 2}},
                            read_at="t")
        self.cp.record_item("dates.epic.11", state="verified", begin_time="2026-10-12",
                            end_time="2026-10-18", problems=[], verified_at="t")
        summary = pt.build_summary(self.cp, expected_tree(), {"dates": {11: {}, 12: {}}})
        self.assertEqual(summary["scope_statement"]["created_work_items"], 0)
        self.assertEqual(summary["scope_statement"]["deleted_work_items"], 0)
        self.assertEqual(summary["scope_statement"]["assignee_changes"], 0)
        self.assertEqual(summary["scope_statement"]["date_writes"], [11])
        self.assertEqual(summary["plans"][0]["plan_id"], "M1")
        self.assertEqual(summary["associations"][0]["plan_item_ids"], [11, 12])
        self.assertEqual({d["issue_id"] for d in summary["dates"]}, {11, 12})


if __name__ == "__main__":
    unittest.main(verbosity=2)
