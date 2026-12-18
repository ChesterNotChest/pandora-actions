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

显式迁移映射（仅离线历史兼容）
------------------------------
主规格改名/合并（``backend--<x>`` → ``standard--backend-<x>``、``backend--security`` 并入
``backend--user``、个别 Requirement 换挂）后，清单与**冻结基线**里的旧名字不该被当成
「已无覆盖」。``openspec/codearts/spec-migrations.json``（``--spec-migrations`` 或
``CODEARTS_SPEC_MIGRATIONS``；结构与判据见 ``scripts/spec_migrations.py``）是唯一登记来源：
``validate`` / ``compare_to_baseline`` / ``freeze_baseline`` / ``build_from_cache`` 接受
``migrations`` 参数，把**已登记**的旧规格名/旧 Requirement 名归一后再判定。它**只改名字**：
ID / 模块 / 父级 / 名称 / 新增 / 真缺失照旧逐项失败；未登记的旧名照旧报错。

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
from typing import Any, Iterable, Optional, Sequence

MANIFEST_SCHEMA_VERSION = 1

_HERE = Path(__file__).resolve()
CODEARTS_DIR = _HERE.parents[1]                       # openspec/codearts
REPO_ROOT = _HERE.parents[3]                          # 仓库根
DEFAULT_MANIFEST = CODEARTS_DIR / "manifest.json"
#: 本地完整状态镜像：可用环境变量覆盖，避免把机器绝对路径写进文档/脚本。
DEFAULT_CACHE_DIR = Path(os.environ.get("CODEARTS_CACHE_DIR")
                         or (REPO_ROOT / ".cache" / "codearts"))
DEFAULT_SPECS_DIR = REPO_ROOT / "openspec" / "specs"

#: 显式迁移映射解析器（同目录 ``spec_migrations.py``）。本文件会被 ``audit/verify.py`` 用
#: importlib 直接加载，那时 ``scripts/`` 不在 sys.path 上，所以这里自行兜底加入。
if str(_HERE.parent) not in sys.path:
    sys.path.insert(0, str(_HERE.parent))
try:
    import spec_migrations  # noqa: E402  （同仓库脚本，只读解析迁移映射）
except Exception:            # pragma: no cover - 解析器随仓库提交，缺失即环境不完整
    spec_migrations = None


def load_migrations(path: Optional[Path] = None) -> tuple[Any, list[str]]:
    """读取显式迁移映射；返回 ``(映射或 None, 问题列表)``。

    文件不存在 = 没有登记任何映射（不是问题）；文件存在但读不了/结构非法 = 如实报告，
    调用方（尤其是写清单的 ``build``）必须据此失败，不能静默当没登记。
    """
    if spec_migrations is None:
        return None, [f"迁移映射解析器不可用：{_HERE.parent / 'spec_migrations.py'}"
                      "（旧规格名将按未登记处理，不会自动当合法）"]
    return spec_migrations.load_or_report(path)


#: 固定模块顺序（与 README 模块表一致），保证清单 diff 稳定。
MODULE_ORDER = ["user", "task", "journal", "goal", "task-user", "department",
                "user-department", "team", "user-team", "role-permission",
                "ai-report", "audit-log", "comment", "daily-item", "notification", "tag", "tag-target", "task-history", "customer", "membership", "customer-membership", "customer-task", "customer-user", "employee-contract", "common"]

TRACKER_EPIC, TRACKER_FEATURE, TRACKER_STORY = 5, 6, 7
#: 清单只承载这三种 tracker（**结构约束**，不是规模契约）。
MANIFEST_TRACKERS = (TRACKER_EPIC, TRACKER_FEATURE, TRACKER_STORY)

#: 初始化批次的冻结规模快照：这是**历史基线**，可以显式验证，但不再是默认永久上限。
#: 规模演进时不需要改代码：默认的 ``validate`` 不做规模比对，需要时显式传入 ``expect``/``baseline``。
INITIALIZATION_ITEM_PROFILE = {
    "modules": 12, "items": 205,
    "trackers": {TRACKER_EPIC: 12, TRACKER_FEATURE: 56, TRACKER_STORY: 137},
}
INITIALIZATION_PROFILE = {**INITIALIZATION_ITEM_PROFILE, "specs": 44, "requirements": 243}
LEGACY_PROFILES = {"initialization": INITIALIZATION_PROFILE,
                   "initialization-items": INITIALIZATION_ITEM_PROFILE}

