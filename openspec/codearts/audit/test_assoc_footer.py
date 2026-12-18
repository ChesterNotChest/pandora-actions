#!/usr/bin/env python3
"""离线 fixture 验证：关联区计划与写入助手（``audit/assoc_footer.py``）。

只读 ``audit/``、``scripts/``；样例建在 ``audit/fixtures/_run/``（用后即删），
**不写 ``modules/``、不写共享 SPEC、不联远端**。

覆盖目标：
  1. 计划只引用「实际覆盖该规格」的 Epic/Feature/Story，覆盖列 = 精确 Requirement 名；
  2. 任一被引用行缺确证 detail_url（checked_at + ID 一致）时只能出计划、拒绝写入；
  3. 写入只改末尾关联区，正文与围栏模板逐字节不变；重复执行更新而非追加；
  4. ``--owner`` 归属门禁；单元格管线/换行合法且可解析回来；
  5. ``--json`` 时 stdout 只有可解析 JSON，提示走 stderr（verify.py 也一并回归）。
"""

from __future__ import annotations

import contextlib
import io
import json
import sys
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
RUN_DIR = HERE / "fixtures" / "_run"
sys.dont_write_bytecode = True
sys.path.insert(0, str(HERE))

import assoc_footer as AF  # noqa: E402
import test_remote_stage as stage  # noqa: E402
import verify as V  # noqa: E402

PROJECT = V.PROJECT_ID
PIPE_REQUIREMENT = "含管线 | 的标题"


def custom_spec_text(*, with_extra_requirement: bool, with_template: bool) -> str:
    base = (HERE / "fixtures" / "specs" / "backend--user" / "spec.md").read_text(
        encoding="utf-8").split("## CodeArts 关联")[0].rstrip()
    if with_extra_requirement:
        base += ("\n\n### Requirement: " + PIPE_REQUIREMENT + "\n"
                 "系统 SHALL 允许标题包含管线字符。\n\n"
                 "#### Scenario: 管线标题\n- **WHEN** 读取该 Requirement\n- **THEN** 标题原样保留\n")
    if with_template:
        base += ("\n## 关联区模板（示例）\n\n```markdown\n## CodeArts 关联\n\n"
                 "项目：示例（00000000000000000000000000000000）\n\n"
                 "| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |\n|---|---|---|---|\n"
                 "| <模块名称> | <Epic / Feature / Story> | "
                 "[<需求项 ID 与标题>](<真实详情 URL>) | <Requirement 名称或页面行为> |\n```\n")
    return base + "\n"


def custom_draft(*, with_extra_requirement: bool) -> dict:
    draft = json.loads(json.dumps(stage.USER_DRAFT))
    if with_extra_requirement:
        draft["epic"]["features"][0]["stories"].append(
            stage.story("user.story.pipe-title", "带管线标题的人员查询",
                        [("backend--user", [PIPE_REQUIREMENT])]))
    return draft


