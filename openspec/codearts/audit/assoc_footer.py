#!/usr/bin/env python3
"""CodeArts 关联区：计划生成与写入助手（只读规划 / 可审查写入）。

职责边界
--------
* ``plan``：从 ``draft.sources`` → **真实 checkpoint** 映射出每份 SPEC 的关联区计划，
  写 ``<cache-dir>/audit/assoc-plan.json`` 与 ``.md``（默认 ``.cache/codearts/audit/``，
  不再往仓库堆一次性长报告）；**只读，不碰任何 SPEC**。
* ``render``：打印将要写入的关联区文本；任一被引用工作项缺「已确证 detail_url
  （带 detail_url_checked_at 且 ID 正确）」即拒绝，**不生成占位链接冒充真实**。
* ``apply``：把关联区写到 SPEC **末尾**；正文（含规格内的围栏模板）逐字节不变；
  重复执行只更新实际 footer，不重复追加；默认 dry-run，须显式 ``--write``。
* ``check``：把 SPEC 现有 footer 与计划比对（absent / identical / differs）。

证据来源
--------
``draft.json`` / ``remote.json`` 的完整内容不进版本库，镜像在 ``.cache/codearts/modules/``。
本工具按 **仓库 modules/ 优先、本地镜像回退** 读取：``--cache-dir`` 指定镜像目录
（默认 ``.cache/codearts``，可用 ``CODEARTS_CACHE_DIR``）。缓存缺失时只能出计划并报告
「未实时核验」，绝不声称可写；此时计划里的「可写」判定自然为 0。

归属
----
业务表后端规格 → 各自模块代理；非业务后端与 standard/procedure → common 代理；
frontend → ``audit``（串行整合）。归属从 ``draft.json`` 派生（不写死份数）。
``--owner`` 必须与计划一致，避免跨模块写别人独占的规格。本工具不联远端、不建远端项、
不改 ``modules/``。

迁移映射（仅离线历史兼容）
--------------------------
主规格改名/合并后，缓存里的旧草稿仍写着旧规格名。``spec-migrations.json``
（``--spec-migrations`` 或 ``CODEARTS_SPEC_MIGRATIONS``）是唯一登记来源；已登记的旧名只在
**计划与覆盖判定**里归一成当前规格名，历史证据（旧草稿、远端描述、冻结基线）一律不改写。
未登记的旧名照旧视为不存在：写盘目标必须真实存在，绝不为旧名字新建 SPEC。
"""

from __future__ import annotations

import argparse
import hashlib
import json
import re
import sys
from datetime import datetime
from pathlib import Path
from typing import Any, Optional

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))

import verify as V  # noqa: E402  （同目录，唯一实现来源）

PROJECT_ID = V.PROJECT_ID
AUDIT_OWNER = "audit"
#: 计划/笔记默认写进本地镜像的 audit/ 子目录，不再往仓库里堆一次性长报告。
CACHE_AUDIT_DIR = V.DEFAULT_CACHE_DIR / "audit"
DEFAULT_PLAN_JSON = CACHE_AUDIT_DIR / "assoc-plan.json"
DEFAULT_PLAN_MD = CACHE_AUDIT_DIR / "assoc-plan.md"
DEFAULT_NOTES = CACHE_AUDIT_DIR / "assoc-notes.json"
REQUIREMENT_RE = re.compile(r"^###\s+Requirement:\s*(.+?)\s*$", re.MULTILINE)
LEVEL_LABEL = {"epic": "Epic", "feature": "Feature", "story": "Story"}

#: 关联区计划所需的最小证据；缺任一即为「只出计划、不可写」
WRITE_BLOCKERS = {
    "missing_item": "checkpoint 中没有该来源标识的条目",
    "unverified": "条目状态不是 verified",
    "no_issue_id": "条目缺整数 issue_id",
    "missing_url": "条目缺 detail_url",
    "unchecked_url": "detail_url 未记录 detail_url_checked_at",
    "invalid_url": "detail_url 未通过 validate_detail_url",
    "url_id_mismatch": "detail_url 与 issue_id 不一致",
    "no_module_name": "checkpoint 缺远端模块名",
}


# --------------------------------------------------------------------------- #
# 载入与取证（只读）
# --------------------------------------------------------------------------- #


def sha256_prefix(path: Path, length: int = 16) -> str:
    if not path.is_file():
        return ""
    return hashlib.sha256(path.read_bytes()).hexdigest()[:length]


def mtime(path: Path) -> str:
    if not path.is_file():
        return ""
    return datetime.fromtimestamp(path.stat().st_mtime).astimezone().strftime("%Y-%m-%d %H:%M:%S")


def read_exact(path: Path) -> str:
    """按**原始字节**解码读取：不经通用换行转换，保留 CRLF 等真实换行。

    ``Path.read_text()`` 默认做 universal-newline 转换（CRLF→LF），会让
    ``detect_eol`` 永远看不到原换行、正文被静默改写——所以读写 SPEC 必须走 bytes
    （写侧用 ``write_text(..., newline="")`` 配合）。
    """
    return path.read_bytes().decode("utf-8")


def spec_requirements(specs_dir: Path, spec: str) -> list[str]:
    path = specs_dir / spec / "spec.md"
    if not path.is_file():
        return []
    body = V.strip_code_fences(path.read_text(encoding="utf-8"))
    return [match.group(1).strip() for match in REQUIREMENT_RE.finditer(body)]