#: 冻结基线（每次冻结点一份）：用于**跨冻结比较**，而不是拿常量当契约。
BASELINE_SCHEMA_VERSION = 1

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
             expect: Any = None, strict_counts: Optional[bool] = None,
             module_registry: Optional[Sequence[str]] = None,
             baseline: Any = None, migrations: Any = None) -> dict[str, Any]:
    """校验清单结构、层级、模块归属与当前 SPEC 覆盖；返回统计摘要。

    规模（例如初始化期的 12/205/44/243）**不是常量契约**：

    * 默认只做与规模无关的硬校验：ID 唯一、层级闭合、模块↔Epic 归属、
      每个 Epic 有 Feature、每个 Feature 有 Story、引用的 SPEC/Requirement 必须存在，
      且**当前 SPEC inventory 必须被完整覆盖**（新增 SPEC 未录入会直接报错，不会静默通过）。
    * ``expect`` 显式给出 profile（dict / profile 名 / 冻结基线路径）时才比对规模；
    * ``strict_counts=True`` 是兼容开关，等价于 ``expect='initialization-items'``；
    * ``module_registry`` 给出登记表时要求 modules key 集合完全一致（“模块来源”契约）；
    * ``baseline`` 给出冻结基线时做**跨冻结完整性**比对（缺失/新增/ID 漂移都要报）；
    * ``migrations`` 给出显式迁移映射时，**已登记**的旧规格名 / 旧 Requirement 名先归一，
      再做 SPEC 存在性、覆盖与冻结基线比对（改名/合并本身不算漂移）；未登记的名字照旧报错，
      不会因为「像旧名字」就放过。

    任何一条不满足都抛 :class:`ManifestError`。"""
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
    _require(len(module_ids) == len(modules), "modules 存在重复 id")
    declared_epics: dict[int, str] = {}
    for key in module_keys:
        epic_id = epic_of_module[key]
        previous = declared_epics.get(epic_id)
        _require(previous is None,
                 f"epic_id={epic_id} 被多个模块登记：{previous!r} 与 {key!r}")
        declared_epics[epic_id] = key
    if module_registry is not None:
        registry = [str(k) for k in module_registry]
        _require(set(module_keys) == set(registry),
                 f"modules key 集合与登记表不一致：{sorted(set(module_keys) ^ set(registry))}")

    item_keys: list[str] = []
    item_ids: set[int] = set()
    tracker_count: dict[int, int] = {}
    by_id: dict[int, dict[str, Any]] = {}
    for entry in items:
        _require(isinstance(entry, dict), f"item 项必须是对象：{entry!r}")
        key = entry.get("key")
        _require(isinstance(key, str) and key, f"item.key 非法：{entry!r}")
        _require(_is_int(entry.get("id")), f"item {key} 缺少整数 id")
        _require(_is_int(entry.get("tracker_id")), f"item {key} 缺少整数 tracker_id")
        _require(entry.get("tracker_id") in MANIFEST_TRACKERS,
                 f"item {key} tracker_id={entry.get('tracker_id')!r} 不在 Epic/Feature/Story 集合内")
        _require(entry.get("module") in module_keys,
                 f"item {key} 的 module={entry.get('module')!r} 不在 modules 中")
        parent = entry.get("parent_id")
        _require(parent is None or _is_int(parent), f"item {key} parent_id 非法：{parent!r}")
        _require(isinstance(entry.get("name"), str) and entry["name"].strip(),
                 f"item {key} 缺少 name")
        sources = entry.get("sources")
        _require(isinstance(sources, list), f"item {key} sources 必须是数组")
        if "retired" in entry:
            _require(entry["retired"] is True and key == "task.story.source-derivation"
                     and entry["id"] == 71163464 and entry["module"] == "task"
                     and entry["tracker_id"] == TRACKER_STORY and sources == [],
                     f"item {key} 的退役标记必须对应已登记的历史 Story，且不得声明当前覆盖")
        for source in sources:
            _require(isinstance(source, dict), f"item {key} 的 source 不是对象：{source!r}")
            spec = source.get("spec")
            reqs = source.get("requirements")
            _require(isinstance(spec, str) and spec, f"item {key} 的 source.spec 非法")
            _require(isinstance(reqs, list) and all(isinstance(r, str) and r for r in reqs),
                     f"item {key} 的 source.requirements 必须是非空字符串数组：{source!r}")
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
            # 跨模块挂父：父级与自身必须同属一个模块（同一业务表内才允许父子）。
            parent_module = by_id[parent].get("module")
            _require(parent_module == entry.get("module"),
                     f"{entry['key']} 的父级 {by_id[parent]['key']} 属于其他模块"
                     f"（{parent_module!r} != {entry.get('module')!r}）")
    # 每个模块恰好一个 Epic：登记的 epic_id 必须唯一，且**所有 Epic 都必须是某个模块的登记 Epic**
    # （同模块里的额外 Epic 也要拒绝，不能因为不再比对总数就放行）。
    for entry in items:
        if entry["tracker_id"] != TRACKER_EPIC:
            continue
        _require(entry["id"] in declared_epics,
                 f"Epic {entry['key']}（id={entry['id']}）不是任何模块登记的 epic_id："
                 "每个模块只允许一个 Epic")
    for key in module_keys:
        epic_id = epic_of_module[key]
        epic = by_id.get(epic_id)
        _require(epic is not None and epic["tracker_id"] == TRACKER_EPIC,
                 f"module {key} 的 epic_id={epic_id!r} 不是 items 中的 Epic")
        _require(epic["module"] == key, f"module {key} 的 epic_id 归属其他模块")
        children = [e for e in items if e.get("parent_id") == epic_id
                    and e["tracker_id"] == TRACKER_FEATURE]
        _require(bool(children), f"module {key} 的 Epic 下没有 Feature")

    # 结构契约（与规模无关）：Feature 必须承载至少一个 Story。
    for entry in items:
        if entry["tracker_id"] != TRACKER_FEATURE:
            continue
        stories = [e for e in items if e.get("parent_id") == entry["id"]
                   and e["tracker_id"] == TRACKER_STORY]
        _require(bool(stories), f"Feature {entry['key']} 下没有 Story")

    for entry in plans:
        _require(isinstance(entry, dict), f"plan 项必须是对象：{entry!r}")
        _require(isinstance(entry.get("key"), str) and entry["key"], "plan.key 非法")
        _require(isinstance(entry.get("id"), str) and entry["id"], f"plan {entry.get('key')} id 非法")
        _require(isinstance(entry.get("type"), str) and entry["type"], f"plan {entry.get('key')} type 非法")
        _require(isinstance(entry.get("name"), str) and entry["name"], f"plan {entry.get('key')} name 非法")

    coverage = _check_spec_coverage(data, _sources_by_spec(data, migrations=migrations),
                                    specs_dir,
                                    _sources_by_spec(data, trackers=(TRACKER_STORY,),
                                                     migrations=migrations))
    profile = derive_profile(data, specs_dir=specs_dir, coverage=coverage)

    expectation = resolve_expectation(expect)
    if expectation is None and strict_counts:
        # 兼容旧调用：显式要求「初始化批次的工作项规模」时才比对。
        expectation = resolve_expectation("initialization-items")
    problems = compare_profile(profile, expectation) if expectation else []
    _require(not problems, "清单规模与显式期望不一致：" + "；".join(problems))

    if baseline is not None:
        frozen = baseline if isinstance(baseline, dict) else load_baseline(baseline)
        frozen_problems = compare_to_baseline(data, frozen, specs_dir=specs_dir,
                                              migrations=migrations)
        _require(not frozen_problems, "清单相对冻结基线发生漂移：" + "；".join(frozen_problems))

    return {"modules": len(modules), "items": len(items), "trackers": profile["trackers"],
            "plans": len(plans), "specs": coverage["specs"],
            "requirements": coverage["requirements"], "profile": profile,
            "expectation": expectation, "baseline_checked": baseline is not None}