class AssocFooterTest(unittest.TestCase):
    maxDiff = None

    def setUp(self) -> None:
        RUN_DIR.mkdir(parents=True, exist_ok=True)

    def tearDown(self) -> None:
        problem = stage.remove_run_dir(RUN_DIR)
        if problem:
            self.fail(problem)

    # -- 清理边界 --------------------------------------------------------- #

    def test_cleanup_guard_refuses_paths_outside_fixtures(self) -> None:
        for outside in (HERE, HERE / "fixtures", Path(HERE / "fixtures" / "specs")):
            self.assertTrue(stage.remove_run_dir(outside), f"应拒绝清理 {outside}")
        self.assertTrue(HERE.is_dir())
        self.assertTrue((HERE / "fixtures").is_dir())
        self.assertTrue((HERE / "fixtures" / "specs").is_dir())
        target, reason = stage.check_cleanup_target(RUN_DIR)
        self.assertEqual(reason, "")
        self.assertEqual(target, (HERE / "fixtures" / "_run").resolve())

    # -- fixture ---------------------------------------------------------- #

    def make_case(self, name: str, *, pipe_requirement: bool = False,
                  template: bool = False, spec_extra: bool = False,
                  defect: dict | None = None,
                  specs: list[str] | None = None) -> dict:
        base = RUN_DIR / name
        specs_dir = base / "specs"
        modules_dir = base / "modules"
        spec_text = custom_spec_text(with_extra_requirement=pipe_requirement,
                                     with_template=template)
        (specs_dir / "backend--user").mkdir(parents=True)
        (specs_dir / "backend--user" / "spec.md").write_text(spec_text, encoding="utf-8",
                                                             newline="\n")
        for spec in specs or []:
            text = (HERE / "fixtures" / "specs" / spec / "spec.md").read_text(encoding="utf-8")
            (specs_dir / spec).mkdir(parents=True, exist_ok=True)
            (specs_dir / spec / "spec.md").write_text(text, encoding="utf-8", newline="\n")
        draft = custom_draft(with_extra_requirement=pipe_requirement)
        checkpoint = stage.build_checkpoint(draft, module_id=9001, issue_start=100001,
                                            defect=defect)
        (modules_dir / "user").mkdir(parents=True)
        (modules_dir / "user" / "draft.json").write_text(
            json.dumps(draft, ensure_ascii=False, indent=2), encoding="utf-8", newline="\n")
        (modules_dir / "user" / "remote.json").write_text(
            json.dumps(checkpoint, ensure_ascii=False, indent=2), encoding="utf-8", newline="\n")
        return {"base": base, "specs_dir": specs_dir, "modules_dir": modules_dir,
                # 隔离用空缓存目录：绝不读仓库真实 .cache/codearts（缓存缺失即未实时核验）
                "cache_dir": base / "cache",
                # 隔离用不存在的迁移映射：真实 spec-migrations.json 由父代理并行写入，
                # 与这些合成 fixture 的规格名无关（需要映射的用例显式传 --spec-migrations）
                "no_migrations": base / "_no_migrations.json",
                "spec_path": specs_dir / "backend--user" / "spec.md",
                "plan_json": base / "plan.json", "plan_md": base / "plan.md",
                "draft": draft}

    def plan_args(self, case: dict, *extra: str) -> list[str]:
        return ["plan", "--specs-dir", str(case["specs_dir"]), "--modules-dir",
                str(case["modules_dir"]), "--cache-dir", str(case["cache_dir"]),
                "--spec-migrations", str(case["no_migrations"]),
                "--plan-json", str(case["plan_json"]),
                "--plan-md", str(case["plan_md"]), *extra]

    def apply_args(self, case: dict, *extra: str) -> list[str]:
        return ["--specs-dir", str(case["specs_dir"]), "--modules-dir",
                str(case["modules_dir"]), "--cache-dir", str(case["cache_dir"]),
                "--spec-migrations", str(case["no_migrations"]), *extra]

    def load_plan(self, case: dict) -> dict:
        return json.loads(case["plan_json"].read_text(encoding="utf-8"))

    # -- 1. 计划映射 ------------------------------------------------------- #

    def test_plan_maps_sources_to_real_checkpoint(self) -> None:
        case = self.make_case("plan", specs=["frontend--field-profile"])
        self.assertEqual(AF.main(self.plan_args(case)), 0)
        plan = self.load_plan(case)
        self.assertEqual(plan["project"]["id"], PROJECT)
        self.assertTrue(plan["project"]["name"])
        entry = plan["specs"]["backend--user"]
        self.assertEqual(entry["owner"], "user")
        self.assertEqual(entry["uncovered_requirements"], [])
        self.assertEqual(len(entry["requirements"]), 2)
        # 行 = Epic + 含来源的 Feature + 含来源的 Story（不含只覆盖前端规格的 Feature）
        self.assertEqual([r["level"] for r in entry["rows"]],
                         ["Epic", "Feature", "Story", "Story"])
        self.assertEqual([r["source_key"] for r in entry["rows"]],
                         ["user.epic", "user.feature.identity", "user.story.create",
                          "user.story.roster"])
        # 覆盖列 = 精确 Requirement 名（Feature/Epic 为其 Story 来源并集）
        self.assertEqual(entry["rows"][1]["coverage"], "人员身份与生命周期、人员增删仅限管理员")
        self.assertEqual(entry["rows"][2]["coverage"], "人员身份与生命周期")
        self.assertEqual(entry["rows"][3]["coverage"], "人员增删仅限管理员")
        self.assertEqual(entry["rows"][0]["coverage"].split("、"),
                         ["人员身份与生命周期", "人员增删仅限管理员"])
        self.assertEqual(entry["rows"][0]["module"], "用户")
        self.assertTrue(entry["writable"])
        self.assertEqual(entry["rows"][0]["url_state"], "confirmed")
        self.assertEqual(plan["summary"]["rows_url_confirmed"], plan["summary"]["rows"])
        md = case["plan_md"].read_text(encoding="utf-8")
        self.assertIn("只读计划", md.splitlines()[2])
        self.assertIn("`backend--user`", md)

    def test_plan_reports_shared_spec_segments_and_owner(self) -> None:
        case = self.make_case("segments", specs=["frontend--field-profile"])
        # 让 task 也覆盖同一前端规格
        checkpoint = stage.build_checkpoint(stage.TASK_DRAFT, module_id=9002, issue_start=200001)
        target = case["modules_dir"] / "task"
        target.mkdir(parents=True)
        (target / "draft.json").write_text(
            json.dumps(stage.TASK_DRAFT, ensure_ascii=False, indent=2), encoding="utf-8",
            newline="\n")
        (target / "remote.json").write_text(
            json.dumps(checkpoint, ensure_ascii=False, indent=2), encoding="utf-8", newline="\n")
        self.assertEqual(AF.main(self.plan_args(case)), 0)
        plan = self.load_plan(case)
        frontend = plan["specs"]["frontend--field-profile"]
        self.assertEqual(frontend["owner"], "audit", "前端规定由 audit 串行写入")
        epic_rows = [r for r in frontend["rows"] if r["level"] == "Epic"]
        self.assertEqual(len(epic_rows), 2)
        for row in epic_rows:
            self.assertTrue(row["coverage"].endswith(f"（{row['module']} 段）"), row["coverage"])
        backend = plan["specs"]["backend--user"]
        self.assertFalse(backend["rows"][0]["coverage"].endswith("段）"),
                         "独占后端规格不需要分段说明")

    # -- 2. URL 门禁 ------------------------------------------------------- #

    def test_missing_or_unchecked_url_blocks_write(self) -> None:
        case = self.make_case("no-url", defect={"user.story.create": {"detail_url": stage.DELETE}})
        before = case["spec_path"].read_text(encoding="utf-8")
        self.assertEqual(AF.main(self.apply_args(case, "apply", "--spec", "backend--user",
                                                "--owner", "user", "--write")), 1)
        self.assertEqual(case["spec_path"].read_text(encoding="utf-8"), before,
                         "缺确证 URL 时不得改动 SPEC")
        self.assertEqual(AF.main(self.plan_args(case)), 0)
        plan = self.load_plan(case)
        entry = plan["specs"]["backend--user"]
        self.assertFalse(entry["writable"])
        self.assertTrue(any("缺 detail_url" in b for b in entry["blockers"]), entry["blockers"])
        md = case["plan_md"].read_text(encoding="utf-8")
        self.assertIn("未确证（missing_url）", md)
        section = md.split("### `backend--user`")[1].split("### `")[0]
        blocked_line = next(line for line in section.splitlines()
                            if "user.story.create" in line)
        self.assertIn("未确证（missing_url）", blocked_line)
        self.assertNotIn("https://", blocked_line, "未确证的行不得出现真实链接")

    def test_footer_writer_rejects_colliding_detail_id(self) -> None:
        """末段 ID 只是子串（100003 vs 9100003）时必须判 url_id_mismatch 并拒绝写入。"""
        case = self.make_case("collision", defect={
            "user.story.create": {"detail_url": stage.TASK_URL.format(pid=PROJECT, iid=9100003)}})
        before = case["spec_path"].read_text(encoding="utf-8")
        self.assertEqual(AF.main(self.apply_args(case, "apply", "--spec", "backend--user",
                                                "--owner", "user", "--write")), 1)
        self.assertEqual(case["spec_path"].read_text(encoding="utf-8"), before,
                         "碰撞 ID 不得写入关联区")
        self.assertEqual(AF.main(self.plan_args(case)), 0)
        entry = self.load_plan(case)["specs"]["backend--user"]
        self.assertFalse(entry["writable"])
        row = next(r for r in entry["rows"] if r["source_key"] == "user.story.create")
        self.assertEqual(row["url_state"], "url_id_mismatch")
        self.assertEqual(row["url"], "")
        self.assertTrue(any("不一致" in b for b in entry["blockers"]), entry["blockers"])

    def test_unchecked_url_alone_blocks_write(self) -> None:
        case = self.make_case("unchecked", defect={"user.epic": {"detail_url_checked_at": stage.DELETE}})
        self.assertEqual(AF.main(self.apply_args(case, "apply", "--spec", "backend--user",
                                                "--owner", "user", "--write")), 1)
        self.assertEqual(AF.main(self.plan_args(case)), 0)
        plan = self.load_plan(case)
        self.assertEqual(plan["specs"]["backend--user"]["rows"][0]["url_state"], "unchecked_url")

    # -- 3. 写入语义 ------------------------------------------------------- #

    def test_dry_run_then_write_then_idempotent(self) -> None:
        case = self.make_case("write")
        before = case["spec_path"].read_text(encoding="utf-8")
        self.assertEqual(AF.main(self.apply_args(case, "apply", "--spec", "backend--user",
                                                "--owner", "user")), 0)
        self.assertEqual(case["spec_path"].read_text(encoding="utf-8"), before, "dry-run 不得落盘")
        self.assertEqual(AF.main(self.apply_args(case, "apply", "--spec", "backend--user",
                                                "--owner", "user", "--write")), 0)
        after = case["spec_path"].read_text(encoding="utf-8")
        self.assertTrue(after.startswith(before.rstrip() + "\n"), "正文必须逐字节保持在前")
        self.assertEqual(AF.code_fence_spans(before), AF.code_fence_spans(after))
        footer = V.parse_spec_footer(after)
        self.assertTrue(footer["present"])
        self.assertEqual(footer["columns"], V.FOOTER_COLUMNS)
        self.assertEqual(len(footer["rows"]), 4)
        self.assertEqual(len(V.real_footer_matches(after)), 1)
        # 重复执行 = 更新，不追加
        self.assertEqual(AF.main(self.apply_args(case, "apply", "--spec", "backend--user",
                                                "--owner", "user", "--write")), 0)
        again = case["spec_path"].read_text(encoding="utf-8")
        self.assertEqual(again, after)
        self.assertEqual(len(V.real_footer_matches(again)), 1)

    def test_footer_replaces_existing_one_and_keeps_fenced_template(self) -> None:
        case = self.make_case("template", template=True)
        # 先生成一次，再人为改动现有 footer（模拟旧链接），助手应覆盖式更新
        self.assertEqual(AF.main(self.apply_args(case, "apply", "--spec", "backend--user",
                                                "--owner", "user", "--write")), 0)
        first = case["spec_path"].read_text(encoding="utf-8")
        case["spec_path"].write_text(first.replace("/detail/100003", "/detail/999999"),
                                     encoding="utf-8", newline="\n")
        tampered = case["spec_path"].read_text(encoding="utf-8")
        self.assertEqual(AF.main(self.apply_args(case, "apply", "--spec", "backend--user",
                                                "--owner", "user", "--write")), 0)
        fixed = case["spec_path"].read_text(encoding="utf-8")
        self.assertNotIn("/detail/999999", fixed)
        self.assertEqual(len(V.real_footer_matches(fixed)), 1)
        self.assertEqual(AF.code_fence_spans(tampered), AF.code_fence_spans(fixed),
                         "围栏模板必须一字不改")
        self.assertIn("<真实详情 URL>", fixed, "正文里的模板占位仍保留")
        self.assertIn("## 关联区模板（示例）", fixed)

    def test_crlf_body_bytes_preserved_on_append_and_update(self) -> None:
        """Windows 字节保留：CRLF 正文在 append/update 后 bytes 完全一致，footer 也是 CRLF。"""
        case = self.make_case("crlf", template=True)
        lf_text = case["spec_path"].read_text(encoding="utf-8")
        case["spec_path"].write_bytes(lf_text.replace("\n", "\r\n").encode("utf-8"))
        original = case["spec_path"].read_bytes()
        self.assertIn(b"\r\n", original)
        self.assertEqual(original.count(b"\n"), original.count(b"\r\n"),
                         "fixture 自身应全为 CRLF")

        write_args = self.apply_args(case, "apply", "--spec", "backend--user",
                                     "--owner", "user", "--write")
        self.assertEqual(AF.main(write_args), 0)
        after = case["spec_path"].read_bytes()
        self.assertTrue(after.startswith(original), "正文 bytes 必须逐字节保持")
        self.assertEqual(after.count(b"\n"), after.count(b"\r\n"),
                         "不得引入孤立 LF（footer 也必须是 CRLF）")
        appended = after[len(original):]
        self.assertIn("## CodeArts 关联".encode("utf-8"), appended)
        self.assertIn("<真实详情 URL>".encode("utf-8"), after, "围栏模板仍在")
        self.assertEqual(AF.code_fence_spans(original.decode("utf-8")),
                         AF.code_fence_spans(after.decode("utf-8")))

        # 覆盖式更新（现有 footer 的链接被改过）：正文 bytes 仍完全一致
        tampered = after.replace(b"/detail/100003", b"/detail/888888")
        self.assertNotEqual(tampered, after)
        case["spec_path"].write_bytes(tampered)
        self.assertEqual(AF.main(write_args), 0)
        fixed = case["spec_path"].read_bytes()
        self.assertEqual(fixed[:len(original)], original, "更新后正文 bytes 仍逐字节一致")
        self.assertNotIn(b"888888", fixed)
        self.assertEqual(fixed.count(b"\n"), fixed.count(b"\r\n"))

        # 幂等：再跑一次字节不变
        self.assertEqual(AF.main(write_args), 0)
        self.assertEqual(case["spec_path"].read_bytes(), fixed)
        self.assertEqual(len(V.real_footer_matches(fixed.decode("utf-8"))), 1)

    def test_render_prints_without_writing(self) -> None:
        case = self.make_case("render")
        before = case["spec_path"].read_text(encoding="utf-8")
        buffer = io.StringIO()
        with contextlib.redirect_stdout(buffer):
            code = AF.main(self.apply_args(case, "render", "--spec", "backend--user"))
        self.assertEqual(code, 0)
        self.assertEqual(case["spec_path"].read_text(encoding="utf-8"), before)
        self.assertIn(V.FOOTER_SECTION, buffer.getvalue())

    def test_owner_gate(self) -> None:
        case = self.make_case("owner")
        before = case["spec_path"].read_text(encoding="utf-8")
        self.assertEqual(AF.main(self.apply_args(case, "apply", "--spec", "backend--user")), 1,
                         "必须显式声明归属")
        self.assertEqual(AF.main(self.apply_args(case, "apply", "--spec", "backend--user",
                                                "--owner", "common", "--write")), 1)
        self.assertEqual(case["spec_path"].read_text(encoding="utf-8"), before)
        self.assertEqual(AF.main(self.apply_args(case, "apply", "--spec", "backend--user",
                                                "--owner", "audit", "--write")), 1,
                         "前端之外的规格不得由 audit 写")
        self.assertEqual(case["spec_path"].read_text(encoding="utf-8"), before)

    # -- 4. 单元格合法性 --------------------------------------------------- #

    def test_pipe_in_requirement_survives_round_trip(self) -> None:
        case = self.make_case("pipe", pipe_requirement=True)
        self.assertEqual(AF.main(self.apply_args(case, "apply", "--spec", "backend--user",
                                                "--owner", "user", "--write")), 0)
        text = case["spec_path"].read_text(encoding="utf-8")
        footer = V.parse_spec_footer(text)
        self.assertEqual(len(footer["rows"]), 5)
        row = next(r for r in footer["rows"] if "user.story.pipe-title" not in r["raw"]
                   and V.unescape_md_cell(r["coverage"]) == PIPE_REQUIREMENT)
        self.assertEqual(V.unescape_md_cell(row["coverage"]), PIPE_REQUIREMENT)
        pipe_line = next(line for line in text.splitlines() if "user.story.pipe-title" in line
                         or PIPE_REQUIREMENT.replace("|", "\\|") in line)
        self.assertEqual(len(V.split_md_row(pipe_line)), 4, "转义管线不得被当成列分隔符")
        self.assertIn("\\|", pipe_line)

    # -- 5. check 与 --json 输出 ------------------------------------------- #

    def test_check_reports_absent_then_identical_then_differs(self) -> None:
        case = self.make_case("check")
        self.assertEqual(AF.main(self.plan_args(case)), 0)
        self.assertEqual(AF.main(self.apply_args(case, "check", "--spec", "backend--user")), 0)
        plan = self.load_plan(case)
        self.assertTrue(plan["specs"]["backend--user"]["writable"])
        self.assertEqual(AF.main(self.apply_args(case, "apply", "--spec", "backend--user",
                                                "--owner", "user", "--write")), 0)
        self.assertEqual(AF.main(self.apply_args(case, "check", "--spec", "backend--user")), 0)
        text = case["spec_path"].read_text(encoding="utf-8")
        case["spec_path"].write_text(text.replace("/detail/100004", "/detail/111111"),
                                     encoding="utf-8", newline="\n")
        self.assertEqual(AF.main(self.apply_args(case, "check", "--spec", "backend--user")), 1)

    def test_json_stdout_stays_parseable_and_banner_goes_to_stderr(self) -> None:
        case = self.make_case("json", specs=["frontend--field-profile"])
        out, err = io.StringIO(), io.StringIO()
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
            code = AF.main(self.plan_args(case, "--json"))
        self.assertEqual(code, 0)
        payload = json.loads(out.getvalue())
        self.assertEqual(payload["summary"]["specs"], 2)
        self.assertIn("计划已写入", err.getvalue(), "提示必须走 stderr")
        # verify.py 同样回归：--json + --write-report 时 stdout 只有 JSON
        report = case["base"] / "coverage.md"
        out, err = io.StringIO(), io.StringIO()
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
            code = V.main(["--specs-dir", str(case["specs_dir"]), "--modules-dir",
                           str(case["modules_dir"]), "--cache-dir", str(case["cache_dir"]),
                           "--no-manifest", "--json", "--write-report", str(report),
                           "--spec-migrations", str(case["no_migrations"])])
        self.assertEqual(code, 0)
        payload = json.loads(out.getvalue())
        self.assertIn("counts", payload)
        self.assertIn("报告已写入", err.getvalue())
        self.assertTrue(report.is_file())