def load_drafts(modules_dir: Path,
                cache_dir: Optional[Path] = None) -> tuple[dict[str, dict], list[str]]:
    """读取 draft.json（原样，不做名字归一）。

    ``specs`` / ``sources`` 里的旧规格名是历史写法，必须原样保留；归属与覆盖判定在
    :func:`build_plan` 里按显式迁移映射用规范化副本进行（见 ``verify.spec_alias``）。
    """
    drafts: dict[str, dict] = {}
    problems: list[str] = []
    for module in V.MODULES:
        key = module["key"]
        path, _source = V._resolve_evidence(modules_dir, cache_dir, key, "draft.json")
        if path is None:
            problems.append(f"{key}: 缺 draft.json（仓库 modules/ 与本地镜像都没有）")
            continue
        try:
            data = json.loads(path.read_text(encoding="utf-8"))
        except json.JSONDecodeError as exc:
            problems.append(f"{key}: draft.json 非法 JSON：{exc}")
            continue
        drafts[key] = data
    return drafts, problems


def walk_nodes(draft: dict) -> list[dict]:
    """摊平草稿：epic → feature → story（含 sources 与需求列表）。"""
    epic = draft.get("epic") if isinstance(draft.get("epic"), dict) else None
    if not epic:
        return []
    out: list[dict] = [{"level": "epic", "key": epic.get("key") or "", "name": epic.get("name") or "",
                        "parent_key": None, "feature_key": None, "sources": [], "node": epic}]
    for feature in epic.get("features") or []:
        if not isinstance(feature, dict):
            continue
        fkey = feature.get("key") or ""
        out.append({"level": "feature", "key": fkey, "name": feature.get("name") or "",
                    "parent_key": epic.get("key") or "", "feature_key": None,
                    "sources": [], "node": feature})
        for item in feature.get("stories") or []:
            if not isinstance(item, dict):
                continue
            out.append({"level": "story", "key": item.get("key") or "", "name": item.get("name") or "",
                        "parent_key": fkey, "feature_key": fkey,
                        "sources": item.get("sources") or [], "node": item})
    return out


def load_checkpoints(modules_dir: Path,
                     cache_dir: Optional[Path] = None) -> tuple[dict[str, dict], list[str]]:
    """读取真实 checkpoint；返回 {module_key: {items, remote_name, module_id, project_names}}。"""
    out: dict[str, dict] = {}
    problems: list[str] = []
    for module in V.MODULES:
        key = module["key"]
        path, source = V._resolve_evidence(modules_dir, cache_dir, key, "remote.json")
        if path is None:
            problems.append(f"{key}: 缺 remote.json（该模块暂不可写关联区；"
                            "缓存缺失即未实时核验）")
            continue
        try:
            data = json.loads(path.read_text(encoding="utf-8"))
        except json.JSONDecodeError as exc:
            problems.append(f"{key}: remote.json 非法 JSON：{exc}")
            continue
        items = data.get("items") if isinstance(data.get("items"), dict) else {}
        modules_meta = data.get("modules") if isinstance(data.get("modules"), dict) else {}
        remote_name = next(iter(modules_meta), "")
        module_entry = modules_meta.get(remote_name) if remote_name else {}
        project_names = set()
        for item in items.values():
            response = item.get("response") if isinstance(item, dict) else None
            project = response.get("project") if isinstance(response, dict) else None
            name = project.get("project_name") if isinstance(project, dict) else None
            if name:
                project_names.add(name)
        out[key] = {"items": items, "remote_name": remote_name,
                    "module_id": (module_entry or {}).get("module_id"),
                    "module_state": (module_entry or {}).get("state"),
                    "project_id": data.get("project_id"),
                    "project_names": project_names,
                    "updated_at": data.get("updated_at"),
                    "evidence_source": source,
                    "path": str(path), "sha256": sha256_prefix(path), "mtime": mtime(path)}
    return out, problems


def project_name_of(checkpoints: dict[str, dict], specs_dir: Path, repo_root: Path) -> tuple[str, str]:
    """项目名统一：优先取 checkpoint 回读的 project.project_name；否则解析 README 的登记行。"""
    names = sorted({n for entry in checkpoints.values() for n in entry.get("project_names") or []})
    if len(names) == 1:
        return names[0], "checkpoint response.project.project_name（全部模块一致）"
    if len(names) > 1:
        return names[0], f"⚠ checkpoint 中出现多个项目名：{names}（需人工确认）"
    readme = repo_root / "openspec" / "codearts" / "README.md"
    if readme.is_file():
        match = re.search(r"项目：([^（(\n]+)（", readme.read_text(encoding="utf-8"))
        if match:
            return match.group(1).strip(), "openspec/codearts/README.md 第 3 行登记"
    return "", "未取到项目名证据"


# --------------------------------------------------------------------------- #
# 计划
# --------------------------------------------------------------------------- #


def owners_of(drafts: dict[str, dict], migrations: Any = None) -> dict[str, str]:
    """规格归属（键为**规范化后**的当前规格名）：前端固定 audit；业务主规格归登记的责任模块。

    合并会让多个模块声明同一个当前规格（``backend--security`` → ``backend--user``），
    所以业务主规格先按登记表定归属，绝不因为「common 也声明了」就把用户表规格改判给 common。
    """
    declarers: dict[str, list[str]] = {}
    for key, draft in drafts.items():
        for spec in draft.get("specs") or []:
            if not isinstance(spec, str) or not spec:
                continue
            current = V.spec_alias(spec, migrations)
            keys = declarers.setdefault(current, [])
            if key not in keys:
                keys.append(key)
    owners: dict[str, str] = {}
    for spec, keys in declarers.items():
        if V.registry_spec_name(spec, migrations).startswith("frontend--"):
            owners[spec] = AUDIT_OWNER
            continue
        primary = V.business_primary_owner(spec, migrations)
        if primary and primary in keys:
            owners[spec] = primary
        elif len(keys) == 1:
            owners[spec] = keys[0]
        elif "common" in keys:
            owners[spec] = "common"
        else:
            owners[spec] = ""  # 归属不明：只出计划
    return owners


