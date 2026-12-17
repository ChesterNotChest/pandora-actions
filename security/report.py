#!/usr/bin/env python3
"""汇总安全测试证据并生成 security/security-report.md（仅标准库）。"""
from __future__ import annotations

import json
import os
import platform
import re
import subprocess
import sys
import xml.etree.ElementTree as ET
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
REPORTS = ROOT / "pandora_server" / "target" / "surefire-reports"
PLAN = ROOT / "openspec" / "changes" / "add-security-tests" / "Pandora后端安全测试方案.md"
TEST_PLAN = ROOT / "openspec" / "changes" / "add-security-tests" / "test-plan.md"
OUTPUT = ROOT / "security" / "security-report.md"
SQLMAP_SUMMARY = ROOT / "security" / "evidence" / "sqlmap" / "summary.json"
STATIC = ROOT / "security" / "check_sql_review.py"

TEST_CLASSES = [
    "com.pandora.server.tests.SecurityTest.SecurityAuthTest",
    "com.pandora.server.tests.SecurityTest.SecurityAccessTest",
    "com.pandora.server.tests.SecurityTest.SecuritySqlInjectionTest",
    "com.pandora.server.tests.SecurityTest.SecurityFileTest",
]


def parse_test_plan():
    """从已批准的 test-plan 解析 编号 -> (类::方法 或命令列表)。"""
    text = TEST_PLAN.read_text(encoding="utf-8")
    mapping = {}
    pending = []
    for line in text.splitlines():
        loc = re.search(r"-\s*\[[ X]\]\s*(.+)$", line)
        if loc:
            pending.append(loc.group(1).strip())
            continue
        m = re.search(r"Assertion scope:\s*(AUTH|ACL|SQL|FILE)-(\d+)", line)
        if m:
            current = f"{m.group(1)}-{m.group(2)}"
            mapping[current] = {"locators": pending}
            pending = []
    return mapping


def plan_case_titles():
    """从归档方案读取用例标题/预期摘要用于报告展示。"""
    if not PLAN.exists():
        return {}
    titles = {}
    for line in PLAN.read_text(encoding="utf-8").splitlines():
        m = re.match(r"\|\s*((?:AUTH|ACL|SQL|FILE)-\d+)\s*\|([^|]*)\|([^|]*)\|", line)
        if m:
            titles[m.group(1)] = (m.group(2).strip(), m.group(3).strip())
    return titles


def parse_surefire():
    results = {}
    for cls in TEST_CLASSES:
        xml = REPORTS / f"TEST-{cls}.xml"
        if not xml.exists():
            continue
        try:
            root = ET.parse(xml).getroot()
        except ET.ParseError as exc:
            raise RuntimeError(f"无法解析 {xml.name}: {exc}") from exc
        for tc in root.findall("testcase"):
            name = tc.attrib.get("name", "")
            # 去掉方法名参数化后缀，保留方法名
            base = name.split("(")[0]
            status = "PASS"
            detail = ""
            failure = tc.find("failure")
            error = tc.find("error")
            skipped = tc.find("skipped")
            if failure is not None:
                status = "FAIL"
                detail = (failure.attrib.get("message") or failure.text or "").strip()
            elif error is not None:
                status = "FAIL"
                detail = (error.attrib.get("message") or error.text or "").strip()
            elif skipped is not None:
                status = "SKIP"
                detail = skipped.attrib.get("message") or "skipped"
            results[f"{cls.rsplit('.', 1)[-1]}::{base}"] = {
                "status": status,
                "detail": detail,
                "time": tc.attrib.get("time", ""),
                "class": cls,
                "method": base,
                "report": str(xml.relative_to(ROOT)),
            }
    return results


def run_static():
    proc = subprocess.run(
        [sys.executable, str(STATIC)],
        cwd=str(ROOT), capture_output=True, text=True, encoding="utf-8", errors="replace"
    )
    out = (proc.stdout + proc.stderr).strip()
    return {"exit": proc.returncode, "output": out}


def read_sqlmap():
    if not SQLMAP_SUMMARY.exists():
        return {
            "status": "BLOCKED",
            "reason": "缺少 security/evidence/sqlmap/summary.json（尚未运行或工具/目标阻塞）",
            "detail": "",
        }
    try:
        data = json.loads(SQLMAP_SUMMARY.read_text(encoding="utf-8"))
    except Exception as exc:  # noqa: BLE001
        return {"status": "BLOCKED", "reason": f"sqlmap summary 解析失败: {exc}", "detail": ""}
    exit_code = data.get("exitCode", data.get("exit_code", 2))
    if exit_code == 0:
        status = "PASS"
    elif exit_code == 1:
        status = "FAIL"
    else:
        status = "BLOCKED"
    reason = data.get("reason") or data.get("message") or data.get("status") or ""
    return {"status": status, "reason": str(reason), "detail": "", "raw": data}


