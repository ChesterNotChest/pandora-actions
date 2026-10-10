#!/usr/bin/env python3
"""离线 fixture 验证：remote 最终阶段（``--require-remote``）校验器。

只读 ``audit/`` 与 ``scripts/codearts_req.py``；**不写任何模块草稿、不改共享 SPEC**。
所有样例都在 ``audit/fixtures/`` 内（``_run/`` 为测试运行时目录，用例结束即删除）。

覆盖目标：
  1. 支持脚本可被导入并复用其判据（曾经因未注册 sys.modules 而静默降级，必须回归）；
  2. 完整 checkpoint + 合规关联区在全量 12 模块严格模式下**本模块**零 FAIL；
  3. 空 items、未 verified、缺 issue_id、重复 ID、错 tracker/父级/模块分类、
     缺详情 URL / 带凭据 URL、跨模块重复来源 key、描述反向引用、关联区 norm
     任一缺失都不得通过；草稿模式缺 remote.json 只能是 PENDING，绝不当作 PASS。

运行：``python openspec/codearts/audit/test_remote_stage.py``
"""

from __future__ import annotations

import json
import shutil
import sys
import unittest
from pathlib import Path

sys.dont_write_bytecode = True  # 不在 audit/ 内留下 __pycache__

HERE = Path(__file__).resolve().parent
FIXTURES = HERE / "fixtures"
RUN_DIR = FIXTURES / "_run"
sys.path.insert(0, str(HERE))

import verify as V  # noqa: E402  （同目录脚本，非第三方依赖）

SUPPORT = V._load_support_module()
PROJECT = V.PROJECT_ID
#: 已确证的真实详情路由（用户提供 Story 71163314 样例，2026-10-10 确认；旧假例 /workitem/detail/ 已废弃）
TASK_URL = "https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/{pid}/task/detail/{iid}"
QUESTIONS = V.QUESTIONS_PATH

#: 注入故障时表示「删除该字段」的哨兵
DELETE = object()
V.DELETE = DELETE


def environment_problems(audit) -> list:
    return [i for i in audit.issues if i.code == "environment"]


def check_cleanup_target(candidate: Path) -> tuple[Path | None, str]:
    """删除前核对：解析后的绝对目标必须**就是** ``audit/fixtures/_run``。

    返回 ``(可删路径, "")``；不安全时返回 ``(None, 原因)``。任何软链/相对路径都先
    ``resolve()``，只允许 fixtures 下名为 ``_run`` 的目录被删除。
    """
    root = FIXTURES.resolve()
    target = Path(candidate).resolve()
    if target.parent != root or target.name != "_run":
        return None, f"拒绝清理 audit/fixtures/_run 之外的路径：{target}"
    return target, ""


def remove_run_dir(candidate: Path) -> str:
    """用 Python（shutil）删除运行时目录；不满足边界则不删并返回原因。"""
    target, reason = check_cleanup_target(candidate)
    if target is None:
        print(reason, file=sys.stderr)
        return reason
    shutil.rmtree(target, ignore_errors=True)
    return ""


def codes(audit, *, module: str | None = None, prefix: str | None = None) -> list[str]:
    out = []
    for issue in audit.issues:
        if module is not None and issue.module != module:
            continue
        if prefix is not None and not issue.code.startswith(prefix):
            continue
        out.append(issue.code)
    return out


def issue_for(audit, code: str, module: str | None = None):
    for issue in audit.issues:
        if issue.code == code and (module is None or issue.module == module):
            return issue
    return None


def draft(module_key: str, module_name: str, specs: list[str], epic: dict,
          dependencies: list[str] | None = None) -> dict:
    return {
        "schema_version": 1,
        "module_key": module_key,
        "module_name": module_name,
        "specs": specs,
        "dependencies": dependencies or [],
        "pending_questions": [],
        "epic": epic,
    }


def story(key: str, name: str, sources: list[tuple[str, list[str]]]) -> dict:
    return {
        "key": key, "name": name, "description": f"{name} 的行为说明",
        "acceptance": [f"{name} 可核验结果"],
        "sources": [{"spec": spec, "requirements": reqs} for spec, reqs in sources],
        "dependencies": [], "pending_questions": [],
    }


USER_DRAFT = draft("user", "用户", ["backend--user", "frontend--field-profile"], {
    "key": "user.epic", "name": "用户业务表模块", "summary": "用户表规格的远端承载",
    "features": [
        {"key": "user.feature.identity", "name": "人员身份与生命周期", "summary": "身份与生命周期",
         "stories": [
             story("user.story.create", "管理员录入人员",
                   [("backend--user", ["人员身份与生命周期"])]),
             story("user.story.roster", "人员名单仅管理员可增删",
                   [("backend--user", ["人员增删仅限管理员"])]),
         ]},
        {"key": "user.feature.profile", "name": "个人页面展示", "summary": "个人页面展示",
         "stories": [
             story("user.story.profile-heatmap", "个人页面展示热力图",
                   [("frontend--field-profile", ["个人页面展示热力图"])]),
         ]},
    ],
})

TASK_DRAFT = draft("task", "任务", ["frontend--field-profile"], {
    "key": "task.epic", "name": "任务业务表模块", "summary": "任务表规格的远端承载",
    "features": [
        {"key": "task.feature.profile", "name": "个人页面任务段", "summary": "个人页面任务段",
         "stories": [
             story("task.story.profile-heatmap", "个人页面展示任务热力图",
                   [("frontend--field-profile", ["个人页面展示热力图"])]),
         ]},
    ],
})