def url_state(item: Any, project_id: str, support: Any) -> tuple[str, Optional[str]]:
    """条目 → URL 状态；只有 ``confirmed`` 可以写进关联区。"""
    if not isinstance(item, dict):
        return "missing_item", None
    if item.get("state") != V.VERIFIED_STATE:
        return "unverified", None
    issue_id = item.get("issue_id")
    if not isinstance(issue_id, int) or isinstance(issue_id, bool):
        return "no_issue_id", None
    url = str(item.get("detail_url") or "").strip()
    if not url:
        return "missing_url", None
    if not str(item.get("detail_url_checked_at") or "").strip():
        return "unchecked_url", None
    # 完整 ID 精确一致（末段路径），绝不做子串匹配：123 不得接受 /detail/91234
    if V.detail_url_issue_id(url) != issue_id:
        return "url_id_mismatch", None
    check = V._check_detail_url(url, project_id, support, issue_id=issue_id)
    if not check.get("ok"):
        return "invalid_url", None
    return "confirmed", url


def cell(text: Any) -> str:
    """Markdown 单元格：转义管线、折叠换行/制表、压掉多余空白。"""
    value = str(text if text is not None else "")
    value = value.replace("\\", "\\\\").replace("|", "\\|")
    value = re.sub(r"[\r\n\t]+", " ", value)
    return re.sub(r"\s{2,}", " ", value).strip()


def coverage_text(requirements: list[str], note: str = "") -> str:
    text = "、".join(requirements) if requirements else "（本规格范围内无单独 Requirement）"
    if note:
        text = f"{text}（{note}）"
    return text


def build_footer(entry: dict, project_name: str, project_id: str, eol: str = "\n") -> str:
    lines = [V.FOOTER_SECTION, "",
             f"项目：{cell(project_name)}（{project_id}）", "",
             "| " + " | ".join(V.FOOTER_COLUMNS) + " |",
             "|" + "---|" * len(V.FOOTER_COLUMNS)]
    for row in entry["rows"]:
        link = f"[{row['issue_id']} {cell(row['name'])}]({row['url']})"
        lines.append("| " + " | ".join([cell(row["module"]), cell(row["level"]),
                                         link, cell(row["coverage"])]) + " |")
    return eol.join(lines)


def relative_to_repo(path: Any, repo_root: Path) -> str:
    """证据里只记仓库相对路径，避免把本机绝对路径写进文档/计划。"""
    try:
        return Path(path).resolve().relative_to(Path(repo_root).resolve()).as_posix()
    except (ValueError, OSError):
        return str(path)


