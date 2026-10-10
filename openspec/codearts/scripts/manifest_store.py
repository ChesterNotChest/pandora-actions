#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""CodeArts 轻量清单 ``openspec/codearts/manifest.json`` 的存储与校验。

存储边界（唯一职责，避免仓库膨胀）
--------------------------------
仓库只提交**可读 ID 与来源映射**：模块 / 工作项的真实 ID、父子层级、tracker 类型、
名称，以及每个工作项承载的 SPEC Requirement。完整的 ``draft.json`` / ``remote.json``
checkpoint / API 响应 / 审计计划 / 实时验证与审查日志**不进版本库**，镜像在本地
``.cache/codearts/``（同构目录 + ``CACHE-MANIFEST.json`` SHA256 清单，已 gitignore）。

因此：

* 本模块负责清单的 ``build``（从本地镜像生成）、``load`` / ``validate``（结构、
  ID 唯一性、层级闭合、SPEC 覆盖）与 ``cross_check_checkpoints``（把永久映射与
  真实 checkpoint 逐条对照）。
* 清单是**静态期望**，不能当作实时核验：实时结论仍须回读远端或读取本地 checkpoint。
  缓存缺失时只允许报告「未实时核验」，不得声称完成。
* 业务合同的唯一来源仍是 ``openspec/specs/`` 下的主 SPEC；本清单只保存来源引用，
  不改写、不代替 SPEC。

清单格式（schema_version=1，每个 item / module / plan 一行，便于 diff）::

    {
      "schema_version": 1,
      "project": {"id": "<project_id>", "name": "<project_name>"},
      "source_revision": "<40 位提交>",
      "modules": [{"key", "id", "name", "epic_id"}],
      "items":   [{"key", "id", "tracker_id", "module", "parent_id", "name",
                   "sources": [{"spec", "requirements": [...]}]}],
      "plans":   [{"key", "id", "type", "name"}]
    }