# --------------------------------------------------------------------------- #
# 规模派生 / 显式期望 / 冻结基线
# --------------------------------------------------------------------------- #


def _sources_by_spec(data: dict[str, Any], *,
                     trackers: Optional[tuple[int, ...]] = None,
                     migrations: Any = None) -> dict[str, set[str]]:
    """从 items 的 sources 汇总 ``{spec: {Requirement}}``（去重）。

    ``trackers`` 给定时只统计这些 tracker（例如只取 Story 的来源）。
    ``migrations`` 给定时按**显式登记**的迁移映射归一：改名/合并（含单条 Requirement 换挂）
    后，旧名字仍能对上当前 SPEC，不会出现「假的不存在 / 覆盖缺失」；未登记的名字原样保留，
    照旧判失败。归一只影响这份**判定副本**，不改写清单里的证据文本。

    规格键**始终登记**：``requirements`` 为空也要参与「引用的 SPEC 必须存在」校验，
    不能因为列表为空就静默放过。
    """
    out: dict[str, set[str]] = {}
    for entry in data.get("items") or []:
        if trackers is not None and entry.get("tracker_id") not in trackers:
            continue
        for source in entry.get("sources") or []:
            if not isinstance(source, dict) or not isinstance(source.get("spec"), str):
                continue
            spec = source["spec"]
            out.setdefault(migrations.spec(spec) if migrations is not None else spec, set())
            for requirement in source.get("requirements") or []:
                if not isinstance(requirement, str) or not requirement:
                    continue
                if migrations is not None:
                    targets = migrations.pairs(spec, [requirement])
                else:
                    targets = [(spec, requirement)]
                for target_spec, target_requirement in targets:
                    out.setdefault(target_spec, set()).add(target_requirement)
    return out