def build_plan(specs_dir: Path, modules_dir: Path, repo_root: Path,
               notes: dict[str, dict], *, cache_dir: Optional[Path] = None,
               notes_path: Optional[Path] = None,
               spec_migrations: Any = None,
               migrations_path: Optional[Path] = None) -> dict:
    """出关联区计划。

    ``spec_migrations`` 给定时按它归一（测试可直接注入）；不给则从 ``migrations_path``
    （默认 ``openspec/codearts/spec-migrations.json`` / ``CODEARTS_SPEC_MIGRATIONS``）读取。
    **计划与写盘都用规范化后的当前规格名**：否则改名后的 SPEC 会被当成不存在，甚至被
    ``apply --write`` 新建出一个「旧名字的幻影 SPEC」。
    """
    migration_problems: list[str] = []
    migrations = spec_migrations
    if migrations is None:
        migrations, migration_problems = V.load_migrations(migrations_path)
    drafts, draft_problems = load_drafts(modules_dir, cache_dir)
    checkpoints, checkpoint_problems = load_checkpoints(modules_dir, cache_dir)
    support = V._load_support_module()
    owners = owners_of(drafts, migrations)
    declared: set[str] = set()
    legacy_declared: dict[str, set[str]] = {}
    for draft in drafts.values():
        for spec in draft.get("specs") or []:
            if not isinstance(spec, str) or not spec:
                continue
            current = V.spec_alias(spec, migrations)
            declared.add(current)
            if current != spec:
                legacy_declared.setdefault(current, set()).add(spec)
    project_name, name_evidence = project_name_of(checkpoints, specs_dir, repo_root)

    # 每个规格的真实覆盖模块（Story 来源证据）；用于判断是否需要分段说明
    coverers: dict[str, set[str]] = {}
    nodes_by_module = {key: walk_nodes(draft) for key, draft in drafts.items()}
    for key, nodes in nodes_by_module.items():
        for node in nodes:
            if node["level"] != "story":
                continue
            specs_of_story, _ = V.draft_conditions(node)
            for spec_name in specs_of_story:
                coverers.setdefault(V.spec_alias(spec_name, migrations), set()).add(key)

    specs_plan: dict[str, dict] = {}
    for spec in sorted(declared):
        requirements = spec_requirements(specs_dir, spec)
        notes_for_spec = notes.get(spec) or {}
        rows: list[dict] = []
        covered: list[str] = []
        blockers: list[str] = []
        module_blocks: list[dict] = []
        for module in V.MODULES:
            key = module["key"]
            entry = checkpoints.get(key)
            if entry is None:
                continue
            nodes = walk_nodes(drafts.get(key) or {})
            if not nodes:
                continue
            # 只保留真正覆盖本规格的 Story，以及它们所属的 Feature/Epic。
            # 归一按 **pair** 做：单条 Requirement 换挂（如 data-access → user）时，
            # 来源规格名归一后并不等于目标规格，必须看 Requirement 的落点。
            story_hits: list[dict] = []
            for node in nodes:
                if node["level"] != "story":
                    continue
                story_specs, pairs = V.draft_conditions(node)
                relevant = {V.spec_alias(name, migrations) for name in story_specs}
                by_spec: dict[str, list[str]] = {}
                for source_spec, requirement in pairs:
                    for target_spec, target_req in V.requirement_targets(source_spec, requirement,
                                                                        migrations):
                        relevant.add(target_spec)
                        bucket = by_spec.setdefault(target_spec, [])
                        if target_req not in bucket:
                            bucket.append(target_req)
                if spec not in relevant:
                    continue
                story_hits.append({"node": node, "requirements": by_spec.get(spec, [])})
            if not story_hits:
                continue
            hit_features = {hit["node"]["feature_key"] for hit in story_hits}
            module_rows: list[dict] = []

            def make_row(level: str, node: dict, requirements: list[str], note: str = "") -> dict:
                item = (entry["items"] or {}).get(node["key"])
                state, url = url_state(item, project_id=PROJECT_ID, support=support)
                issue_id = item.get("issue_id") if isinstance(item, dict) else None
                row = {
                    "module": entry.get("remote_name") or module["table"] or key,
                    "module_key": key, "level": LEVEL_LABEL[level], "source_key": node["key"],
                    "name": node["name"], "issue_id": issue_id, "url": url or "",
                    "url_state": state, "coverage": coverage_text(requirements, note),
                    "requirements": requirements, "note": note,
                }
                if state != "confirmed":
                    blocker = (f"[{spec}] {row['level']} {row['source_key']}（{row['name']}）："
                               f"{WRITE_BLOCKERS.get(state, state)}")
                    if blocker not in blockers:
                        blockers.append(blocker)
                return row

            epic = next((n for n in nodes if n["level"] == "epic"), None)
            epic_requirements = sorted({r for hit in story_hits for r in hit["requirements"]},
                                       key=lambda r: requirements.index(r) if r in requirements else 999)
            covered.extend(r for r in epic_requirements if r not in covered)
            if epic is not None:
                # 多模块共享规格时，Epic 行补机械分段说明（可由 assoc-notes.json 覆盖）
                segment = (f"{entry.get('remote_name') or key} 段"
                           if len(coverers.get(spec, ())) > 1 else "")
                note = str(notes_for_spec.get(epic["key"]) or segment)
                module_rows.append(make_row("epic", epic, epic_requirements, note))
            for node in nodes:
                if node["level"] == "feature" and node["key"] in hit_features:
                    feature_requirements = sorted(
                        {r for hit in story_hits if hit["node"]["feature_key"] == node["key"]
                         for r in hit["requirements"]},
                        key=lambda r: requirements.index(r) if r in requirements else 999)
                    module_rows.append(make_row("feature", node, feature_requirements,
                                                str(notes_for_spec.get(node["key"]) or "")))
                    for hit in story_hits:
                        if hit["node"]["feature_key"] != node["key"]:
                            continue
                        story_requirements = sorted(
                            set(hit["requirements"]),
                            key=lambda r: requirements.index(r) if r in requirements else 999)
                        module_rows.append(make_row("story", hit["node"], story_requirements,
                                                    str(notes_for_spec.get(hit["node"]["key"]) or "")))
            rows.extend(module_rows)
            module_blocks.append({"module_key": key, "remote_name": entry.get("remote_name"),
                                  "rows": len(module_rows),
                                  "requirements": epic_requirements})

        uncovered = [r for r in requirements if r not in covered]
        url_ready = bool(rows) and not blockers
        spec_text = ""
        spec_file = specs_dir / spec / "spec.md"
        headings = 0
        if spec_file.is_file():
            spec_text = read_exact(spec_file)
            headings = len(V.real_footer_matches(spec_text))
        entry_plan = {
            "owner": owners.get(spec, ""), "category": V.spec_category(spec, migrations),
            "path": f"openspec/specs/{spec}/spec.md",
            "requirements": requirements, "covered_requirements": covered,
            "uncovered_requirements": uncovered,
            "modules": module_blocks, "rows": rows,
            "footer_headings": headings,
            "footer_state": ("duplicate" if headings > 1 else
                             ("present" if headings == 1 else "absent")),
            "blockers": blockers + ([f"[{spec}] 没有任何 draft.sources 覆盖以下 Requirement："
                                     + "、".join(uncovered)] if uncovered else []),
            "url_ready": url_ready, "writable": url_ready and not uncovered and bool(owners.get(spec)),
            #: 计划键是**当前**规格名；这里如实记录它是由哪些改名前的旧名归一而来
            "legacy_specs": sorted(legacy_declared.get(spec, ())),
        }
        specs_plan[spec] = entry_plan

    # 补齐：声明了但既无来源、也无归属的规格也要出现在计划里（如实标缺口）
    for spec in sorted(set(owners) - set(specs_plan)):
        requirements = spec_requirements(specs_dir, spec)
        specs_plan[spec] = {
            "owner": owners.get(spec, ""), "category": V.spec_category(spec, migrations),
            "path": f"openspec/specs/{spec}/spec.md", "requirements": requirements,
            "covered_requirements": [], "uncovered_requirements": requirements,
            "modules": [], "rows": [],
            "blockers": [f"[{spec}] 没有任何 draft.sources 覆盖本规格 Requirement"],
            "url_ready": False, "writable": False,
            "legacy_specs": sorted(legacy_declared.get(spec, ())),
        }

    rows_total = sum(len(s["rows"]) for s in specs_plan.values())
    rows_confirmed = sum(1 for s in specs_plan.values() for r in s["rows"]
                         if r["url_state"] == "confirmed")
    migrations_summary = (migrations.summary() if migrations is not None
                          else {"source": "", "spec_aliases": 0, "requirement_aliases": 0,
                                "spec_pairs": [], "requirement_pairs": [],
                                "scope": "迁移映射不可用"})
    plan = {
        "generated_at": datetime.now().astimezone().strftime("%Y-%m-%d %H:%M:%S %z"),
        "project": {"name": project_name, "id": PROJECT_ID, "name_evidence": name_evidence},
        "evidence": {
            "specs_dir": relative_to_repo(specs_dir, repo_root),
            "modules_dir": relative_to_repo(modules_dir, repo_root),
            "cache_dir": relative_to_repo(cache_dir, repo_root) if cache_dir else None,
            "support_script": {"path": relative_to_repo(V.SUPPORT_SCRIPT, repo_root),
                               "sha256": sha256_prefix(V.SUPPORT_SCRIPT)},
            "support_module_loaded": support is not None,
            "checkpoints": {key: {"sha256": entry["sha256"], "mtime": entry["mtime"],
                                  "project_id": entry.get("project_id"),
                                  "module_id": entry.get("module_id"),
                                  "evidence_source": entry.get("evidence_source"),
                                  "items": len(entry["items"])}
                            for key, entry in sorted(checkpoints.items())},
            "live_check": ("有真实 checkpoint 可供核对" if checkpoints
                           else "无 checkpoint：只能出计划，未实时核验"),
            "spec_migrations": migrations_summary,
            "rules": [
                "行只引用**实际覆盖该规格**的 Epic/Feature/Story（来自 draft.sources）",
                "Feature 的覆盖范围 = 其 Story 来源需求并集；Epic 的覆盖范围 = 该模块对本规格的需求并集",
                "覆盖列 = 精确 Requirement 名（+ 计划备注）；不得为页面分段新建远端项",
                "只有 detail_url 已确证（checked_at + ID 一致）才可写；否则只出计划",
                "写 SPEC 时只改末尾 CodeArts 关联区，正文与围栏模板逐字节不变",
                "计划键与写盘目标都用**当前**规格名：改名前的旧名按 spec-migrations.json 归一，"
                "绝不新建旧名字的 SPEC，也不改写任何历史证据（旧草稿、远端描述、冻结基线）",
            ],
        },
        "summary": {
            "specs": len(specs_plan), "writable": sum(1 for s in specs_plan.values() if s["writable"]),
            "url_blocked": sum(1 for s in specs_plan.values() if not s["url_ready"]),
            "incomplete_coverage": sum(1 for s in specs_plan.values() if s["uncovered_requirements"]),
            "rows": rows_total, "rows_url_confirmed": rows_confirmed,
            "requirements": sum(len(s["requirements"]) for s in specs_plan.values()),
        },
        "owners": {owner: sorted(s for s, o in owners.items() if o == owner)
                   for owner in sorted({o for o in owners.values() if o})},
        "notes_hook": {"path": relative_to_repo(notes_path or DEFAULT_NOTES, repo_root),
                       "format": {"<spec>": {"<source_key>": "行内备注（逐字采用）"}}},
        "problems": draft_problems + checkpoint_problems + migration_problems,
        #: 迁移映射坏了必须单独可见（它会让旧规格名静默退回「未登记」）
        "migration_problems": list(migration_problems),
        "specs": specs_plan,
    }
    return plan