"""

from __future__ import annotations

import argparse
import json
import os
import re
import sys
from pathlib import Path
from typing import Any, Iterable, Optional

MANIFEST_SCHEMA_VERSION = 1

_HERE = Path(__file__).resolve()
CODEARTS_DIR = _HERE.parents[1]                       # openspec/codearts
REPO_ROOT = _HERE.parents[3]                          # 仓库根
DEFAULT_MANIFEST = CODEARTS_DIR / "manifest.json"
#: 本地完整状态镜像：可用环境变量覆盖，避免把机器绝对路径写进文档/脚本。
DEFAULT_CACHE_DIR = Path(os.environ.get("CODEARTS_CACHE_DIR")
                         or (REPO_ROOT / ".cache" / "codearts"))
DEFAULT_SPECS_DIR = REPO_ROOT / "openspec" / "specs"

#: 固定模块顺序（与 README 模块表一致），保证清单 diff 稳定。
MODULE_ORDER = ["user", "task", "journal", "goal", "task-user", "department",
                "user-department", "team", "user-team", "role-permission",
                "ai-report", "common"]

TRACKER_EPIC, TRACKER_FEATURE, TRACKER_STORY = 5, 6, 7
EXPECTED_TRACKERS = {TRACKER_EPIC: 12, TRACKER_FEATURE: 56, TRACKER_STORY: 137}
EXPECTED_TOTAL = 205
EXPECTED_SPECS = 44
EXPECTED_REQUIREMENTS = 243
REVISION_RE = re.compile(r"^[0-9a-f]{40}$")
REQUIREMENT_RE = re.compile(r"^###\s+Requirement:\s*(.+?)\s*$", re.MULTILINE)


class ManifestError(ValueError):
    """清单结构 / 覆盖 / 映射不符合约定。"""


# --------------------------------------------------------------------------- #
# SPEC 读取（只读标题，不解析正文语义）
# --------------------------------------------------------------------------- #


def spec_requirements(specs_dir: Path = DEFAULT_SPECS_DIR) -> dict[str, list[str]]:
    """``{spec 名: [Requirement 标题, ...]}``，按目录名（spec 名）读取 ``spec.md``。"""
    out: dict[str, list[str]] = {}
    if not specs_dir.is_dir():
        return out
    for spec_dir in sorted(p for p in specs_dir.iterdir() if p.is_dir()):
        spec_md = spec_dir / "spec.md"
        if not spec_md.is_file():
            continue
        text = spec_md.read_text(encoding="utf-8")
        out[spec_dir.name] = [m.strip() for m in REQUIREMENT_RE.findall(text)]
    return out


# --------------------------------------------------------------------------- #
# 结构校验
# --------------------------------------------------------------------------- #


def _require(cond: bool, message: str) -> None:
    if not cond:
        raise ManifestError(message)


def _is_int(value: Any) -> bool:
    return isinstance(value, int) and not isinstance(value, bool)


def validate(data: Any, *, specs_dir: Optional[Path] = None,
             strict_counts: bool = True) -> dict[str, Any]:
    """校验清单结构与 SPEC 覆盖；返回统计摘要。任何问题都抛 :class:`ManifestError`。"""
    _require(isinstance(data, dict), "清单顶层必须是 JSON 对象")
    _require(data.get("schema_version") == MANIFEST_SCHEMA_VERSION,
             f"schema_version 必须是 {MANIFEST_SCHEMA_VERSION}，实际 {data.get('schema_version')!r}")
    project = data.get("project")
    _require(isinstance(project, dict) and str(project.get("id") or "").strip()
             and str(project.get("name") or "").strip(),
             "project 必须包含非空 id 与 name")
    revision = str(data.get("source_revision") or "")
    _require(bool(REVISION_RE.match(revision)),
             f"source_revision 必须是 40 位小写提交哈希，实际 {revision!r}")

    modules = data.get("modules")
    items = data.get("items")
    plans = data.get("plans")
    _require(isinstance(modules, list) and modules, "modules 必须是非空数组")
    _require(isinstance(items, list) and items, "items 必须是非空数组")
    _require(isinstance(plans, list), "plans 必须是数组")

    module_keys: list[str] = []
    module_ids: set[int] = set()
    epic_of_module: dict[str, int] = {}
    for entry in modules:
        _require(isinstance(entry, dict), f"module 项必须是对象：{entry!r}")
        key = entry.get("key")
        _require(isinstance(key, str) and key, f"module.key 非法：{entry!r}")
        _require(_is_int(entry.get("id")), f"module {key} 缺少整数 id")
        _require(isinstance(entry.get("name"), str) and entry["name"].strip(),
                 f"module {key} 缺少 name")
        _require(_is_int(entry.get("epic_id")), f"module {key} 缺少整数 epic_id")
        module_keys.append(key)
        module_ids.add(entry["id"])
        epic_of_module[key] = entry["epic_id"]
    _require(len(set(module_keys)) == len(module_keys), "modules 存在重复 key")
    _require(len(module_ids) == len(module_ids), "modules 存在重复 id")
    if strict_counts:
        _require(len(modules) == len(MODULE_ORDER),
                 f"modules 数量应为 {len(MODULE_ORDER)}，实际 {len(modules)}")
        _require(set(module_keys) == set(MODULE_ORDER),
                 f"modules key 集合与约定不一致：{sorted(set(module_keys) ^ set(MODULE_ORDER))}")

    item_keys: list[str] = []
    item_ids: set[int] = set()
    tracker_count: dict[int, int] = {}
    by_id: dict[int, dict[str, Any]] = {}
    sources_by_spec: dict[str, list[str]] = {}
    for entry in items:
        _require(isinstance(entry, dict), f"item 项必须是对象：{entry!r}")
        key = entry.get("key")
        _require(isinstance(key, str) and key, f"item.key 非法：{entry!r}")
        _require(_is_int(entry.get("id")), f"item {key} 缺少整数 id")
        _require(_is_int(entry.get("tracker_id")), f"item {key} 缺少整数 tracker_id")
        _require(entry.get("tracker_id") in EXPECTED_TRACKERS,
                 f"item {key} tracker_id={entry.get('tracker_id')!r} 不在 Epic/Feature/Story 集合内")
        _require(entry.get("module") in module_keys,
                 f"item {key} 的 module={entry.get('module')!r} 不在 modules 中")
        parent = entry.get("parent_id")
        _require(parent is None or _is_int(parent), f"item {key} parent_id 非法：{parent!r}")
        _require(isinstance(entry.get("name"), str) and entry["name"].strip(),
                 f"item {key} 缺少 name")
        sources = entry.get("sources")
        _require(isinstance(sources, list), f"item {key} sources 必须是数组")
        for source in sources:
            _require(isinstance(source, dict), f"item {key} 的 source 不是对象：{source!r}")
            spec = source.get("spec")
            reqs = source.get("requirements")
            _require(isinstance(spec, str) and spec, f"item {key} 的 source.spec 非法")
            _require(isinstance(reqs, list) and all(isinstance(r, str) and r for r in reqs),
                     f"item {key} 的 source.requirements 必须是非空字符串数组：{source!r}")
            sources_by_spec.setdefault(spec, []).extend(reqs)
        item_keys.append(key)
        item_ids.add(entry["id"])
        by_id[entry["id"]] = entry
        tracker_count[entry["tracker_id"]] = tracker_count.get(entry["tracker_id"], 0) + 1
    _require(len(item_keys) == len(set(item_keys)), "items 存在重复 key")
    _require(len(item_ids) == len(items), "items 存在重复 id")

    # 层级闭合 + 模块 Epic 归属
    for entry in items:
        tracker, parent = entry["tracker_id"], entry.get("parent_id")
        if tracker == TRACKER_EPIC:
            _require(parent is None, f"{entry['key']} 是 Epic 但带 parent_id={parent!r}")
        else:
            _require(parent in by_id, f"{entry['key']} 的 parent_id={parent!r} 不在 items 中")
            expected = TRACKER_EPIC if tracker == TRACKER_FEATURE else TRACKER_FEATURE
            _require(by_id[parent]["tracker_id"] == expected,
                     f"{entry['key']} 的父级类型不是预期 tracker {expected}")
    for key in module_keys:
        epic_id = epic_of_module[key]
        epic = by_id.get(epic_id)
        _require(epic is not None and epic["tracker_id"] == TRACKER_EPIC,
                 f"module {key} 的 epic_id={epic_id!r} 不是 items 中的 Epic")
        _require(epic["module"] == key, f"module {key} 的 epic_id 归属其他模块")
        children = [e for e in items if e.get("parent_id") == epic_id
                    and e["tracker_id"] == TRACKER_FEATURE]
        _require(bool(children), f"module {key} 的 Epic 下没有 Feature")

    if strict_counts:
        _require(tracker_count == EXPECTED_TRACKERS,
                 f"tracker 分布应为 {EXPECTED_TRACKERS}，实际 {tracker_count}")
        _require(len(items) == EXPECTED_TOTAL,
                 f"items 总数应为 {EXPECTED_TOTAL}，实际 {len(items)}")

    for entry in plans:
        _require(isinstance(entry, dict), f"plan 项必须是对象：{entry!r}")
        _require(isinstance(entry.get("key"), str) and entry["key"], "plan.key 非法")
        _require(isinstance(entry.get("id"), str) and entry["id"], f"plan {entry.get('key')} id 非法")
        _require(isinstance(entry.get("type"), str) and entry["type"], f"plan {entry.get('key')} type 非法")
        _require(isinstance(entry.get("name"), str) and entry["name"], f"plan {entry.get('key')} name 非法")

    coverage = _check_spec_coverage(data, sources_by_spec, specs_dir, strict_counts)
    return {"modules": len(modules), "items": len(items), "trackers": tracker_count,
            "plans": len(plans), "specs": coverage["specs"], "requirements": coverage["requirements"]}


def _check_spec_coverage(data: dict[str, Any], sources_by_spec: dict[str, list[str]],
                         specs_dir: Optional[Path], strict_counts: bool) -> dict[str, int]:
    """清单引用的 SPEC / Requirement 必须真实存在，且逐份被完整覆盖。"""
    if specs_dir is None:
        return {"specs": len(sources_by_spec),
                "requirements": len({(s, r) for s, rs in sources_by_spec.items() for r in rs})}
    known = spec_requirements(specs_dir)
    if not known:
        raise ManifestError(f"找不到任何主 SPEC：{specs_dir}")
    covered = 0
    for spec, reqs in sorted(sources_by_spec.items()):
        _require(spec in known, f"清单引用了不存在的 SPEC：{spec}")
        unknown = sorted(set(reqs) - set(known[spec]))
        _require(not unknown, f"{spec} 引用了不存在的 Requirement：{unknown[:5]}")
        missing = sorted(set(known[spec]) - set(reqs))
        _require(not missing, f"{spec} 的 Requirement 未被清单完整覆盖：{missing[:5]}")
        covered += len(set(reqs))
    if strict_counts:
        _require(len(sources_by_spec) == EXPECTED_SPECS,
                 f"清单覆盖 SPEC 数应为 {EXPECTED_SPECS}，实际 {len(sources_by_spec)}")
        _require(covered == EXPECTED_REQUIREMENTS,
                 f"清单覆盖 Requirement 数应为 {EXPECTED_REQUIREMENTS}，实际 {covered}")
    return {"specs": len(sources_by_spec), "requirements": covered}


def load(path: Path = DEFAULT_MANIFEST, *, specs_dir: Optional[Path] = DEFAULT_SPECS_DIR,
         strict_counts: bool = True) -> dict[str, Any]:
    """读取并校验清单。"""
    try:
        data = json.loads(Path(path).read_text(encoding="utf-8"))
    except (OSError, ValueError) as exc:
        raise ManifestError(f"清单无法读取：{path}（{exc}）") from exc
    validate(data, specs_dir=specs_dir, strict_counts=strict_counts)
    return data


def item_index(data: dict[str, Any]) -> dict[str, dict[str, Any]]:
    return {entry["key"]: entry for entry in data["items"]}


# --------------------------------------------------------------------------- #
# 与真实 checkpoint 对照（永久映射）
# --------------------------------------------------------------------------- #


def cross_check_checkpoints(data: dict[str, Any], checkpoints: dict[str, dict[str, Any]]) -> list[str]:
    """把清单中的永久映射与各模块真实 checkpoint（``remote.json`` 解析结果）逐条对照。

    ``checkpoints`` 形如 ``{module_key: {"module_id": int, "module_name": str,
    "items": {source_key: {"issue_id", "tracker_id", "parent_id", "name"}}}}``。
    返回问题列表（空表示一致）；只做对照，不修改任何数据。
    """
    problems: list[str] = []
    by_key = item_index(data)
    for module in data["modules"]:
        key = module["key"]
        cp = checkpoints.get(key)
        if cp is None:
            problems.append(f"{key}: 缺少 checkpoint，无法核对永久映射")
            continue
        if cp.get("module_id") != module["id"]:
            problems.append(f"{key}: manifest module_id={module['id']} != checkpoint {cp.get('module_id')}")
        if cp.get("module_name") and cp["module_name"] != module["name"]:
            problems.append(f"{key}: manifest module name={module['name']!r} != checkpoint "
                            f"{cp['module_name']!r}")
        cp_items = cp.get("items") or {}
        manifest_keys = {e["key"] for e in data["items"] if e["module"] == key}
        if set(cp_items) != manifest_keys:
            problems.append(f"{key}: manifest 来源标识集合与 checkpoint 不一致："
                            f"only_manifest={sorted(manifest_keys - set(cp_items))} "
                            f"only_checkpoint={sorted(set(cp_items) - manifest_keys)}")
        for source_key, item in cp_items.items():
            entry = by_key.get(source_key)
            if entry is None:
                continue
            if entry["id"] != item.get("issue_id"):
                problems.append(f"{source_key}: manifest id={entry['id']} != checkpoint "
                                f"{item.get('issue_id')}")
            if entry["tracker_id"] != item.get("tracker_id"):
                problems.append(f"{source_key}: manifest tracker_id={entry['tracker_id']} != "
                                f"checkpoint {item.get('tracker_id')}")
            if entry.get("parent_id") != item.get("parent_id"):
                problems.append(f"{source_key}: manifest parent_id={entry.get('parent_id')} != "
                                f"checkpoint {item.get('parent_id')}")
            if item.get("name") and entry["name"] != item["name"]:
                problems.append(f"{source_key}: manifest name={entry['name']!r} != "
                                f"checkpoint {item['name']!r}")
    return problems


# --------------------------------------------------------------------------- #
# 从本地镜像生成
# --------------------------------------------------------------------------- #


def _read_json(path: Path) -> dict[str, Any]:
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, ValueError) as exc:
        raise ManifestError(f"无法读取 {path}：{exc}") from exc
    if not isinstance(data, dict):
        raise ManifestError(f"{path} 顶层不是 JSON 对象")
    return data


def _draft_nodes(draft: dict[str, Any]) -> list[dict[str, Any]]:
    """把 draft 的 Epic → Feature → Story 树展平为 ``[{key, name, tracker, parent_key, sources}]``。"""
    nodes: list[dict[str, Any]] = []
    epic = draft.get("epic") or {}
    if not isinstance(epic, dict) or not epic.get("key"):
        raise ManifestError(f"{draft.get('module_key')!r} 的 draft 缺少 epic.key")
    nodes.append({"key": epic["key"], "name": epic.get("name"), "tracker": TRACKER_EPIC,
                  "parent_key": None, "sources": epic.get("sources") or []})
    for feature in epic.get("features") or []:
        if not feature.get("key"):
            raise ManifestError(f"{epic['key']} 下有 Feature 缺少 key")
        nodes.append({"key": feature["key"], "name": feature.get("name"),
                      "tracker": TRACKER_FEATURE, "parent_key": epic["key"],
                      "sources": feature.get("sources") or []})
        for story in feature.get("stories") or []:
            if not story.get("key"):
                raise ManifestError(f"{feature['key']} 下有 Story 缺少 key")
            nodes.append({"key": story["key"], "name": story.get("name"),
                          "tracker": TRACKER_STORY, "parent_key": feature["key"],
                          "sources": story.get("sources") or []})
    return nodes


def _normalise_sources(sources: Iterable[Any], spec_names: set[str]) -> list[dict[str, Any]]:
    merged: dict[str, list[str]] = {}
    order: list[str] = []
    for source in sources:
        if not isinstance(source, dict):
            continue
        spec = source.get("spec")
        if not isinstance(spec, str) or not spec:
            continue
        if spec not in spec_names:
            raise ManifestError(f"draft 引用了不存在的主 SPEC：{spec}")
        if spec not in merged:
            merged[spec] = []
            order.append(spec)
        for requirement in source.get("requirements") or []:
            if requirement not in merged[spec]:
                merged[spec].append(requirement)
    return [{"spec": spec, "requirements": merged[spec]} for spec in order]


def build_from_cache(cache_dir: Path = DEFAULT_CACHE_DIR, *,
                     source_revision: str, project_id: str,
                     specs_dir: Path = DEFAULT_SPECS_DIR) -> dict[str, Any]:
    """从 ``<cache>/modules/<key>/{draft,remote}.json`` 生成清单（不读远端）。"""
    modules_dir = Path(cache_dir) / "modules"
    known_specs = spec_requirements(specs_dir)
    if not known_specs:
        raise ManifestError(f"找不到主 SPEC：{specs_dir}")

    modules: list[dict[str, Any]] = []
    items: list[dict[str, Any]] = []
    project_name = ""
    for key in MODULE_ORDER:
        draft_path = modules_dir / key / "draft.json"
        remote_path = modules_dir / key / "remote.json"
        if not draft_path.is_file() or not remote_path.is_file():
            raise ManifestError(f"本地镜像缺少 {key} 的 draft/remote：{modules_dir}")
        draft = _read_json(draft_path)
        remote = _read_json(remote_path)
        if draft.get("module_key") != key:
            raise ManifestError(f"{draft_path} module_key={draft.get('module_key')!r} != {key!r}")
        remote_modules = remote.get("modules") or {}
        if len(remote_modules) != 1:
            raise ManifestError(f"{remote_path} modules 数量应为 1，实际 {len(remote_modules)}")
        module_entry = next(iter(remote_modules.values()))
        remote_items = remote.get("items") or {}

        nodes = _draft_nodes(draft)
        node_keys = [n["key"] for n in nodes]
        if sorted(node_keys) != sorted(remote_items):
            only_draft = sorted(set(node_keys) - set(remote_items))
            only_remote = sorted(set(remote_items) - set(node_keys))
            raise ManifestError(f"{key}: draft/remote 来源标识不一致 "
                                f"only_draft={only_draft} only_remote={only_remote}")
        key_to_id = {n["key"]: remote_items[n["key"]].get("issue_id") for n in nodes}
        epic_id = key_to_id[nodes[0]["key"]]

        module_name = (module_entry.get("remote_name_actual")
                       or module_entry.get("remote_name") or draft.get("module_name"))
        modules.append({"key": key, "id": module_entry.get("module_id"),
                        "name": module_name, "epic_id": epic_id})
        for node in nodes:
            entry = remote_items[node["key"]]
            response = entry.get("response") or {}
            project = response.get("project") or {}
            if not project_name and project.get("project_name"):
                project_name = project["project_name"]
            if entry.get("state") != "verified":
                raise ManifestError(f"{key}:{node['key']} state={entry.get('state')!r} 非 verified，"
                                    "不写入清单基线")
            parent_id = None
            if node["parent_key"] is not None:
                parent_id = key_to_id[node["parent_key"]]
                actual_parent = (response.get("parent_issue") or {}).get("id")
                if actual_parent is not None and actual_parent != parent_id:
                    raise ManifestError(f"{key}:{node['key']} 父级回读 {actual_parent} != "
                                        f"draft 父级 {parent_id}")
            items.append({
                "key": node["key"],
                "id": entry.get("issue_id"),
                "tracker_id": entry.get("tracker_id"),
                "module": key,
                "parent_id": parent_id,
                "name": entry.get("name") or node["name"],
                "sources": _normalise_sources(node["sources"], set(known_specs)),
            })

    plans = _plans_from_cache(Path(cache_dir))
    data = {
        "schema_version": MANIFEST_SCHEMA_VERSION,
        "project": {"id": project_id, "name": project_name or project_id},
        "source_revision": source_revision,
        "modules": modules,
        "items": items,
        "plans": plans,
    }
    validate(data, specs_dir=specs_dir, strict_counts=True)
    return data


def _plans_from_cache(cache_dir: Path) -> list[dict[str, Any]]:
    remote_plans = cache_dir / "planning" / "api" / "remote-plans.json"
    data = _read_json(remote_plans)
    items = data.get("items") or {}
    plans: list[dict[str, Any]] = []
    for key in ("plan.mind", "plan.gantt"):
        entry = items.get(key)
        if not isinstance(entry, dict) or not entry.get("plan_id"):
            raise ManifestError(f"{remote_plans} 缺少 {key} 的真实 plan_id")
        if entry.get("state") != "verified":
            raise ManifestError(f"{key} state={entry.get('state')!r} 非 verified")
        plans.append({"key": key, "id": str(entry["plan_id"]),
                      "type": entry.get("type"), "name": entry.get("name")})
    return plans


# --------------------------------------------------------------------------- #
# 序列化：顶层缩进，modules/items/plans 每项一行
# --------------------------------------------------------------------------- #


def dumps(data: dict[str, Any]) -> str:
    """稳定、可 diff 的清单文本；每个 module / item / plan 占一行。"""
    lines = ["{"]
    lines.append(f'  "schema_version": {MANIFEST_SCHEMA_VERSION},')
    lines.append(f'  "project": {json.dumps(data["project"], ensure_ascii=False)},')
    lines.append(f'  "source_revision": {json.dumps(data["source_revision"])},')
    for field in ("modules", "items", "plans"):
        entries = data.get(field) or []
        lines.append(f'  "{field}": [')
        for index, entry in enumerate(entries):
            suffix = "," if index < len(entries) - 1 else ""
            lines.append(f'    {json.dumps(entry, ensure_ascii=False, sort_keys=False)}{suffix}')
        lines.append("  ]" + ("," if field != "plans" else ""))
    lines.append("}")
    return "\n".join(lines) + "\n"


def save(path: Path = DEFAULT_MANIFEST, data: Optional[dict[str, Any]] = None) -> Path:
    if data is None:
        raise ManifestError("save 需要 data")
    target = Path(path)
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text(dumps(data), encoding="utf-8", newline="\n")
    return target


# --------------------------------------------------------------------------- #
# CLI
# --------------------------------------------------------------------------- #


def main(argv: Optional[list[str]] = None) -> int:
    for stream in (sys.stdout, sys.stderr):
        try:
            stream.reconfigure(encoding="utf-8", errors="replace")
        except (AttributeError, ValueError):
            pass
    parser = argparse.ArgumentParser(prog="manifest_store", description="CodeArts 轻量清单存储与校验")
    sub = parser.add_subparsers(dest="command", required=True)

    build = sub.add_parser("build", help="从本地镜像 .cache/codearts 生成清单")
    build.add_argument("--cache-dir", default=str(DEFAULT_CACHE_DIR))
    build.add_argument("--out", default=str(DEFAULT_MANIFEST))
    build.add_argument("--specs-dir", default=str(DEFAULT_SPECS_DIR))
    build.add_argument("--source-revision", required=True, help="清单对应的 40 位提交哈希")
    build.add_argument("--project-id", default="63a38a7675b34b5a8dfec42659837fe6")

    check = sub.add_parser("check", help="校验已有清单（结构 + SPEC 覆盖）")
    check.add_argument("--manifest", default=str(DEFAULT_MANIFEST))
    check.add_argument("--specs-dir", default=str(DEFAULT_SPECS_DIR))
    check.add_argument("--lenient", action="store_true", help="不强制 12/205/44/243 的固定规模")

    args = parser.parse_args(argv)
    try:
        if args.command == "build":
            data = build_from_cache(Path(args.cache_dir), source_revision=args.source_revision,
                                    project_id=args.project_id, specs_dir=Path(args.specs_dir))
            save(Path(args.out), data)
            summary = validate(data, specs_dir=Path(args.specs_dir))
            print(json.dumps({"written": args.out, **summary}, ensure_ascii=False))
            return 0
        data = load(Path(args.manifest), specs_dir=Path(args.specs_dir),
                    strict_counts=not args.lenient)
        summary = validate(data, specs_dir=Path(args.specs_dir), strict_counts=not args.lenient)
        print(json.dumps({"manifest": args.manifest, "ok": True, **summary}, ensure_ascii=False))
        return 0
    except ManifestError as exc:
        print(json.dumps({"ok": False, "error": str(exc)}, ensure_ascii=False), file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())