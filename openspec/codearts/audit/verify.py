#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""CodeArts 初始化跨模块验收器（公共能力协作代理：跨模块验收）。

只用 Python 标准库。核验对象是**真实当前草稿**，不写镜像实现测试：

* draft 阶段（当前）：``modules/<key>/draft.json`` 的结构、key 唯一性、
  dependencies 合法性、来源 Requirement 精确存在、主规格 Requirement 覆盖、
  业务表一对一、前端多模块分段与重复行为人工审核、pending_questions 对应
  当前 ``QUESTIONS.md`` 编号。
* remote 阶段（可选）：仅当 ``modules/<key>/remote.json`` **真实存在**时，按
  ``scripts/codearts_req.py`` 中实际存在的落盘格式（``Checkpoint`` 字段、
  ``validate_detail_url``）做证据驱动的核对。不猜测该文件的最终 schema；
  形状无法与支持脚本对应时不判定通过/失败，只报人工确认。

判定分级
--------
``FAIL``    结构错误、假 source（规格或 Requirement 不存在）、业务主规格漏
            Requirement、QUESTIONS 编号不存在等硬错误（退出码 1）。
``REVIEW``  允许但须由父代理/人工判断：前端多模块分段中的相同行为重复 Story、
            跨模块引用同一后端 Requirement、声明来源与实际来源不一致等。
``PENDING`` 尚未生成或尚未录入：缺模块草稿、缺 remote.json。不当作已完成，
            也不算失败。
``INFO``    观察值（如前端分段共享同一 Requirement 的分工明细）。

用法::

    python openspec/codearts/audit/verify.py                  # 文本报告
    python openspec/codearts/audit/verify.py --json           # 机器可读
    python openspec/codearts/audit/verify.py --markdown       # Markdown
    python openspec/codearts/audit/verify.py --write-report openspec/codearts/audit/coverage.md
    python openspec/codearts/audit/verify.py --modules-dir <临时目录>   # 故障注入探测