def render_plan_md(plan: dict) -> str:
    s = plan["summary"]
    out: list[str] = []
    out.append("# CodeArts 关联区计划（由 audit/assoc_footer.py 生成）")
    out.append("")
    out.append("> 只读计划：本文件不写任何 SPEC。写 SPEC 必须等到被引用工作项的 `detail_url` 全部确证。")
    out.append("")
    out.append("## 1. 汇总")
    out.append("")
    out.append(f"- 生成时间：`{plan['generated_at']}`")
    out.append(f"- 项目：{plan['project']['name']}（`{plan['project']['id']}`）"
               f"，证据：{plan['project']['name_evidence']}")
    migrations = plan["evidence"].get("spec_migrations") or {}
    if migrations.get("spec_aliases") or migrations.get("requirement_aliases"):
        out.append(f"- 迁移映射（**仅离线历史兼容，未实时回读**）：`{migrations.get('source')}`｜"
                   f"规格 {migrations.get('spec_aliases')} 条 / Requirement "
                   f"{migrations.get('requirement_aliases')} 条；计划键与写盘目标都用归一后的"
                   "**当前**规格名，历史证据（旧草稿、远端描述、冻结基线）一律不改写，"
                   "也绝不新建旧名字的 SPEC")
        for pair in migrations.get("spec_pairs") or []:
            out.append(f"  - {pair}")
        for pair in migrations.get("requirement_pairs") or []:
            out.append(f"  - {pair}")
    else:
        out.append("- 迁移映射：未登记（未提供 `spec-migrations.json`；旧规格名一律按未登记处理，"
                   "不会自动当合法）")
    out.append(f"- 纳入范围：**{s['specs']} 份 SPEC / {s['requirements']} 条 Requirement**；"
               f"计划引用 **{s['rows']} 行**（Epic/Feature/Story）")
    out.append(f"- 可写（URL 全部确证且覆盖完整）：**{s['writable']}** 份；"
               f"被 URL 阻断：**{s['url_blocked']}** 份；覆盖不完整：**{s['incomplete_coverage']}** 份")
    out.append(f"- 已确证 URL 的行：{s['rows_url_confirmed']} / {s['rows']}")
    out.append("")
    out.append("## 2. 分工（谁写哪份 SPEC）")
    out.append("")
    out.append("| 归属 | SPEC 数 | SPEC |")
    out.append("|---|---|---|")
    for owner, specs in plan["owners"].items():
        label = {"common": "common 代理（非业务 + 标准/流程）",
                 "audit": "audit（串行整合 16 前端）"}.get(owner, f"{owner} 模块代理")
        out.append(f"| {label} | {len(specs)} | " + "、".join(f"`{x}`" for x in specs) + " |")
    out.append("")
    out.append("## 3. 逐 SPEC 计划")
    out.append("")
    for spec, entry in plan["specs"].items():
        state = ("可写" if entry["writable"] else
                 ("只出计划（URL 未确证）" if entry["rows"] and entry["uncovered_requirements"] == []
                  else "只出计划（覆盖不完整）"))
        out.append(f"### `{spec}`（{entry['category']}｜归属 {entry['owner'] or '未定'}｜{state}）")
        out.append("")
        out.append(f"- 路径：`{entry['path']}`；Requirement {len(entry['requirements'])} 条，"
                   f"计划覆盖 {len(entry['covered_requirements'])} 条；"
                   f"现有关联区：{entry.get('footer_state', 'absent')}"
                   + ("（⚠ 出现多个关联区标题，需人工确认）"
                      if entry.get("footer_state") == "duplicate" else ""))
        if entry.get("legacy_specs"):
            out.append(f"- 旧规格名（按迁移映射归一到 `{spec}`）："
                       + "、".join(f"`{old}`" for old in entry["legacy_specs"]))
        if entry["rows"]:
            out.append("")
            out.append("| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |")
            out.append("|---|---|---|---|---|---|")
            for row in entry["rows"]:
                url_cell = row["url"] if row["url_state"] == "confirmed" else f"**未确证（{row['url_state']}）**"
                out.append(f"| {row['module']} | {row['level']} | `{row['source_key']}` | "
                           f"{row['issue_id'] if row['issue_id'] is not None else '—'} | {url_cell} | "
                           f"{row['coverage']} |")
        if entry["uncovered_requirements"]:
            out.append("")
            out.append("- **未覆盖 Requirement（须由对应模块补 draft.sources，不在本工具内改草稿）**："
                       + "、".join(f"`{r}`" for r in entry["uncovered_requirements"]))
        if entry["blockers"] and not entry["writable"]:
            out.append("")
            out.append("- 阻断项：")
            for blocker in entry["blockers"][:12]:
                out.append(f"  - {blocker}")
            if len(entry["blockers"]) > 12:
                out.append(f"  - …另有 {len(entry['blockers']) - 12} 条")
        out.append("")
    out.append("## 4. 写入规则（助手强制）")
    out.append("")
    out.append("1. 只改 SPEC **末尾**的 `## CodeArts 关联`；正文与规格内围栏模板逐字节不变。")
    out.append("2. 任一被引用行缺「已确证 detail_url」→ 拒绝写入，只保留计划。")
    out.append("3. 重复执行 = 覆盖式更新实际 footer，不重复追加。")
    out.append("4. 单元格内管线转义为 `\\|`、换行折叠为空格，保证 Markdown 合法。")
    out.append("5. 不为页面分段新建远端项；计划只引用既有工作项。")
    out.append("6. `--owner` 必须与上表归属一致（前端固定为 `audit`）。")
    out.append("")
    if plan["problems"]:
        out.append("## 5. 载入问题（如实记录）")
        out.append("")
        for problem in plan["problems"]:
            out.append(f"- {problem}")
        out.append("")
    return "\n".join(out).rstrip() + "\n"


