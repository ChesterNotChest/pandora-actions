#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""``plan_tool`` 离线单元测试：**不触网、不写远端、不改本机 KooCLI 缓存**。

覆盖本阶段真正有风险的判据：
* ``ImportScrumIssueToPlan`` 的 **原始数组 body**（整数、去重、≤100、只允许 12 Epic 白名单）；
* 写操作单次尝试 + 未知结果落 ``unknown_outcome`` 并阻断盲目重建；
* 规划**先查后写**（同名唯一才复用；blocked 时拒绝）；
* 甘特日期：已存在其它起止值 → 停下报告；类型不是 Epic → 拒绝；payload 只含两个日期字段；
* 写后逐项比对**除日期外**的全部字段；漂移必须被发现；
* ``skip`` 也要保存/核验首次非日期基线，且**不覆盖**原基线掩盖漂移；dry-run 不写 checkpoint；
* ``--only`` 严格正整数白名单校验，且在**任何远端请求之前**完成；
* 期望树优先读轻量清单 manifest，并做完整性校验（规模只在显式传入冻结快照时比对）；
* 本机 KooCLI 元数据只做**只读上报 + 提示**（仓库工具不写本机缓存）。
"""

import json
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

_API_DIR = Path(__file__).resolve().parents[1]
for _candidate in (_API_DIR, _API_DIR.parent, _API_DIR.parents[1] / "scripts"):
    if str(_candidate) not in sys.path:
        sys.path.insert(0, str(_candidate))

import plan_tool as pt  # noqa: E402
import verify_live as vl  # noqa: E402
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
        self.runner.push("ListPlanInfo", ok("ListPlanInfo", {"result": {
            "id": "PLAN", "name": pt.GANTT_NAME, "type": "gantt",
            "project_id": pt.PROJECT_ID}}))
        self.runner.push("ListIssuesInPlanByCondition", ok("ListIssuesInPlanByCondition",
                         {"result": {"issues": []}}))
        self.runner.push("ImportScrumIssueToPlan", unmarked_failure("ImportScrumIssueToPlan"))
        with self.assertRaises(cr.UnknownOutcome):
            pt.associate_epics(self.client, self.cp, expected_tree(), plan_key="plan.gantt", apply=True)
        self.assertEqual(self.runner.count("ImportScrumIssueToPlan", write=True), 1)
        with self.assertRaises(cr.PreconditionError):
            pt.associate_epics(self.client, self.cp, expected_tree(), plan_key="plan.gantt", apply=True)
        self.assertEqual(self.runner.count("ImportScrumIssueToPlan", write=True), 1)

    def test_association_imports_only_missing_epics_and_reads_back(self):
        self.cp.record_item("plan.gantt", state="verified", plan_id="PLAN", name=pt.GANTT_NAME,
                            type="gantt")
        self.runner.push("ListPlanInfo", ok("ListPlanInfo", {"result": {
            "id": "PLAN", "name": pt.GANTT_NAME, "type": "gantt",
            "project_id": pt.PROJECT_ID}}))
        self.runner.push("ListIssuesInPlanByCondition",
                         ok("ListIssuesInPlanByCondition", {"result": {"issues": [{"id": 11}]}}),
                         ok("ListIssuesInPlanByCondition", {"result": {"issues": [{"id": 11}, {"id": 12}]}}))
        self.runner.push("ImportScrumIssueToPlan", ok("ImportScrumIssueToPlan", {"status": "success"}))
        result = pt.associate_epics(self.client, self.cp, expected_tree(), plan_key="plan.gantt", apply=True)
        self.assertEqual(result["issue_ids"], [12])
        self.assertEqual(self.runner.last_request("ImportScrumIssueToPlan", write=True)["body"], [12])
        self.assertEqual(self.cp.item_entry("assoc.plan.gantt")["state"], "verified")

    def test_association_does_not_import_when_already_linked(self):
        self.cp.record_item("plan.gantt", state="verified", plan_id="PLAN", name=pt.GANTT_NAME,
                            type="gantt")
        self.runner.push("ListPlanInfo", ok("ListPlanInfo", {"result": {
            "id": "PLAN", "name": pt.GANTT_NAME, "type": "gantt",
            "project_id": pt.PROJECT_ID}}))
        self.runner.push("ListIssuesInPlanByCondition", ok("ListIssuesInPlanByCondition",
                         {"result": {"issues": [{"id": 11}, {"id": 12}]}}))
        result = pt.associate_epics(self.client, self.cp, expected_tree(), plan_key="plan.gantt", apply=True)
        self.assertEqual(result["action"], "already-associated")
        self.assertEqual(self.runner.count("ImportScrumIssueToPlan", write=True), 0)

    def test_association_refuses_unexpected_roots_and_detects_failed_readback(self):
        self.cp.record_item("plan.gantt", state="verified", plan_id="PLAN", name=pt.GANTT_NAME,
                            type="gantt")
        info = {"result": {"id": "PLAN", "name": pt.GANTT_NAME, "type": "gantt",
                           "project_id": pt.PROJECT_ID}}
        self.runner.push("ListPlanInfo", ok("ListPlanInfo", info), ok("ListPlanInfo", info))
        self.runner.push("ListIssuesInPlanByCondition",
                         ok("ListIssuesInPlanByCondition", {"result": {"issues": [{"id": 99}]}}),
                         ok("ListIssuesInPlanByCondition", {"result": {"issues": [{"id": 11}]}}),
                         ok("ListIssuesInPlanByCondition", {"result": {"issues": [{"id": 11}]}}))
        with self.assertRaises(cr.PreconditionError):
            pt.associate_epics(self.client, self.cp, expected_tree(), plan_key="plan.gantt", apply=True)
        self.assertEqual(self.runner.count("ImportScrumIssueToPlan", write=True), 0)
        self.runner.push("ImportScrumIssueToPlan", ok("ImportScrumIssueToPlan", {"status": "success"}))
        with self.assertRaises(cr.PreconditionError):
            pt.associate_epics(self.client, self.cp, expected_tree(), plan_key="plan.gantt", apply=True)
        self.assertEqual(self.cp.item_entry("assoc.plan.gantt")["state"], "created_unverified")

    def test_association_rejects_missing_list_instead_of_assuming_empty(self):
        self.cp.record_item("plan.gantt", state="verified", plan_id="PLAN", name=pt.GANTT_NAME,
                            type="gantt")
        self.runner.push("ListPlanInfo", ok("ListPlanInfo", {"result": {
            "id": "PLAN", "name": pt.GANTT_NAME, "type": "gantt",
            "project_id": pt.PROJECT_ID}}))
        self.runner.push("ListIssuesInPlanByCondition", ok("ListIssuesInPlanByCondition",
                         {"result": {"total_count": 0}}))
        with self.assertRaises(cr.PreconditionError):
            pt.associate_epics(self.client, self.cp, expected_tree(), plan_key="plan.gantt", apply=True)
        self.assertEqual(self.runner.count("ImportScrumIssueToPlan", write=True), 0)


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
        self.assertFalse((self.tmp / "remote-plans.json").exists())

    def test_dry_run_writes_nothing_even_on_conflict_or_skip(self):
        for snapshot in (epic_snapshot(11, begin="2026-01-01", end="2026-01-02"),
                         epic_snapshot(11, begin="2026-10-12", end="2026-10-18")):
            self.runner.push("ShowIssueV4", ok("ShowIssueV4", snapshot))
            pt.apply_epic_dates(self.client, self.cp, expected_tree(epics=(11,)),
                                self.schedule(), apply=False)
            self.assertFalse((self.tmp / "remote-plans.json").exists())
        self.assertIsNone(self.cp.item_entry("dates.epic.11"))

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

    def test_non_date_advance_is_read_strictly(self):
        """推进记录只读展示：非 dict 一律当没有，绝不参与放行判定。"""
        self.assertEqual(pt.non_date_advance_of({}), {})
        self.assertEqual(pt.non_date_advance_of({"non_date_advance": ["x"]}), {})
        self.assertEqual(pt.non_date_advance_of({"non_date_advance": {"approved": ["d"]}}),
                         {"approved": ["d"]})


class TestSkipBaseline(BaseCase):
    """item 3：skip 也必须保存/核验首次非日期基线，且不能覆盖原基线掩盖漂移。"""

    def schedule(self, start="2026-10-12", end="2026-10-18"):
        return {"dates": {11: {"start_date": start, "end_date": end}}}

    def test_first_skip_captures_baseline(self):
        self.runner.push("ShowIssueV4", ok("ShowIssueV4", epic_snapshot(
            11, begin="2026-10-12", end="2026-10-18", description="<p>原始描述</p>")))
        results = pt.apply_epic_dates(self.client, self.cp, expected_tree(epics=(11,)),
                                      self.schedule(), apply=True)
        self.assertEqual(results[0]["action"], "skip")
        entry = self.cp.item_entry("dates.epic.11")
        self.assertEqual(entry["state"], "verified")
        self.assertEqual(entry["problems"], [])
        self.assertEqual(entry["before_non_date"]["description"], "<p>原始描述</p>")
        self.assertEqual(results[0]["baseline_source"], "captured")

    def test_repeat_skip_compares_existing_baseline_and_reports_drift(self):
        self.runner.push("ShowIssueV4", ok("ShowIssueV4", epic_snapshot(
            11, begin="2026-10-12", end="2026-10-18", name="原名字")))
        pt.apply_epic_dates(self.client, self.cp, expected_tree(epics=(11,)),
                            self.schedule(), apply=True)
        original = self.cp.item_entry("dates.epic.11")["before_non_date"]
        # 第二次：日期仍然相等（skip），但标题被改 → 必须报告漂移，且不覆盖原基线
        self.runner.push("ShowIssueV4", ok("ShowIssueV4", epic_snapshot(
            11, begin="2026-10-12", end="2026-10-18", name="被改的名字")))
        results = pt.apply_epic_dates(self.client, self.cp, expected_tree(epics=(11,)),
                                      self.schedule(), apply=True)
        self.assertEqual(results[0]["action"], "skip")
        self.assertTrue(results[0]["problems"])
        self.assertIn("name", " ".join(results[0]["problems"]))
        entry = self.cp.item_entry("dates.epic.11")
        self.assertEqual(entry["state"], "conflict")
        self.assertEqual(entry["before_non_date"], original)     # 原基线未被覆盖
        self.assertEqual(entry["before_non_date"]["name"], "原名字")
        self.assertEqual(results[0]["baseline_source"], "existing")

    def test_no_baseline_is_not_treated_as_pass_by_verify(self):
        self.cp.record_item("plan.mind", state="verified", plan_id="M1", name=pt.MIND_NAME,
                            type="mind")
        self.cp.record_item("plan.gantt", state="verified", plan_id="G1", name=pt.GANTT_NAME,
                            type="gantt")
        self.cp.record_item("dates.epic.11", state="verified", begin_time="S", end_time="E")
        remote_plans = [{"id": "M1", "name": pt.MIND_NAME, "type": "mind"},
                        {"id": "G1", "name": pt.GANTT_NAME, "type": "gantt"}]
        with mock.patch.object(pt, "list_plans", return_value=remote_plans), \
                mock.patch.object(pt, "readback_association", return_value={"ok": True}), \
                mock.patch.object(pt, "snapshot_issue",
                                  return_value={"id": 11, "begin_time": "S", "end_time": "E"}):
            found = pt.verify_everything(
                self.client, self.cp, expected_tree(epics=(11,)),
                {"dates": {11: {"start_date": "S", "end_date": "E"}}})
        # 没有基线 → 明确问题；不是静默通过，也不会 KeyError
        self.assertEqual(found["ok"], False)
        self.assertTrue(any("基线" in problem for problem in found["problems"]), found["problems"])

    def test_verify_reports_drift_against_first_baseline(self):
        self.cp.record_item("plan.mind", state="verified", plan_id="M1", name=pt.MIND_NAME,
                            type="mind")
        self.cp.record_item("plan.gantt", state="verified", plan_id="G1", name=pt.GANTT_NAME,
                            type="gantt")
        self.cp.record_item("dates.epic.11", state="verified", begin_time="S", end_time="E",
                            before_non_date={"description": "原始", "begin_time": None,
                                             "end_time": None, "updated_time": "t"})
        remote_plans = [{"id": "M1", "name": pt.MIND_NAME, "type": "mind"},
                        {"id": "G1", "name": pt.GANTT_NAME, "type": "gantt"}]
        with mock.patch.object(pt, "list_plans", return_value=remote_plans), \
                mock.patch.object(pt, "readback_association", return_value={"ok": True}), \
                mock.patch.object(pt, "snapshot_issue",
                                  return_value={"id": 11, "begin_time": "S", "end_time": "E",
                                                "description": "被改过", "updated_time": "t2"}):
            found = pt.verify_everything(
                self.client, self.cp, expected_tree(epics=(11,)),
                {"dates": {11: {"start_date": "S", "end_date": "E"}}})
        self.assertEqual(found["ok"], False)
        self.assertTrue(any("description" in problem for problem in found["problems"]),
                        found["problems"])

    def test_require_baseline_missing_is_a_clear_error(self):
        missing = self.tmp / "does-not-exist" / "remote-plans.json"
        with self.assertRaises(cr.PreconditionError) as ctx:
            pt.require_baseline(missing)
        self.assertIn("缺少本地完整基线", str(ctx.exception))
        present = self.tmp / "remote-plans.json"
        present.write_text("{}", encoding="utf-8")
        self.assertEqual(pt.require_baseline(present), present)


class TestOnlyFilter(BaseCase):
    """item 4：``--only`` 必须是 12 Epic 的正整数子集，且校验发生在远端请求之前。"""

    def schedule(self, epics=(11, 12)):
        return {"dates": {i: {"start_date": "2026-10-12", "end_date": "2026-10-18"}
                          for i in epics}}

    def test_parse_rejects_empty_and_non_positive_integer_tokens(self):
        allowed = [11, 12]
        for bad in (None, "", " ", ",", "11,", ",11", "1,,2", "abc", "0", "-5", "1.5", "11,a"):
            with self.subTest(bad=bad):
                with self.assertRaises(cr.PreconditionError):
                    pt.parse_only_spec(bad, allowed)

    def test_parse_rejects_whitelist_outsiders_fully_and_partially(self):
        for bad in ("999", "11,999", "999,1000"):
            with self.subTest(bad=bad):
                with self.assertRaises(cr.PreconditionError) as ctx:
                    pt.parse_only_spec(bad, [11, 12])
                self.assertIn("白名单外", str(ctx.exception))

    def test_parse_accepts_valid_subset_and_dedupes(self):
        self.assertEqual(pt.parse_only_spec(" 11 , 12 ", [11, 12]), [11, 12])
        self.assertEqual(pt.parse_only_spec("11,11", [11, 12]), [11])
        self.assertEqual(pt.parse_only_spec("12", [11, 12]), [12])

    def test_validate_rejects_empty_selection(self):
        with self.assertRaises(cr.PreconditionError):
            pt._validate_only_ids([], [11, 12])

    def test_apply_rejects_outsider_before_any_remote_request(self):
        with self.assertRaises(cr.PreconditionError):
            pt.apply_epic_dates(self.client, self.cp, expected_tree(epics=(11, 12)),
                                self.schedule(), apply=True, only=[11, 999])
        self.assertEqual(self.runner.calls, [])
        self.assertIsNone(self.cp.item_entry("dates.epic.11"))

    def test_apply_with_valid_subset_only_touches_that_epic(self):
        self.runner.push("ShowIssueV4", ok("ShowIssueV4", epic_snapshot(12)))
        results = pt.apply_epic_dates(self.client, self.cp, expected_tree(epics=(11, 12)),
                                      self.schedule(), apply=False, only=[12])
        self.assertEqual([r["issue_id"] for r in results], [12])
        self.assertEqual(results[0]["action"], "dry-run-write")
        self.assertEqual(self.runner.count("ShowIssueV4"), 1)

    def test_cmd_dates_rejects_invalid_only_without_network(self):
        # 校验在远端请求之前：坏 --only + 不可达的 CLI 也应先在本地失败
        with mock.patch.object(pt, "load_schedule", return_value=self.schedule()), \
                mock.patch.object(pt, "load_expected_tree",
                                  return_value=expected_tree(epics=(11, 12))), \
                mock.patch.object(pt, "_client",
                                  side_effect=AssertionError("不应创建远端客户端")):
            for bad in ("", "abc", "999", "11,999"):
                with self.subTest(bad=bad):
                    args = mock.Mock(only=bad, apply=False)
                    with self.assertRaises(cr.PreconditionError):
                        pt.cmd_dates(args)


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

    def test_list_rejects_malformed_nodes_instead_of_treating_them_as_missing(self):
        for node in ({"subject": "missing id"}, None,
                     {"id": 1, "children": [{"subject": "missing child id"}]},
                     {"id": 1, "children": {"id": 2}}):
            with self.subTest(node=node):
                client = mock.Mock()
                client.call.return_value.parsed = {"result": {"issues": [node]}}
                with self.assertRaises(cr.PreconditionError):
                    pt.list_issues_in_plan(client, "P", "PLAN")

    def test_list_accepts_an_explicit_empty_result(self):
        client = mock.Mock()
        client.call.return_value.parsed = {"result": {"issues": []}}
        self.assertEqual(pt.list_issues_in_plan(client, "P", "PLAN"), [])


# --------------------------------------------------------------------------- #
# 5. 期望树（由清单/镜像派生）与排期读取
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
        expected = pt.load_expected_tree(self.root, manifest_path=None, require_full=False)
        self.assertEqual(expected["epic_ids"], [1, 2])
        self.assertEqual(expected["feature_ids"], [11, 21])
        self.assertEqual(expected["story_ids"], [111, 112, 121])
        self.assertEqual(expected["features_by_epic"][1], [11])
        self.assertEqual(sorted(expected["stories_by_feature"][11]), [111, 112])
        self.assertEqual(expected["all_ids"], [1, 2, 11, 21, 111, 112, 121])
        self.assertEqual(expected["origin"], str(self.root))

    def test_missing_every_source_is_a_clear_error(self):
        empty = self.root / "empty"
        empty.mkdir()
        with self.assertRaises(cr.PreconditionError) as ctx:
            pt.load_expected_tree(empty, manifest_path=None, require_full=False)
        self.assertIn("没有可用的期望树来源", str(ctx.exception))

    def test_require_full_rejects_wrong_scale(self):
        self.write_module("user", {**self.item("user.epic", 1, 5)})
        with self.assertRaises(cr.PreconditionError) as ctx:
            pt.load_expected_tree(self.root, manifest_path=None, require_full=True)
        self.assertIn("拒绝作为验收基线", str(ctx.exception))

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
# 6. 轻量清单 manifest（优先来源；默认完整性校验，规模可显式按冻结快照核对）
# --------------------------------------------------------------------------- #


def tiny_manifest_payload(*, epics=2, stories_per_feature=1,
                          project_id=None, schema_version=1):
    """小规模清单：只用于 require_full=False 的结构/优先级测试（1 Feature / N Story）。"""
    items = []
    next_id = 1000
    for e in range(epics):
        epic_id = next_id
        next_id += 1
        items.append({"key": f"m{e}.epic", "id": epic_id, "tracker_id": 5, "module": f"m{e}",
                      "parent_id": None, "name": f"Epic {e}", "sources": []})
        feature_id = next_id
        next_id += 1
        items.append({"key": f"m{e}.feature.0", "id": feature_id, "tracker_id": 6,
                      "module": f"m{e}", "parent_id": epic_id, "name": f"Feature {e}",
                      "sources": []})
        for s in range(stories_per_feature):
            story_id = next_id
            next_id += 1
            items.append({"key": f"m{e}.story.{s}", "id": story_id, "tracker_id": 7,
                          "module": f"m{e}", "parent_id": feature_id, "name": f"Story {e}.{s}",
                          "sources": []})
    return {"schema_version": schema_version,
            "project": {"id": project_id or pt.PROJECT_ID, "name": "爱与正义的火箭队"},
            "source_revision": "90b0673acd9cb0b6306ea674bd905bccc2073d00",
            "modules": [], "items": items}


def full_manifest_payload(**overrides):
    """精确构造 12 Epic / 56 Feature / 137 Story / 205 项 + 12 模块的轻量清单（初始化快照）。"""
    payload = tiny_manifest_payload(epics=0)
    epic_ids, feature_ids = [], []
    next_id = 100000
    for e in range(12):
        epic_id = next_id
        next_id += 1
        epic_ids.append(epic_id)
        payload["items"].append({"key": f"m{e}.epic", "id": epic_id, "tracker_id": 5,
                                 "module": f"m{e}", "parent_id": None, "name": f"Epic {e}",
                                 "sources": []})
    payload["modules"] = [{"key": f"m{e}", "id": 9000 + e, "name": f"模块{e}",
                           "epic_id": epic_ids[e]} for e in range(12)]
    for f in range(56):
        feature_id = next_id
        next_id += 1
        feature_ids.append(feature_id)
        payload["items"].append({"key": f"m{f // 5}.feature.{f}", "id": feature_id,
                                 "tracker_id": 6, "module": f"m{f // 5}",
                                 "parent_id": epic_ids[f % 12], "name": f"Feature {f}",
                                 "sources": []})
    for s in range(137):
        payload["items"].append({"key": f"m{s % 12}.story.{s}", "id": next_id,
                                 "tracker_id": 7, "module": f"m{s % 12}",
                                 "parent_id": feature_ids[s % 56], "name": f"Story {s}",
                                 "sources": []})
        next_id += 1
    payload.update(overrides)
    return payload


class TestManifestTree(unittest.TestCase):
    def setUp(self):
        self._tmp = tempfile.TemporaryDirectory()
        self.root = Path(self._tmp.name)

    def tearDown(self):
        self._tmp.cleanup()

    def write_manifest(self, payload, name="manifest.json"):
        path = self.root / name
        path.write_text(json.dumps(payload, ensure_ascii=False), encoding="utf-8")
        return path

    def test_full_manifest_builds_12_56_137_205_tree(self):
        path = self.write_manifest(full_manifest_payload())
        expected = pt.load_expected_tree(manifest_path=path)      # require_full 默认开启
        self.assertEqual(len(expected["epic_ids"]), 12)
        self.assertEqual(len(expected["feature_ids"]), 56)
        self.assertEqual(len(expected["story_ids"]), 137)
        self.assertEqual(len(expected["all_ids"]), 205)
        # 显式按初始化快照核对（规模不是默认契约，但历史基线仍可验证）
        pt.validate_full_tree(expected, expect=pt.INITIALIZATION_COUNTS)
        self.assertEqual(pt.tree_counts(expected), pt.INITIALIZATION_COUNTS)
        self.assertEqual(expected["source_revision"],
                         "90b0673acd9cb0b6306ea674bd905bccc2073d00")
        self.assertEqual(expected["origin"], str(path))
        self.assertEqual(sorted(expected["features_by_epic"]), expected["epic_ids"])

    def test_default_validation_accepts_evolved_scale(self):
        """去掉一个 Story 后结构仍完整：默认校验必须通过（不把 205 当永久上限），
        但显式按初始化快照核对时要拒绝。"""
        payload = full_manifest_payload()
        payload["items"] = payload["items"][:-1]                 # 204 项，层级仍完整
        path = self.write_manifest(payload)
        expected = pt.load_expected_tree(manifest_path=path)
        self.assertEqual(pt.tree_counts(expected)["total"], 204)
        with self.assertRaises(cr.PreconditionError) as ctx:
            pt.validate_full_tree(expected, expect=pt.INITIALIZATION_COUNTS)
        self.assertIn("拒绝作为验收基线", str(ctx.exception))

    def test_incomplete_tree_is_rejected(self):
        """规模不变、层级悬空：必须拒绝（真实缺失/悬空不能靠计数掩盖）。"""
        payload = full_manifest_payload()
        feature = next(item for item in payload["items"] if item["tracker_id"] == 6)
        feature["parent_id"] = 999999                             # 规模不变，层级悬空
        path = self.write_manifest(payload)
        with self.assertRaises(cr.PreconditionError) as ctx:
            pt.load_expected_tree(manifest_path=path)
        self.assertIn("层级不闭合", str(ctx.exception))

    def test_module_without_feature_or_story_is_rejected(self):
        payload = full_manifest_payload()
        payload["items"] = [item for item in payload["items"]
                            if not (item["tracker_id"] == 6 and item["key"] == "m0.feature.0")]
        path = self.write_manifest(payload)
        with self.assertRaises(cr.PreconditionError) as ctx:
            pt.load_expected_tree(manifest_path=path)
        self.assertIn("拒绝作为验收基线", str(ctx.exception))

    def test_extra_epic_in_registered_module_is_rejected(self):
        """同模块的额外 Epic 必须拒绝：每个模块恰好一个登记 Epic（不看总数也要拦住）。"""
        payload = full_manifest_payload()
        payload["items"].append({"key": "m0.epic.extra", "id": 999999, "tracker_id": 5,
                                 "module": "m0", "parent_id": None, "name": "额外 Epic",
                                 "sources": []})
        path = self.write_manifest(payload)
        with self.assertRaises(cr.PreconditionError) as ctx:
            pt.load_expected_tree(manifest_path=path)
        self.assertIn("未登记为任何模块 Epic", str(ctx.exception))

    def test_manifest_without_modules_is_rejected_as_baseline(self):
        """清单未声明 modules 时无法核对模块↔Epic：不得当验收基线。"""
        path = self.write_manifest(full_manifest_payload(modules=[]))
        with self.assertRaises(cr.PreconditionError) as ctx:
            pt.load_expected_tree(manifest_path=path)
        self.assertIn("模块", str(ctx.exception))

    def test_small_manifest_is_valid_without_count_expectation(self):
        """小规模但完整的清单默认可作为结构基线；按初始化快照核对时才拒绝。"""
        path = self.write_manifest(tiny_manifest_payload(epics=2))
        payload = json.loads(path.read_text(encoding="utf-8"))
        payload["modules"] = [{"key": item["module"], "id": 500 + index,
                               "name": f"模块{index}", "epic_id": item["id"]}
                              for index, item in enumerate(payload["items"])
                              if item["tracker_id"] == 5]
        path.write_text(json.dumps(payload, ensure_ascii=False), encoding="utf-8")
        expected = pt.load_expected_tree(manifest_path=path)
        self.assertEqual(pt.tree_counts(expected)["total"], 6)
        with self.assertRaises(cr.PreconditionError):
            pt.load_expected_tree(manifest_path=path, expect=pt.INITIALIZATION_COUNTS)

    def test_bad_schema_or_project_is_rejected(self):
        bad_schema = self.write_manifest(tiny_manifest_payload(schema_version=2),
                                         "bad-schema.json")
        with self.assertRaises(cr.PreconditionError):
            pt.load_expected_tree(manifest_path=bad_schema)
        bad_project = self.write_manifest(tiny_manifest_payload(project_id="other-project"),
                                          "bad-project.json")
        with self.assertRaises(cr.PreconditionError) as ctx:
            pt.load_expected_tree(manifest_path=bad_project)
        self.assertIn("项目", str(ctx.exception))

    def test_manifest_takes_priority_over_modules_dir(self):
        modules = self.root / "modules"
        (modules / "user").mkdir(parents=True)
        (modules / "user" / "remote.json").write_text(json.dumps({"items": {}}), encoding="utf-8")
        path = self.write_manifest(tiny_manifest_payload(epics=1))
        expected = pt.load_expected_tree(modules, manifest_path=path, require_full=False)
        self.assertEqual(expected["origin"], str(path))

    def test_repo_manifest_if_present_is_a_valid_full_baseline(self):
        if not pt.MANIFEST.exists():
            self.skipTest(f"仓库尚未生成轻量清单：{pt.MANIFEST}")
        expected = pt.load_expected_tree()          # 默认只做完整性校验（规模可演进）
        pt.validate_full_tree(expected)
        counts = pt.tree_counts(expected)
        manifest = json.loads(pt.MANIFEST.read_text(encoding="utf-8"))
        self.assertEqual(counts["epic"], len(manifest["modules"]))
        self.assertEqual(counts["total"], len(manifest["items"]))
        if counts != pt.INITIALIZATION_COUNTS:
            with self.assertRaises(cr.PreconditionError):
                pt.validate_full_tree(expected, expect=pt.INITIALIZATION_COUNTS)
        self.assertEqual(expected["source_revision"], manifest["source_revision"])


# --------------------------------------------------------------------------- #
# 7. 本机 KooCLI 元数据：只读上报 + 提示（仓库工具不写本机缓存）
# --------------------------------------------------------------------------- #


class TestMetadataReadOnly(unittest.TestCase):
    def setUp(self):
        self._tmp = tempfile.TemporaryDirectory()
        self.meta = Path(self._tmp.name)
        self.apis = self.meta / "apis_cn.json"
        self.apis.write_text(json.dumps({
            "updateTime": 1, "isMultiple": False,
            "apiList": {"createscrumplantoproject": {"Name": "CreateScrumPlanToProject"}}},
            ensure_ascii=False), encoding="utf-8")
        self._original = self.apis.read_text(encoding="utf-8")
        self._saved = (pt.META_DIR, pt.META_APIS)
        pt.META_DIR = self.meta
        pt.META_APIS = self.apis

    def tearDown(self):
        pt.META_DIR, pt.META_APIS = self._saved
        self._tmp.cleanup()

    def test_status_is_read_only_and_reports_missing_ops(self):
        before = sorted(path.name for path in self.meta.iterdir())
        status = pt.metadata_status()
        self.assertEqual(status["registered"], [])
        self.assertEqual(sorted(status["missing"]), sorted(pt.CLI_GAP_OPERATIONS))
        self.assertIn("planning_metadata.py", status["local_tool"])
        self.assertEqual(sorted(path.name for path in self.meta.iterdir()), before)
        self.assertEqual(self.apis.read_text(encoding="utf-8"), self._original)

    def test_status_detects_registered_ops(self):
        data = json.loads(self._original)
        data["apiList"]["listplaninfo"] = {"Name": "ListPlanInfo"}
        self.apis.write_text(json.dumps(data), encoding="utf-8")
        self.assertEqual(pt.metadata_status()["registered"], ["ListPlanInfo"])
        self.assertEqual(pt.metadata_status()["missing_template"], ["ListPlanInfo"])
        (self.meta / "ListPlanInfo_cn.yaml").write_text("{}", encoding="utf-8")
        self.assertEqual(pt.metadata_status()["missing_template"], [])

    def test_repo_tool_exposes_no_metadata_mutation(self):
        for gone in ("ensure_local_api_metadata", "revert_local_api_metadata", "META_BACKUP"):
            self.assertFalse(hasattr(pt, gone), f"仓库工具不应保留 {gone}")
        with self.assertRaises(SystemExit):
            pt.build_parser().parse_args(["metadata"])

    def test_hint_points_at_local_skill_tool(self):
        with mock.patch.object(pt.Path, "is_file", return_value=True):
            hint = pt.metadata_hint("ListPlanInfo")
        self.assertIn("ListPlanInfo", hint)
        self.assertIn("planning_metadata.py", hint)
        self.assertIn("ensure", hint)

    def test_hint_reports_missing_skill_tool(self):
        with mock.patch.object(pt.Path, "is_file", return_value=False):
            self.assertIn("未安装", pt.metadata_hint("ListPlanInfo"))
            self.assertFalse(pt.metadata_status()["local_tool_available"])

    def test_unsupported_operation_detection(self):
        self.assertTrue(pt.is_unsupported_operation_error(
            Exception("[USE_ERROR]不支持的operation")))
        self.assertTrue(pt.is_unsupported_operation_error(
            Exception("unsupported operation: Foo")))
        self.assertFalse(pt.is_unsupported_operation_error(Exception("network timeout")))

    def test_remote_plans_lives_in_cache_not_repo(self):
        self.assertEqual(pt.REMOTE_PLANS,
                         pt.CACHE_DIR / "planning" / "api" / "remote-plans.json")
        self.assertEqual(pt.CACHE_DIR.parent.name, ".cache")
        self.assertNotIn("openspec", str(pt.REMOTE_PLANS))
        self.assertEqual(pt.MODULES_DIR.name, "modules")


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


# --------------------------------------------------------------------------- #
# 8. verify_live：本地基线为输入、缺证据报错、输出只落 .cache
# --------------------------------------------------------------------------- #


class StubClient:
    """最小只读客户端替身：只实现 build_report 直接用到的方法。"""

    def __init__(self, items, snapshots):
        self._items = items
        self._snapshots = snapshots

    def list_issues(self, project_id):
        return list(self._items)

    def show_issue(self, project_id, issue_id):
        return self._snapshots[issue_id]


class TestVerifyLive(unittest.TestCase):
    def setUp(self):
        self._tmp = tempfile.TemporaryDirectory()
        self.root = Path(self._tmp.name)
        self.manifest = self.root / "manifest.json"
        self.manifest.write_text(json.dumps(tiny_manifest_payload(epics=1)),
                                 encoding="utf-8")

    def tearDown(self):
        self._tmp.cleanup()

    def test_load_inputs_missing_baseline_is_a_clear_error(self):
        cache = self.root / "cache"
        with self.assertRaises(cr.PreconditionError) as ctx:
            vl.load_inputs(cache_dir=cache, baseline_path=self.root / "nope.json",
                           manifest_path=self.manifest)
        message = str(ctx.exception)
        self.assertIn("缺少本地完整基线", message)
        self.assertIn("fresh clone", message)
        self.assertFalse(cache.exists())

    def test_load_inputs_rejects_empty_or_foreign_baseline(self):
        baseline = self.root / "remote-plans.json"
        baseline.write_text(json.dumps({"project_id": pt.PROJECT_ID, "items": {}}),
                            encoding="utf-8")
        with self.assertRaises(cr.PreconditionError):
            vl.load_inputs(cache_dir=self.root / "cache", baseline_path=baseline,
                           manifest_path=self.manifest)
        baseline.write_text(json.dumps({"project_id": "other", "items": {"x": {}}}),
                            encoding="utf-8")
        with self.assertRaises(cr.PreconditionError) as ctx:
            vl.load_inputs(cache_dir=self.root / "cache", baseline_path=baseline,
                           manifest_path=self.manifest)
        self.assertIn("项目", str(ctx.exception))

    def test_load_inputs_requires_module_declared_full_manifest(self):
        baseline = self.root / "remote-plans.json"
        baseline.write_text(json.dumps({"project_id": pt.PROJECT_ID, "items": {"a": {}}}),
                            encoding="utf-8")
        with self.assertRaises(cr.PreconditionError):
            vl.load_inputs(cache_dir=self.root / "cache", baseline_path=baseline,
                           manifest_path=self.manifest)

    def test_build_report_flags_missing_baseline_without_keyerror(self):
        expected = {"epics": {}, "epic_ids": [11], "feature_ids": [], "story_ids": [],
                    "all_ids": [11], "features_by_epic": {11: []}, "stories_by_feature": {},
                    "origin": "test", "source_revision": None}
        checkpoint = {"project_id": pt.PROJECT_ID, "items": {
            "plan.mind": {"plan_id": "M1", "name": pt.MIND_NAME, "type": "mind"},
            "plan.gantt": {"plan_id": "G1", "name": pt.GANTT_NAME, "type": "gantt"}}}
        client = StubClient([{"id": 11, "parent_issue": None, "tracker": {"id": 5}}],
                            {11: {"id": 11, "begin_time": "S", "end_time": "E",
                                  "description": "d"}})
        with mock.patch.object(vl.plan, "plan_info",
                               return_value={"result": {"id": "M1", "name": pt.MIND_NAME,
                                                        "type": "mind",
                                                        "project_id": pt.PROJECT_ID}}), \
                mock.patch.object(vl.plan, "list_issues_in_plan",
                                  return_value=[{"id": 11}]), \
                mock.patch.object(vl.plan, "load_schedule",
                                  return_value={"dates": {11: {"start_date": "S",
                                                               "end_date": "E"}}}):
            report = vl.build_report(client, expected, checkpoint)
        self.assertEqual(report["ok"], False)
        self.assertTrue(any("before_non_date" in problem for problem in report["failures"]),
                        report["failures"])
        self.assertTrue(all(d["other_fields_unchanged"] is False for d in report["epic_dates"]))

    def test_main_without_baseline_writes_no_evidence(self):
        cache = self.root / "cache"
        rc = vl.main(["--cache-dir", str(cache), "--baseline", str(self.root / "nope.json"),
                      "--manifest", str(self.manifest)])
        self.assertEqual(rc, 2)
        self.assertFalse(cache.exists())

    def _baseline(self, extra: dict | None = None) -> Path:
        baseline = self.root / "remote-plans.json"
        payload = {"project_id": pt.PROJECT_ID,
                   "items": {"plan.mind": {"plan_id": "M1"}, **(extra or {})}}
        baseline.write_text(json.dumps(payload), encoding="utf-8")
        return baseline

    def _manifest_with_module(self, *, source_revision: str) -> Path:
        """带 1 个已声明模块的完整小清单（require_full=True 能通过）。"""
        payload = tiny_manifest_payload(epics=1)
        payload["modules"] = [{"key": "m0", "id": 1, "name": "M0", "epic_id": 1000}]
        payload["source_revision"] = source_revision
        path = self.root / "manifest-with-module.json"
        path.write_text(json.dumps(payload), encoding="utf-8")
        return path

    def test_default_manifest_is_the_repo_manifest_not_the_cache(self):
        """不传 ``--manifest`` 时必须用仓库清单（当前锚点），不能退化成缓存镜像树。"""
        inputs = vl.load_inputs(cache_dir=self.root / "cache",
                                baseline_path=self._baseline())
        expected = inputs["expected"]
        repo = json.loads(pt.MANIFEST.read_text(encoding="utf-8"))
        self.assertEqual(expected["origin"], str(pt.MANIFEST))
        self.assertEqual(expected["source_revision"], repo["source_revision"])
        self.assertRegex(expected["source_revision"], r"^[0-9a-f]{40}$")
        self.assertEqual(sorted(expected["all_ids"]), sorted(e["id"] for e in repo["items"]))
        # 显式传 None（=跳过清单）不能冒充验收基线
        with self.assertRaises(cr.PreconditionError) as ctx:
            vl.load_inputs(cache_dir=self.root / "cache", baseline_path=self._baseline(),
                           manifest_path=None)
        self.assertIn("完整清单", str(ctx.exception))
        self.assertIn("source_revision", str(ctx.exception))

    def test_explicit_other_manifest_is_respected(self):
        other = self._manifest_with_module(source_revision="a" * 40)
        inputs = vl.load_inputs(cache_dir=self.root / "cache", baseline_path=self._baseline(),
                                manifest_path=other)
        self.assertEqual(inputs["expected"]["origin"], str(other))
        self.assertEqual(inputs["expected"]["source_revision"], "a" * 40)
        self.assertEqual(len(inputs["expected"]["all_ids"]), 3)
        # 显式路径缺模块声明时仍然拒绝（不放宽成"有清单就过"）
        broken = self.root / "broken.json"
        broken.write_text(json.dumps({"schema_version": 1,
                                      "project": {"id": pt.PROJECT_ID}}), encoding="utf-8")
        with self.assertRaises(cr.PreconditionError):
            vl.load_inputs(cache_dir=self.root / "cache", baseline_path=self._baseline(),
                           manifest_path=broken)

    def test_main_defaults_to_repo_manifest_without_manifest_flag(self):
        """命令行不带 --manifest 时也走仓库清单（回归：曾把 None 当"跳过清单"）。"""
        cache = self.root / "cache"
        seen = {}
        real_load = vl.load_inputs

        def spy(**kwargs):
            seen.update(kwargs)
            return real_load(**kwargs)

        with mock.patch.object(vl, "load_inputs", side_effect=spy), \
                mock.patch.object(vl.plan.cr, "HcloudClient",
                                  side_effect=cr.PreconditionError("stop")):
            rc = vl.main(["--cache-dir", str(cache), "--baseline", str(self._baseline())])
        self.assertEqual(rc, 2)
        self.assertIs(seen.get("manifest_path"), vl.plan._UNSET)
        self.assertFalse(cache.exists())


if __name__ == "__main__":
    unittest.main(verbosity=2)