"""

from __future__ import annotations

import argparse
import difflib
import hashlib
import importlib.util
import json
import re
import sys
from dataclasses import dataclass, field
from datetime import datetime
from pathlib import Path
from typing import Any, Optional

# --------------------------------------------------------------------------- #
# 路径
# --------------------------------------------------------------------------- #

HERE = Path(__file__).resolve().parent          # openspec/codearts/audit
CODEARTS_DIR = HERE.parent                      # openspec/codearts
OPENSPEC_DIR = CODEARTS_DIR.parent              # openspec
REPO_ROOT = OPENSPEC_DIR.parent                 # 仓库根
DEFAULT_SPECS_DIR = OPENSPEC_DIR / "specs"
DEFAULT_MODULES_DIR = CODEARTS_DIR / "modules"
QUESTIONS_PATH = REPO_ROOT / "QUESTIONS.md"
SUPPORT_SCRIPT = CODEARTS_DIR / "scripts" / "codearts_req.py"
PROJECT_ID = "63a38a7675b34b5a8dfec42659837fe6"  # README 记录的项目 ID

# --------------------------------------------------------------------------- #
# 模块登记（README「模块与责任」＋本轮公共协作分工）
# --------------------------------------------------------------------------- #

MODULES: list[dict[str, Any]] = [
    dict(key="user", name="用户", table="用户", primary="backend--user",
         frontend=["frontend--admin-personnel", "frontend--field-profile",
                   "frontend--admin-organization"]),
    dict(key="task", name="任务", table="任务", primary="backend--task",
         frontend=["frontend--admin-home", "frontend--admin-task", "frontend--field-task",
                   "frontend--field-task-detail", "frontend--field-calendar",
                   "frontend--field-home"]),
    dict(key="journal", name="日志", table="日志", primary="backend--journal",
         frontend=["frontend--field-journal", "frontend--field-home"]),
    dict(key="goal", name="目标", table="目标", primary="backend--goal",
         frontend=["frontend--field-home"]),
    dict(key="task-user", name="任务—用户关系", table="任务—用户关系", primary="backend--task-user",
         frontend=["frontend--field-home", "frontend--field-task",
                   "frontend--field-task-detail"]),
    dict(key="department", name="部门", table="部门", primary="backend--department",
         frontend=["frontend--admin-organization"]),
    dict(key="user-department", name="用户—部门关系", table="用户—部门关系",
         primary="backend--user-department", frontend=["frontend--admin-organization"]),
    dict(key="team", name="团队", table="团队", primary="backend--team",
         frontend=["frontend--admin-organization"]),
    dict(key="user-team", name="用户—团队关系", table="用户—团队关系", primary="backend--user-team",
         frontend=["frontend--admin-organization"]),
    dict(key="role-permission", name="职位—权限实体关系", table="职位—权限实体关系",
         primary="backend--role-permission", frontend=["frontend--admin-shell"]),
    dict(key="ai-report", name="AI 分析报告", table="AI 分析报告", primary="backend--ai-report",
         frontend=["frontend--field-ai"]),
    dict(key="common", name="公共能力（非业务表）", table=None, primary=None,
         frontend=["frontend--admin-shell", "frontend--field-home",
                   "frontend--field-navigation", "frontend--design-language",
                   "frontend--client-entrypoints", "frontend--admin-system"],
         nonbiz=["backend--api-contract", "backend--data-access",
                 "backend--data-model-common", "backend--server-foundation",
                 "backend--transport-security", "backend--containerized-deployment",
                 "backend--admin-web-hosting"]),
]

MODULE_BY_KEY = {m["key"]: m for m in MODULES}
MODULE_KEYS = set(MODULE_BY_KEY)
BUSINESS_PRIMARY = {m["primary"]: m["key"] for m in MODULES if m.get("primary")}
NONBIZ_SPECS = {s: "common" for s in MODULE_BY_KEY["common"]["nonbiz"]}

#: 前端规格的分段归属（来自 README 与主代理本轮分工；仅用于归因与人工审核提示）
FRONTEND_SEGMENT_OWNERS: dict[str, list[str]] = {
    "frontend--admin-home": ["task"],
    "frontend--admin-shell": ["role-permission", "common"],
    "frontend--admin-organization": ["user", "department", "user-department",
                                     "team", "user-team"],
    "frontend--admin-personnel": ["user"],
    "frontend--admin-task": ["task"],
    "frontend--admin-system": ["common"],
    "frontend--field-ai": ["ai-report"],
    "frontend--field-calendar": ["task"],
    "frontend--field-home": ["goal", "task", "task-user", "journal", "common"],
    "frontend--field-journal": ["journal"],
    "frontend--field-navigation": ["common"],
    "frontend--field-profile": ["user"],
    "frontend--field-task": ["task", "task-user"],
    "frontend--field-task-detail": ["task", "task-user"],
    "frontend--design-language": ["common"],
    "frontend--client-entrypoints": ["common"],
}

#: 硬性可疑文本：只有真正可能意味着「真实值缺失/夹带链接凭据」才升级为 REVIEW
REVIEW_TEXT_PATTERNS = [
    (re.compile(r"<\s*>"), "空尖括号占位"),
    (re.compile(r"<\s*(项目名称|项目\s*ID|需求项\s*ID|模块名称|标题|编号|URL)\s*>"), "模板占位词"),
    (re.compile(r"https?://[^\s]*codearts[^\s]*", re.IGNORECASE), "疑似 CodeArts 链接"),
    (re.compile(r"(?i)(access_token|secret|x-auth-token)\s*[=:]"), "疑似凭据字样"),
]

#: 观察级：模式记法（形如 `<前缀>--<名称>`）与规则正文里的「占位」措辞属正常写作
INFO_TEXT_PATTERNS = [
    (re.compile(r"<[^<>\n]{1,48}>"), "尖括号为模式记法或示例值"),
    (re.compile(r"\bTBD\b|\bTODO\b", re.IGNORECASE), "TBD/TODO 字样"),
    (re.compile(r"待填|待补|占位"), "占位措辞（多为规则正文）"),
    (re.compile(r"https?://"), "草稿含 URL 字样（须确认不是需求项链接）"),
]

SEVERITY_ORDER = {"FAIL": 0, "REVIEW": 1, "PENDING": 2, "INFO": 3}
QUESTION_RE = re.compile(r"^####\s+(Q-\d+)\s*(.*)$", re.MULTILINE)


# --------------------------------------------------------------------------- #
# 结果容器
# --------------------------------------------------------------------------- #


@dataclass
class Issue:
    severity: str
    code: str
    module: str
    message: str
    evidence: str = ""


@dataclass
class Audit:
    specs: dict[str, dict] = field(default_factory=dict)
    drafts: dict[str, dict] = field(default_factory=dict)
    questions: dict[str, dict] = field(default_factory=dict)
    question_total: Optional[int] = None
    coverage: dict[str, dict[str, list[tuple[str, str]]]] = field(default_factory=dict)
    issues: list[Issue] = field(default_factory=list)
    remote: dict[str, Any] = field(default_factory=dict)
    started_at: str = ""
    auxiliary_probes: list[str] = field(default_factory=list)

    def add(self, severity: str, code: str, module: str, message: str, evidence: str = "") -> None:
        self.issues.append(Issue(severity, code, module, message, evidence))

    def by_severity(self, severity: str) -> list[Issue]:
        return [i for i in self.issues if i.severity == severity]


# --------------------------------------------------------------------------- #
# 读取：规格、QUESTIONS、草稿
# --------------------------------------------------------------------------- #


def _sha256_prefix(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()[:16]


def _mtime(path: Path) -> str:
    return datetime.fromtimestamp(path.stat().st_mtime).astimezone().strftime("%Y-%m-%d %H:%M:%S")


def load_specs(specs_dir: Path, audit: Audit, problems: list[str]) -> None:
    if not specs_dir.is_dir():
        problems.append(f"规格目录不存在：{specs_dir}")
        return
    for spec_dir in sorted(p for p in specs_dir.iterdir() if p.is_dir()):
        spec_file = spec_dir / "spec.md"
        if not spec_file.is_file():
            continue
        text = spec_file.read_text(encoding="utf-8")
        requirements: list[dict[str, Any]] = []
        current: Optional[dict[str, Any]] = None
        for lineno, line in enumerate(text.splitlines(), 1):
            req = re.match(r"^###\s+Requirement\s*[:：]\s*(.+?)\s*$", line)
            if req:
                current = {"title": req.group(1), "line": lineno, "scenarios": 0}
                requirements.append(current)
                continue
            if current is not None and re.match(r"^####\s+Scenario", line):
                current["scenarios"] += 1
        audit.specs[spec_dir.name] = {
            "path": spec_file,
            "requirements": requirements,
            "titles": [r["title"] for r in requirements],
            "sha256": _sha256_prefix(spec_file),
            "mtime": _mtime(spec_file),
            "category": spec_category(spec_dir.name),
        }


def spec_category(spec: str) -> str:
    if spec in BUSINESS_PRIMARY:
        return "业务表后端"
    if spec in NONBIZ_SPECS:
        return "非业务后端"
    if spec.startswith("frontend--"):
        return "前端页面"
    if spec.startswith("standard--"):
        return "标准"
    if spec.startswith("procedure--"):
        return "流程"
    if spec.startswith("backend--"):
        return "未登记后端"
    return "未登记"


def load_questions(path: Path, audit: Audit, problems: list[str]) -> None:
    if not path.is_file():
        problems.append(f"QUESTIONS.md 不存在：{path}")
        return
    text = path.read_text(encoding="utf-8")
    blocks = list(QUESTION_RE.finditer(text))
    for index, match in enumerate(blocks):
        start = match.end()
        end = blocks[index + 1].start() if index + 1 < len(blocks) else len(text)
        body = text[start:end]
        state = "未标注"
        for marker in ("待答复", "实现中暂定", "搁置"):
            if marker in body:
                state = marker
                break
        audit.questions[match.group(1)] = {
            "title": match.group(2).strip(),
            "state": state,
            "line": text[: match.start()].count("\n") + 1,
        }
    total = re.search(r"\|\s*\|\s*\*\*合计\*\*\s*\|\s*\*\*(\d+)\*\*\s*\|", text)
    if total:
        audit.question_total = int(total.group(1))


def story_key_prefix_ok(key: str, module_key: str, level: str) -> bool:
    return key.startswith(f"{module_key}.{level}.")


def load_drafts(modules_dir: Path, audit: Audit, problems: list[str]) -> None:
    if not modules_dir.is_dir():
        problems.append(f"模块目录不存在：{modules_dir}")
        return
    dir_keys = sorted(p.name for p in modules_dir.iterdir() if p.is_dir())
    for key in dir_keys:
        if key not in MODULE_KEYS:
            audit.add("REVIEW", "unknown_module_dir", key, "模块目录不在登记表中，归属需人工确认")
    for key in [m["key"] for m in MODULES]:
        record: dict[str, Any] = {
            "module_key": key, "dir_key": key, "exists": False, "parse_ok": False,
            "error": "", "json": None, "path": modules_dir / key / "draft.json",
            "sha256": "", "mtime": "", "declared_specs": [], "source_specs": {},
            "story_keys": [], "feature_keys": [], "epic_key": "",
            "pending": [], "pending_story_level": [],
            "dep_missing_labels": {},
            "features": 0, "stories": 0, "acceptance": 0,
            "covered": {}, "uncovered": {},
        }
        if key not in dir_keys:
            audit.drafts[key] = record
            continue
        source_exists = (modules_dir / key / "review.md").is_file()
        draft_path = record["path"]
        if not draft_path.is_file():
            audit.drafts[key] = record
            audit.add("PENDING", "module_draft_missing", key,
                      "模块目录存在但没有 draft.json（未生成稿）",
                      evidence=f"{draft_path} 不存在；review.md {'存在' if source_exists else '不存在'}")
            continue
        record["exists"] = True
        record["sha256"] = _sha256_prefix(draft_path)
        record["mtime"] = _mtime(draft_path)
        try:
            data = json.loads(draft_path.read_text(encoding="utf-8"))
        except json.JSONDecodeError as exc:
            record["error"] = str(exc)
            audit.drafts[key] = record
            audit.add("FAIL", "draft_json_invalid", key, f"draft.json 不是合法 JSON：{exc}")
            continue
        except OSError as exc:
            record["error"] = str(exc)
            audit.drafts[key] = record
            audit.add("FAIL", "draft_read_error", key, f"draft.json 读取失败：{exc}")
            continue
        if not isinstance(data, dict):
            record["error"] = "顶层不是对象"
            audit.drafts[key] = record
            audit.add("FAIL", "draft_not_object", key, "draft.json 顶层必须是 JSON 对象")
            continue
        record["parse_ok"] = True
        record["json"] = data
        audit.drafts[key] = record


# --------------------------------------------------------------------------- #
# 结构核验
# --------------------------------------------------------------------------- #


def check_module_structure(audit: Audit, key: str) -> None:
    record = audit.drafts[key]
    if not record["parse_ok"]:
        return
    data = record["json"]
    declared = data.get("specs")
    module_key = data.get("module_key")
    record["declared_specs"] = list(declared) if isinstance(declared, list) else []

    if data.get("schema_version") != 1:
        audit.add("FAIL", "schema_version", key,
                  f"schema_version 必须是 1，实际 {data.get('schema_version')!r}")
    if not isinstance(module_key, str) or not module_key:
        audit.add("FAIL", "module_key_missing", key, "module_key 缺失或非字符串")
    elif module_key != key:
        audit.add("FAIL", "module_key_mismatch", key,
                  f"module_key={module_key!r} 与目录 {key!r} 不一致")
    elif module_key not in MODULE_KEYS:
        audit.add("FAIL", "module_not_registered", key, f"module_key={module_key!r} 不在 12 模块登记表")
    if not isinstance(data.get("module_name"), str) or not data.get("module_name", "").strip():
        audit.add("FAIL", "module_name_missing", key, "module_name 缺失或为空")

    # specs 声明
    if not isinstance(declared, list) or not declared:
        audit.add("FAIL", "specs_declared_missing", key, "specs 声明缺失或为空")
    else:
        for spec in declared:
            if not isinstance(spec, str) or spec not in audit.specs:
                audit.add("FAIL", "spec_missing", key,
                          f"specs 声明的规格不存在：{spec!r}（假 source）")

    # dependencies
    deps = data.get("dependencies")
    if deps is None:
        audit.add("FAIL", "dependencies_missing", key, "dependencies 字段缺失")
    elif not isinstance(deps, list):
        audit.add("FAIL", "dependencies_type", key, "dependencies 必须是数组")
    else:
        for dep in deps:
            if not isinstance(dep, str) or dep not in MODULE_KEYS:
                audit.add("FAIL", "dependency_unknown", key, f"dependencies 含未登记模块：{dep!r}")
            elif dep == key:
                audit.add("FAIL", "dependency_self", key, "dependencies 不能包含自身")
            elif not audit.drafts.get(dep, {}).get("parse_ok"):
                audit.add("PENDING", "dependency_draft_missing", key,
                          f"依赖模块 {dep} 的草稿尚未生成/不可用",
                          evidence="依赖声明合法，但被依赖方未就绪")

    record["pending"] = list(data.get("pending_questions") or [])
    check_question_refs(audit, key, record["pending"], "模块级")

    # epic / feature / story
    epic = data.get("epic")
    if not isinstance(epic, dict):
        audit.add("FAIL", "epic_missing", key, "epic 缺失或不是对象")
        return
    record["epic_key"] = epic.get("key") or ""
    if not record["epic_key"]:
        audit.add("FAIL", "epic_key_missing", key, "epic.key 缺失")
    elif not record["epic_key"].startswith(f"{key}.epic"):
        audit.add("REVIEW", "epic_key_pattern", key,
                  f"epic.key={record['epic_key']!r} 不符合 <module>.epic 约定")
    for f in ("name", "summary"):
        if not str(epic.get(f) or "").strip():
            audit.add("FAIL", f"epic_{f}_missing", key, f"epic.{f} 缺失或为空")
    features = epic.get("features")
    if not isinstance(features, list) or not features:
        audit.add("FAIL", "features_missing", key, "epic.features 缺失或为空")
        return
    record["features"] = len(features)

    for fi, feature in enumerate(features):
        label = f"epic.features[{fi}]"
        if not isinstance(feature, dict):
            audit.add("FAIL", "feature_not_object", key, f"{label} 不是对象")
            continue
        fkey = feature.get("key") or ""
        record["feature_keys"].append(fkey)
        if not fkey:
            audit.add("FAIL", "feature_key_missing", key, f"{label}.key 缺失")
        elif not story_key_prefix_ok(fkey, key, "feature"):
            audit.add("REVIEW", "feature_key_pattern", key,
                      f"{label}.key={fkey!r} 不符合 <module>.feature.<slug> 约定")
        for f in ("name", "summary"):
            if not str(feature.get(f) or "").strip():
                audit.add("FAIL", f"feature_{f}_missing", key, f"{label}.{f} 缺失或为空")
        stories = feature.get("stories")
        if not isinstance(stories, list) or not stories:
            audit.add("FAIL", "stories_missing", key, f"{label}.stories 缺失或为空")
            continue
        for si, story in enumerate(stories):
            check_story(audit, key, record, story, f"{label}.stories[{si}]")


def check_story(audit: Audit, key: str, record: dict, story: Any, label: str) -> None:
    if not isinstance(story, dict):
        audit.add("FAIL", "story_not_object", key, f"{label} 不是对象")
        return
    record["stories"] += 1
    skey = story.get("key") or ""
    record["story_keys"].append(skey)
    if not skey:
        audit.add("FAIL", "story_key_missing", key, f"{label}.key 缺失")
    elif not story_key_prefix_ok(skey, key, "story"):
        audit.add("REVIEW", "story_key_pattern", key,
                  f"{label}.key={skey!r} 不符合 <module>.story.<slug> 约定")
    for f in ("name", "description"):
        if not str(story.get(f) or "").strip():
            audit.add("FAIL", f"story_{f}_missing", key, f"{label}.{f} 缺失或为空")
    acceptance = story.get("acceptance")
    if not isinstance(acceptance, list) or not acceptance:
        audit.add("FAIL", "story_acceptance_missing", key, f"{label}.acceptance 缺失或为空")
    else:
        for ai, item in enumerate(acceptance):
            if not isinstance(item, str) or not item.strip():
                audit.add("FAIL", "story_acceptance_item", key,
                          f"{label}.acceptance[{ai}] 不是非空字符串")
        record["acceptance"] += len(acceptance)

    sources = story.get("sources")
    if not isinstance(sources, list) or not sources:
        audit.add("FAIL", "story_sources_missing", key, f"{label}.sources 缺失或为空")
    else:
        for xi, source in enumerate(sources):
            check_source(audit, key, record, source, f"{label}.sources[{xi}]")

    story_deps = story.get("dependencies")
    if story_deps is None:
        audit.add("FAIL", "story_dependencies_missing", key, f"{label}.dependencies 缺失")
    elif not isinstance(story_deps, list):
        audit.add("FAIL", "story_dependencies_type", key, f"{label}.dependencies 必须是数组")
    else:
        for dep in story_deps:
            if not isinstance(dep, str) or dep not in MODULE_KEYS:
                audit.add("FAIL", "story_dependency_unknown", key,
                          f"{label}.dependencies 含未登记模块：{dep!r}")
            elif dep == key:
                audit.add("FAIL", "story_dependency_self", key,
                          f"{label}.dependencies 不能包含自身")
            elif not audit.drafts.get(dep, {}).get("parse_ok"):
                record["dep_missing_labels"].setdefault(dep, []).append(label)

    story_pending = story.get("pending_questions")
    if story_pending is None:
        audit.add("FAIL", "story_pending_missing", key, f"{label}.pending_questions 缺失")
    elif not isinstance(story_pending, list):
        audit.add("FAIL", "story_pending_type", key, f"{label}.pending_questions 必须是数组")
    else:
        record["pending_story_level"].extend(story_pending)
        check_question_refs(audit, key, story_pending, f"{label}")

    # 占位/链接/凭据扫描
    texts = [(f"{label}.name", str(story.get("name") or "")),
             (f"{label}.description", str(story.get("description") or ""))]
    for ai, item in enumerate(acceptance or []):
        texts.append((f"{label}.acceptance[{ai}]", str(item)))
    for where, text in texts:
        for pattern, why in REVIEW_TEXT_PATTERNS:
            if pattern.search(text):
                audit.add("REVIEW", "placeholder_text", key,
                          f"{where} 含{why}", evidence=text[:120])
        for pattern, why in INFO_TEXT_PATTERNS:
            if pattern.search(text):
                audit.add("INFO", "text_observed", key,
                          f"{where} 含{why}", evidence=text[:120])


def check_source(audit: Audit, key: str, record: dict, source: Any, label: str) -> None:
    if not isinstance(source, dict):
        audit.add("FAIL", "source_not_object", key, f"{label} 不是对象")
        return
    spec = source.get("spec")
    if not isinstance(spec, str) or not spec:
        audit.add("FAIL", "source_spec_missing", key, f"{label}.spec 缺失")
        return
    record["source_specs"][spec] = record["source_specs"].get(spec, 0) + 1
    spec_info = audit.specs.get(spec)
    if spec_info is None:
        audit.add("FAIL", "source_spec_fake", key,
                  f"{label}.spec={spec!r} 在 openspec/specs 下不存在（假 source）")
        return
    requirements = source.get("requirements")
    if not isinstance(requirements, list) or not requirements:
        audit.add("FAIL", "source_requirements_missing", key, f"{label}.requirements 缺失或为空")
        return
    titles = spec_info["titles"]
    for req in requirements:
        if not isinstance(req, str) or not req.strip():
            audit.add("FAIL", "source_requirement_type", key, f"{label}.requirements 含非字符串项")
            continue
        if req not in titles:
            near = difflib.get_close_matches(req, titles, n=2, cutoff=0.55)
            hint = f"；相近标题：{near}" if near else ""
            audit.add("FAIL", "source_requirement_fake", key,
                      f"{label} 引用 {spec} 的 Requirement 不存在：{req!r}{hint}")


def check_question_refs(audit: Audit, key: str, pending: list[Any], where: str) -> None:
    for q in pending:
        if not isinstance(q, str) or not q.strip():
            audit.add("FAIL", "pending_question_type", key, f"{where} pending_questions 含非字符串项")
            continue
        if not re.fullmatch(r"Q-\d+", q.strip()):
            audit.add("FAIL", "pending_question_format", key,
                      f"{where} pending_questions 项 {q!r} 不是 Q-<数字> 形式")
            continue
        if q.strip() not in audit.questions:
            audit.add("FAIL", "pending_question_unknown", key,
                      f"{where} 引用 {q!r}，但当前 QUESTIONS.md 无此编号")


def check_cross_module_keys(audit: Audit) -> None:
    seen: dict[str, str] = {}
    for key, record in audit.drafts.items():
        if not record["parse_ok"]:
            continue
        all_keys = [record["epic_key"]] + record["feature_keys"] + record["story_keys"]
        for node_key in all_keys:
            if not node_key:
                continue
            if node_key in seen:
                if seen[node_key] != key:
                    audit.add("FAIL", "key_not_unique_cross_module", key,
                              f"key {node_key!r} 与模块 {seen[node_key]} 重复（key 必须唯一）")
            else:
                seen[node_key] = key
        for field_name, keys in (("feature", record["feature_keys"]),
                                 ("story", record["story_keys"])):
            dupes = {k for k in keys if keys.count(k) > 1 and k}
            for d in sorted(dupes):
                audit.add("FAIL", "key_not_unique_in_module", key,
                          f"{field_name} key {d!r} 在模块内重复")


def check_declarations_match_sources(audit: Audit, key: str) -> None:
    record = audit.drafts[key]
    if not record["parse_ok"]:
        return
    declared = set(record["declared_specs"])
    used = set(record["source_specs"])
    for spec in sorted(used - declared):
        audit.add("REVIEW", "source_not_declared", key,
                  f"来源实际引用了 specs 未声明的规格：{spec}",
                  evidence=f"声明：{sorted(declared)}")
    for spec in sorted(declared - used):
        audit.add("INFO", "declared_unused", key,
                  f"specs 声明了 {spec} 但草稿未引用其 Requirement")


def check_pending_superset(audit: Audit, key: str) -> None:
    record = audit.drafts[key]
    if not record["parse_ok"]:
        return
    module_level = {q for q in record["pending"] if isinstance(q, str)}
    story_level = {q for q in record["pending_story_level"] if isinstance(q, str)}
    missing = story_level - module_level
    if missing:
        audit.add("REVIEW", "pending_not_aggregated", key,
                  f"Story 级未决问题未汇总到模块级 pending_questions：{sorted(missing)}")


def check_story_dependency_missing(audit: Audit, key: str) -> None:
    record = audit.drafts[key]
    for dep, labels in sorted(record["dep_missing_labels"].items()):
        audit.add("PENDING", "story_dependency_draft_missing", key,
                  f"{len(labels)} 个 Story 依赖模块 {dep}，其草稿尚未生成/不可用",
                  evidence="、".join(labels))


def check_declared_business_primary(audit: Audit, key: str) -> None:
    record = audit.drafts[key]
    if not record["parse_ok"]:
        return
    for spec in record["declared_specs"]:
        if spec in BUSINESS_PRIMARY and BUSINESS_PRIMARY[spec] != key:
            audit.add("REVIEW", "declared_other_business_primary", key,
                      f"declared specs 含其它模块的业务主规格 {spec}（业务表一对一，须人工确认）",
                      evidence=f"该主规格归属：{BUSINESS_PRIMARY[spec]}")
        if spec.startswith("standard--") or spec.startswith("procedure--"):
            if key == "common":
                audit.add("INFO", "declared_nonbusiness_standard_common", key,
                          f"common 声明非业务规格 {spec}（职责内：标准与流程按实际职责挂公共模块）")
            else:
                audit.add("REVIEW", "declared_nonbusiness_standard", key,
                          f"declared specs 含非业务规格 {spec}：标准/流程不要求逐条挂表，须确认挂载职责")


# --------------------------------------------------------------------------- #
# 覆盖核验
# --------------------------------------------------------------------------- #


def build_coverage(audit: Audit) -> None:
    for spec in audit.specs:
        audit.coverage[spec] = {title: [] for title in audit.specs[spec]["titles"]}
    for key, record in audit.drafts.items():
        if not record["parse_ok"]:
            continue
        for story in iter_stories(record["json"]):
            skey = story.get("key") or "?"
            for source in story.get("sources") or []:
                if not isinstance(source, dict):
                    continue
                spec = source.get("spec")
                if spec not in audit.coverage:
                    continue
                for req in source.get("requirements") or []:
                    if req in audit.coverage[spec]:
                        audit.coverage[spec][req].append((key, skey))
        record["covered"] = {spec: 0 for spec in audit.specs}
        for spec, reqs in audit.coverage.items():
            record["covered"][spec] = sum(1 for r, owners in reqs.items()
                                          if any(o[0] == key for o in owners))


def iter_stories(data: dict) -> list[dict]:
    out: list[dict] = []
    epic = data.get("epic") if isinstance(data, dict) else None
    if not isinstance(epic, dict):
        return out
    for feature in epic.get("features") or []:
        if not isinstance(feature, dict):
            continue
        for story in feature.get("stories") or []:
            if isinstance(story, dict):
                out.append(story)
    return out


def evaluate_coverage(audit: Audit) -> dict[str, dict[str, Any]]:
    """按 SPEC 类别判定覆盖；业务表后端要求 100% 且归属唯一。"""
    summary: dict[str, dict[str, Any]] = {}
    for spec, spec_info in audit.specs.items():
        reqs = audit.coverage[spec]
        total = len(reqs)
        covered = {r: owners for r, owners in reqs.items() if owners}
        uncovered = [r for r in reqs if not reqs[r]]
        coverers = sorted({o[0] for owners in covered.values() for o in owners})
        category = spec_info["category"]
        owner = BUSINESS_PRIMARY.get(spec)
        status = ""
        if category == "业务表后端":
            owner_record = audit.drafts.get(owner, {})
            extra = [c for c in coverers if c != owner]
            if not owner_record.get("parse_ok"):
                status = "待生成稿"
                audit.add("PENDING", "business_primary_draft_missing", owner or "-",
                          f"{spec} 的责任模块草稿未生成，{total} 条 Requirement 的覆盖未知（不作为已完成）",
                          evidence=f"覆盖模块：{coverers or '无'}")
            elif uncovered:
                status = "缺口"
                for req in uncovered:
                    audit.add("FAIL", "business_requirement_uncovered", owner,
                              f"{spec} 的 Requirement 未被本模块覆盖：{req}")
            elif extra:
                status = "跨模块重复"
                for c in extra:
                    audit.add("REVIEW", "cross_module_backend_coverage", c,
                              f"{c} 覆盖了其它模块的主规格 {spec}（同一后端 Requirement 多模块覆盖，须人工确认归属）")
            else:
                status = "已覆盖"
        elif category == "前端页面":
            if not total:
                status = "无 Requirement"
            elif not coverers:
                owners = FRONTEND_SEGMENT_OWNERS.get(spec, [])
                missing_drafts = [o for o in owners if not audit.drafts.get(o, {}).get("parse_ok")]
                if owners and len(missing_drafts) == len(owners):
                    status = "待生成稿"
                    audit.add("PENDING", "frontend_spec_pending_draft", ",".join(owners) or "-",
                              f"{spec} 的全部责任模块草稿均未生成，页面行为尚未进入草稿")
                else:
                    status = "未覆盖"
                    audit.add("REVIEW", "frontend_spec_uncovered", ",".join(owners) or "-",
                              f"{spec} 的 {total} 条 Requirement 尚无任何模块草稿覆盖",
                              evidence=f"责任分段模块：{owners}")
            elif uncovered:
                status = "部分覆盖"
                owners = FRONTEND_SEGMENT_OWNERS.get(spec, [])
                missing_drafts = [o for o in owners if not audit.drafts.get(o, {}).get("parse_ok")]
                for req in uncovered:
                    if owners and missing_drafts:
                        audit.add("PENDING", "frontend_requirement_pending_draft", spec,
                                  f"{spec} 的 Requirement 未覆盖，责任模块草稿未生成：{req}",
                                  evidence=f"相关模块：{owners}；未就绪：{missing_drafts}")
                    else:
                        audit.add("REVIEW", "frontend_requirement_uncovered",
                                  ",".join(owners) or "-",
                                  f"{spec} 的 Requirement 未被任何模块草稿覆盖：{req}")
            else:
                status = "已覆盖"
            check_segment_owners(audit, spec, coverers)
        elif category in ("非业务后端", "未登记后端"):
            status = "观察（不要求逐条挂表）"
        elif category in ("标准", "流程"):
            status = "不在逐条挂表范围"
        else:
            status = "未登记"
        summary[spec] = {
            "category": category, "total": total, "covered": len(covered),
            "uncovered": uncovered, "coverers": coverers, "owner": owner,
            "status": status, "reqs": reqs,
        }
    return summary


def check_segment_owners(audit: Audit, spec: str, coverers: list[str]) -> None:
    """前端分段责任模块若有草稿却对该页面零覆盖，或草稿未生成，分别报 REVIEW / PENDING。"""
    if not coverers:
        return
    for owner in FRONTEND_SEGMENT_OWNERS.get(spec, []):
        if owner in coverers:
            continue
        record = audit.drafts.get(owner, {})
        if record.get("parse_ok"):
            audit.add("REVIEW", "segment_owner_no_story", owner,
                      f"责任模块 {owner} 对 {spec} 分段尚无对应 Story（其它分段模块已有覆盖）",
                      evidence=f"当前覆盖模块：{coverers}")
        else:
            audit.add("PENDING", "segment_owner_draft_missing", owner,
                      f"责任模块 {owner} 的 {spec} 分段草稿尚未生成",
                      evidence=f"当前覆盖模块：{coverers}")


def check_duplicate_behaviour(audit: Audit) -> None:
    """前端多模块分段允许；相同行为重复 Story 须人工审核。"""
    for spec, reqs in audit.coverage.items():
        for req, owners in reqs.items():
            if len(owners) < 2:
                continue
            if spec in BUSINESS_PRIMARY:
                continue  # 已在覆盖评估里报跨模块重复
            by_module: dict[str, list[str]] = {}
            for module, skey in owners:
                by_module.setdefault(module, []).append(skey)
            names = story_names(audit)
            if len(by_module) < 2:
                if len(owners) > 1:
                    keys = [k for _, k in owners]
                    similar = similar_pairs(keys, names)
                    if similar:
                        audit.add("REVIEW", "same_module_duplicate_story", ", ".join(by_module),
                                  f"{spec} 的同一 Requirement「{req}」在同一模块内被 "
                                  f"{len(owners)} 个名称高度相似的 Story 覆盖，须人工确认是否重复",
                                  evidence=similar)
                    else:
                        audit.add("INFO", "same_module_multi_story", ", ".join(by_module),
                                  f"{spec} 的同一 Requirement「{req}」由同模块 {len(owners)} 个 Story 拆分覆盖（允许）",
                                  evidence="、".join(keys))
                continue
            audit.add("INFO", "frontend_segmented_requirement", spec,
                      f"{spec} 的 Requirement「{req}」由 {len(by_module)} 个模块分段覆盖",
                      evidence="；".join(f"{m}: {', '.join(ks)}" for m, ks in sorted(by_module.items())))
            for module_a, keys_a in sorted(by_module.items()):
                for module_b, keys_b in sorted(by_module.items()):
                    if module_a >= module_b:
                        continue
                    for ka in keys_a:
                        for kb in keys_b:
                            na, nb = names.get(ka, ""), names.get(kb, "")
                            ratio = difflib.SequenceMatcher(None, na, nb).ratio() if na and nb else 0.0
                            if ratio >= 0.80:
                                audit.add("REVIEW", "duplicate_story_behaviour",
                                          f"{module_a},{module_b}",
                                          f"跨模块 Story 名称高度相似（{ratio:.2f}），"
                                          f"且引用同一 Requirement「{req}」，须人工确认是否重复建设",
                                          evidence=f"{ka}「{na}」 vs {kb}「{nb}」")

    # 全局同名 Story：同名且来源有交集 → 须人工审核；否则仅观察
    story_sources = story_source_map(audit)
    same_name: dict[str, list[str]] = {}
    for skey, name in story_names(audit).items():
        if name:
            same_name.setdefault(name, []).append(skey)
    for name, keys in same_name.items():
        if len(keys) < 2:
            continue
        modules = sorted({k.split(".")[0] for k in keys})
        overlapping = []
        for i, ka in enumerate(keys):
            for kb in keys[i + 1:]:
                if story_sources.get(ka, set()) & story_sources.get(kb, set()):
                    overlapping.append(f"{ka} vs {kb}")
        if overlapping:
            audit.add("REVIEW", "duplicate_story_name", ",".join(modules),
                      f"Story 名称完全相同且来源 Requirement 相同：「{name}」",
                      evidence="；".join(overlapping))
        else:
            audit.add("INFO", "same_story_name", ",".join(modules),
                      f"Story 名称相同但来源不同：「{name}」", evidence="、".join(keys))


def similar_pairs(keys: list[str], names: dict[str, str], threshold: float = 0.80) -> str:
    hits: list[str] = []
    for i, ka in enumerate(keys):
        for kb in keys[i + 1:]:
            na, nb = names.get(ka, ""), names.get(kb, "")
            ratio = difflib.SequenceMatcher(None, na, nb).ratio() if na and nb else 0.0
            if ratio >= threshold:
                hits.append(f"{ka}「{na}」 vs {kb}「{nb}」相似度 {ratio:.2f}")
    return "；".join(hits)


def story_source_map(audit: Audit) -> dict[str, set[tuple[str, str]]]:
    out: dict[str, set[tuple[str, str]]] = {}
    for key, record in audit.drafts.items():
        if not record["parse_ok"]:
            continue
        for story in iter_stories(record["json"]):
            skey = str(story.get("key") or "")
            entry = out.setdefault(skey, set())
            for source in story.get("sources") or []:
                if isinstance(source, dict) and isinstance(source.get("spec"), str):
                    for req in source.get("requirements") or []:
                        if isinstance(req, str):
                            entry.add((source["spec"], req))
    return out


def story_names(audit: Audit) -> dict[str, str]:
    out: dict[str, str] = {}
    for key, record in audit.drafts.items():
        if not record["parse_ok"]:
            continue
        for story in iter_stories(record["json"]):
            skey = str(story.get("key") or "")
            if skey:
                out[skey] = str(story.get("name") or "").strip()
    return out


# --------------------------------------------------------------------------- #
# remote 阶段（证据驱动，不猜 schema）
# --------------------------------------------------------------------------- #


def _load_support_module() -> Any:
    """按真实存在的支持脚本加载其校验函数；失败则返回 None（不猜规则）。"""
    if not SUPPORT_SCRIPT.is_file():
        return None
    try:
        spec = importlib.util.spec_from_file_location("codearts_req_support", SUPPORT_SCRIPT)
        if spec is None or spec.loader is None:
            return None
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        return module
    except Exception:  # 支持脚本不可导入时不阻断核验
        return None


def audit_remote(audit: Audit, modules_dir: Path) -> None:
    files = sorted(p for p in modules_dir.glob("*/remote.json") if p.is_file())
    support = _load_support_module()
    result: dict[str, Any] = {
        "stage": "draft-only" if not files else "draft+remote",
        "evidence": (f"支持脚本 {'存在' if SUPPORT_SCRIPT.is_file() else '不存在'}："
                     f"{SUPPORT_SCRIPT}；Checkpoint 字段见 scripts/codearts_req.py:325-346"),
        "files": [], "support_module_loaded": support is not None,
        "notes": [],
    }
    if not files:
        missing = [key for key in audit.drafts if audit.drafts[key]["exists"]]
        if missing:
            audit.add("PENDING", "remote_json_missing", ",".join(missing),
                      f"{len(missing)} 个已生成草稿的模块尚无 remote.json：远端模块与工作项 ID、"
                      "详情链接、核验结果尚未录入",
                      evidence="、".join(f"{k} (draft {audit.drafts[k]['sha256'][:8]})" for k in missing))
        result["notes"].append("无 remote.json：本轮只核验 draft 阶段，远端覆盖结论未知")
        audit.remote = result
        return

    observed_states = {"planned", "verified", "created_unverified", "unknown_outcome"}
    for path in files:
        module_dir_key = path.parent.name
        entry: dict[str, Any] = {"path": str(path), "module_dir": module_dir_key,
                                 "sha256": _sha256_prefix(path), "mtime": _mtime(path)}
        try:
            data = json.loads(path.read_text(encoding="utf-8"))
        except json.JSONDecodeError as exc:
            entry["shape"] = "invalid-json"
            audit.add("FAIL", "remote_json_invalid", module_dir_key,
                      f"remote.json 不是合法 JSON：{exc}")
            result["files"].append(entry)
            continue
        if not isinstance(data, dict):
            entry["shape"] = "non-object"
            audit.add("FAIL", "remote_json_shape", module_dir_key,
                      "remote.json 顶层不是对象，且不支持脚本中不存在该形状")
            result["files"].append(entry)
            continue
        entry["top_keys"] = sorted(data)
        if isinstance(data.get("items"), dict) and isinstance(data.get("modules"), dict):
            entry["shape"] = "checkpoint-like（与 scripts/codearts_req.py Checkpoint 字段一致）"
            check_remote_checkpoint(audit, module_dir_key, data, path, observed_states, support)
        else:
            entry["shape"] = "未在支持脚本中找到对应形状"
            audit.add("REVIEW", "remote_json_schema_unconfirmed", module_dir_key,
                      "remote.json 存在但其 schema 未在支持脚本中找到证据，不判定通过/失败",
                      evidence=f"顶层键：{sorted(data)}；支持脚本证据文件：{SUPPORT_SCRIPT.name}")
        result["files"].append(entry)
    audit.remote = result


def check_remote_checkpoint(audit: Audit, module_dir_key: str, data: dict, path: Path,
                            observed_states: set[str], support: Any) -> None:
    if data.get("schema_version") != 1:
        audit.add("REVIEW", "remote_schema_version", module_dir_key,
                  f"remote.json schema_version={data.get('schema_version')!r}，"
                  f"支持脚本 Checkpoint.SCHEMA_VERSION=1")
    if data.get("module_key") and data["module_key"] != module_dir_key:
        audit.add("FAIL", "remote_module_key_mismatch", module_dir_key,
                  f"remote.json module_key={data['module_key']!r} 与目录不一致")
    record = audit.drafts.get(module_dir_key, {})
    draft_keys = set(record.get("story_keys") or []) | set(record.get("feature_keys") or [])
    if record.get("epic_key"):
        draft_keys.add(record["epic_key"])
    draft_keys.add(f"{module_dir_key}.module")

    items = data.get("items") or {}
    verified = 0
    for source_key, item in items.items():
        if not isinstance(item, dict):
            audit.add("FAIL", "remote_item_shape", module_dir_key,
                      f"items[{source_key}] 不是对象")
            continue
        state = item.get("state")
        if state not in observed_states:
            audit.add("REVIEW", "remote_state_unobserved", module_dir_key,
                      f"items[{source_key}].state={state!r} 不在支持脚本出现的状态集合中",
                      evidence=f"已观察状态：{sorted(observed_states)}")
        if source_key not in draft_keys:
            audit.add("REVIEW", "remote_source_key_unknown", module_dir_key,
                      f"items 的 source_key {source_key!r} 未对应草稿中的 key",
                      evidence="支持脚本用 key/<module>.<level> 作为来源标识")
        if state in ("verified", "created_unverified"):
            if not isinstance(item.get("issue_id"), int):
                severity = "FAIL" if state == "verified" else "REVIEW"
                audit.add(severity, "remote_issue_id_missing", module_dir_key,
                          f"items[{source_key}] 状态 {state} 但没有整数 issue_id")
            else:
                verified += 1
            if not str(item.get("detail_url") or "").strip():
                audit.add("REVIEW", "remote_detail_url_missing", module_dir_key,
                          f"items[{source_key}] 状态 {state} 但缺 detail_url（详情链接）")
        url = str(item.get("detail_url") or "").strip()
        if url:
            check = support.validate_detail_url(url, project_id=data.get("project_id")) if support \
                else _fallback_detail_url_check(url, data.get("project_id"))
            if not check["ok"]:
                audit.add("FAIL", "remote_detail_url_invalid", module_dir_key,
                          f"items[{source_key}].detail_url 未通过校验：" + "；".join(check["problems"]),
                          evidence=url)
    if not items:
        audit.add("REVIEW", "remote_items_empty", module_dir_key, "remote.json 的 items 为空")


def _fallback_detail_url_check(url: str, project_id: Optional[str]) -> dict:
    from urllib.parse import parse_qs, urlparse
    parsed = urlparse(url)
    problems: list[str] = []
    if parsed.scheme != "https":
        problems.append("必须是 https 链接")
    if not parsed.netloc:
        problems.append("缺少域名")
    banned = {"access_token", "token", "ak", "sk", "x-auth-token", "signature",
              "expires", "ticket", "auth"}
    hits = sorted({k.lower() for k in parse_qs(parsed.query)} & banned)
    if hits:
        problems.append("包含疑似凭据/临时授权参数：" + ", ".join(hits))
    if project_id and project_id not in url:
        problems.append("链接中未出现本项目 ID")
    return {"url": url, "ok": not problems, "problems": problems}


# --------------------------------------------------------------------------- #
# 报告
# --------------------------------------------------------------------------- #


def collapse_info(audit: Audit, keep: int = 3) -> None:
    """把同类 INFO 观察合并成一条，避免报告被大量重复观察淹没（不影响 FAIL/REVIEW/PENDING）。"""
    groups: dict[tuple[str, str], dict[str, Any]] = {}
    order: list[tuple[str, str]] = []
    others: list[Issue] = []
    for issue in audit.issues:
        if issue.severity != "INFO":
            others.append(issue)
            continue
        gkey = (issue.code, issue.module)
        group = groups.setdefault(gkey, {"n": 0, "messages": [], "evidences": []})
        if group["n"] == 0:
            order.append(gkey)
        group["n"] += 1
        if issue.message not in group["messages"] and len(group["messages"]) < keep:
            group["messages"].append(issue.message)
        if issue.evidence and len(group["evidences"]) < keep:
            group["evidences"].append(issue.evidence)
    merged: list[Issue] = []
    for code, module in order:
        group = groups[(code, module)]
        if group["n"] == 1:
            message = group["messages"][0]
        else:
            message = f"{group['n']} 条同类观察：{'；'.join(group['messages'])}"
        merged.append(Issue("INFO", code, module, message, " ｜ ".join(group["evidences"])))
    audit.issues = others + merged


def run(specs_dir: Path, modules_dir: Path, questions_path: Path) -> Audit:
    audit = Audit(started_at=datetime.now().astimezone().strftime("%Y-%m-%d %H:%M:%S %z"))
    problems: list[str] = []
    load_specs(specs_dir, audit, problems)
    load_questions(questions_path, audit, problems)
    load_drafts(modules_dir, audit, problems)
    for key in [m["key"] for m in MODULES]:
        check_module_structure(audit, key)
        check_declarations_match_sources(audit, key)
        check_declared_business_primary(audit, key)
        check_story_dependency_missing(audit, key)
        check_pending_superset(audit, key)
    check_cross_module_keys(audit)
    build_coverage(audit)
    audit.coverage_summary = evaluate_coverage(audit)  # type: ignore[attr-defined]
    check_duplicate_behaviour(audit)
    audit_remote(audit, modules_dir)
    for problem in problems:
        audit.add("FAIL", "environment", "-", problem)
    collapse_info(audit)
    return audit


def counts(audit: Audit) -> dict[str, int]:
    out = {"FAIL": 0, "REVIEW": 0, "PENDING": 0, "INFO": 0}
    for issue in audit.issues:
        out[issue.severity] = out.get(issue.severity, 0) + 1
    return out


def module_state(audit: Audit, key: str) -> str:
    record = audit.drafts[key]
    if not record["exists"]:
        return "未生成稿（PENDING）"
    if not record["parse_ok"]:
        return "JSON 解析失败（FAIL）"
    fails = [i for i in audit.by_severity("FAIL") if i.module == key]
    if fails:
        return f"失败项 {len(fails)}"
    return "草稿结构通过"


def render_text(audit: Audit) -> str:
    summary = audit.coverage_summary  # type: ignore[attr-defined]
    c = counts(audit)
    lines: list[str] = []
    lines.append("CodeArts 初始化跨模块验收（draft 阶段核验，只读）")
    lines.append(f"运行时间：{audit.started_at}")
    lines.append(f"阶段：{audit.remote['stage']}｜规格 {len(audit.specs)} 份｜"
                 f"模块目录 {len(audit.drafts)} 个｜QUESTIONS 编号 {len(audit.questions)} 条")
    lines.append(f"结论：FAIL {c['FAIL']}｜REVIEW {c['REVIEW']}｜PENDING {c['PENDING']}｜INFO {c['INFO']}")
    lines.append("")
    lines.append("模块总览：")
    for m in MODULES:
        key = m["key"]
        record = audit.drafts[key]
        primary = m.get("primary") or "-"
        if primary in summary:
            cov = f"{summary[primary]['covered']}/{summary[primary]['total']}"
        else:
            cov = "-"
        lines.append(f"  {key:<16} Feature {record['features']:>2} Story {record['stories']:>2} "
                     f"主规格 {primary:<24} 覆盖 {cov:<7} {module_state(audit, key)}"
                     f"  读取 {record['mtime'] or '—'} {record['sha256'][:8]}")
    lines.append("")
    lines.append("各 SPEC Requirement 覆盖：")
    for spec in sorted(summary):
        info = summary[spec]
        lines.append(f"  {spec:<34} {info['category']:<10} {info['covered']}/{info['total']:<3} "
                     f"{info['status']:<12} 覆盖模块={','.join(info['coverers']) or '-'}")
        for req in info["uncovered"]:
            lines.append(f"      · 未覆盖：{req}")
    lines.append("")
    for severity in ("FAIL", "REVIEW", "PENDING", "INFO"):
        items = audit.by_severity(severity)
        lines.append(f"{severity}（{len(items)}）：")
        for issue in items:
            lines.append(f"  [{issue.module}] {issue.code}: {issue.message}")
            if issue.evidence:
                lines.append(f"        证据：{issue.evidence}")
        lines.append("")
    if audit.remote["files"]:
        lines.append("remote.json：")
        for f in audit.remote["files"]:
            lines.append(f"  {f['path']}  shape={f.get('shape')}  读取 {f['mtime']}")
    return "\n".join(lines)


def render_json(audit: Audit) -> str:
    summary = audit.coverage_summary  # type: ignore[attr-defined]
    payload = {
        "started_at": audit.started_at,
        "stage": audit.remote["stage"],
        "counts": counts(audit),
        "specs": {spec: {k: v for k, v in info.items() if k != "reqs"}
                  for spec, info in summary.items()},
        "modules": {
            key: {
                "exists": record["exists"], "parse_ok": record["parse_ok"],
                "features": record["features"], "stories": record["stories"],
                "acceptance": record["acceptance"],
                "declared_specs": record["declared_specs"],
                "source_specs": record["source_specs"],
                "pending_questions": record["pending"],
                "story_level_pending": sorted(set(record["pending_story_level"])),
                "path": str(record["path"]), "mtime": record["mtime"],
                "sha256": record["sha256"],
            }
            for key, record in audit.drafts.items()
        },
        "questions": audit.questions,
        "question_ledger_total": audit.question_total,
        "remote": audit.remote,
        "issues": [vars(i) for i in sorted(audit.issues, key=lambda i: SEVERITY_ORDER[i.severity])],
    }
    return json.dumps(payload, ensure_ascii=False, indent=2)


def render_markdown(audit: Audit) -> str:
    summary = audit.coverage_summary  # type: ignore[attr-defined]
    c = counts(audit)
    out: list[str] = []
    out.append("# CodeArts 初始化跨模块覆盖核验")
    out.append("")
    out.append("> 本文件由 `openspec/codearts/audit/verify.py` 生成；核验只读，不改任何模块草稿。"
               "草稿可能被对应模块代理持续修订，结论绑定下方读取时间与哈希。")
    out.append("")
    out.append("**结论边界**：FAIL 为 0 只表示 key 唯一、dependencies 合法、来源 Requirement 精确存在、"
               "业务主规格覆盖完整、未决问题编号存在——是**结构自洽**，不是业务语义验收，"
               "也不表示远端对象已建立。相同行为是否重复建设、前端分段 Story 切分是否恰当，"
               "须按第 7 节逐项人工判断；本脚本不替需求方裁决业务取值。")
    out.append("")
    out.append("## 1. 运行信息与阶段")
    out.append("")
    out.append(f"- 运行时间：`{audit.started_at}`")
    out.append(f"- 阶段：`{audit.remote['stage']}`（draft 阶段为当前结论；remote 阶段仅在 "
               "`modules/<key>/remote.json` 真实存在时核验）")
    out.append(f"- 结论计数：FAIL **{c['FAIL']}**｜REVIEW **{c['REVIEW']}**｜"
               f"PENDING **{c['PENDING']}**｜INFO {c['INFO']}")
    out.append(f"- 规格：`openspec/specs` 共 {len(audit.specs)} 份；模块草稿目录 {len(audit.drafts)} 个；"
               f"`QUESTIONS.md` 解析到编号 {len(audit.questions)} 条（一览合计 {audit.question_total}）")
    out.append(f"- remote 证据：{audit.remote['evidence']}")
    out.append("")
    out.append("### 1.1 读取到的实际文件（时间与哈希）")
    out.append("")
    out.append("| 模块 | draft.json | 读取时间 | sha256 前 16 位 | 解析 |")
    out.append("|---|---|---|---|---|")
    for m in MODULES:
        record = audit.drafts[m["key"]]
        out.append(f"| {m['key']} | {'存在' if record['exists'] else '**不存在**'} | "
                   f"{record['mtime'] or '—'} | {record['sha256'] or '—'} | "
                   f"{'OK' if record['parse_ok'] else (record['error'] or '—')} |")
    out.append("")
    out.append("## 2. 模块总览")
    out.append("")
    out.append("| 模块 | 业务表 | Feature | Story | 验收条数 | 主规格 | 主规格 Requirement 覆盖 | 未决问题 | 结论 |")
    out.append("|---|---|---|---|---|---|---|---|---|")
    for m in MODULES:
        key = m["key"]
        record = audit.drafts[key]
        primary = m.get("primary")
        if primary and primary in summary:
            cov = f"{summary[primary]['covered']}/{summary[primary]['total']}"
        else:
            cov = "—"
        pending = "、".join(record["pending"]) or "—"
        out.append(f"| {key} | {m['table'] or '（非业务表）'} | {record['features']} | "
                   f"{record['stories']} | {record['acceptance']} | `{primary or '—'}` | {cov} | "
                   f"{pending} | {module_state(audit, key)} |")
    out.append("")
    totals = {f: sum(audit.drafts[mk][f] for mk in audit.drafts)
              for f in ("features", "stories", "acceptance")}
    out.append(f"合计：Feature {totals['features']}｜Story {totals['stories']}｜验收条数 {totals['acceptance']}。")
    out.append("")
    out.append("## 3. 各 SPEC Requirement 覆盖")
    out.append("")
    out.append("| SPEC | 类别 | Requirement | 已覆盖 | 覆盖模块 | 状态 |")
    out.append("|---|---|---|---|---|---|")
    for spec in sorted(summary):
        info = summary[spec]
        out.append(f"| `{spec}` | {info['category']} | {info['total']} | {info['covered']} | "
                   f"{'、'.join(info['coverers']) or '—'} | {info['status']} |")
    out.append("")
    out.append("### 3.1 未覆盖 Requirement 明细（业务表后端与前端页面）")
    out.append("")
    any_uncovered = False
    for spec in sorted(summary):
        info = summary[spec]
        if info["category"] not in ("业务表后端", "前端页面"):
            continue
        if info["uncovered"]:
            any_uncovered = True
            out.append(f"- `{spec}`（{info['category']}，责任模块 "
                       f"{'、'.join(FRONTEND_SEGMENT_OWNERS.get(spec, [])) or info['owner'] or '—'}）："
                       + "；".join(info["uncovered"]))
    if not any_uncovered:
        out.append("- 无。")
    out.append("")
    out.append("非业务后端、`standard--` 与 `procedure--` 的 Requirement 不要求逐条挂到业务表，"
               "上表只作为观察值（`观察（不要求逐条挂表）` / `不在逐条挂表范围`）。")
    out.append("")
    out.append("## 4. 未决问题集")
    out.append("")
    out.append("| 模块 | 模块级 pending_questions | Story 级引用 | 台账状态 |")
    out.append("|---|---|---|---|")
    for m in MODULES:
        record = audit.drafts[m["key"]]
        module_level = record["pending"]
        story_level = sorted(set(record["pending_story_level"]))
        states = "；".join(
            f"{q}={'存在/' + audit.questions[q]['state'] if q in audit.questions else '**编号不存在**'}"
            for q in module_level + [q for q in story_level if q not in module_level])
        out.append(f"| {m['key']} | {'、'.join(module_level) or '—'} | "
                   f"{'、'.join(story_level) or '—'} | {states or '—'} |")
    out.append("")
    out.append(f"当前 `QUESTIONS.md` 编号：{'、'.join(sorted(audit.questions)) or '—'}"
               f"（共 {len(audit.questions)} 条，一览合计 {audit.question_total}）。")
    out.append("")
    out.append("## 5. 缺口与待生成稿（PENDING，不当作已完成）")
    out.append("")
    pending = audit.by_severity("PENDING")
    if pending:
        for issue in pending:
            out.append(f"- [{issue.module}] `{issue.code}`：{issue.message}"
                       + (f"（{issue.evidence}）" if issue.evidence else ""))
    else:
        out.append("- 无。")
    out.append("")
    out.append("## 6. 失败项（FAIL）")
    out.append("")
    fails = audit.by_severity("FAIL")
    if fails:
        for issue in fails:
            out.append(f"- [{issue.module}] `{issue.code}`：{issue.message}"
                       + (f"｜证据：{issue.evidence}" if issue.evidence else ""))
    else:
        out.append("- 无。")
    out.append("")
    out.append("## 7. 待父审查项（REVIEW）")
    out.append("")
    reviews = audit.by_severity("REVIEW")
    if reviews:
        for issue in reviews:
            out.append(f"- [{issue.module}] `{issue.code}`：{issue.message}"
                       + (f"｜证据：{issue.evidence}" if issue.evidence else ""))
    else:
        out.append("- 无。")
    out.append("")
    infos = audit.by_severity("INFO")
    out.append("## 8. 观察项（INFO）")
    out.append("")
    if infos:
        for issue in infos:
            out.append(f"- [{issue.module}] `{issue.code}`：{issue.message}"
                       + (f"｜证据：{issue.evidence}" if issue.evidence else ""))
    else:
        out.append("- 无。")
    out.append("")
    out.append("## 9. 校验入口")
    out.append("")
    out.append("```powershell")
    out.append("python openspec/codearts/audit/verify.py                    # 文本报告，FAIL 时退出码 1")
    out.append("python openspec/codearts/audit/verify.py --json             # 机器可读")
    out.append("python openspec/codearts/audit/verify.py --write-report openspec/codearts/audit/coverage.md")
    out.append("```")
    out.append("")
    return "\n".join(out)


# --------------------------------------------------------------------------- #
# 入口
# --------------------------------------------------------------------------- #


def main(argv: Optional[list[str]] = None) -> int:
    for stream in (sys.stdout, sys.stderr):
        try:
            stream.reconfigure(encoding="utf-8", errors="replace")
        except (AttributeError, ValueError):
            pass
    parser = argparse.ArgumentParser(prog="verify", description="CodeArts 初始化跨模块验收（只读）")
    parser.add_argument("--specs-dir", default=str(DEFAULT_SPECS_DIR))
    parser.add_argument("--modules-dir", default=str(DEFAULT_MODULES_DIR))
    parser.add_argument("--questions", default=str(QUESTIONS_PATH))
    parser.add_argument("--json", action="store_true", help="输出 JSON")
    parser.add_argument("--markdown", action="store_true", help="输出 Markdown")
    parser.add_argument("--write-report", default=None, help="把 Markdown 报告写入指定文件")
    parser.add_argument("--strict", action="store_true", help="REVIEW 也导致退出码 1")
    args = parser.parse_args(argv)

    audit = run(Path(args.specs_dir), Path(args.modules_dir), Path(args.questions))

    markdown = render_markdown(audit)
    if args.write_report:
        target = Path(args.write_report)
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_text(markdown, encoding="utf-8", newline="\n")
        print(f"报告已写入：{target}")
    if args.json:
        print(render_json(audit))
    elif args.markdown:
        print(markdown)
    else:
        print(render_text(audit))

    if audit.by_severity("FAIL"):
        return 1
    if args.strict and audit.by_severity("REVIEW"):
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())