def sources_of(node: dict) -> tuple[list[str], list[tuple[str, str]]]:
    """与支持脚本 ``_sources_of`` 同构（脚本不可用时仍可自洽）。"""
    if SUPPORT is not None and hasattr(SUPPORT, "_sources_of"):
        return SUPPORT._sources_of(node)
    specs: list[str] = []
    pairs: list[tuple[str, str]] = []
    for source in node.get("sources") or []:
        spec = source.get("spec")
        if spec and spec not in specs:
            specs.append(spec)
        for req in source.get("requirements") or []:
            pairs.append((spec, req))
    return specs, pairs


def expected_description(module_draft: dict, node: dict, level: str) -> str:
    """按支持脚本 ``build_description``（== ensure_draft 的录入格式）构造期望描述。"""
    specs, pairs = sources_of(node)
    if not specs:
        specs = list(module_draft.get("specs") or [])
    deps = list(node.get("dependencies") or [])
    if level == "epic":
        deps = deps + list(module_draft.get("dependencies") or [])
    return SUPPORT.build_description(
        source_key=node["key"], specs=specs, requirement_pairs=pairs,
        summary=node.get("summary") or node.get("description"),
        confirmed=node.get("confirmed") or [],
        acceptance=node.get("acceptance") or [],
        dependencies=deps, pending=node.get("pending_questions") or [],
        repo_url=SUPPORT.DEFAULT_REPO_URL)


def nodes_of(module_draft: dict) -> list[dict]:
    epic = module_draft["epic"]
    out = [{"level": "epic", "key": epic["key"], "name": epic["name"],
            "parent_key": None, "node": epic}]
    for feature in epic["features"]:
        out.append({"level": "feature", "key": feature["key"], "name": feature["name"],
                    "parent_key": epic["key"], "node": feature})
        for item in feature["stories"]:
            out.append({"level": "story", "key": item["key"], "name": item["name"],
                        "parent_key": feature["key"], "node": item})
    return out


def build_checkpoint(module_draft: dict, *, module_id: int, issue_start: int,
                     defect: dict | None = None) -> dict:
    """按支持脚本 Checkpoint(SCHEMA_VERSION=2) 的真实字段构造完整 checkpoint。

    ``defect`` 可对指定 source_key 注入故障：``{"<key>": {field: value|DELETE}}``。
    """
    remote_name = SUPPORT.normalize_module_name(module_draft["module_name"],
                                                module_draft["module_key"])
    items: dict[str, dict] = {}
    issue_id_by_key: dict[str, int] = {}
    for offset, node in enumerate(nodes_of(module_draft)):
        issue_id_by_key[node["key"]] = issue_start + offset
    for node in nodes_of(module_draft):
        issue_id = issue_id_by_key[node["key"]]
        parent_key = node["parent_key"]
        description = expected_description(module_draft, node["node"], node["level"])
        item = {
            "source_key": node["key"],
            "state": "verified",
            "tracker_id": V.TRACKER_BY_LEVEL[node["level"]],
            "name": node["name"],
            "parent_source_key": parent_key,
            "module_remote_name": remote_name,
            "expected_description": description,
            "response": {
                "id": issue_id, "name": node["name"],
                "tracker": {"id": V.TRACKER_BY_LEVEL[node["level"]]},
                "parent_issue": ({"id": issue_id_by_key[parent_key]}
                                 if parent_key else None),
                "module": {"id": module_id},
                "description": description,
            },
            "problems": [],
            "issue_id": issue_id,
            "detail_url": TASK_URL.format(pid=PROJECT, iid=issue_id),
            "detail_url_checked_at": "2026-10-10T10:00:00+00:00",
            "verified_at": "2026-10-10T10:00:00+00:00",
        }
        for field, value in ((defect or {}).get(node["key"]) or {}).items():
            if value is DELETE:
                item.pop(field, None)
            else:
                item[field] = value
        items[node["key"]] = item
    return {
        "schema_version": V.CHECKPOINT_SCHEMA_VERSION,
        "module_key": module_draft["module_key"],
        "project_id": PROJECT,
        "updated_at": "2026-10-10T10:00:00+00:00",
        "modules": {remote_name: {"remote_name": remote_name, "state": "verified",
                                  "module_id": module_id,
                                  "display_name": module_draft["module_name"],
                                  "problems": []}},
        "items": items,
    }


class SupportScriptGuardTest(unittest.TestCase):
    """支持脚本必须可导入：曾因未注册 sys.modules 而静默降级为「不猜规则」。"""

    def test_support_script_loads_and_is_reused(self) -> None:
        self.assertIsNotNone(SUPPORT, "支持脚本必须可导入（sys.modules 注册后 dataclass 才能生效）")
        self.assertEqual(SUPPORT.normalize_module_name("职位—权限实体关系", "role-permission"),
                         "职位-权限实体关系")
        check = SUPPORT.validate_detail_url(
            TASK_URL.format(pid=PROJECT, iid=1), project_id=PROJECT)
        self.assertTrue(check["ok"])
        audit = V.run(FIXTURES / "specs", FIXTURES / "specs", QUESTIONS)
        self.assertTrue(audit.remote["support_module_loaded"])