# --------------------------------------------------------------------------- #
# footer 写入
# --------------------------------------------------------------------------- #


def code_fence_spans(text: str) -> list[str]:
    """抽取全部围栏代码块的**原文片段**，用于证明写入没有改动正文。"""
    return [text[start:end] for start, end in V.code_fence_spans(text)]


def locate_footer(text: str) -> tuple[int, str]:
    """返回 (最后一个真实关联区的起始下标, 该处文本)；无则 (−1, "")。

    使用与解析器同一套围栏边界（``V.real_footer_matches``，保持原文偏移），
    避免「先剥围栏再切片」导致的索引错位（围栏模板在前时会把正文切掉）。
    """
    matches = V.real_footer_matches(text)
    if not matches:
        return -1, ""
    start = matches[-1].start()
    return start, text[start:]


def detect_eol(text: str) -> str:
    crlf = text.count("\r\n")
    lf = text.count("\n") - crlf
    return "\r\n" if crlf > lf else "\n"


def apply_footer_text(original: str, footer: str, eol: str) -> tuple[str, str]:
    """返回 (新文本, 动作)；保证正文逐字节不变且不重复追加。"""
    start, existing = locate_footer(original)
    if start >= 0:
        if existing.rstrip() == footer.rstrip():
            return original, "identical"
        prefix = original[:start]
        new = prefix + footer + eol
        return new, "updated"
    prefix = original
    if prefix and not prefix.endswith(eol):
        prefix += eol
    if not prefix.endswith(eol * 2):
        prefix += eol
    return prefix + footer + eol, "appended"


