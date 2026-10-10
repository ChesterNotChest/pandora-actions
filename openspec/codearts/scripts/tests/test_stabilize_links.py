#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""``stabilize_links`` 离线单元测试。

覆盖（全部使用假 runner / 假 verifier，**绝不触网、绝不写远端**）：

* 精确前缀替换：单个 / 混合 / 已有固定链接 / 非目标文字 / 非目标 URL；
* 共同 manifest 白名单：错误项目、错误提交、条数不符、重复 key、名称式模块解析；
* 扫描阻断：缺 source key、固定 commit 上路径不存在；
* checkpoint 不完整阻断 apply；
* 写入：UpdateIssueV4 只传 description、写后逐项比对通过 → applied；
* 未知写结果：中止 + 不盲重试（第二次 apply 被 checkpoint 阻断）；
* 非描述字段漂移：verify_failed 中止；
* 已有目标链接：核验后跳过，不写；
* recover 只读恢复：落地→applied / 未落地→pending；
* verify 只读核验：残留旧前缀即失败；
* 离线 dry-run 不产生任何写调用。
"""

import contextlib
import copy
import io
import json
import sys
import unittest
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

import codearts_req as cr  # noqa: E402
import stabilize_links as sl  # noqa: E402

PROJECT_ID = cr.DEFAULT_PROJECT_ID
MODULE_ID = 46691
ITEM_BASE_ID = 700000


# --------------------------------------------------------------------------- #
# 夹具
# --------------------------------------------------------------------------- #


def manifest_payload(keys, specs_by_key=None, *, project_id=PROJECT_ID,
                     revision=sl.FIXED_REVISION, modules=None, pad_to=None):
    specs_by_key = specs_by_key or {}
    keys = list(keys)
    if pad_to:
        keys += [f"pad.item.{index:03d}" for index in range(pad_to - len(keys))]
    modules = modules or [{"key": "m0", "id": MODULE_ID, "name": "user", "epic_id": None}]
    items = []
    for index, key in enumerate(keys):
        items.append({
            "key": key, "id": ITEM_BASE_ID + index, "tracker_id": 7, "module": "m0",
            "parent_id": None, "name": f"项 {key}",
            "sources": [{"spec": specs_by_key.get(key, "backend--user"),
                         "requirements": ["R1"]}],
        })
    return {
        "schema_version": 1,
        "project": {"id": project_id, "name": "爱与正义的火箭队"},
        "source_revision": revision,
        "modules": modules,
        "items": items,
        "plans": [{"key": "plan.epic", "id": 1, "type": "epic", "name": "计划"}],
    }


def write_manifest(tmp_path, payload, name="manifest.json"):
    path = Path(tmp_path) / name
    path.write_text(json.dumps(payload, ensure_ascii=False, indent=2), encoding="utf-8")
    return path


def issue_object(item, description, *, name=None, module_id=MODULE_ID, tracker_id=None,
                 parent_id=None, updated_time="2026-10-10T01:02:03Z"):
    return {
        "id": item["id"],
        "name": name if name is not None else item["name"],
        "description": description,
        "tracker": {"id": tracker_id if tracker_id is not None else item["tracker_id"],
                    "name": cr.TRACKER_NAMES.get(item["tracker_id"], "Story")},
        "status": {"id": 1, "name": "新建"},
        "priority": {"id": 2, "name": "中"},
        "module": {"id": module_id, "name": "user"},
        "parent_issue": {"id": parent_id} if parent_id else None,
        "creator": {"id": 999, "user_id": "a" * 32, "user_num_id": 1667266},
        "updated_time": updated_time,
    }


def old_link_description(source_key, specs, extra=""):
    parts = [f"<p><strong>来源标识：{source_key}</strong></p>"]
    for spec in specs:
        parts.append(f'<p><a href="{sl.OLD_SPEC_PREFIX}{spec}/spec.md">'
                     f'openspec/specs/{spec}/spec.md</a></p>')
    parts.append(extra)
    return "".join(parts)


def fixed_link_description(source_key, specs, extra=""):
    parts = [f"<p><strong>来源标识：{source_key}</strong></p>"]
    for spec in specs:
        parts.append(f'<p><a href="{sl.FIXED_SPEC_PREFIX}{spec}/spec.md">'
                     f'openspec/specs/{spec}/spec.md</a></p>')
    parts.append(extra)
    return "".join(parts)


class FakeCloud:
    """假的 hcloud 传输层：只认 ShowIssueV4 / UpdateIssueV4。"""

    def __init__(self):
        self.issues = {}
        self.show_calls = []
        self.update_calls = []
        self.update_mode = "ok"          # ok | ambiguous | rejected
        self.after_update = None         # callable(issue) 模拟非描述字段漂移

    def seed(self, payload, descriptions):
        for item in payload["items"]:
            description = descriptions.get(item["key"])
            if description is not None:
                self.issues[item["id"]] = issue_object(item, description)

    def runner(self, operation, request, write):
        if operation == "ShowIssueV4":
            issue_id = request["path"]["issue_id"]
            self.show_calls.append(issue_id)
            obj = self.issues.get(issue_id)
            if obj is None:
                result = cr.CallResult(operation, 0, parsed={}, raw="{}")
                return result
            payload = copy.deepcopy(obj)   # 模拟真实 JSON 响应：每次回读都是新对象
            return cr.CallResult(operation, 0, parsed=payload,
                                 raw=json.dumps(payload, ensure_ascii=False))
        if operation == "UpdateIssueV4":
            self.update_calls.append(json.loads(json.dumps(request)))
            if self.update_mode == "ambiguous":
                result = cr.CallResult(operation, 1, parsed=None, raw="unmarked failure", error="")
                cr.HcloudClient._classify(result, write=True)
                return result
            if self.update_mode == "rejected":
                result = cr.CallResult(operation, 1, parsed=None,
                                       raw="[API_ERROR] 参数不合法", error="")
                cr.HcloudClient._classify(result, write=True)
                return result
            issue_id = request["path"]["issue_id"]
            obj = self.issues[issue_id]
            obj["description"] = request["body"]["description"]
            obj["updated_time"] = "2026-10-11T00:00:00Z"
            if self.after_update:
                self.after_update(obj)
            return cr.CallResult(operation, 0, parsed={"id": issue_id}, raw='{"id": %d}' % issue_id)
        raise AssertionError(f"未预期的操作：{operation}")


class FakeVerifier:
    def __init__(self, missing=()):
        self.missing = set(missing)
        self.checked = []

    def check(self, rel_paths):
        rels = sorted(set(rel_paths))
        self.checked.extend(rels)
        return {path: path not in self.missing for path in rels}


def invite_args(tmp_path, manifest_path, count, command):
    return ["--manifest", str(manifest_path), "--cache-dir", str(Path(tmp_path) / "cache"),
            "--repo-root", str(tmp_path), "--expected-count", str(count)] + command


def invoke(argv, *, cloud=None, verifier=None):
    original_client = sl.build_client
    original_verifier = sl.build_verifier
    if cloud is not None:
        sl.build_client = lambda args: cr.HcloudClient(runner=cloud.runner)
    if verifier is not None:
        sl.build_verifier = lambda args: verifier
    out, err = io.StringIO(), io.StringIO()
    try:
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
            code = sl.main(argv)
    finally:
        sl.build_client = original_client
        sl.build_verifier = original_verifier
    return code, out.getvalue(), err.getvalue()


def checkpoint_of(tmp_path, key):
    path = Path(tmp_path) / "cache" / sl.LINK_SUBDIR / "checkpoint.json"
    return json.loads(path.read_text(encoding="utf-8"))["items"][key]


# --------------------------------------------------------------------------- #
# 纯函数：精确前缀替换
# --------------------------------------------------------------------------- #


class RewriteTests(unittest.TestCase):
    def test_single_old_link_is_replaced(self):
        source = old_link_description("user.story.create", ["backend--user"])
        outcome = sl.rewrite_description(source)
        self.assertTrue(outcome.changed)
        self.assertEqual(outcome.old_link_count, 1)
        self.assertEqual(outcome.fixed_link_count, 0)
        self.assertEqual(outcome.old_paths, ("backend--user/spec.md",))
        self.assertIn(f'href="{sl.FIXED_SPEC_PREFIX}backend--user/spec.md"', outcome.new_description)
        self.assertNotIn(sl.OLD_SPEC_PREFIX, outcome.new_description)
        self.assertEqual(outcome.problems, ())
        # 锚文本（相对路径）保持不变
        self.assertIn(">openspec/specs/backend--user/spec.md</a>", outcome.new_description)

    def test_mixed_old_and_already_fixed(self):
        source = (old_link_description("a.story.x", ["backend--user"])
                  + f'<p><a href="{sl.FIXED_SPEC_PREFIX}frontend--field-home/spec.md">x</a></p>')
        outcome = sl.rewrite_description(source)
        self.assertEqual((outcome.old_link_count, outcome.fixed_link_count), (1, 1))
        self.assertEqual(outcome.new_description.count(sl.FIXED_SPEC_PREFIX), 2)
        self.assertIn("backend--user/spec.md", outcome.new_description)
        self.assertEqual(outcome.problems, ())

    def test_already_fixed_is_untouched(self):
        source = fixed_link_description("user.story.create", ["backend--user"])
        outcome = sl.rewrite_description(source)
        self.assertFalse(outcome.changed)
        self.assertEqual(outcome.old_link_count, 0)
        self.assertEqual(outcome.fixed_link_count, 1)
        self.assertEqual(outcome.new_description, source)

    def test_non_target_text_and_other_urls_are_untouched(self):
        source = (f'<p>见 {sl.OLD_BRANCH} 分支说明</p>'
                  f'<p><a href="{sl.OLD_REPO_URL}/README.md">readme</a></p>'
                  f'<p><a href="{sl.REPO_URL}/blob/main/openspec/specs/backend--user/spec.md">main</a></p>')
        outcome = sl.rewrite_description(source)
        self.assertFalse(outcome.changed)
        self.assertEqual(outcome.new_description, source)
        self.assertEqual(outcome.old_link_count, 0)
        self.assertEqual(outcome.non_target_mentions, 2)  # 裸文字一次 + 旧分支其它路径一次
        self.assertEqual(outcome.problems, ())

    def test_verify_only_url_replacement_rejects_other_edits(self):
        source = old_link_description("user.story.create", ["backend--user"])
        good = sl.rewrite_description(source).new_description
        sl.verify_only_url_replacement(source, good)
        with self.assertRaises(cr.PreconditionError):
            sl.verify_only_url_replacement(source, source)
        with self.assertRaises(cr.PreconditionError):
            sl.verify_only_url_replacement(source, good + "<p>额外</p>")

    def test_selfcheck_command(self):
        code, out, _ = invoke(["selfcheck"])
        self.assertEqual(code, 0)
        self.assertEqual(json.loads(out)["failures"], [])


# --------------------------------------------------------------------------- #
# manifest 白名单
# --------------------------------------------------------------------------- #


class ManifestTests(unittest.TestCase):
    def test_accepts_205_items_and_name_module_resolution(self):
        payload = manifest_payload(
            ["user.story.create"], pad_to=205,
            modules=[{"key": "m0", "id": MODULE_ID, "name": "user", "epic_id": None}])
        payload["items"][0]["module"] = "user"   # 用模块名引用
        path = write_manifest(self._tmp(), payload)
        manifest = sl.load_manifest(path)
        self.assertEqual(len(manifest.items), 205)
        self.assertEqual(manifest.items["user.story.create"].module, "m0")
        self.assertEqual(manifest.project_id, PROJECT_ID)

    def test_rejects_wrong_project(self):
        path = write_manifest(self._tmp(), manifest_payload(
            ["user.story.create"], pad_to=205, project_id="b" * 32))
        with self.assertRaises(sl.ManifestError):
            sl.load_manifest(path)

    def test_rejects_wrong_source_revision(self):
        path = write_manifest(self._tmp(), manifest_payload(
            ["user.story.create"], pad_to=205, revision="deadbeef"))
        with self.assertRaises(sl.ManifestError):
            sl.load_manifest(path)

    def test_rejects_wrong_item_count(self):
        path = write_manifest(self._tmp(), manifest_payload(
            ["user.story.create"], pad_to=204))
        with self.assertRaises(sl.ManifestError):
            sl.load_manifest(path)

    def test_rejects_duplicate_key(self):
        payload = manifest_payload(["user.story.create"], pad_to=205)
        payload["items"][1]["key"] = payload["items"][0]["key"]
        path = write_manifest(self._tmp(), payload)
        with self.assertRaises(sl.ManifestError):
            sl.load_manifest(path)

    def test_rejects_bad_schema_version(self):
        payload = manifest_payload(["user.story.create"], pad_to=205)
        payload["schema_version"] = 2
        path = write_manifest(self._tmp(), payload)
        with self.assertRaises(sl.ManifestError):
            sl.load_manifest(path)

    def test_missing_manifest_blocks_without_self_invented_ids(self):
        with self.assertRaises(sl.ManifestError):
            sl.load_manifest(self._tmp() / "missing.json")

    def _tmp(self):
        import tempfile
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        return Path(tmp.name)


# --------------------------------------------------------------------------- #
# 扫描与计划
# --------------------------------------------------------------------------- #


class ScanTests(unittest.TestCase):
    def setUp(self):
        import tempfile
        self._tmpdir = tempfile.TemporaryDirectory()
        self.addCleanup(self._tmpdir.cleanup)
        self.tmp = Path(self._tmpdir.name)

    def _fixture(self, keys, descriptions, *, specs=None, count=None):
        count = count or len(keys)
        payload = manifest_payload(keys, specs, pad_to=count)
        path = write_manifest(self.tmp, payload)
        cloud = FakeCloud()
        cloud.seed(payload, descriptions)
        return payload, path, cloud

    def test_plan_records_pending_and_already_fixed(self):
        keys = ["user.story.create", "user.story.edit", "user.story.read"]
        payload, path, cloud = self._fixture(keys, {
            keys[0]: old_link_description(keys[0], ["backend--user"]),
            keys[1]: fixed_link_description(keys[1], ["backend--user"]),
            keys[2]: "<p>无链接与来源标识</p>",
        })
        code, out, _ = invoke(invite_args(self.tmp, path, len(keys), ["plan"]),
                              cloud=cloud, verifier=FakeVerifier())
        self.assertEqual(code, 0)
        self.assertEqual(json.loads(out)["scan"]["state"], "complete")
        self.assertEqual(checkpoint_of(self.tmp, keys[0])["state"], "pending")
        self.assertEqual(checkpoint_of(self.tmp, keys[1])["state"], "already_fixed")
        # 无 source key 的条目被阻断，且不因缺链接而误判为可写
        entry = checkpoint_of(self.tmp, keys[2])
        self.assertEqual(entry["state"], "no_links")
        self.assertIn("missing_source_key", entry["reasons"])

    def test_scan_blocks_missing_spec_at_revision(self):
        keys = ["user.story.create"]
        payload, path, cloud = self._fixture(keys, {
            keys[0]: old_link_description(keys[0], ["backend--user"]),
        })
        verifier = FakeVerifier(missing={"backend--user/spec.md"})
        code, _, _ = invoke(invite_args(self.tmp, path, 1, ["plan"]), cloud=cloud,
                            verifier=verifier)
        self.assertEqual(code, 0)
        entry = checkpoint_of(self.tmp, keys[0])
        self.assertTrue(entry["blocked"])
        self.assertTrue(any(reason.startswith("path_missing_at_revision")
                            for reason in entry["reasons"]))

    def test_plan_partial_blocks_apply(self):
        keys = ["user.story.create", "user.story.edit"]
        payload, path, cloud = self._fixture(keys, {
            keys[0]: old_link_description(keys[0], ["backend--user"]),
            keys[1]: old_link_description(keys[1], ["backend--user"]),
        }, count=3)
        code, out, _ = invoke(invite_args(self.tmp, path, 3, ["plan", "--keys", keys[0]]),
                              cloud=cloud, verifier=FakeVerifier())
        self.assertEqual(code, 1)
        self.assertEqual(json.loads(out)["scan"]["state"], "partial")
        code, _, err = invoke(invite_args(self.tmp, path, 3, ["apply", "--write"]),
                              cloud=cloud, verifier=FakeVerifier())
        self.assertEqual(code, 2)
        self.assertIn("checkpoint 不完整", err)
        self.assertEqual(cloud.update_calls, [])

    def test_apply_without_plan_is_blocked(self):
        keys = ["user.story.create"]
        payload, path, cloud = self._fixture(keys, {
            keys[0]: old_link_description(keys[0], ["backend--user"]),
        })
        code, _, err = invoke(invite_args(self.tmp, path, 1, ["apply", "--write"]),
                              cloud=cloud, verifier=FakeVerifier())
        self.assertEqual(code, 2)
        self.assertIn("checkpoint 不完整", err)
        self.assertEqual(cloud.update_calls, [])


# --------------------------------------------------------------------------- #
# 写入 / 回读 / 恢复
# --------------------------------------------------------------------------- #


class ApplyTests(unittest.TestCase):
    def setUp(self):
        import tempfile
        self._tmpdir = tempfile.TemporaryDirectory()
        self.addCleanup(self._tmpdir.cleanup)
        self.tmp = Path(self._tmpdir.name)

    def _prepare(self, descriptions, *, specs=None):
        keys = list(descriptions)
        payload = manifest_payload(keys, specs, pad_to=len(keys))
        path = write_manifest(self.tmp, payload)
        cloud = FakeCloud()
        cloud.seed(payload, descriptions)
        verifier = FakeVerifier()
        code, out, err = invoke(invite_args(self.tmp, path, len(keys), ["plan"]),
                                cloud=cloud, verifier=verifier)
        self.assertEqual(code, 0, msg=f"plan failed: {out} {err}")
        return keys, path, cloud, verifier

    def test_dry_run_makes_no_write_calls(self):
        keys, path, cloud, verifier = self._prepare({
            "user.story.create": old_link_description("user.story.create", ["backend--user"]),
        })
        code, out, _ = invoke(invite_args(self.tmp, path, 1, ["apply"]))
        self.assertEqual(code, 0)
        self.assertTrue(json.loads(out)["dry_run"])
        self.assertEqual(json.loads(out)["would_write"], 1)
        self.assertEqual(cloud.update_calls, [])

    def test_apply_writes_only_description_and_verifies(self):
        source = old_link_description("user.story.create", ["backend--user", "frontend--field-profile"])
        keys, path, cloud, verifier = self._prepare({"user.story.create": source})
        code, out, err = invoke(invite_args(self.tmp, path, 1, ["apply", "--write"]),
                                cloud=cloud, verifier=verifier)
        self.assertEqual(code, 0, msg=f"{out} {err}")
        self.assertEqual(len(cloud.update_calls), 1)
        request = cloud.update_calls[0]
        self.assertEqual(request["path"]["issue_id"], ITEM_BASE_ID)
        self.assertEqual(set(request["body"]), {"description"})
        expected = sl.rewrite_description(source).new_description
        self.assertEqual(request["body"]["description"], expected)
        self.assertEqual(cloud.issues[ITEM_BASE_ID]["description"], expected)
        entry = checkpoint_of(self.tmp, "user.story.create")
        self.assertEqual(entry["state"], "applied")
        self.assertEqual(json.loads(out)["results"], {"applied": 1})

    def test_already_fixed_is_verified_and_skipped(self):
        keys, path, cloud, verifier = self._prepare({
            "user.story.create": fixed_link_description("user.story.create", ["backend--user"]),
        })
        code, out, _ = invoke(invite_args(self.tmp, path, 1, ["apply", "--write"]),
                              cloud=cloud, verifier=verifier)
        self.assertEqual(code, 0)
        self.assertEqual(cloud.update_calls, [])
        self.assertEqual(json.loads(out)["results"], {"skipped_already_fixed": 1})

    def test_unknown_outcome_aborts_and_never_retries(self):
        keys, path, cloud, verifier = self._prepare({
            "user.story.create": old_link_description("user.story.create", ["backend--user"]),
        })
        cloud.update_mode = "ambiguous"
        code, out, _ = invoke(invite_args(self.tmp, path, 1, ["apply", "--write"]),
                              cloud=cloud, verifier=verifier)
        self.assertEqual(code, 1)
        self.assertTrue(json.loads(out)["aborted"])
        self.assertEqual(len(cloud.update_calls), 1)
        self.assertEqual(checkpoint_of(self.tmp, "user.story.create")["state"], "unknown_outcome")
        # 第二次 apply 被 checkpoint 的未解决状态阻断，仍未重试
        code, _, err = invoke(invite_args(self.tmp, path, 1, ["apply", "--write"]),
                              cloud=cloud, verifier=verifier)
        self.assertEqual(code, 2)
        self.assertIn("recover", err)
        self.assertEqual(len(cloud.update_calls), 1)

    def test_write_rejected_stays_pending_without_retry(self):
        keys, path, cloud, verifier = self._prepare({
            "user.story.create": old_link_description("user.story.create", ["backend--user"]),
        })
        cloud.update_mode = "rejected"
        code, out, _ = invoke(invite_args(self.tmp, path, 1, ["apply", "--write"]),
                              cloud=cloud, verifier=verifier)
        self.assertEqual(code, 0)
        self.assertEqual(json.loads(out)["results"], {"write_rejected": 1})
        entry = checkpoint_of(self.tmp, "user.story.create")
        self.assertEqual(entry["state"], "pending")
        self.assertEqual(len(cloud.update_calls), 1)

    def test_non_description_field_drift_fails_verification(self):
        keys, path, cloud, verifier = self._prepare({
            "user.story.create": old_link_description("user.story.create", ["backend--user"]),
        })
        cloud.after_update = lambda issue: issue.__setitem__("name", "被改动的名称")
        code, out, _ = invoke(invite_args(self.tmp, path, 1, ["apply", "--write"]),
                              cloud=cloud, verifier=verifier)
        self.assertEqual(code, 1)
        self.assertTrue(json.loads(out)["aborted"])
        entry = checkpoint_of(self.tmp, "user.story.create")
        self.assertEqual(entry["state"], "verify_failed")
        self.assertIn("non_description_field_drift", entry["reasons"])
        self.assertIn("name", entry["field_diffs"][0])

    def test_recover_resolves_applied_after_unknown(self):
        source = old_link_description("user.story.create", ["backend--user"])
        keys, path, cloud, verifier = self._prepare({"user.story.create": source})
        cloud.update_mode = "ambiguous"
        code, _, _ = invoke(invite_args(self.tmp, path, 1, ["apply", "--write"]),
                            cloud=cloud, verifier=verifier)
        self.assertEqual(code, 1)
        # 模拟"写其实已经生效但 CLI 结果不明"
        cloud.issues[ITEM_BASE_ID]["description"] = sl.rewrite_description(source).new_description
        code, out, _ = invoke(invite_args(self.tmp, path, 1, ["recover"]), cloud=cloud,
                              verifier=verifier)
        self.assertEqual(code, 0)
        self.assertEqual(json.loads(out)["results"], {"resolved_applied": 1})
        self.assertEqual(checkpoint_of(self.tmp, "user.story.create")["state"], "applied")
        self.assertEqual(len(cloud.update_calls), 1)

    def test_recover_resolves_not_applied_to_pending(self):
        source = old_link_description("user.story.create", ["backend--user"])
        keys, path, cloud, verifier = self._prepare({"user.story.create": source})
        cloud.update_mode = "ambiguous"
        invoke(invite_args(self.tmp, path, 1, ["apply", "--write"]), cloud=cloud, verifier=verifier)
        code, out, _ = invoke(invite_args(self.tmp, path, 1, ["recover"]), cloud=cloud,
                              verifier=verifier)
        self.assertEqual(code, 0)
        self.assertEqual(json.loads(out)["results"], {"resolved_not_applied": 1})
        self.assertEqual(checkpoint_of(self.tmp, "user.story.create")["state"], "pending")
        # 恢复后可重新执行，且只写了一次新的 update
        cloud.update_mode = "ok"
        code, _, _ = invoke(invite_args(self.tmp, path, 1, ["apply", "--write"]),
                            cloud=cloud, verifier=verifier)
        self.assertEqual(code, 0)
        self.assertEqual(len(cloud.update_calls), 2)

    def test_verify_flags_remaining_old_prefix(self):
        keys, path, cloud, verifier = self._prepare({
            "user.story.create": old_link_description("user.story.create", ["backend--user"]),
        })
        code, out, _ = invoke(invite_args(self.tmp, path, 1, ["verify"]), cloud=cloud,
                              verifier=verifier)
        self.assertEqual(code, 1)
        self.assertEqual(json.loads(out)["failed"], 1)
        self.assertTrue(any(reason.startswith("old_prefix_remaining")
                            for reason in json.loads(out)["first_failures"][0]["reasons"]))

    def test_verify_passes_after_apply(self):
        keys, path, cloud, verifier = self._prepare({
            "user.story.create": old_link_description("user.story.create", ["backend--user"]),
        })
        invoke(invite_args(self.tmp, path, 1, ["apply", "--write"]), cloud=cloud, verifier=verifier)
        code, out, _ = invoke(invite_args(self.tmp, path, 1, ["verify"]), cloud=cloud,
                              verifier=verifier)
        self.assertEqual(code, 0)
        self.assertEqual(json.loads(out)["failed"], 0)

    def test_verify_flags_field_drift_against_frozen_before(self):
        keys, path, cloud, verifier = self._prepare({
            "user.story.create": old_link_description("user.story.create", ["backend--user"]),
        })
        invoke(invite_args(self.tmp, path, 1, ["apply", "--write"]), cloud=cloud, verifier=verifier)
        cloud.issues[ITEM_BASE_ID]["name"] = "事后被改的标题"
        code, out, _ = invoke(invite_args(self.tmp, path, 1, ["verify"]), cloud=cloud,
                              verifier=verifier)
        self.assertEqual(code, 1)
        data = json.loads(out)
        self.assertEqual(data["field_drift_count"], 1)
        self.assertTrue(any(reason.startswith("non_description_field_drift_since_before")
                            for reason in data["first_failures"][0]["reasons"]))

    def test_first_before_snapshot_is_frozen_across_rereads(self):
        source = old_link_description("user.story.create", ["backend--user"])
        keys, path, cloud, verifier = self._prepare({"user.story.create": source})
        snapshot = Path(self.tmp) / "cache" / sl.LINK_SUBDIR / "snapshots" / \
            "before-user.story.create.json"
        first = json.loads(snapshot.read_text(encoding="utf-8"))
        self.assertIn(sl.OLD_SPEC_PREFIX, first["description"])
        # 复扫 + 写前重读 + 写入后，首次 before 证据不得被覆盖
        invoke(invite_args(self.tmp, path, 1, ["plan"]), cloud=cloud, verifier=verifier)
        invoke(invite_args(self.tmp, path, 1, ["apply", "--write"]), cloud=cloud, verifier=verifier)
        again = json.loads(snapshot.read_text(encoding="utf-8"))
        self.assertEqual(again, first)
        entry = checkpoint_of(self.tmp, "user.story.create")
        self.assertFalse(entry["before_snapshot_created"])
        snapshots = (Path(self.tmp) / "cache" / sl.LINK_SUBDIR / "snapshots")
        self.assertTrue(list(snapshots.glob("rescan-user.story.create-*.json")))
        self.assertTrue(list(snapshots.glob("prewrite-user.story.create-*.json")))
        self.assertTrue(list(snapshots.glob("after-user.story.create-*.json")))
        after = json.loads(sorted(snapshots.glob("after-user.story.create-*.json"))[0]
                           .read_text(encoding="utf-8"))
        self.assertNotIn(sl.OLD_SPEC_PREFIX, after["description"])


# --------------------------------------------------------------------------- #
# 离线命令与 manifest 校验命令
# --------------------------------------------------------------------------- #


class OfflineCommandTests(unittest.TestCase):
    def setUp(self):
        import tempfile
        self._tmpdir = tempfile.TemporaryDirectory()
        self.addCleanup(self._tmpdir.cleanup)
        self.tmp = Path(self._tmpdir.name)

    def test_manifest_status_offline(self):
        payload = manifest_payload(["user.story.create"], pad_to=205)
        path = write_manifest(self.tmp, payload)
        code, out, _ = invoke(invite_args(self.tmp, path, 205, ["manifest-status"]))
        self.assertEqual(code, 0)
        data = json.loads(out)
        self.assertEqual(data["items"], 205)
        self.assertEqual(data["source_revision"], sl.FIXED_REVISION)
        self.assertIsNone(data["specs_missing_at_revision"])

    def test_status_tolerates_missing_manifest(self):
        missing = self.tmp / "nope.json"
        code, out, _ = invoke(["--manifest", str(missing), "--cache-dir", str(self.tmp / "cache"),
                               "status"])
        self.assertEqual(code, 0)
        self.assertIn("manifest_error", json.loads(out))

    def test_record_store_and_checkpoint_live_under_cache_dir(self):
        payload = manifest_payload(["user.story.create"], pad_to=1)
        path = write_manifest(self.tmp, payload)
        cloud = FakeCloud()
        cloud.seed(payload, {"user.story.create":
                             old_link_description("user.story.create", ["backend--user"])})
        invoke(invite_args(self.tmp, path, 1, ["plan"]), cloud=cloud, verifier=FakeVerifier())
        cache = self.tmp / "cache" / sl.LINK_SUBDIR
        self.assertTrue((cache / "checkpoint.json").exists())
        self.assertTrue((cache / "plan.json").exists())
        self.assertTrue((cache / "snapshots" / "before-user.story.create.json").exists())


if __name__ == "__main__":
    unittest.main()