@unittest.skipUnless(SUPPORT is not None, "支持脚本不可导入：无法按真实录入格式构造 fixture")
class RemoteStageTest(unittest.TestCase):
    maxDiff = None

    def setUp(self) -> None:
        RUN_DIR.mkdir(parents=True, exist_ok=True)

    def tearDown(self) -> None:
        problem = remove_run_dir(RUN_DIR)
        if problem:
            self.fail(problem)

    # -- 基础设施 --------------------------------------------------------- #

    def run_case(self, name: str, modules: dict[str, tuple[dict, dict]], *,
                 specs: list[str], strict: bool, spec_overrides: dict[str, str] | None = None):
        base = RUN_DIR / name
        specs_dir = base / "specs"
        modules_dir = base / "modules"
        for spec in specs:
            text = (spec_overrides or {}).get(spec)
            if text is None:
                text = (FIXTURES / "specs" / spec / "spec.md").read_text(encoding="utf-8")
            target = specs_dir / spec / "spec.md"
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_text(text, encoding="utf-8", newline="\n")
        for key, (module_draft, remote) in modules.items():
            target = modules_dir / key
            target.mkdir(parents=True, exist_ok=True)
            (target / "draft.json").write_text(
                json.dumps(module_draft, ensure_ascii=False, indent=2),
                encoding="utf-8", newline="\n")
            if remote is not None:
                (target / "remote.json").write_text(
                    json.dumps(remote, ensure_ascii=False, indent=2),
                    encoding="utf-8", newline="\n")
        audit = V.run(specs_dir, modules_dir, QUESTIONS, strict_remote=strict,
                      project_id=PROJECT)
        self.assertEqual(environment_problems(audit), [],
                         "fixture 环境问题不应出现：" + str(environment_problems(audit)))
        return audit

    # -- 1. 支持脚本判据可用（见 SupportScriptGuardTest） ---------------- #

    # -- 2. 完整证据：本模块零远端 FAIL，但其余模块必须报缺 ----------------- #

    def test_happy_path_strict_has_no_remote_fail_for_covered_modules(self) -> None:
        audit = self.run_case(
            "happy", {"user": (USER_DRAFT, build_checkpoint(USER_DRAFT, module_id=9001,
                                                            issue_start=100001)),
                      "task": (TASK_DRAFT, build_checkpoint(TASK_DRAFT, module_id=9002,
                                                            issue_start=200001))},
            specs=["backend--user", "frontend--field-profile"], strict=True)
        for module in ("user", "task"):
            self.assertEqual(codes(audit, module=module, prefix="remote_"), [],
                             f"{module} 不应有 remote 失败：" + str(codes(audit, module=module)))
            self.assertEqual(codes(audit, module=module, prefix="spec_footer"), [])
        self.assertEqual([i.module for i in audit.issues
                          if i.code == "spec_footer_link_not_in_checkpoint"], [])
        # 其余 10 个模块无 remote.json：严格模式下必须是 FAIL（最终证据缺失）
        missing = [i for i in audit.issues if i.code == "remote_missing_final"
                   and i.severity == "FAIL"]
        self.assertEqual(len(missing), 10)

    def test_shared_frontend_segmentation_keeps_original_ownership(self) -> None:
        audit = self.run_case(
            "shared", {"user": (USER_DRAFT, build_checkpoint(USER_DRAFT, module_id=9001,
                                                             issue_start=100001)),
                       "task": (TASK_DRAFT, build_checkpoint(TASK_DRAFT, module_id=9002,
                                                             issue_start=200001))},
            specs=["backend--user", "frontend--field-profile"], strict=False)
        self.assertEqual(
            codes(audit, prefix="remote_source_key_duplicate_ownership"), [])
        info = issue_for(audit, "frontend_segmented_requirement")
        self.assertIsNotNone(info, "共享前端规格被两段覆盖应留下观察项")

    # -- 3. 草稿模式：缺证据只能是 PENDING -------------------------------- #

    def test_missing_remote_is_pending_in_draft_mode(self) -> None:
        footerless = (FIXTURES / "specs" / "backend--user" / "spec.md").read_text(
            encoding="utf-8").split("## CodeArts 关联")[0]
        audit = self.run_case(
            "draft-only", {"user": (USER_DRAFT, None)},
            specs=["backend--user", "frontend--field-profile"], strict=False,
            spec_overrides={"backend--user": footerless})
        pending = issue_for(audit, "remote_json_missing", "task")
        self.assertIsNotNone(pending)
        self.assertEqual(pending.severity, "PENDING")
        self.assertEqual(codes(audit, prefix="remote_missing_final"), [])
        self.assertEqual(issue_for(audit, "remote_json_missing", "user").severity, "PENDING")
        # 关联区缺失在草稿模式同样是 PENDING，不得当作通过
        self.assertEqual(issue_for(audit, "spec_footer_missing", "backend--user").severity,
                         "PENDING")

    # -- 4. 空/不完整证据绝不通过 ----------------------------------------- #

    def test_empty_items_and_modules_never_pass(self) -> None:
        checkpoint = build_checkpoint(USER_DRAFT, module_id=9001, issue_start=100001)
        checkpoint["items"] = {}
        checkpoint["modules"] = {}
        audit = self.run_case("empty", {"user": (USER_DRAFT, checkpoint)},
                              specs=["backend--user", "frontend--field-profile"], strict=True)
        self.assertEqual(issue_for(audit, "remote_items_empty", "user").severity, "FAIL")
        self.assertEqual(issue_for(audit, "remote_modules_empty", "user").severity, "FAIL")
        # 草稿节点全部缺条目，逐条报缺
        self.assertGreaterEqual(len(codes(audit, module="user", prefix="remote_item_missing")), 5)

    def test_unverified_and_missing_issue_id(self) -> None:
        checkpoint = build_checkpoint(USER_DRAFT, module_id=9001, issue_start=100001,
                                      defect={
                                          "user.story.create": {"state": "creating",
                                                                "issue_id": V.DELETE},
                                          "user.story.roster": {"state": "created_unverified"},
                                      })
        audit = self.run_case("unverified", {"user": (USER_DRAFT, checkpoint)},
                              specs=["backend--user", "frontend--field-profile"], strict=True)
        self.assertEqual(issue_for(audit, "remote_item_not_verified", "user").severity, "FAIL")
        self.assertEqual(issue_for(audit, "remote_issue_id_missing", "user").severity, "FAIL")

    def test_verified_item_with_problems_is_fail_even_in_draft_mode(self) -> None:
        checkpoint = build_checkpoint(USER_DRAFT, module_id=9001, issue_start=100001,
                                      defect={"user.story.create": {
                                          "problems": ["description 与远端不一致"]}})
        audit = self.run_case("problems", {"user": (USER_DRAFT, checkpoint)},
                              specs=["backend--user", "frontend--field-profile"], strict=False)
        issue = issue_for(audit, "remote_item_problems", "user")
        self.assertIsNotNone(issue)
        self.assertEqual(issue.severity, "FAIL")

    # -- 5. 唯一性 / 层级 / 父级 / 分类 ----------------------------------- #

    def test_duplicate_issue_id_across_items(self) -> None:
        checkpoint = build_checkpoint(USER_DRAFT, module_id=9001, issue_start=100001,
                                      defect={"user.story.roster": {"issue_id": 100003}})
        audit = self.run_case("dup-id", {"user": (USER_DRAFT, checkpoint)},
                              specs=["backend--user", "frontend--field-profile"], strict=False)
        issue = issue_for(audit, "remote_issue_id_duplicate")
        self.assertIsNotNone(issue)
        self.assertEqual(issue.severity, "FAIL")
        self.assertIn("100003", issue.message)

    def test_duplicate_issue_id_across_modules(self) -> None:
        user_cp = build_checkpoint(USER_DRAFT, module_id=9001, issue_start=100001)
        task_cp = build_checkpoint(TASK_DRAFT, module_id=9002, issue_start=200001)
        task_cp["items"]["task.story.profile-heatmap"]["issue_id"] = 100006
        task_cp["items"]["task.story.profile-heatmap"]["response"]["id"] = 100006
        audit = self.run_case("dup-cross", {"user": (USER_DRAFT, user_cp),
                                            "task": (TASK_DRAFT, task_cp)},
                              specs=["backend--user", "frontend--field-profile"], strict=False)
        self.assertEqual(issue_for(audit, "remote_issue_id_duplicate").severity, "FAIL")

    def test_wrong_tracker_parent_and_module_classification(self) -> None:
        checkpoint = build_checkpoint(USER_DRAFT, module_id=9001, issue_start=100001,
                                      defect={"user.story.create": {
                                          "tracker_id": 5,
                                          "parent_source_key": "user.epic",
                                          "module_remote_name": "别的模块"}})
        audit = self.run_case("wrong-fields", {"user": (USER_DRAFT, checkpoint)},
                              specs=["backend--user", "frontend--field-profile"], strict=False)
        self.assertEqual(issue_for(audit, "remote_tracker_mismatch", "user").severity, "FAIL")
        self.assertEqual(
            issue_for(audit, "remote_module_classification_mismatch", "user").severity, "FAIL")
        # 父级应为 user.feature.identity
        self.assertEqual(issue_for(audit, "remote_parent_mismatch", "user").severity, "FAIL")

    def test_verified_description_readback_mismatch_is_fail(self) -> None:
        checkpoint = build_checkpoint(USER_DRAFT, module_id=9001, issue_start=100001)
        item = checkpoint["items"]["user.story.create"]
        item["response"]["description"] = "<p>无关内容</p>"
        audit = self.run_case("readback", {"user": (USER_DRAFT, checkpoint)},
                              specs=["backend--user", "frontend--field-profile"], strict=False)
        issue = issue_for(audit, "remote_readback_mismatch", "user")
        self.assertIsNotNone(issue)
        self.assertEqual(issue.severity, "FAIL")

    # -- 6. 详情 URL 与来源 key 归属 -------------------------------------- #

    def test_detail_url_evidence_required_and_credentials_rejected(self) -> None:
        checkpoint = build_checkpoint(USER_DRAFT, module_id=9001, issue_start=100001,
                                      defect={
                                          "user.story.create": {
                                              "detail_url": DELETE,
                                              "detail_url_checked_at": DELETE},
                                          "user.story.roster": {
                                              "detail_url": TASK_URL.format(pid=PROJECT, iid=100004)
                                              + "?access_token=SECRET",
                                              "detail_url_checked_at": DELETE},
                                      })
        audit = self.run_case("urls", {"user": (USER_DRAFT, checkpoint)},
                              specs=["backend--user", "frontend--field-profile"], strict=True)
        self.assertEqual(issue_for(audit, "remote_detail_url_missing", "user").severity, "FAIL")
        self.assertEqual(issue_for(audit, "remote_detail_url_invalid", "user").severity, "FAIL")
        self.assertEqual(issue_for(audit, "remote_detail_url_unchecked", "user").severity,
                         "FAIL")

    def test_duplicate_source_key_across_modules_is_fail(self) -> None:
        user_cp = build_checkpoint(USER_DRAFT, module_id=9001, issue_start=100001)
        task_cp = build_checkpoint(TASK_DRAFT, module_id=9002, issue_start=200001)
        task_cp["items"]["user.story.create"] = dict(
            user_cp["items"]["user.story.create"])
        audit = self.run_case("dup-key", {"user": (USER_DRAFT, user_cp),
                                          "task": (TASK_DRAFT, task_cp)},
                              specs=["backend--user", "frontend--field-profile"], strict=False)
        issue = issue_for(audit, "remote_source_key_duplicate_ownership")
        self.assertIsNotNone(issue)
        self.assertEqual(issue.severity, "FAIL")

    def test_project_mismatch_is_fail(self) -> None:
        checkpoint = build_checkpoint(USER_DRAFT, module_id=9001, issue_start=100001)
        checkpoint["project_id"] = "00000000000000000000000000000000"
        audit = self.run_case("project", {"user": (USER_DRAFT, checkpoint)},
                              specs=["backend--user", "frontend--field-profile"], strict=False)
        self.assertEqual(issue_for(audit, "remote_project_mismatch").severity, "FAIL")

    # -- 6.1 详情链接：完整 ID 精确一致（子串碰撞必须拒绝） ---------------- #

    def test_detail_url_issue_id_is_exact_last_segment(self) -> None:
        """纯函数：取最后一段完整数字，绝不做子串包含判断。"""
        self.assertEqual(V.detail_url_issue_id(TASK_URL.format(pid=PROJECT, iid=71163314)),
                         71163314)
        self.assertEqual(V.detail_url_issue_id(TASK_URL.format(pid=PROJECT, iid=91234)), 91234)
        self.assertIsNone(V.detail_url_issue_id(
            TASK_URL.format(pid=PROJECT, iid=1).replace("/detail/1", "/task/list")))
        self.assertIsNone(V.detail_url_issue_id("https://example.com/x/detail/abc"))

    def test_detail_url_id_collision_is_rejected(self) -> None:
        """``123`` 不得接受 ``/detail/91234``/``1234``；真实尺度的 ``7116331`` 亦然。"""
        pairs = [(123, 91234), (123, 1234), (1234, 91234), (7116331, 71163314)]
        for expected_id, actual_id in pairs:
            with self.subTest(expected=expected_id, actual=actual_id):
                self.assertIn(str(expected_id), str(actual_id),
                              "用例本身必须构成子串碰撞")
                check = V._check_detail_url(TASK_URL.format(pid=PROJECT, iid=actual_id),
                                            PROJECT, SUPPORT, issue_id=expected_id)
                self.assertFalse(check["ok"], f"{expected_id} 不应接受 {actual_id}")
                self.assertTrue(any(f"完整的 {expected_id}" in p or "路由不一致" in p
                                    for p in check["problems"]), check["problems"])
        # 反向：ID 正确时必须通过（避免修成一律拒绝）
        self.assertTrue(V._check_detail_url(TASK_URL.format(pid=PROJECT, iid=71163314),
                                            PROJECT, SUPPORT, issue_id=71163314)["ok"])

    def test_collision_rejected_even_without_support_script(self) -> None:
        """审计侧精确判据独立成立：支持脚本不可用时同样拒绝子串碰撞。"""
        collision = TASK_URL.format(pid=PROJECT, iid=91234)
        self.assertFalse(V._fallback_detail_url_check(collision, PROJECT, 123)["ok"])
        self.assertTrue(V._fallback_detail_url_check(TASK_URL.format(pid=PROJECT, iid=123),
                                                     PROJECT, 123)["ok"])

    def test_detail_url_end_to_end_collision_is_fail(self) -> None:
        checkpoint = build_checkpoint(USER_DRAFT, module_id=9001, issue_start=100001)
        item = checkpoint["items"]["user.story.create"]  # issue_id = 100003
        item["detail_url"] = TASK_URL.format(pid=PROJECT, iid=9100003)
        audit = self.run_case("collision", {"user": (USER_DRAFT, checkpoint)},
                              specs=["backend--user", "frontend--field-profile"], strict=True)
        issue = issue_for(audit, "remote_detail_url_invalid", "user")
        self.assertIsNotNone(issue, "端到端也必须拒绝子串碰撞：" + str(codes(audit, module="user")))
        self.assertEqual(issue.severity, "FAIL")
        self.assertIn("9100003", issue.evidence or "")

    def test_detail_url_wrong_host_project_and_entry_list_rejected(self) -> None:
        good = TASK_URL.format(pid=PROJECT, iid=100003)
        bad_urls = {
            "错误主机": good.replace("devcloud.cn-north-4.huaweicloud.com", "evil.example.com"),
            "相似主机": good.replace("devcloud.cn-north-4.huaweicloud.com",
                                     "devcloud.cn-north-4.huaweicloud.com.evil.example.com"),
            "错误项目": good.replace(PROJECT, "0123456789abcdef0123456789abcdef"),
            "入口列表": good.replace("/task/detail/100003", "/task/list"),
            "列表带ID": good.replace("/task/detail/", "/task/list/"),
            "旧假路由": good.replace("/task/detail/", "/workitem/detail/"),
            "多余路径段": good + "/extra",
            "片段参数": good + "?access_token=SECRET",
            "非https": good.replace("https://", "http://"),
        }
        for label, url in bad_urls.items():
            with self.subTest(case=label):
                check = V._check_detail_url(url, PROJECT, SUPPORT, issue_id=100003)
                self.assertFalse(check["ok"], f"{label} 应被拒绝：{url}")

    def test_footer_link_with_colliding_id_is_not_matched(self) -> None:
        """关联区里的链接 ID 撞车时不得被当成 checkpoint 项（回归旧的子串匹配）。"""
        text = (FIXTURES / "specs" / "backend--user" / "spec.md").read_text(encoding="utf-8")
        tampered = text.replace(TASK_URL.format(pid=PROJECT, iid=100003),
                                TASK_URL.format(pid=PROJECT, iid=9100003))
        self.assertNotEqual(tampered, text)
        audit = self.run_case("footer-collision", {"user": (USER_DRAFT, build_checkpoint(
            USER_DRAFT, module_id=9001, issue_start=100001))},
            specs=["backend--user", "frontend--field-profile"], strict=True,
            spec_overrides={"backend--user": tampered})
        self.assertIsNotNone(issue_for(audit, "spec_footer_link_not_in_checkpoint",
                                       "backend--user"))
        # 撞车链接不得被算作 100003 的覆盖证据：该行承载的 Requirement 仍应报未覆盖
        uncovered = [i for i in audit.issues if i.code == "spec_footer_requirement_missing"]
        self.assertTrue(any("人员身份与生命周期" in i.message for i in uncovered),
                        "碰撞链接不得作为覆盖证据：" + str([i.message for i in uncovered]))

    # -- 7. 描述反向引用（纯函数） ---------------------------------------- #

    def test_description_reverse_reference_rules(self) -> None:
        node = {"level": "story", "key": "user.story.create", "name": "管理员录入人员",
                "parent_key": "user.feature.identity",
                "node": USER_DRAFT["epic"]["features"][0]["stories"][0]}
        good = expected_description(USER_DRAFT, node["node"], node["level"])
        self.assertEqual(V.check_description_content(good, node), [])
        # 去掉仓库链接
        broken = good.replace('href="', 'href="x-').replace("openspec/specs/", "hidden/")
        self.assertTrue(any("可点击仓库链接" in p
                            for p in V.check_description_content(broken, node)))
        # 去掉 Requirement
        broken = good.replace("人员身份与生命周期", "被删掉的措辞")
        self.assertTrue(any("Requirement" in p
                            for p in V.check_description_content(broken, node)))
        # 去掉验收条件
        broken = good.replace("可核验结果", "被删掉的验收")
        self.assertTrue(any("验收条件" in p
                            for p in V.check_description_content(broken, node)))
        # 来源标识不符
        broken = good.replace("来源标识：user.story.create", "来源标识：user.story.other")
        self.assertTrue(any("来源标识不符" in p
                            for p in V.check_description_content(broken, node)))

    def test_description_drift_is_detected(self) -> None:
        checkpoint = build_checkpoint(USER_DRAFT, module_id=9001, issue_start=100001)
        item = checkpoint["items"]["user.story.create"]
        item["expected_description"] = item["expected_description"].replace(
            "可核验结果", "改写后的验收")
        item["response"]["description"] = item["expected_description"]
        audit = self.run_case("drift", {"user": (USER_DRAFT, checkpoint)},
                              specs=["backend--user", "frontend--field-profile"], strict=True)
        drift = [i for i in audit.issues if i.code == "remote_description_drift"]
        self.assertTrue(drift, "与 build_description 重建结果不一致必须报出")
        self.assertEqual(drift[0].severity, "FAIL")

    # -- 8. 关联区 norm（纯解析 + 端到端） -------------------------------- #

    def test_footer_parsing_ignores_template_fences(self) -> None:
        text = (FIXTURES / "specs" / "backend--user" / "spec.md").read_text(encoding="utf-8")
        footer = V.parse_spec_footer(text)
        self.assertTrue(footer["present"])
        self.assertEqual(footer["project_id"], PROJECT)
        self.assertEqual(footer["columns"], V.FOOTER_COLUMNS)
        self.assertEqual(len(footer["rows"]), 4)
        self.assertEqual(footer["rows"][3]["coverage"], "人员增删仅限管理员")
        fenced = "## 一些规格\n\n```markdown\n## CodeArts 关联\n\n| a | b | c | d |\n```\n"
        self.assertFalse(V.parse_spec_footer(fenced)["present"],
                         "围栏里的模板示例不是真实关联区")
        inline = "规格 SHALL 在末尾设置 `## CodeArts 关联` 章节。\n"
        self.assertFalse(V.parse_spec_footer(inline)["present"],
                         "行内代码引用不是真实关联区")

    def test_footer_missing_placeholder_and_wrong_rows(self) -> None:
        text = (FIXTURES / "specs" / "backend--user" / "spec.md").read_text(encoding="utf-8")
        base_rows = """## CodeArts 关联

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
"""
        # 缺关联区
        audit = self.run_case("footer-missing", {"user": (USER_DRAFT, build_checkpoint(
            USER_DRAFT, module_id=9001, issue_start=100001))},
            specs=["backend--user", "frontend--field-profile"], strict=True,
            spec_overrides={"backend--user": text.split("## CodeArts 关联")[0]})
        self.assertEqual(issue_for(audit, "spec_footer_missing", "backend--user").severity, "FAIL")
        # 占位与模板行
        placeholder = text.split("## CodeArts 关联")[0] + base_rows + (
            "| <模块名称> | <Epic / Feature / Story> | "
            "[<需求项 ID 与标题>](<真实详情 URL>) | <Requirement 名称或页面行为> |\n")
        audit = self.run_case("footer-placeholder", {"user": (USER_DRAFT, build_checkpoint(
            USER_DRAFT, module_id=9001, issue_start=100001))},
            specs=["backend--user", "frontend--field-profile"], strict=True,
            spec_overrides={"backend--user": placeholder})
        self.assertEqual(
            issue_for(audit, "spec_footer_nonconforming", "backend--user").severity, "FAIL")
        # 链接指向不存在的 checkpoint 项 + 层级不符 + Requirement 未覆盖
        wrong = text.split("## CodeArts 关联")[0] + base_rows + (
            "| 用户 | Bug | [999999 不存在的工作项](" + TASK_URL.format(pid=PROJECT, iid=999999)
            + ") | 与本规格无关 |\n")
        audit = self.run_case("footer-wrong", {"user": (USER_DRAFT, build_checkpoint(
            USER_DRAFT, module_id=9001, issue_start=100001))},
            specs=["backend--user", "frontend--field-profile"], strict=True,
            spec_overrides={"backend--user": wrong})
        self.assertEqual(
            issue_for(audit, "spec_footer_link_not_in_checkpoint", "backend--user").severity,
            "FAIL")
        uncovered = [i for i in audit.issues if i.code == "spec_footer_requirement_missing"]
        self.assertEqual(len(uncovered), 2, "两条 Requirement 都未覆盖，应逐条报出")

    def test_footer_pending_marker_is_not_pass(self) -> None:
        text = (FIXTURES / "specs" / "backend--user" / "spec.md").read_text(encoding="utf-8")
        marked = text.replace("本规格整体范围", "尚未录入")
        audit = self.run_case("footer-pending", {"user": (USER_DRAFT, build_checkpoint(
            USER_DRAFT, module_id=9001, issue_start=100001))},
            specs=["backend--user", "frontend--field-profile"], strict=False,
            spec_overrides={"backend--user": marked})
        issue = issue_for(audit, "spec_footer_pending_marked", "backend--user")
        self.assertIsNotNone(issue)
        self.assertEqual(issue.severity, "PENDING")