def self_check_footer(text: str, entry: dict, project_id: str) -> list[str]:
    """把渲染结果解析回来，逐行核对（fail-closed）。"""
    problems: list[str] = []
    parsed = V.parse_spec_footer(text)
    if not parsed["present"]:
        problems.append("渲染结果里找不到关联区")
        return problems
    if parsed["project_id"] != project_id:
        problems.append(f"项目 ID 解析不符：{parsed['project_id']!r}")
    if parsed["columns"] != V.FOOTER_COLUMNS:
        problems.append(f"表头不符：{parsed['columns']}")
    if len(parsed["rows"]) != len(entry["rows"]):
        problems.append(f"行数不符：解析 {len(parsed['rows'])}，计划 {len(entry['rows'])}")
        return problems
    for parsed_row, row in zip(parsed["rows"], entry["rows"]):
        if V.unescape_md_cell(parsed_row["module"]) != row["module"]:
            problems.append(f"模块列不符：{parsed_row['module']!r} vs {row['module']!r}")
        if parsed_row["level"] != row["level"]:
            problems.append(f"层级不符：{parsed_row['level']!r} vs {row['level']!r}")
        if parsed_row["url"] != row["url"]:
            problems.append(f"URL 不符：{parsed_row['url']!r} vs {row['url']!r}")
        if V.unescape_md_cell(parsed_row["coverage"]) != row["coverage"]:
            problems.append(f"覆盖列不符：{parsed_row['coverage']!r} vs {row['coverage']!r}")
        if not re.match(rf"^{row['issue_id']} \S", parsed_row["link_text"]):
            problems.append(f"链接文字缺少 ID：{parsed_row['link_text']!r}")
    return problems


def footer_now_state(original: str, footer: str) -> str:
    start, existing = locate_footer(original)
    if start < 0:
        return "absent"
    return "identical" if existing.rstrip() == footer.rstrip() else "differs"


# --------------------------------------------------------------------------- #
# 入口
# --------------------------------------------------------------------------- #