def derive_profile(data: dict[str, Any], *, specs_dir: Optional[Path] = None,
                   coverage: Optional[dict[str, int]] = None) -> dict[str, Any]:
    """从清单（必要时结合真实 SPEC inventory）**派生**规模画像；不读任何规模常量。"""
    by_tracker: dict[int, int] = {}
    for entry in data.get("items") or []:
        tracker = entry.get("tracker_id") if isinstance(entry, dict) else None
        if _is_int(tracker):
            by_tracker[tracker] = by_tracker.get(tracker, 0) + 1
    if coverage is None:
        sources = _sources_by_spec(data)
        coverage = {"specs": len(sources),
                    "requirements": sum(len(v) for v in sources.values())}
    profile: dict[str, Any] = {
        "modules": len(data.get("modules") or []),
        "items": len(data.get("items") or []),
        "trackers": {t: by_tracker.get(t, 0) for t in MANIFEST_TRACKERS},
        "specs": coverage["specs"], "requirements": coverage["requirements"],
    }
    if specs_dir is not None:
        known = spec_requirements(specs_dir)
        profile["spec_inventory"] = {"specs": len(known),
                                     "requirements": sum(len(v) for v in known.values())}
    return profile


def resolve_expectation(expect: Any) -> Optional[dict[str, Any]]:
    """把 profile 名 / dict / 冻结基线（路径或对象）解析成规模画像；``None`` 表示不比对规模。"""
    if expect is None:
        return None
    if isinstance(expect, str):
        if expect in LEGACY_PROFILES:
            return dict(LEGACY_PROFILES[expect])
        candidate = Path(expect)
        if candidate.is_file():
            return dict(load_baseline(candidate).get("profile") or {})
        raise ManifestError(f"未知的期望 profile 名或冻结基线路径：{expect!r}")
    if isinstance(expect, Path):
        return dict(load_baseline(expect).get("profile") or {})
    if isinstance(expect, dict):
        profile = expect.get("profile")
        if isinstance(profile, dict):
            return dict(profile)
        return {k: (dict(v) if isinstance(v, dict) else v) for k, v in expect.items()}
    raise ManifestError(f"expect 类型不支持：{type(expect).__name__}")


def compare_profile(derived: dict[str, Any], expected: Optional[dict[str, Any]]) -> list[str]:
    """只比对 ``expected`` 里**显式给出**的键；返回问题列表（空 = 一致）。"""
    if not expected:
        return []
    problems: list[str] = []
    for key, want in expected.items():
        if key == "spec_inventory":
            continue
        if key == "trackers" and isinstance(want, dict):
            have = derived.get("trackers") or {}
            normalized = {}
            for tracker, count in have.items():
                try:
                    normalized[int(tracker)] = count
                except (TypeError, ValueError):
                    normalized[tracker] = count
            for tracker, count in want.items():
                try:
                    tracker_key: Any = int(tracker)
                except (TypeError, ValueError):
                    tracker_key = tracker
                actual = normalized.get(tracker_key)
                if actual != count:
                    problems.append(f"tracker {tracker_key} 数量 {actual} != 期望 {count}")
            continue
        have_value = derived.get(key)
        if have_value != want:
            problems.append(f"{key} 实际 {have_value} != 期望 {want}")
    return problems