def sanitize(text, limit=320):
    text = re.sub(r"(?i)(Bearer\s+)[A-Za-z0-9._~+/=-]+", r"\1<redacted>", text or "")
    text = re.sub(r"(?i)(password['\"\s:=]+)[^'\"\s,}]+", r"\1<redacted>", text)
    text = re.sub(r'"uploadReceipt"\s*:\s*"[^"]*"', '"uploadReceipt":"<redacted>"', text)
    text = re.sub(r'"([A-Za-z0-9_./|=-]{24,})"', '"<redacted>"', text)
    text = text.replace("\r", " ").replace("\n", " ")
    return text[:limit] + ("…" if len(text) > limit else "")


def command_output(cmd):
    try:
        proc = subprocess.run(cmd, cwd=str(ROOT), capture_output=True, text=True,
                              encoding="utf-8", errors="replace", timeout=20)
        combined = (proc.stdout or "") + "\n" + (proc.stderr or "")
        for line in combined.splitlines():
            if line.strip():
                return line.strip()
        return ""
    except Exception:  # noqa: BLE001
        return ""


def worktree_dirty():
    try:
        proc = subprocess.run(
            ["git", "status", "--porcelain", "--",
             "pandora_server/src/com/pandora/server/tests/SecurityTest",
             "security", "openspec/changes/add-security-tests"],
            cwd=str(ROOT), capture_output=True, text=True, encoding="utf-8",
            errors="replace", timeout=20)
        return bool(proc.stdout.strip())
    except Exception:  # noqa: BLE001
        return False


def status_label(status):
    return {"PASS": "通过", "FAIL": "失败", "SKIP": "跳过", "BLOCKED": "阻塞", "MISSING": "缺少证据"}.get(status, status)