# -- 缓存证据：显式 --cache-dir 与「缓存缺失不冒充完成」 ------------------ #

    def test_cache_fallback_supplies_checkpoint_evidence(self) -> None:
        case = self.make_case("cache-evidence", specs=["frontend--field-profile"])
        source = case["modules_dir"] / "user"
        target = case["cache_dir"] / "modules" / "user"
        target.parent.mkdir(parents=True, exist_ok=True)
        source.rename(target)          # 仓库 modules 里不再有 user，证据只在缓存
        self.assertEqual(AF.main(self.plan_args(case)), 0)
        plan = self.load_plan(case)
        self.assertEqual(plan["summary"]["specs"], 2)
        self.assertEqual(plan["summary"]["writable"], 2)
        self.assertEqual(len(plan["specs"]["backend--user"]["rows"]), 4)
        self.assertFalse([p for p in plan["problems"] if p.startswith("user:")],
                         "缓存回退后 user 不应再报缺证据：" + str(plan["problems"]))
        self.assertEqual(sorted({c["evidence_source"]
                                 for c in plan["evidence"]["checkpoints"].values()}), ["cache"])
        # 证据里只记仓库相对路径，不再泄露本机绝对路径
        self.assertFalse(plan["evidence"]["cache_dir"].startswith(("E:", "C:", "/")),
                         plan["evidence"]["cache_dir"])
        self.assertIn("cache-evidence", plan["evidence"]["cache_dir"])

    def test_missing_cache_and_modules_reports_no_writable(self) -> None:
        case = self.make_case("no-evidence")
        import shutil
        shutil.rmtree(case["modules_dir"] / "user")
        self.assertEqual(AF.main(self.plan_args(case)), 0)
        plan = self.load_plan(case)
        self.assertEqual(plan["summary"]["writable"], 0)
        self.assertEqual(plan["summary"]["rows"], 0)
        self.assertIn("未实时核验", plan["evidence"]["live_check"])
        self.assertEqual(len(plan["problems"]), 2 * len(V.MODULES),
                         "每个模块的 draft 与 remote 都必须报缺")