def freeze_baseline(data: dict[str, Any], *, specs_dir: Optional[Path] = None,
                    frozen_at: Optional[str] = None, note: str = "",
                    migrations: Any = None) -> dict[str, Any]:
    """生成**冻结基线**：派生画像 + 每个工作项的永久映射 + 每个 SPEC 的 Requirement 集合。

    比常量更可演进：后续冻结或 ``check --baseline`` 与它比对，即可发现缺失/新增/漂移。

    ``migrations`` 给定时按显式映射把旧规格名/旧 Requirement 名归一后再写入基线，这样
    **新冻结的基线一律是当前名字**，后续比较无需再解释改名（旧基线仍可解释）。
    """
    coverage = _check_spec_coverage(data, _sources_by_spec(data, migrations=migrations), specs_dir,
                                    _sources_by_spec(data, trackers=(TRACKER_STORY,),
                                                     migrations=migrations))
    profile = derive_profile(data, specs_dir=specs_dir, coverage=coverage)
    items: dict[str, Any] = {}
    for entry in data.get("items") or []:
        items[str(entry["id"])] = {"key": entry.get("key"), "tracker_id": entry.get("tracker_id"),
                                   "module": entry.get("module"), "parent_id": entry.get("parent_id"),
                                   "name": entry.get("name")}
    specs: dict[str, set[str]] = _sources_by_spec(data, migrations=migrations)
    if specs_dir is not None:
        for spec, reqs in spec_requirements(specs_dir).items():
            specs.setdefault(spec, set()).update(reqs)
    return {"baseline_schema_version": BASELINE_SCHEMA_VERSION,
            "project": data.get("project"), "source_revision": data.get("source_revision"),
            "frozen_at": frozen_at or _now_utc(), "note": note, "profile": profile,
            "items": items, "specs": {s: sorted(r) for s, r in sorted(specs.items())}}


def compare_to_baseline(data: dict[str, Any], baseline: dict[str, Any], *,
                        specs_dir: Optional[Path] = None,
                        migrations: Any = None) -> list[str]:
    """把当前清单与冻结基线逐项比对（缺失/新增/字段漂移/Requirement 减少）；空 = 一致。

    ``migrations`` 给定时，冻结基线里**改名/合并前**的 SPEC 与 Requirement 名先按显式登记
    映射归一，再判断「是否仍被覆盖」：改名本身不算漂移，单条 Requirement 换挂到别的规格也
    不算丢失。映射**只改名字**——ID / 模块 / 父级 / 名称 / 新增 / 真缺失照旧逐项失败，
    绝不用映射把真实漂移糊过去。
    """

    def _moved(spec: str, requirement: str) -> list[tuple[str, str]]:
        if migrations is None:
            return [(spec, requirement)]
        return migrations.pairs(spec, [requirement])

    problems: list[str] = []
    frozen_items = baseline.get("items") or {}
    current = {str(entry["id"]): entry for entry in data.get("items") or []}

    def _order(value: str):
        return int(value) if str(value).lstrip("-").isdigit() else 0

    missing = sorted(set(frozen_items) - set(current), key=_order)
    added = sorted(set(current) - set(frozen_items), key=_order)
    if missing:
        problems.append(f"冻结基线中 {len(missing)} 项在新清单缺失：{missing[:5]}")
    if added:
        problems.append(f"新清单新增 {len(added)} 项（如属有意演进需重新冻结）：{added[:5]}")
    for issue_id in sorted(set(frozen_items) & set(current), key=_order):
        want, have = frozen_items[issue_id], current[issue_id]
        for field in ("key", "tracker_id", "module", "parent_id", "name"):
            if want.get(field) != have.get(field):
                problems.append(f"{issue_id}: {field} 基线={want.get(field)!r} "
                                f"当前={have.get(field)!r}")

    frozen_specs = baseline.get("specs")
    if isinstance(frozen_specs, dict):
        current_specs = _sources_by_spec(data, migrations=migrations)
        if specs_dir is not None:
            for spec, reqs in spec_requirements(specs_dir).items():
                current_specs.setdefault(spec, set()).update(reqs)
        for spec, reqs in sorted(frozen_specs.items()):
            if not isinstance(reqs, list):
                continue
            target_spec = migrations.spec(spec) if migrations is not None else spec
            have = current_specs.get(target_spec)
            if have is None:
                problems.append(f"冻结基线中的 SPEC {spec} 在新清单已无覆盖"
                                + (f"（已按迁移映射查 {target_spec}）" if target_spec != spec else ""))
                continue
            gone: list[str] = []
            for requirement in reqs:
                if any(req not in current_specs.get(target, ())
                       for target, req in _moved(spec, requirement)):
                    gone.append(requirement)
            if gone:
                problems.append(f"{spec}: 基线 Requirement 在新清单缺失：{gone[:5]}")

    scale = {k: v for k, v in (baseline.get("profile") or {}).items()
             if k in ("modules", "items", "trackers")}
    problems.extend(compare_profile(derive_profile(data), scale))
    return problems