def main():
    mapping = parse_test_plan()
    titles = plan_case_titles()
    results = parse_surefire()
    static = run_static()
    sqlmap = read_sqlmap()

    case_ids = sorted(mapping, key=lambda x: ({"AUTH": 0, "ACL": 1, "SQL": 2, "FILE": 3}[x.split("-")[0]], int(x.split("-")[1])))
    if not case_ids:
        print("未从 test-plan 解析到任何用例", file=sys.stderr)
        return 1

    rows = []
    failures = []
    blocked = []
    missing = []
    for cid in case_ids:
        info = mapping[cid]
        is_sqlmap = any("run-security.sh sqlmap" in loc for loc in info["locators"])
        method_locs = [loc for loc in info["locators"] if "::" in loc]
        static_needed = any("run-security.sh static" in loc for loc in info["locators"])
        if is_sqlmap:
            status = sqlmap["status"]
            locator = "bash security/run-security.sh sqlmap"
            note = sqlmap.get("reason", "")
            if status == "BLOCKED":
                blocked.append((cid, note))
        else:
            status = "PASS"
            notes = []
            locators = []
            for loc in method_locs:
                class_part, method = loc.rsplit("::", 1)
                class_file = class_part.replace("\\", "/").rsplit("/", 1)[-1]
                cls_name = class_file.rsplit(".", 1)[0]
                key = f"{cls_name}::{method}"
                res = results.get(key)
                locators.append(loc)
                if res is None:
                    status = "MISSING"
                    notes.append(f"缺少 Surefire 结果: {key}")
                    missing.append((cid, key))
                elif res["status"] == "FAIL":
                    if status != "MISSING":
                        status = "FAIL"
                    notes.append(f"{key} 失败: {sanitize(res['detail'])}")
                elif res["status"] == "SKIP":
                    if status == "PASS":
                        status = "SKIP"
                    notes.append(f"{key} 跳过: {sanitize(res['detail'])}")
            if static_needed and status == "PASS":
                locators.append("bash security/run-security.sh static (exit=%d)" % static["exit"])
                if static["exit"] != 0:
                    status = "FAIL"
                    notes.append("静态 SQL 审查失败: " + sanitize(static["output"]))
            locator = "; ".join(locators) if locators else "; ".join(info["locators"])
            note = "; ".join(notes)
            if status == "FAIL":
                failures.append((cid, note))
        title = titles.get(cid, ("", ""))[0]
        rows.append((cid, title, status, locator, note))

    commit = command_output(["git", "rev-parse", "--short", "HEAD"]) or "unknown"
    java_version = command_output(["java", "-version"]) or os.environ.get("JAVA_VERSION", "unknown")
    lines = [
        "# Pandora 后端安全测试报告",
        "",
        f"- 执行日期（UTC）：{datetime.now(timezone.utc).isoformat(timespec='seconds')}",
        f"- 当前提交：`{commit}`；工作树：{'含未提交修改（本报告基于当前测试资产与脚本工作树生成）' if worktree_dirty() else '干净'}；基线对照：`a2b3bbcd`（安全规划基线）",
        f"- 环境：{platform.system()} {platform.release()}；JDK：{java_version}；Python：{platform.python_version()}",
        f"- 测试库配置：DB_HOST={os.environ.get('DB_HOST', '未设置')}，DB_PORT={os.environ.get('DB_PORT', '未设置')}，"
        f"TEST_DB_NAME={os.environ.get('TEST_DB_NAME', os.environ.get('DB_NAME', '未设置'))}（隔离 pandora_test* 库）",
        "- 执行命令：`PANDORA_MYSQL_TEST=true bash security/run-security.sh suite`、`bash security/run-security.sh static`、"
        "`bash security/run-security.sh sqlmap`、`bash security/run-security.sh report`",
        f"- 测试方案：`openspec/changes/add-security-tests/Pandora后端安全测试方案.md`（56 条）",
        f"- 测试计划：`openspec/changes/add-security-tests/test-plan.md`",
        f"- 静态 SQL 审查：exit={static['exit']}；结果：`{sanitize(static['output'], 200)}`",
        f"- SQL-09 只读扫描：{sqlmap['status']}；说明：`{sanitize(sqlmap.get('reason', ''), 200)}`",
        f"- 用例总数：{len(rows)}；通过：{sum(1 for r in rows if r[2] == 'PASS')}；"
        f"失败：{sum(1 for r in rows if r[2] == 'FAIL')}；"
        f"跳过：{sum(1 for r in rows if r[2] == 'SKIP')}；"
        f"缺少证据：{sum(1 for r in rows if r[2] == 'MISSING')}；"
        f"阻塞：{sum(1 for r in rows if r[2] == 'BLOCKED')}",
        "",
        "## 用例结果",
        "",
        "| 用例 | 测试名/命令 | 状态 | 证据与说明 |",
        "| --- | --- | --- | --- |",
    ]
    for cid, title, status, locator, note in rows:
        label = f"{cid} {title}".strip() if title else cid
        cell = sanitize(note, 400) or ("断言通过" if status == "PASS" else "")
        lines.append(f"| {label} | `{sanitize(locator, 240)}` | {status_label(status)} | {cell.replace('|', '/')} |")
    lines += ["", "## 失败项与阻塞项说明", ""]
    if failures:
        for cid, note in failures:
            lines.append(f"- **{cid} 失败**：{sanitize(note, 500)}")
    else:
        lines.append("- 无失败项。")
    if blocked:
        for cid, note in blocked:
            lines.append(f"- **{cid} 阻塞**：{sanitize(note, 500)}")
    if missing:
        for cid, key in missing:
            lines.append(f"- **{cid} 缺少证据**：未找到 `{key}` 的 Surefire 结果，复现：`bash security/run-security.sh suite`")
    if not failures and not blocked and not missing:
        lines.append("- 无阻塞项。")
    lines += [
        "",
        "## 证据位置与复测方式",
        "",
        "- Surefire 明细：`pandora_server/target/surefire-reports/TEST-com.pandora.server.tests.SecurityTest.*.xml`",
        "- 静态审查：`bash security/run-security.sh static`（`security/sql-review.json`、`security/check_sql_review.py`）",
        "- 只读扫描：`bash security/run-security.sh sqlmap`（脱敏摘要 `security/evidence/sqlmap/summary.json` / `summary.md`，脱敏日志 `security/evidence/sqlmap/sqlmap-*.txt`）",
        "- 复测：`PANDORA_MYSQL_TEST=true bash security/run-security.sh suite`，再执行 `bash security/run-security.sh report`",
        "- 所有载荷均为合成测试数据；报告与证据不包含真实令牌、口令或生产数据。",
        "",
    ]
    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    OUTPUT.write_text("\n".join(lines), encoding="utf-8")
    print(f"wrote {OUTPUT.relative_to(ROOT)} ({len(rows)} cases: "
          f"{sum(1 for r in rows if r[2] == 'PASS')} pass, {sum(1 for r in rows if r[2] == 'FAIL')} fail, "
          f"{sum(1 for r in rows if r[2] == 'BLOCKED')} blocked, {sum(1 for r in rows if r[2] == 'MISSING')} missing)")
    if not results:
        return 1
    if missing:
        return 1
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except Exception as exc:  # noqa: BLE001
        print(f"report failed: {exc}", file=sys.stderr)
        sys.exit(1)