@unittest.skipUnless(SUPPORT is not None, "支持脚本不可导入：无法按真实录入格式构造 fixture")
class CacheEvidenceTest(unittest.TestCase):
    """缓存参数、仓库优先、缺证据不冒充完成，以及清单校验的关键回归。"""

    maxDiff = None

    def setUp(self) -> None:
        RUN_DIR.mkdir(parents=True, exist_ok=True)

    def tearDown(self) -> None:
        problem = remove_run_dir(RUN_DIR)
        if problem:
            self.fail(problem)

    def build(self, name: str, modules: dict[str, tuple[dict, dict | None]], *,
              specs: list[str], to_cache: bool) -> dict:
        """构造仓库/缓存证据；返回路径集合（仓库目录始终存在，可为空）。"""
        base = RUN_DIR / name
        specs_dir = base / "specs"
        for spec in specs:
            text = (FIXTURES / "specs" / spec / "spec.md").read_text(encoding="utf-8")
            (specs_dir / spec).mkdir(parents=True, exist_ok=True)
            (specs_dir / spec / "spec.md").write_text(text, encoding="utf-8", newline="\n")
        modules_dir = base / "repo-modules"
        modules_dir.mkdir(parents=True, exist_ok=True)
        cache_dir = base / "cache"
        target = (cache_dir / "modules") if to_cache else modules_dir
        for key, (module_draft, remote) in modules.items():
            folder = target / key
            folder.mkdir(parents=True, exist_ok=True)
            (folder / "draft.json").write_text(
                json.dumps(module_draft, ensure_ascii=False), encoding="utf-8", newline="\n")
            if remote is not None:
                (folder / "remote.json").write_text(
                    json.dumps(remote, ensure_ascii=False), encoding="utf-8", newline="\n")
        return {"base": base, "specs_dir": specs_dir, "modules_dir": modules_dir,
                "cache_dir": cache_dir}

    def covered(self) -> dict[str, tuple[dict, dict]]:
        return {"user": (USER_DRAFT, build_checkpoint(USER_DRAFT, module_id=9001,
                                                      issue_start=100001)),
                "task": (TASK_DRAFT, build_checkpoint(TASK_DRAFT, module_id=9002,
                                                      issue_start=200001))}

    SPECS = ["backend--user", "frontend--field-profile"]

    def test_cache_supplies_evidence_when_repo_modules_are_empty(self) -> None:
        case = self.build("cache-live", self.covered(), specs=self.SPECS, to_cache=True)
        audit = V.run(case["specs_dir"], case["modules_dir"], QUESTIONS,
                      strict_remote=True, project_id=PROJECT, cache_dir=case["cache_dir"])
        for module in ("user", "task"):
            self.assertEqual(codes(audit, module=module, prefix="remote_"), [],
                             f"{module} 的缓存证据应被采纳：" + str(codes(audit, module=module)))
        self.assertEqual(len([i for i in audit.issues if i.code == "remote_missing_final"]), 10)
        self.assertEqual(audit.remote["modules"]["user"]["evidence_source"], "cache",
                         "证据来源必须如实标注为本地缓存")

    def test_repo_copy_takes_precedence_over_cache(self) -> None:
        case = self.build("cache-precedence", self.covered(), specs=self.SPECS, to_cache=True)
        # 仓库放一份未 verified 的坏副本：应以仓库为准，缓存不能把它“洗白”
        broken = json.loads(json.dumps(self.covered()["user"][1]))
        for item in broken["items"].values():
            item["state"] = "creating"
        folder = case["modules_dir"] / "user"
        folder.mkdir(parents=True, exist_ok=True)
        (folder / "remote.json").write_text(json.dumps(broken, ensure_ascii=False),
                                            encoding="utf-8", newline="\n")
        audit = V.run(case["specs_dir"], case["modules_dir"], QUESTIONS,
                      strict_remote=True, project_id=PROJECT, cache_dir=case["cache_dir"])
        self.assertNotEqual(codes(audit, module="user", prefix="remote_"), [],
                            "仓库坏副本必须被核验为失败，不能被缓存覆盖")
        self.assertEqual(audit.remote["modules"]["user"]["evidence_source"], "modules")

    def test_missing_cache_and_repo_reports_unverified_never_pass(self) -> None:
        case = self.build("no-evidence", {}, specs=self.SPECS, to_cache=False)
        strict = V.run(case["specs_dir"], case["modules_dir"], QUESTIONS,
                       strict_remote=True, project_id=PROJECT, cache_dir=case["cache_dir"])
        self.assertEqual(len([i for i in strict.issues if i.code == "remote_missing_final"]), 12)
        draft = V.run(case["specs_dir"], case["modules_dir"], QUESTIONS,
                      strict_remote=False, project_id=PROJECT, cache_dir=case["cache_dir"])
        pending = issue_for(draft, "remote_json_missing", "user")
        self.assertIsNotNone(pending)
        self.assertEqual(pending.severity, "PENDING")
        self.assertEqual(codes(draft, prefix="remote_missing_final"), [],
                         "草稿模式不得把缺证据升级成 FAIL，也不得当作通过")
        messages = [i.message for i in draft.issues if i.code == "module_draft_missing"]
        self.assertTrue(any("未实时核验" in m for m in messages),
                        "缺缓存时草稿缺失必须写明未实时核验")

    def test_manifest_missing_is_review_and_corrupt_is_fail(self) -> None:
        case = self.build("manifest-bad", self.covered(), specs=self.SPECS, to_cache=True)
        missing = V.run(case["specs_dir"], case["modules_dir"], QUESTIONS,
                        project_id=PROJECT, cache_dir=case["cache_dir"],
                        manifest_path=case["base"] / "no-manifest.json")
        issue = issue_for(missing, "manifest_missing")
        self.assertIsNotNone(issue)
        self.assertEqual(issue.severity, "REVIEW")
        corrupt = case["base"] / "corrupt.json"
        corrupt.write_text("{ 不是 JSON", encoding="utf-8")
        audit = V.run(case["specs_dir"], case["modules_dir"], QUESTIONS,
                      project_id=PROJECT, cache_dir=case["cache_dir"], manifest_path=corrupt)
        issue = issue_for(audit, "manifest_invalid")
        self.assertIsNotNone(issue)
        self.assertEqual(issue.severity, "FAIL")

    def write_manifest_for(self, case: dict, specs: list[str]) -> Path:
        """为给定 specs 目录生成一份结构完整、覆盖完整的离线清单（规模不写死）。"""
        module = V._load_manifest_module()
        known = module.spec_requirements(case["specs_dir"])
        sources = [{"spec": spec, "requirements": known[spec]}
                   for spec in specs if known.get(spec)]
        data = {
            "schema_version": 1,
            "project": {"id": PROJECT, "name": "爱与正义的火箭队"},
            "source_revision": "90b0673acd9cb0b6306ea674bd905bccc2073d00",
            "modules": [{"key": "user", "id": 9001, "name": "用户", "epic_id": 100}],
            "items": [
                {"key": "user.epic", "id": 100, "tracker_id": 5, "module": "user",
                 "parent_id": None, "name": "用户业务表模块", "sources": []},
                {"key": "user.feature.x", "id": 101, "tracker_id": 6, "module": "user",
                 "parent_id": 100, "name": "特性", "sources": []},
                {"key": "user.story.x", "id": 102, "tracker_id": 7, "module": "user",
                 "parent_id": 101, "name": "故事", "sources": sources},
            ],
            "plans": [],
        }
        path = case["base"] / "manifest.json"
        path.write_text(json.dumps(data, ensure_ascii=False), encoding="utf-8", newline="\n")
        return path

    def test_valid_manifest_without_checkpoints_is_not_live_checked(self) -> None:
        case = self.build("manifest-static", {}, specs=self.SPECS, to_cache=False)
        manifest = self.write_manifest_for(case, self.SPECS)
        audit = V.run(case["specs_dir"], case["modules_dir"], QUESTIONS,
                      strict_remote=True, project_id=PROJECT, cache_dir=case["cache_dir"],
                      manifest_path=manifest)
        self.assertIsNotNone(issue_for(audit, "manifest_ok"), "清单本身必须通过结构与覆盖校验")
        issue = issue_for(audit, "manifest_not_live_checked")
        self.assertIsNotNone(issue, "没有 checkpoint 时必须报告未实时核验")
        self.assertEqual(issue.severity, "REVIEW")
        self.assertEqual(codes(audit, prefix="manifest_checkpoint"), [],
                         "没有 checkpoint 时不得声称永久映射已核对")

    def test_manifest_not_covering_current_specs_is_fail(self) -> None:
        """当前 SPEC inventory 有未录入项时必须 FAIL，不能因为「规模随便」而静默通过。"""
        case = self.build("manifest-uncovered", {}, specs=self.SPECS, to_cache=False)
        manifest = self.write_manifest_for(case, self.SPECS)
        payload = json.loads(manifest.read_text(encoding="utf-8"))
        payload["items"][2]["sources"] = []                      # 覆盖被掏空
        manifest.write_text(json.dumps(payload, ensure_ascii=False), encoding="utf-8",
                            newline="\n")
        audit = V.run(case["specs_dir"], case["modules_dir"], QUESTIONS,
                      strict_remote=True, project_id=PROJECT, cache_dir=case["cache_dir"],
                      manifest_path=manifest)
        issue = issue_for(audit, "manifest_invalid")
        self.assertIsNotNone(issue, "SPEC Requirement 未覆盖必须报 FAIL")
        self.assertEqual(issue.severity, "FAIL")

    def test_manifest_frozen_baseline_drift_is_fail(self) -> None:
        """显式传入冻结基线时，规模/字段漂移必须 FAIL（默认不比对固定规模）。"""
        case = self.build("manifest-baseline", {}, specs=self.SPECS, to_cache=False)
        manifest = self.write_manifest_for(case, self.SPECS)
        module = V._load_manifest_module()
        data = json.loads(manifest.read_text(encoding="utf-8"))
        frozen = module.freeze_baseline(data, specs_dir=case["specs_dir"],
                                        frozen_at="2026-10-11T00:00:00+00:00")
        frozen["items"]["9999"] = {"key": "user.story.gone", "tracker_id": 7, "module": "user",
                                   "parent_id": 101, "name": "已撤下的故事"}
        baseline = case["base"] / "baseline.json"
        module.save_baseline(baseline, frozen)
        audit = V.run(case["specs_dir"], case["modules_dir"], QUESTIONS,
                      strict_remote=True, project_id=PROJECT, cache_dir=case["cache_dir"],
                      manifest_path=manifest, manifest_baseline=baseline)
        issue = issue_for(audit, "manifest_invalid")
        self.assertIsNotNone(issue, "相对冻结基线的缺失必须 FAIL")
        self.assertEqual(issue.severity, "FAIL")

    def test_legacy_repo_ref_is_not_treated_as_description_drift(self) -> None:
        legacy = SUPPORT.DEFAULT_REPO_URL.replace("90b0673acd9cb0b6306ea674bd905bccc2073d00",
                                                  "spec-codearts-init")
        text = f'<a href="{legacy}/openspec/specs/backend--user/spec.md">来源</a>'
        self.assertEqual(V.recorded_repo_url(text, SUPPORT), legacy)
        self.assertIsNone(V.recorded_repo_url("没有链接的正文", SUPPORT))
        # 显式 --repo-url 由调用方直接采用：recorded 只用于「未显式指定」时的回退
        self.assertIsNone(V.recorded_repo_url("", SUPPORT))


if __name__ == "__main__":
    unittest.main(verbosity=2)