def load_baseline(path: Path | str) -> dict[str, Any]:
    """读取冻结基线；schema 版本不符直接拒绝（不把别的 JSON 当基线）。"""
    try:
        raw = json.loads(Path(path).read_text(encoding="utf-8"))
    except (OSError, ValueError) as exc:
        raise ManifestError(f"冻结基线无法读取：{path}（{exc}）") from exc
    if not isinstance(raw, dict):
        raise ManifestError(f"冻结基线不是 JSON 对象：{path}")
    if raw.get("baseline_schema_version") != BASELINE_SCHEMA_VERSION:
        raise ManifestError(
            f"冻结基线 schema 版本必须是 {BASELINE_SCHEMA_VERSION}：{path}")
    if not isinstance(raw.get("items"), dict) or not isinstance(raw.get("profile"), dict):
        raise ManifestError(f"冻结基线缺少 items/profile：{path}")
    return raw


def save_baseline(path: Path | str, baseline: dict[str, Any]) -> Path:
    """写出冻结基线（稳定排序、每行一个键，便于 diff）。"""
    target = Path(path)
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text(json.dumps(baseline, ensure_ascii=False, indent=2, sort_keys=True) + "\n",
                      encoding="utf-8", newline="\n")
    return target


def _now_utc() -> str:
    from datetime import datetime, timezone
    return datetime.now(timezone.utc).isoformat(timespec="seconds")


def _check_spec_coverage(data: dict[str, Any], sources_by_spec: dict[str, Any],
                         specs_dir: Optional[Path],
                         story_sources_by_spec: Optional[dict[str, Any]] = None,
                         migrations: Any = None) -> dict[str, int]:
    """清单引用的 SPEC / Requirement 必须真实存在，且**当前 SPEC inventory 必须被完整覆盖**。

    覆盖判定以 **Story 来源**为准：Epic/Feature 上的来源仍然必须有效（引用真实 SPEC/Requirement），
    但只有祖先来源、没有任何 Story 承载某条 Requirement 时视为**未覆盖**，不允许用层级来源冒充。

    传入的两份来源表由调用方按 ``migrations`` 归一；这里只在兜底自建 Story 来源表时沿用同一映射。
    """
    counts = {"specs": len(sources_by_spec),
              "requirements": sum(len(set(v)) for v in sources_by_spec.values())}
    if specs_dir is None:
        return counts
    if story_sources_by_spec is None:
        story_sources_by_spec = _sources_by_spec(data, trackers=(TRACKER_STORY,),
                                                 migrations=migrations)
    known = spec_requirements(specs_dir)
    if not known:
        raise ManifestError(f"找不到任何主 SPEC：{specs_dir}")
    for spec, reqs in sorted(sources_by_spec.items()):
        _require(spec in known, f"清单引用了不存在的 SPEC：{spec}")
        unknown = sorted(set(reqs) - set(known[spec]))
        _require(not unknown, f"{spec} 引用了不存在的 Requirement：{unknown[:5]}")
    for spec in sorted(known):
        covered = set(story_sources_by_spec.get(spec) or ())
        missing = sorted(set(known[spec]) - covered)
        _require(not missing,
                 f"{spec} 的 Requirement 未被任何 Story 覆盖（Epic/Feature 来源不算）："
                 f"{missing[:5]}")
    uncovered_specs = sorted(set(known) - set(story_sources_by_spec))
    _require(not uncovered_specs,
             f"当前 SPEC inventory 中未被任何 Story 覆盖的 SPEC：{uncovered_specs[:5]}")
    return {"specs": len(sources_by_spec),
            "requirements": sum(len(set(v)) for v in sources_by_spec.values())}