def main(argv: Optional[list[str]] = None) -> int:
    for stream in (sys.stdout, sys.stderr):
        try:
            stream.reconfigure(encoding="utf-8", errors="replace")
        except (AttributeError, ValueError):
            pass
    parser = argparse.ArgumentParser(
        prog="assoc_footer", description="CodeArts 关联区计划与写入助手（只读规划；显式 --write 才落盘 SPEC）")
    parser.add_argument("command", choices=["plan", "render", "apply", "check"])
    parser.add_argument("--spec", default=None, help="单个 SPEC 名（render/apply/check 用）")
    parser.add_argument("--owner", default=None, help="写入者归属（必须与计划一致；前端固定 audit）")
    parser.add_argument("--specs-dir", default=str(V.DEFAULT_SPECS_DIR))
    parser.add_argument("--modules-dir", default=str(V.DEFAULT_MODULES_DIR))
    parser.add_argument("--cache-dir", default=str(V.DEFAULT_CACHE_DIR),
                        help="本地完整状态镜像（默认 .cache/codearts）：仓库 modules/ 缺 draft/remote "
                             "时从这里读取；给一个空目录即只读仓库（缺证据只报告未实时核验）")
    parser.add_argument("--plan-json", default=None, help="默认写入 <cache-dir>/audit/assoc-plan.json")
    parser.add_argument("--plan-md", default=None, help="默认写入 <cache-dir>/audit/assoc-plan.md")
    parser.add_argument("--notes", default=None, help="默认 <cache-dir>/audit/assoc-notes.json")
    parser.add_argument("--spec-migrations", default=None,
                        help="显式迁移映射 JSON（旧规格名 / 旧 Requirement 名 → 当前名字）："
                             "默认 openspec/codearts/spec-migrations.json，可用 "
                             "CODEARTS_SPEC_MIGRATIONS 覆盖。**仅离线历史兼容**：计划键与写盘"
                             "目标用归一后的当前规格名，历史证据一律不改写；未登记的旧名照旧"
                             "视为不存在（不会新建旧名字的 SPEC）")
    parser.add_argument("--write", action="store_true", help="apply 时真正写入 SPEC（默认 dry-run）")
    parser.add_argument("--json", action="store_true", help="stdout 输出 JSON（提示走 stderr）")
    args = parser.parse_args(argv)

    specs_dir = Path(args.specs_dir)
    modules_dir = Path(args.modules_dir)
    cache_dir = Path(args.cache_dir) if args.cache_dir else None
    cache_audit = (cache_dir / "audit") if cache_dir else HERE
    plan_json = Path(args.plan_json) if args.plan_json else cache_audit / "assoc-plan.json"
    plan_md = Path(args.plan_md) if args.plan_md else cache_audit / "assoc-plan.md"
    notes_path = Path(args.notes) if args.notes else cache_audit / "assoc-notes.json"
    notes = json.loads(notes_path.read_text(encoding="utf-8")) if notes_path.is_file() else {}
    plan = build_plan(specs_dir, modules_dir, V.REPO_ROOT, notes, cache_dir=cache_dir,
                      notes_path=notes_path,
                      migrations_path=(Path(args.spec_migrations)
                                       if args.spec_migrations else None))
    specs = plan["specs"]
    # 迁移映射坏了 = 旧规格名会静默退回「未登记」：任何命令都不得当作成功
    migration_problems = list(plan.get("migration_problems") or [])

    if args.command == "plan":
        plan_json.parent.mkdir(parents=True, exist_ok=True)
        plan_md.parent.mkdir(parents=True, exist_ok=True)
        plan_json.write_text(json.dumps(plan, ensure_ascii=False, indent=2) + "\n",
                             encoding="utf-8", newline="\n")
        plan_md.write_text(render_plan_md(plan), encoding="utf-8", newline="\n")
        banner = sys.stderr if args.json else sys.stdout
        print(f"计划已写入：{plan_json} 与 {plan_md}", file=banner)
        for problem in migration_problems:
            print(f"! {problem}", file=sys.stderr)
        if args.json:
            print(json.dumps({"summary": plan["summary"], "plan_json": str(plan_json),
                              "plan_md": str(plan_md),
                              "migration_problems": migration_problems},
                             ensure_ascii=False, indent=2))
        return 1 if migration_problems else 0

    targets = [args.spec] if args.spec else sorted(specs)
    if args.spec is None and args.owner:
        # 不给 --spec 时按归属批量（串行）：如 `apply --owner audit --write` 只处理 16 份前端
        targets = [spec for spec in targets if (specs.get(spec) or {}).get("owner") == args.owner]
    failures = len(migration_problems)
    results: list[dict] = []
    for spec in targets:
        entry = specs.get(spec)
        if entry is None:
            results.append({"spec": spec, "state": "unknown_spec"})
            failures += 1
            continue
        path = specs_dir / spec / "spec.md"
        original = read_exact(path) if path.is_file() else ""
        eol = detect_eol(original) if original else "\n"
        footer = build_footer(entry, plan["project"]["name"], plan["project"]["id"], eol)
        state = footer_now_state(original, footer)
        record = {"spec": spec, "owner": entry["owner"], "state": state,
                  "writable": entry["writable"], "rows": len(entry["rows"]),
                  "blockers": entry["blockers"]}

        if not path.is_file():
            # 目标 SPEC 不存在（例如传了迁移前的旧规格名）：**绝不新建文件**
            record["state"] = "spec_missing"
            failures += 1
            results.append(record)
            continue
        if args.command in ("render", "apply"):
            if not entry["rows"]:
                record["state"] = "no_rows"
                failures += 1
            elif not entry["writable"]:
                record["state"] = "blocked"
                failures += 1
            elif args.command == "apply" and args.owner and args.owner != entry["owner"]:
                record["state"] = "owner_mismatch"
                failures += 1
            elif args.command == "apply" and not args.owner:
                record["state"] = "owner_required"
                failures += 1
            else:
                problems = self_check_footer(footer, entry, plan["project"]["id"])
                if problems:
                    record["state"] = "self_check_failed"
                    record["problems"] = problems
                    failures += 1
                elif args.command == "render":
                    record["footer"] = footer
                elif state == "identical":
                    record["state"] = "identical"
                elif not args.write:
                    record["state"] = "dry_run_differs"
                else:
                    new_text, action = apply_footer_text(original, footer, eol)
                    if code_fence_spans(original) != code_fence_spans(new_text):
                        record["state"] = "would_modify_body"
                        failures += 1
                    else:
                        path.write_text(new_text, encoding="utf-8", newline="")
                        record["state"] = action
                        record["bytes"] = len(new_text.encode("utf-8"))
        elif args.command == "check":
            if not original:
                record["state"] = "spec_missing"
                failures += 1
            elif len(V.real_footer_matches(original)) > 1:
                record["state"] = "duplicate_footer"
                failures += 1
            elif state == "differs":
                # 已存在但内容与计划不一致：必须覆盖式更新
                failures += 1
        results.append(record)

    payload = {"generated_at": plan["generated_at"], "plan_summary": plan["summary"],
               "results": results, "failures": failures,
               "migration_problems": migration_problems}
    if args.json:
        print(json.dumps(payload, ensure_ascii=False, indent=2))
    else:
        for problem in migration_problems:
            print(f"! {problem}")
        for record in results:
            if record.get("footer"):
                print(record["footer"])
                print()
            line = f"[{record['spec']}] {record['state']}"
            if record.get("rows") is not None:
                line += f"（行 {record['rows']}，归属 {record.get('owner') or '未定'}）"
            print(line)
            if record.get("problems"):
                for problem in record["problems"]:
                    print(f"    ! {problem}")
            if record["state"] == "blocked":
                for blocker in record["blockers"][:6]:
                    print(f"    · 阻断：{blocker}")
        tallies: dict[str, int] = {}
        for record in results:
            tallies[record["state"]] = tallies.get(record["state"], 0) + 1
        summary = " / ".join(f"{state} {count}" for state, count in sorted(tallies.items()))
        print(f"合计：{len(results)} 份（{summary}），failures={failures}")
        if args.command == "check" and tallies.get("absent"):
            print("说明：absent = 该 SPEC 尚未写入关联区（最终门槛由 verify.py --require-remote 的 "
                  "spec_footer_missing 判定，不算 check 失败）。")
    return 1 if failures else 0


if __name__ == "__main__":
    raise SystemExit(main())