# -- 显式迁移映射：计划/写盘都用当前规格名，绝不新建旧名字的 SPEC ------------- #


class SpecMigrationFooterTest(unittest.TestCase):
    """改名后的关联区助手：计划键与写盘目标都归一到当前规格名。

    合成结构：``backend--data-access`` 已改名为 ``standard--backend-data-access``，
    但草稿仍声明旧名、checkpoint 也仍是旧名；映射文件是临时 fixture。
    """

    maxDiff = None
    RENAMED = "standard--backend-data-access"
    LEGACY = "backend--data-access"
    R_BOUNDARY = "数据访问边界"
    R_PASSWORD = "密码的散列转换与持久化集中在一处"

    def setUp(self) -> None:
        RUN_DIR.mkdir(parents=True, exist_ok=True)

    def tearDown(self) -> None:
        problem = stage.remove_run_dir(RUN_DIR)
        if problem:
            self.fail(problem)

    def make_case(self, name: str) -> dict:
        base = RUN_DIR / name
        specs_dir = base / "specs"
        modules_dir = base / "modules"
        spec_text = ("# " + self.RENAMED + " Specification（fixture）\n\n## Requirements\n\n"
                     f"### Requirement: {self.R_BOUNDARY}\n系统 SHALL 约束边界。\n\n"
                     f"### Requirement: {self.R_PASSWORD}\n系统 SHALL 集中处理密码散列。\n")
        (specs_dir / self.RENAMED).mkdir(parents=True)
        (specs_dir / self.RENAMED / "spec.md").write_text(spec_text, encoding="utf-8",
                                                          newline="\n")
        module_draft = stage.draft("common", "公共能力", [self.LEGACY], {
            "key": "common.epic", "name": "公共能力", "summary": "非业务后端规格的远端承载",
            "features": [
                {"key": "common.feature.data", "name": "数据访问", "summary": "数据访问",
                 "stories": [
                     stage.story("common.story.boundary", "数据访问边界",
                                 [(self.LEGACY, [self.R_BOUNDARY])]),
                     stage.story("common.story.password", "密码散列集中处理",
                                 [(self.LEGACY, [self.R_PASSWORD])]),
                 ]},
            ],
        })
        folder = modules_dir / "common"
        folder.mkdir(parents=True)
        (folder / "draft.json").write_text(json.dumps(module_draft, ensure_ascii=False, indent=2),
                                           encoding="utf-8", newline="\n")
        (folder / "remote.json").write_text(
            json.dumps(stage.build_checkpoint(module_draft, module_id=9002, issue_start=200001),
                       ensure_ascii=False, indent=2), encoding="utf-8", newline="\n")
        migrations = base / "spec-migrations.json"
        migrations.write_text(json.dumps({
            "schema_version": 1,
            "spec_aliases": {self.LEGACY: self.RENAMED},
            "requirement_aliases": [],
        }, ensure_ascii=False), encoding="utf-8", newline="\n")
        return {"base": base, "specs_dir": specs_dir, "modules_dir": modules_dir,
                "cache_dir": base / "empty-cache", "migrations": migrations,
                "no_migrations": base / "_no_migrations.json",
                "plan_json": base / "plan.json", "plan_md": base / "plan.md",
                "spec_path": specs_dir / self.RENAMED / "spec.md"}

    def args(self, case: dict, migrations: bool, *extra: str) -> list[str]:
        return ["--specs-dir", str(case["specs_dir"]), "--modules-dir", str(case["modules_dir"]),
                "--cache-dir", str(case["cache_dir"]),
                "--spec-migrations", str(case["migrations"] if migrations
                                         else case["no_migrations"]), *extra]

    def test_plan_and_write_use_the_current_spec_name(self) -> None:
        case = self.make_case("migrate-plan")
        args = ["plan", *self.args(case, True),
                "--plan-json", str(case["plan_json"]), "--plan-md", str(case["plan_md"])]
        self.assertEqual(AF.main(args), 0)
        plan = json.loads(case["plan_json"].read_text(encoding="utf-8"))
        self.assertNotIn(self.LEGACY, plan["specs"], "计划键必须是当前规格名")
        entry = plan["specs"][self.RENAMED]
        self.assertEqual(entry["owner"], "common")
        self.assertEqual(entry["legacy_specs"], [self.LEGACY])
        self.assertEqual(entry["requirements"], [self.R_BOUNDARY, self.R_PASSWORD])
        self.assertEqual(entry["uncovered_requirements"], [])
        self.assertEqual([r["source_key"] for r in entry["rows"]],
                         ["common.epic", "common.feature.data", "common.story.boundary",
                          "common.story.password"])
        self.assertTrue(entry["writable"])
        md = case["plan_md"].read_text(encoding="utf-8")
        self.assertIn("仅离线历史兼容", md)
        self.assertIn(self.LEGACY, md)

        # dry-run 不落盘；显式 --write 才写当前规格
        before = case["spec_path"].read_text(encoding="utf-8")
        self.assertEqual(AF.main(["apply", *self.args(case, True), "--spec", self.RENAMED,
                                  "--owner", "common"]), 0)
        self.assertEqual(case["spec_path"].read_text(encoding="utf-8"), before)
        self.assertEqual(AF.main(["apply", *self.args(case, True), "--spec", self.RENAMED,
                                  "--owner", "common", "--write"]), 0)
        written = case["spec_path"].read_text(encoding="utf-8")
        self.assertTrue(written.startswith(before.rstrip() + "\n"))
        self.assertEqual(V.parse_spec_footer(written)["present"], True)
        self.assertFalse((case["specs_dir"] / self.LEGACY).exists(),
                         "绝不为旧规格名新建幻影 SPEC")
        self.assertEqual(AF.main(["check", *self.args(case, True), "--spec", self.RENAMED]), 0)

    def test_legacy_spec_name_is_never_created(self) -> None:
        """没有映射时旧名仍是旧名：助手只出计划，传旧名不得新建 SPEC（fail-closed）。"""
        case = self.make_case("migrate-legacy")
        args = ["plan", *self.args(case, False),
                "--plan-json", str(case["plan_json"]), "--plan-md", str(case["plan_md"])]
        self.assertEqual(AF.main(args), 0)
        plan = json.loads(case["plan_json"].read_text(encoding="utf-8"))
        self.assertIn(self.LEGACY, plan["specs"])
        self.assertEqual(plan["specs"][self.LEGACY]["requirements"], [],
                         "当前目录里没有这个规格：计划如实为空")
        self.assertNotIn(self.RENAMED, plan["specs"])
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            code = AF.main(["apply", *self.args(case, False), "--spec", self.LEGACY,
                            "--owner", "common", "--write", "--json"])
        self.assertEqual(code, 1)
        self.assertEqual(json.loads(out.getvalue())["results"][0]["state"], "spec_missing")
        self.assertFalse((case["specs_dir"] / self.LEGACY).exists(),
                         "写盘目标必须是真实存在的当前 SPEC，绝不新建旧名字的文件")

    def test_broken_mapping_file_fails_closed(self) -> None:
        case = self.make_case("migrate-broken")
        case["migrations"].write_text('{"schema_version": 9}', encoding="utf-8", newline="\n")
        code = AF.main(["plan", *self.args(case, True),
                        "--plan-json", str(case["plan_json"]), "--plan-md", str(case["plan_md"])])
        self.assertEqual(code, 1, "结构非法的迁移映射不得当作成功")
        plan = json.loads(case["plan_json"].read_text(encoding="utf-8"))
        self.assertTrue(plan["migration_problems"])
        self.assertIn("schema_version", plan["migration_problems"][0])
        self.assertFalse((case["specs_dir"] / self.LEGACY).exists())


if __name__ == "__main__":
    unittest.main(verbosity=2)