def load(path: Path = DEFAULT_MANIFEST, *, specs_dir: Optional[Path] = DEFAULT_SPECS_DIR,
         strict_counts: Optional[bool] = None, **kwargs: Any) -> dict[str, Any]:
    """读取并校验清单；``**kwargs`` 透传 ``validate``（``expect`` / ``module_registry`` / ``baseline``）。"""
    try:
        data = json.loads(Path(path).read_text(encoding="utf-8"))
    except (OSError, ValueError) as exc:
        raise ManifestError(f"清单无法读取：{path}（{exc}）") from exc
    validate(data, specs_dir=specs_dir, strict_counts=strict_counts, **kwargs)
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
                          "sources": story.get("sources") or [],
                          "retired": story.get("retired") is True})
    return nodes


def _normalise_sources(sources: Iterable[Any], spec_names: set[str],
                       migrations: Any = None) -> list[dict[str, Any]]:
    """把 draft 的 sources 归并成 ``[{"spec", "requirements"}]``（保序、去重）。

    ``migrations`` 给定时按显式映射归一成**当前**规格名与 Requirement 名：清单保存的是
    「当前来源映射」，而草稿可能仍是改名前的旧写法。未登记的名字照旧报错。
    """
    merged: dict[str, list[str]] = {}
    order: list[str] = []
    for source in sources:
        if not isinstance(source, dict):
            continue
        spec = source.get("spec")
        if not isinstance(spec, str) or not spec:
            continue
        target_spec = migrations.spec(spec) if migrations is not None else spec
        if target_spec not in spec_names:
            raise ManifestError(f"draft 引用了不存在的主 SPEC：{spec}")
        for requirement in source.get("requirements") or []:
            if not isinstance(requirement, str) or not requirement:
                raise ManifestError(
                    f"draft 的 source.requirements 含非字符串项：{spec}／{requirement!r}")
            if migrations is not None:
                targets = migrations.pairs(spec, [requirement])
            else:
                targets = [(spec, requirement)]
            for requirement_spec, target_requirement in targets:
                if requirement_spec not in spec_names:
                    raise ManifestError(
                        f"draft 引用了不存在的主 SPEC：{requirement_spec}"
                        f"（来源 {spec}／{requirement!r} 的迁移映射目标）")
                if requirement_spec not in merged:
                    merged[requirement_spec] = []
                    order.append(requirement_spec)
                if target_requirement not in merged[requirement_spec]:
                    merged[requirement_spec].append(target_requirement)
    return [{"spec": spec, "requirements": merged[spec]} for spec in order]


def build_from_cache(cache_dir: Path = DEFAULT_CACHE_DIR, *,
                     source_revision: str, project_id: str,
                     specs_dir: Path = DEFAULT_SPECS_DIR,
                     migrations: Any = None) -> dict[str, Any]:
    """从 ``<cache>/modules/<key>/{draft,remote}.json`` 生成清单（不读远端）。

    ``migrations`` 给定时，草稿里改名前的旧规格名/旧 Requirement 名按显式映射归一后写入
    清单：清单记录的永远是**当前**来源映射（未登记的旧名照旧报错，不自动当合法）。
    """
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
            manifest_item = {
                "key": node["key"],
                "id": entry.get("issue_id"),
                "tracker_id": entry.get("tracker_id"),
                "module": key,
                "parent_id": parent_id,
                "name": entry.get("name") or node["name"],
                "sources": _normalise_sources(node["sources"], set(known_specs), migrations),
            }
            if node.get("retired"):
                manifest_item["retired"] = True
            items.append(manifest_item)

    plans = _plans_from_cache(Path(cache_dir))
    data = {
        "schema_version": MANIFEST_SCHEMA_VERSION,
        "project": {"id": project_id, "name": project_name or project_id},
        "source_revision": source_revision,
        "modules": modules,
        "items": items,
        "plans": plans,
    }
    validate(data, specs_dir=specs_dir, module_registry=MODULE_ORDER)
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

    migrate_help = ("显式迁移映射 JSON（旧规格名 / 旧 Requirement 名 → 当前名字）：默认 "
                    "openspec/codearts/spec-migrations.json，可用 CODEARTS_SPEC_MIGRATIONS 覆盖。"
                    "**仅离线历史兼容**：只归一判定副本与新建清单的来源映射，不改写已有清单、"
                    "冻结基线或远端文本；未登记的旧名照旧报错")

    build = sub.add_parser("build", help="从本地镜像 .cache/codearts 生成清单")
    build.add_argument("--cache-dir", default=str(DEFAULT_CACHE_DIR))
    build.add_argument("--out", default=str(DEFAULT_MANIFEST))
    build.add_argument("--specs-dir", default=str(DEFAULT_SPECS_DIR))
    build.add_argument("--source-revision", required=True, help="清单对应的 40 位提交哈希")
    build.add_argument("--project-id", default="63a38a7675b34b5a8dfec42659837fe6")
    build.add_argument("--spec-migrations", default=None, help=migrate_help)

    check = sub.add_parser("check", help="校验已有清单（结构 + 当前 SPEC 覆盖 + 可选冻结基线）")
    check.add_argument("--manifest", default=str(DEFAULT_MANIFEST))
    check.add_argument("--specs-dir", default=str(DEFAULT_SPECS_DIR))
    check.add_argument("--expect-profile", choices=sorted(LEGACY_PROFILES), default=None,
                       help="显式按历史快照校验规模（默认不做固定规模比对）")
    check.add_argument("--baseline", default=None,
                       help="与冻结基线逐项比对：缺失/新增/字段漂移/Requirement 减少都要报；"
                            "冻结时的旧规格名按 --spec-migrations 归一后比对（改名不算漂移，"
                            "ID/模块/父级/名称漂移照旧失败）")
    check.add_argument("--lenient", action="store_true",
                       help="兼容旧命令：跳过模块登记表一致性（规模默认已不再固定）")
    check.add_argument("--spec-migrations", default=None, help=migrate_help)

    freeze = sub.add_parser("freeze", help="生成冻结基线（派生画像 + 永久映射 + SPEC Requirement）")
    freeze.add_argument("--manifest", default=str(DEFAULT_MANIFEST))
    freeze.add_argument("--specs-dir", default=str(DEFAULT_SPECS_DIR))
    freeze.add_argument("--out", required=True)
    freeze.add_argument("--note", default="")
    freeze.add_argument("--spec-migrations", default=None, help=migrate_help)

    args = parser.parse_args(argv)
    try:
        migrations_path = Path(args.spec_migrations) if args.spec_migrations else None
        migrations, migration_problems = load_migrations(migrations_path)
        if migration_problems:
            # 登记坏了 = 旧规格名会静默退回「未登记」：任何命令都不得当作成功
            for problem in migration_problems:
                print(json.dumps({"ok": False, "error": problem}, ensure_ascii=False),
                      file=sys.stderr)
            return 1
        if args.command == "build":
            data = build_from_cache(Path(args.cache_dir), source_revision=args.source_revision,
                                    project_id=args.project_id, specs_dir=Path(args.specs_dir),
                                    migrations=migrations)
            save(Path(args.out), data)
            summary = validate(data, specs_dir=Path(args.specs_dir), module_registry=MODULE_ORDER,
                               migrations=migrations)
            print(json.dumps({"written": args.out, **summary}, ensure_ascii=False))
            return 0
        if args.command == "freeze":
            data = load(Path(args.manifest), specs_dir=Path(args.specs_dir),
                        migrations=migrations)
            frozen = freeze_baseline(data, specs_dir=Path(args.specs_dir), note=args.note,
                                     migrations=migrations)
            save_baseline(Path(args.out), frozen)
            print(json.dumps({"frozen": args.out, "note": args.note,
                              "profile": frozen["profile"], "items": len(frozen["items"]),
                              "specs": len(frozen["specs"])}, ensure_ascii=False))
            return 0
        registry = None if args.lenient else MODULE_ORDER
        data = load(Path(args.manifest), specs_dir=Path(args.specs_dir),
                    expect=args.expect_profile, baseline=args.baseline, module_registry=registry,
                    migrations=migrations)
        summary = validate(data, specs_dir=Path(args.specs_dir), expect=args.expect_profile,
                           baseline=args.baseline, module_registry=registry,
                           migrations=migrations)
        print(json.dumps({"manifest": args.manifest, "ok": True, **summary}, ensure_ascii=False))
        return 0
    except ManifestError as exc:
        print(json.dumps({"ok": False, "error": str(exc)}, ensure_ascii=False), file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
