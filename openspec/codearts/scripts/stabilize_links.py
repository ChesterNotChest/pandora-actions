#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""CodeArts 反向链接固定提交迁移工具（stabilize links）。

目标：把 205 条工作项描述里的**唯一目标形态**反向链接的仓库/分支前缀，精确换为固定提交：

* 旧前缀：``https://github.com/ChesterNotChest/pandora-actions/blob/spec-codearts-init/openspec/specs/``
* 新前缀：``https://github.com/ChesterNotChest/pandora-actions/blob/90b0673.../openspec/specs/``

除该精确前缀外，任何文字（普通文本、其它分支或其它路径的链接、锚文本）一律不改。
稳定反链目标固定为 ``90b0673acd9cb0b6306ea674bd905bccc2073d00``。

安全约束（与 ``codearts_req`` 同源）：

* 白名单来自共同 ``openspec/codearts/manifest.json``：schema_version、固定提交、项目、205 项必须一致；
  缺失 manifest 时只允许离线自检（``selfcheck``），**绝不自造 ID**。
* 操作白名单只有 ``ShowIssueV4``（读）与 ``UpdateIssueV4``（写）；写请求 body **只传 description**，
  绝不新建 / 删除工作项或需求。
* 写前落 intent + 完整 ``ShowIssueV4`` 快照；写后逐项 Show 回读比对：除 ``description`` / ``updated_time``
  外所有字段必须完全一致，且描述必须**正好等于**旧前缀到新前缀的纯替换结果。
* 新描述里出现的每条 ``openspec/specs/`` 路径都必须在固定 commit 真实存在（本仓 ``git cat-file
  --batch-check`` 批量检查）；缺失即阻断该条，不写出断链。
* 写结果不明确（超时 / 无输出 / 网络类 / 5xx）记 ``unknown_outcome`` 并**立即中止**；只允许 ``recover``
  只读核对，禁止盲重试。
* checkpoint 不完整（未全量扫描、缺条目、存在未解决写状态）阻断写入。
* 运行过程与快照只落在 ``.cache/codearts/link-migration/``；只用官方 KooCLI 与标准库，
  不读取、不打印、不落盘任何密钥；控制台只输出摘要，不回显大段描述。
"""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import re
import subprocess
import sys
import uuid
from collections import Counter
from dataclasses import dataclass
from datetime import datetime, timezone
from pathlib import Path
from typing import Any, Iterable, Optional, Sequence

_SCRIPT_DIR = Path(__file__).resolve().parent
if str(_SCRIPT_DIR) not in sys.path:
    sys.path.insert(0, str(_SCRIPT_DIR))

import codearts_req as cr  # noqa: E402

# --------------------------------------------------------------------------- #
# 常量
# --------------------------------------------------------------------------- #

SCHEMA_VERSION = 1
FIXED_REVISION = "90b0673acd9cb0b6306ea674bd905bccc2073d00"
REPO_URL = "https://github.com/ChesterNotChest/pandora-actions"
OLD_REPO_URL = f"{REPO_URL}/blob/spec-codearts-init"
FIXED_REPO_URL = f"{REPO_URL}/blob/{FIXED_REVISION}"
SPEC_DIR = "openspec/specs"
OLD_SPEC_PREFIX = f"{OLD_REPO_URL}/{SPEC_DIR}/"
FIXED_SPEC_PREFIX = f"{FIXED_REPO_URL}/{SPEC_DIR}/"
OLD_BRANCH = "spec-codearts-init"

EXPECTED_ITEM_COUNT = 205
DEFAULT_PROJECT_ID = cr.DEFAULT_PROJECT_ID

_REPO_ROOT = Path(__file__).resolve().parents[3]
DEFAULT_MANIFEST = _SCRIPT_DIR.parent / "manifest.json"
DEFAULT_CACHE_DIR = _REPO_ROOT / ".cache" / "codearts"
LINK_SUBDIR = "link-migration"

#: 这些状态说明上一次写操作结果未确认或已确认异常，apply 必须阻断，只能靠 recover 只读解决。
BLOCKING_STATES = ("updating", "unknown_outcome", "verify_failed", "drift")
#: 这些状态说明全量扫描还不完整，apply 必须阻断。
INCOMPLETE_STATES = ("scan_failed",) + BLOCKING_STATES

#: URL 之后的终止字符：属性引号、空白、标签、括号等。
_PATH_STOP_RE = re.compile(r"[\s\"'<>)\]}，。；]")
_SPEC_KEY_RE = re.compile(r"^[A-Za-z0-9][A-Za-z0-9._-]*$")

#: 本工具只允许这两个官方操作：绝不新建或删除工作项 / 需求。
READ_OPERATION = "ShowIssueV4"
WRITE_OPERATION = "UpdateIssueV4"


class ManifestError(cr.PreconditionError):
    """共同 manifest 缺失、结构非法或与白名单不一致。"""


class CheckpointIncomplete(cr.PreconditionError):
    """迁移 checkpoint 不完整，拒绝写入。"""


class SpecCheckError(cr.PreconditionError):
    """无法在固定 commit 上核验 SPEC 路径（git 不可用 / 输出异常）。"""


def _now() -> str:
    return datetime.now(timezone.utc).isoformat(timespec="seconds")


def _run_id() -> str:
    stamp = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%SZ")
    return f"{stamp}-{uuid.uuid4().hex[:8]}"


def _sha256(text: str) -> str:
    return hashlib.sha256(text.encode("utf-8")).hexdigest()


def _is_int(value: Any) -> bool:
    return isinstance(value, int) and not isinstance(value, bool)


def _print(payload: Any) -> None:
    print(json.dumps(payload, ensure_ascii=False, indent=2))


# --------------------------------------------------------------------------- #
# Manifest（共同轻量清单）
# --------------------------------------------------------------------------- #


@dataclass(frozen=True)
class ModuleEntry:
    key: str
    id: int
    name: str
    epic_id: Optional[int]


@dataclass(frozen=True)
class SourceRef:
    spec: str
    requirements: tuple


@dataclass(frozen=True)
class ItemEntry:
    key: str
    id: int
    tracker_id: int
    module: str          # 已解析为 manifest modules 的 key
    parent_id: Optional[int]
    name: str
    sources: tuple


@dataclass
class Manifest:
    path: Path
    project_id: str
    project_name: str
    source_revision: str
    modules: dict
    items: dict
    plans: list
    warnings: list

    @property
    def item_ids(self) -> set:
        return {item.id for item in self.items.values()}

    def module_of(self, item: ItemEntry) -> ModuleEntry:
        return self.modules[item.module]


def _as_text(value: Any, what: str) -> str:
    if not isinstance(value, str) or not value.strip():
        raise ManifestError(f"{what} 必须是非空字符串：{value!r}")
    return value


def load_manifest(path: Path | str = DEFAULT_MANIFEST, *,
                  expected_count: int = EXPECTED_ITEM_COUNT,
                  expected_project_id: Optional[str] = DEFAULT_PROJECT_ID) -> Manifest:
    """加载并严格校验共同 manifest。任何不一致都抛 ManifestError（阻断）。"""
    p = Path(path)
    if not p.exists():
        raise ManifestError(
            f"共同 manifest 不存在：{p}；离线实现可运行 stabilize_links selfcheck，"
            "但绝不能自造 ID 或跳过多清单核验")
    try:
        raw = json.loads(p.read_text(encoding="utf-8"))
    except (OSError, ValueError) as exc:
        raise ManifestError(f"manifest 读取失败：{exc}") from exc
    if not isinstance(raw, dict):
        raise ManifestError("manifest 顶层必须是 JSON 对象")

    version = raw.get("schema_version")
    if version != SCHEMA_VERSION:
        raise ManifestError(f"manifest schema_version 必须是 {SCHEMA_VERSION}，实际 {version!r}")

    project = raw.get("project")
    if not isinstance(project, dict):
        raise ManifestError("manifest 缺少 project 对象")
    project_id = _as_text(project.get("id"), "project.id")
    if not re.fullmatch(r"[0-9a-fA-F]{32}", project_id):
        raise ManifestError(f"project.id 必须是 32 位 ID：{project_id!r}")
    if expected_project_id and project_id != expected_project_id:
        raise ManifestError(f"manifest 项目 {project_id!r} 与期望项目 {expected_project_id!r} 不一致")
    project_name = _as_text(project.get("name"), "project.name")

    revision = raw.get("source_revision")
    if revision != FIXED_REVISION:
        raise ManifestError(f"manifest source_revision 必须是固定提交 {FIXED_REVISION}：{revision!r}")

    modules_raw = raw.get("modules")
    if not isinstance(modules_raw, list) or not modules_raw:
        raise ManifestError("manifest modules 必须是非空数组")
    modules: dict = {}
    module_names: dict = {}
    for entry in modules_raw:
        if not isinstance(entry, dict):
            raise ManifestError("manifest modules 元素必须是对象")
        key = _as_text(entry.get("key"), "modules[].key")
        if key in modules:
            raise ManifestError(f"modules 存在重复 key：{key!r}")
        mid = entry.get("id")
        if not _is_int(mid):
            raise ManifestError(f"modules[{key}].id 必须是整数：{mid!r}")
        name = _as_text(entry.get("name"), f"modules[{key}].name")
        epic_id = entry.get("epic_id")
        if epic_id is not None and not _is_int(epic_id):
            raise ManifestError(f"modules[{key}].epic_id 必须是整数或 null：{epic_id!r}")
        modules[key] = ModuleEntry(key=key, id=mid, name=name, epic_id=epic_id)
        if name in module_names and module_names[name] != key:
            raise ManifestError(f"模块名 {name!r} 对应多个 key，manifest 不自洽")
        module_names[name] = key

    items_raw = raw.get("items")
    if not isinstance(items_raw, list):
        raise ManifestError("manifest items 必须是数组")
    if len(items_raw) != expected_count:
        raise ManifestError(
            f"manifest items 必须恰好 {expected_count} 项（205 项白名单），实际 {len(items_raw)} 项")

    items: dict = {}
    item_ids: set = set()
    for entry in items_raw:
        if not isinstance(entry, dict):
            raise ManifestError("manifest items 元素必须是对象")
        key = _as_text(entry.get("key"), "items[].key")
        if key in items:
            raise ManifestError(f"items 存在重复 key：{key!r}")
        try:
            cr.validate_source_key(key)
        except cr.PreconditionError as exc:
            raise ManifestError(f"items[{key}].key 非法：{exc}") from exc
        iid = entry.get("id")
        if not _is_int(iid):
            raise ManifestError(f"items[{key}].id 必须是整数：{iid!r}")
        if iid in item_ids:
            raise ManifestError(f"items 存在重复 id：{iid}")
        item_ids.add(iid)
        tracker_id = entry.get("tracker_id")
        if not _is_int(tracker_id) or tracker_id not in cr.TRACKER_NAMES:
            raise ManifestError(f"items[{key}].tracker_id 未知：{tracker_id!r}")
        raw_module = _as_text(entry.get("module"), f"items[{key}].module")
        if raw_module in modules:
            module_key = raw_module
        elif raw_module in module_names:
            module_key = module_names[raw_module]
        else:
            raise ManifestError(f"items[{key}].module 不在 manifest modules 中：{raw_module!r}")
        parent_id = entry.get("parent_id")
        if parent_id is not None and not _is_int(parent_id):
            raise ManifestError(f"items[{key}].parent_id 必须是整数或 null：{parent_id!r}")
        name = _as_text(entry.get("name"), f"items[{key}].name")
        sources_raw = entry.get("sources")
        if not isinstance(sources_raw, list):
            raise ManifestError(f"items[{key}].sources 必须是数组")
        sources = []
        for source in sources_raw:
            if not isinstance(source, dict):
                raise ManifestError(f"items[{key}].sources 元素必须是对象")
            spec = _as_text(source.get("spec"), f"items[{key}].sources[].spec")
            if not _SPEC_KEY_RE.match(spec):
                raise ManifestError(f"items[{key}] 的 spec 名非法：{spec!r}")
            requirements = source.get("requirements", [])
            if not isinstance(requirements, list):
                raise ManifestError(f"items[{key}].sources[{spec}].requirements 必须是数组")
            sources.append(SourceRef(spec=spec, requirements=tuple(str(r) for r in requirements)))
        items[key] = ItemEntry(key=key, id=iid, tracker_id=tracker_id, module=module_key,
                               parent_id=parent_id, name=name, sources=tuple(sources))

    plans = raw.get("plans", [])
    if not isinstance(plans, list):
        raise ManifestError("manifest plans 必须是数组")

    warnings = []
    for item in items.values():
        if item.parent_id is not None and item.parent_id not in item_ids:
            warnings.append(f"items[{item.key}].parent_id={item.parent_id} 不在 205 项中")
    return Manifest(path=p, project_id=project_id, project_name=project_name,
                    source_revision=revision, modules=modules, items=items,
                    plans=list(plans), warnings=warnings)


def compare_issue_to_manifest(issue: dict, manifest: Manifest, item: ItemEntry) -> list:
    """回读项与 manifest 白名单的 id / 父级 / type / module / name 必须一致。"""
    diffs = []
    if cr.issue_id_of(issue) != item.id:
        diffs.append(f"id:{cr.issue_id_of(issue)!r}!={item.id}")
    tracker = cr.nested_id_of(issue, "tracker")
    if tracker != item.tracker_id:
        diffs.append(f"tracker.id:{tracker!r}!={item.tracker_id}")
    parent = cr.nested_id_of(issue, "parent_issue")
    expected_parent = item.parent_id if item.parent_id is not None else None
    if parent != expected_parent:
        diffs.append(f"parent_issue.id:{parent!r}!={expected_parent!r}")
    module_id = cr.nested_id_of(issue, "module")
    expected_module = manifest.module_of(item).id
    if module_id != expected_module:
        diffs.append(f"module.id:{module_id!r}!={expected_module}")
    if cr.issue_name_of(issue) != item.name:
        diffs.append(f"name:{cr.issue_name_of(issue)!r}!={item.name!r}")
    return diffs


# --------------------------------------------------------------------------- #
# 描述重写（纯函数）
# --------------------------------------------------------------------------- #


@dataclass
class RewriteOutcome:
    old_description: str
    new_description: str
    changed: bool
    old_link_count: int
    fixed_link_count: int
    old_paths: tuple
    fixed_paths: tuple
    non_target_mentions: int
    problems: tuple

    @property
    def all_paths(self) -> tuple:
        return tuple(sorted(set(self.old_paths) | set(self.fixed_paths)))

    @property
    def specs(self) -> tuple:
        return tuple(sorted({p[: -len("/spec.md")] for p in self.all_paths
                             if p.endswith("/spec.md")}))


def _paths_with_prefix(text: str, prefix: str) -> list:
    """取出 prefix 之后、URL 终止字符之前的相对路径（保序，允许重复）。"""
    paths = []
    for match in re.finditer(re.escape(prefix), text or ""):
        rest = text[match.end():]
        stop = _PATH_STOP_RE.search(rest)
        raw = rest[: stop.start()] if stop else rest
        paths.append(raw.strip().rstrip(".,;:!?'\""))
    return paths


def rewrite_description(description: str) -> RewriteOutcome:
    """精确前缀替换，并自证只替换了 URL 前缀、其它文字未动。"""
    if not isinstance(description, str):
        raise cr.PreconditionError("description 不是字符串，拒绝重写")
    old_paths = tuple(_paths_with_prefix(description, OLD_SPEC_PREFIX))
    fixed_paths = tuple(_paths_with_prefix(description, FIXED_SPEC_PREFIX))
    old_link_count = description.count(OLD_SPEC_PREFIX)
    fixed_link_count = description.count(FIXED_SPEC_PREFIX)
    mentions_before = description.count(OLD_BRANCH)
    new = description.replace(OLD_SPEC_PREFIX, FIXED_SPEC_PREFIX)

    problems = []
    if new.count(OLD_SPEC_PREFIX) != 0:
        problems.append("替换后仍存在旧前缀")
    if new.count(FIXED_SPEC_PREFIX) != old_link_count + fixed_link_count:
        problems.append("替换后固定前缀数量 != 旧链接数 + 已有固定链接数")
    if new.count(OLD_BRANCH) != mentions_before - old_link_count:
        problems.append("旧分支文字的出现次数变化与替换量不符（普通文字被改动）")
    if len(old_paths) != old_link_count:
        problems.append("旧前缀出现次数与可解析路径数不符")
    if len(fixed_paths) != fixed_link_count:
        problems.append("固定前缀出现次数与可解析路径数不符")
    if old_link_count and new == description:
        problems.append("检测到旧链接但替换结果未变化")

    return RewriteOutcome(old_description=description, new_description=new,
                          changed=new != description, old_link_count=old_link_count,
                          fixed_link_count=fixed_link_count, old_paths=old_paths,
                          fixed_paths=fixed_paths,
                          non_target_mentions=mentions_before - old_link_count,
                          problems=tuple(problems))


def verify_only_url_replacement(description: str, planned: str) -> None:
    """写前硬断言：planned 必须正好是 description 的旧前缀到新前缀纯替换结果。"""
    if not isinstance(planned, str) or not isinstance(description, str):
        raise cr.PreconditionError("planned/description 必须是字符串")
    expected = description.replace(OLD_SPEC_PREFIX, FIXED_SPEC_PREFIX)
    if planned != expected:
        raise cr.PreconditionError("planned 描述不是旧前缀到新前缀的纯替换结果，拒绝写入")
    if planned == description:
        raise cr.PreconditionError("planned 描述与原文相同（没有可替换的旧前缀），拒绝写入")


def _diff_fields(before: Any, after: Any, path: str = "",
                 ignore_top: Sequence = ("description", "updated_time")) -> list:
    """逐字段深比对；只忽略顶层 description / updated_time。"""
    diffs: list = []
    if isinstance(before, dict) and isinstance(after, dict):
        for key in sorted(set(before) | set(after)):
            if not path and key in ignore_top:
                continue
            sub = f"{path}.{key}" if path else key
            if key not in before:
                diffs.append(f"{sub} (added)")
            elif key not in after:
                diffs.append(f"{sub} (removed)")
            else:
                diffs.extend(_diff_fields(before[key], after[key], sub, ignore_top))
    elif isinstance(before, list) and isinstance(after, list):
        if len(before) != len(after):
            diffs.append(f"{path} (len {len(before)}->{len(after)})")
        else:
            for index, (left, right) in enumerate(zip(before, after)):
                diffs.extend(_diff_fields(left, right, f"{path}[{index}]", ignore_top))
    elif before != after:
        diffs.append(path or "<root>")
    return diffs


# --------------------------------------------------------------------------- #
# 固定 commit 的 SPEC 路径核验（本地 git，批量）
# --------------------------------------------------------------------------- #


class GitSpecVerifier:
    """用 git cat-file --batch-check 批量核验固定 commit 上的 openspec/specs 路径。"""

    def __init__(self, repo_root: Path | str = _REPO_ROOT, revision: str = FIXED_REVISION,
                 git_exe: str = "git", cache_path: Optional[Path | str] = None):
        self.repo_root = Path(repo_root)
        self.revision = revision
        self.git_exe = git_exe
        self.cache_path = Path(cache_path) if cache_path else None
        self._cache: Optional[dict] = None
        self._commit: Optional[str] = None

    # -- 基础 -------------------------------------------------------------- #
    def _run(self, argv: Sequence[str], *, stdin: Optional[str] = None) -> subprocess.CompletedProcess:
        try:
            return subprocess.run(list(argv), input=stdin, capture_output=True, timeout=300,
                                  encoding="utf-8", errors="replace")
        except FileNotFoundError as exc:
            raise SpecCheckError(f"未找到 git 可执行文件 {self.git_exe!r}，无法核验 SPEC 路径") from exc
        except subprocess.TimeoutExpired as exc:
            raise SpecCheckError("git 核验超时") from exc

    def resolve_commit(self) -> str:
        if self._commit:
            return self._commit
        proc = self._run([self.git_exe, "-C", str(self.repo_root), "rev-parse", "--verify",
                          f"{self.revision}^{{commit}}"])
        resolved = (proc.stdout or "").strip()
        if proc.returncode != 0 or not resolved:
            detail = (proc.stderr or "").strip()[:200]
            raise SpecCheckError(f"本仓无法解析固定提交 {self.revision}（git rev-parse 失败）：{detail}")
        if self.revision == FIXED_REVISION and resolved != FIXED_REVISION:
            raise SpecCheckError(f"解析到的提交 {resolved} 不是稳定目标 {FIXED_REVISION}")
        self._commit = resolved
        return resolved

    # -- 缓存 -------------------------------------------------------------- #
    def _load_cache(self) -> dict:
        if self._cache is not None:
            return self._cache
        cache: dict = {}
        if self.cache_path and self.cache_path.exists():
            try:
                loaded = json.loads(self.cache_path.read_text(encoding="utf-8"))
                if isinstance(loaded, dict) and loaded.get("revision") == self.revision:
                    cache = {k: bool(v) for k, v in (loaded.get("paths") or {}).items()}
            except (OSError, ValueError):
                cache = {}
        self._cache = cache
        return cache

    def _save_cache(self) -> None:
        if not self.cache_path:
            return
        self.cache_path.parent.mkdir(parents=True, exist_ok=True)
        payload = {"revision": self.revision, "checked_at": _now(), "paths": self._cache or {}}
        tmp = self.cache_path.with_suffix(self.cache_path.suffix + ".tmp")
        tmp.write_text(json.dumps(payload, ensure_ascii=False, indent=2), encoding="utf-8")
        os.replace(tmp, self.cache_path)

    # -- 核验 -------------------------------------------------------------- #
    def check(self, rel_paths: Iterable[str]) -> dict:
        """rel_paths 是相对 openspec/specs/ 的路径；返回 {path: 是否存在}。"""
        rels = sorted({p for p in rel_paths if isinstance(p, str) and p})
        if not rels:
            return {}
        cache = self._load_cache()
        todo = [p for p in rels if p not in cache]
        if todo:
            commit = self.resolve_commit()
            queries = [f"{commit}:{SPEC_DIR}/{p}" for p in todo]
            proc = self._run([self.git_exe, "-C", str(self.repo_root), "cat-file", "--batch-check"],
                             stdin="\n".join(queries) + "\n")
            lines = [line for line in (proc.stdout or "").splitlines() if line.strip()]
            if proc.returncode != 0 or len(lines) != len(todo):
                detail = (proc.stderr or "").strip()[:200]
                raise SpecCheckError(
                    f"git cat-file --batch-check 输出异常（rc={proc.returncode}，"
                    f"期望 {len(todo)} 行，实际 {len(lines)} 行）：{detail}")
            for path, line in zip(todo, lines):
                ok = (" missing" not in line) and ("ambiguous" not in line) and ("blob" in line)
                cache[path] = bool(ok)
            self._save_cache()
        return {p: bool(cache.get(p)) for p in rels}


# --------------------------------------------------------------------------- #
# 运行记录（只落 .cache/codearts/link-migration/）
# --------------------------------------------------------------------------- #


class RecordStore:
    def __init__(self, root: Path | str):
        self.root = Path(root)
        self.snapshots = self.root / "snapshots"
        self.reports = self.root / "reports"

    def rel(self, path: Path) -> str:
        return Path(path).resolve().relative_to(self.root.resolve()).as_posix()

    def write_json(self, relative: str, payload: Any) -> Path:
        target = self.root / relative
        target.parent.mkdir(parents=True, exist_ok=True)
        tmp = target.with_suffix(target.suffix + ".tmp")
        tmp.write_text(json.dumps(payload, ensure_ascii=False, indent=2), encoding="utf-8")
        os.replace(tmp, target)
        return target

    def write_json_once(self, relative: str, payload: Any) -> tuple:
        """首次写即冻结：文件已存在时绝不覆盖（保留最初远端证据）。返回 (path, created)。"""
        target = self.root / relative
        if target.exists():
            return target, False
        return self.write_json(relative, payload), True

    def read_json(self, relative: str) -> Any:
        return json.loads((self.root / relative).read_text(encoding="utf-8"))


# --------------------------------------------------------------------------- #
# checkpoint
# --------------------------------------------------------------------------- #


class MigrationCheckpoint:
    """迁移状态机：扫描完整性 + 每项写前 intent / 写后核对。"""

    SCHEMA_VERSION = 1

    def __init__(self, path: Path | str, *, project_id: Optional[str] = None,
                 source_revision: Optional[str] = None, manifest_path: Optional[str] = None):
        self.path = Path(path)
        self.data: dict = {
            "schema_version": self.SCHEMA_VERSION,
            "project_id": project_id,
            "source_revision": source_revision or FIXED_REVISION,
            "manifest": manifest_path,
            "updated_at": None,
            "scan": {"state": "none", "recorded": 0, "expected_count": None},
            "items": {},
        }
        if self.path.exists():
            loaded = json.loads(self.path.read_text(encoding="utf-8"))
            if not isinstance(loaded, dict):
                raise cr.CheckpointConflict(f"迁移 checkpoint 不是 JSON 对象：{self.path}")
            existing_project = loaded.get("project_id")
            if project_id and existing_project and existing_project != project_id:
                raise cr.CheckpointConflict(
                    f"checkpoint 属于项目 {existing_project}，拒绝用 {project_id} 覆盖：{self.path}")
            existing_rev = loaded.get("source_revision")
            if existing_rev and existing_rev != (source_revision or FIXED_REVISION):
                raise cr.CheckpointConflict(
                    f"checkpoint 属于提交 {existing_rev}，拒绝用 {source_revision} 覆盖：{self.path}")
            self.data.update(loaded)
            self.data.setdefault("scan", {"state": "none", "recorded": 0, "expected_count": None})
            self.data.setdefault("items", {})

    # -- 读 ---------------------------------------------------------------- #
    def entry(self, key: str) -> Optional[dict]:
        return self.data["items"].get(key)

    def states(self) -> Counter:
        return Counter(entry.get("state") for entry in self.data["items"].values())

    def unresolved(self) -> list:
        return sorted(k for k, e in self.data["items"].items() if e.get("state") in BLOCKING_STATES)

    # -- 写 ---------------------------------------------------------------- #
    def set_entry(self, entry_key: str, **fields: Any) -> dict:
        fields.pop("key", None)
        entry = self.data["items"].setdefault(entry_key, {"key": entry_key})
        entry.update(fields)
        return entry

    def save(self) -> Path:
        self.data["updated_at"] = _now()
        self.path.parent.mkdir(parents=True, exist_ok=True)
        tmp = self.path.with_suffix(self.path.suffix + ".tmp")
        tmp.write_text(json.dumps(self.data, ensure_ascii=False, indent=2), encoding="utf-8")
        os.replace(tmp, self.path)
        return self.path

    # -- 完整性 ------------------------------------------------------------ #
    def require_complete(self, manifest: Manifest, expected_count: int) -> None:
        problems = []
        scan = self.data.get("scan") or {}
        if scan.get("state") != "complete":
            problems.append(f"扫描状态 {scan.get('state')!r} 不是 complete")
        missing = [k for k in manifest.items if k not in self.data["items"]]
        if missing:
            problems.append(f"缺少 {len(missing)} 项扫描结果（例如 {missing[:3]}）")
        extra = [k for k in self.data["items"] if k not in manifest.items]
        if extra:
            problems.append(f"checkpoint 含 manifest 之外 {len(extra)} 项（例如 {extra[:3]}）")
        unresolved = self.unresolved()
        if unresolved:
            problems.append(f"{len(unresolved)} 项存在未解决写状态需先 recover（例如 {unresolved[:3]}）")
        scan_failed = sorted(k for k, e in self.data["items"].items()
                             if e.get("state") == "scan_failed")
        if scan_failed:
            problems.append(f"{len(scan_failed)} 项扫描失败（例如 {scan_failed[:3]}）")
        if len(self.data["items"]) > expected_count:
            problems.append(f"checkpoint 条目数 {len(self.data['items'])} 超过 {expected_count}")
        if problems:
            raise CheckpointIncomplete("迁移 checkpoint 不完整，拒绝写入：" + "；".join(problems))


# --------------------------------------------------------------------------- #
# 扫描 / 计划
# --------------------------------------------------------------------------- #


def _plan_base(item: ItemEntry) -> dict:
    return {"key": item.key, "issue_id": item.id, "module": item.module,
            "tracker_id": item.tracker_id, "parent_id": item.parent_id, "name": item.name}


def _show_issue(client, project_id: str, issue_id: int) -> Optional[dict]:
    """只读回读：固定走 READ_OPERATION，与写入操作一起构成操作白名单。"""
    payload = client.call(READ_OPERATION, path={"project_id": project_id, "issue_id": issue_id},
                          attempts=2).parsed
    return cr.issue_object_of(payload)


def _check_paths(verifier, paths: Iterable[str], spec_cache: dict) -> list:
    todo = sorted({p for p in paths if p and p not in spec_cache})
    if todo:
        spec_cache.update(verifier.check(todo))
    return [p for p in sorted(set(paths)) if not spec_cache.get(p)]


def plan_from_issue(*, issue: dict, item: ItemEntry, manifest: Manifest, verifier,
                    store: RecordStore, spec_cache: dict) -> dict:
    """由一次完整 ShowIssueV4 回读生成该项的计划与判定（纯逻辑，不写远端）。"""
    base = {**_plan_base(item), "scanned_at": _now()}
    description = issue.get("description")
    if not isinstance(description, str):
        return {**base, "state": "blocked", "blocked": True, "reasons": ["description_not_string"]}

    outcome = rewrite_description(description)
    reasons: list = []
    notes: list = []

    field_diffs = compare_issue_to_manifest(issue, manifest, item)
    if field_diffs:
        reasons.append("manifest_field_mismatch: " + ", ".join(field_diffs))
    source_key = cr.extract_source_key(description)
    if source_key is None:
        reasons.append("missing_source_key")
    elif source_key != item.key:
        reasons.append(f"source_key_mismatch: {source_key!r} != {item.key!r}")
    if outcome.problems:
        reasons.append("rewrite_invariant: " + "；".join(outcome.problems))
    if outcome.non_target_mentions:
        notes.append(f"non_target_old_branch_mentions={outcome.non_target_mentions}")

    missing = _check_paths(verifier, outcome.all_paths, spec_cache)
    if missing:
        shown = ", ".join(missing[:5]) + ("..." if len(missing) > 5 else "")
        reasons.append(f"path_missing_at_revision: {shown}")

    if outcome.changed:
        state = "pending"
        expected_sha = _sha256(outcome.new_description)
        expected_kind = "planned"
    elif outcome.fixed_link_count:
        state = "already_fixed"
        expected_sha = _sha256(description)
        expected_kind = "current"
    else:
        state = "no_links"
        expected_sha = None
        expected_kind = None

    # 首次 before 快照冻结：复扫 / 写前重读一律不覆盖最初远端证据。
    before_path, before_created = store.write_json_once(f"snapshots/before-{item.key}.json", issue)
    rescan_snapshot = None
    if not before_created:
        rescan_snapshot = store.rel(
            store.write_json(f"snapshots/rescan-{item.key}-{_run_id()}.json", issue))
    planned_path = None
    if state == "pending":
        planned_path = store.write_json(f"snapshots/planned-{item.key}.json", {
            "key": item.key, "issue_id": item.id, "source_key": source_key,
            "old_paths": list(outcome.old_paths), "fixed_paths": list(outcome.fixed_paths),
            "planned_description": outcome.new_description,
        })

    return {
        **base,
        "state": state,
        "blocked": bool(reasons),
        "reasons": reasons,
        "notes": notes,
        "old_link_count": outcome.old_link_count,
        "fixed_link_count": outcome.fixed_link_count,
        "old_paths": list(outcome.old_paths),
        "fixed_paths": list(outcome.fixed_paths),
        "specs": list(outcome.specs),
        "non_target_mentions": outcome.non_target_mentions,
        "source_key": source_key,
        "field_diffs": field_diffs,
        "description_sha256": _sha256(description),
        "description_bytes": len(description.encode("utf-8")),
        "expected_final_sha256": expected_sha,
        "expected_kind": expected_kind,
        "before_snapshot": store.rel(before_path),
        "before_snapshot_created": before_created,
        "rescan_snapshot": rescan_snapshot,
        "planned_snapshot": store.rel(planned_path) if planned_path else None,
    }


def scan_item(*, client, verifier, manifest: Manifest, item: ItemEntry,
              store: RecordStore, spec_cache: Optional[dict] = None) -> dict:
    """只读：ShowIssueV4 取完整描述并生成计划。"""
    spec_cache = spec_cache if spec_cache is not None else {}
    base = {**_plan_base(item), "scanned_at": _now()}
    try:
        issue = _show_issue(client, manifest.project_id, item.id)
    except cr.HcloudError as exc:
        return {**base, "state": "scan_failed", "blocked": True,
                "reasons": [f"show_failed: {exc}"]}
    if issue is None:
        return {**base, "state": "scan_failed", "blocked": True, "reasons": ["show_empty"]}
    return plan_from_issue(issue=issue, item=item, manifest=manifest, verifier=verifier,
                           store=store, spec_cache=spec_cache)


def _plan_row(entry: dict) -> dict:
    """报告行：不含大段描述。"""
    return {key: entry.get(key) for key in
            ("key", "issue_id", "module", "tracker_id", "parent_id", "name", "state", "blocked",
             "reasons", "notes", "old_link_count", "fixed_link_count", "old_paths", "fixed_paths",
             "specs", "non_target_mentions", "source_key", "description_sha256",
             "expected_final_sha256", "expected_kind", "before_snapshot", "planned_snapshot",
             "write", "field_diffs")}


def summarize_checkpoint(cp: MigrationCheckpoint, manifest: Optional[Manifest] = None) -> dict:
    items = cp.data["items"]
    states = Counter(entry.get("state") for entry in items.values())
    reason_kinds = Counter(reason.split(":", 1)[0] for entry in items.values()
                           for reason in entry.get("reasons", []))
    pending = [e for e in items.values() if e.get("state") == "pending" and not e.get("blocked")]
    return {
        "scan": cp.data.get("scan"),
        "expected_count": cp.data.get("scan", {}).get("expected_count"),
        "recorded": len(items),
        "missing_from_manifest": (sorted(set(manifest.items) - set(items)) if manifest else None),
        "states": dict(sorted(states.items(), key=lambda kv: str(kv[0]))),
        "blocked": sum(1 for e in items.values() if e.get("blocked")),
        "reason_kinds": dict(sorted(reason_kinds.items())),
        "unresolved_write_states": cp.unresolved(),
        "pending_writable": len(pending),
        "old_links_total": sum(int(e.get("old_link_count") or 0) for e in items.values()),
        "already_fixed_total": sum(1 for e in items.values() if e.get("state") == "already_fixed"),
        "non_target_mentions_total": sum(int(e.get("non_target_mentions") or 0)
                                         for e in items.values()),
    }


# --------------------------------------------------------------------------- #
# 写入 / 校验
# --------------------------------------------------------------------------- #


def apply_item(*, client, verifier, manifest: Manifest, item: ItemEntry, store: RecordStore,
               cp: MigrationCheckpoint, spec_cache: dict) -> dict:
    """对单项执行：写前重读 → intent → UpdateIssueV4（仅 description）→ 写后逐项比对。"""
    key = item.key
    entry = cp.entry(key) or {}
    if entry.get("blocked"):
        return {"result": "skipped_blocked", "reasons": entry.get("reasons")}
    state = entry.get("state")
    if state == "already_fixed":
        return {"result": "skipped_already_fixed"}
    if state == "no_links":
        return {"result": "skipped_no_links"}
    if state != "pending":
        return {"result": "skipped_unexpected_state", "state": state}

    # 写前重读：以当前远端为准，避免用过期 intent 写入
    issue = _show_issue(client, manifest.project_id, item.id)
    if issue is None:
        return {"result": "skipped_readback_empty"}
    fresh = plan_from_issue(issue=issue, item=item, manifest=manifest, verifier=verifier,
                            store=store, spec_cache=spec_cache)
    if fresh.get("blocked"):
        cp.set_entry(key, state="blocked", blocked=True, reasons=fresh.get("reasons", []))
        cp.save()
        return {"result": "skipped_fresh_blocked", "reasons": fresh.get("reasons")}
    if fresh.get("state") == "already_fixed":
        cp.set_entry(key, state="already_fixed", blocked=False, reasons=[],
                     expected_final_sha256=fresh.get("expected_final_sha256"),
                     expected_kind=fresh.get("expected_kind"))
        cp.save()
        return {"result": "skipped_already_fixed"}
    if fresh.get("state") != "pending":
        cp.set_entry(key, state=fresh.get("state"), blocked=bool(fresh.get("blocked")),
                     reasons=fresh.get("reasons", []))
        cp.save()
        return {"result": "skipped_nothing_to_do", "state": fresh.get("state")}
    if fresh.get("description_sha256") != entry.get("description_sha256"):
        cp.set_entry(key, state="blocked", blocked=True,
                     reasons=["changed_since_scan"], notes=fresh.get("notes", []))
        cp.save()
        return {"result": "blocked_changed_since_scan"}

    planned = store.read_json(fresh["planned_snapshot"])["planned_description"]
    verify_only_url_replacement(issue["description"], planned)

    run = _run_id()
    prewrite_path = store.write_json(f"snapshots/prewrite-{key}-{run}.json", issue)
    intent_path = store.write_json(f"snapshots/intent-{key}-{run}.json", {
        "key": key, "issue_id": item.id, "project_id": manifest.project_id,
        "source_revision": FIXED_REVISION, "module": item.module,
        "tracker_id": item.tracker_id, "parent_id": item.parent_id, "name": item.name,
        "source_key": fresh.get("source_key"),
        "description_sha256_before": fresh.get("description_sha256"),
        "description_sha256_planned": _sha256(planned),
        "body_keys": ["description"],
        "first_before_snapshot": fresh.get("before_snapshot"),
        "prewrite_snapshot": store.rel(prewrite_path),
        "after_snapshot": f"snapshots/after-{key}-{run}.json",
        "verify_snapshot": f"snapshots/verify-{key}-{run}.json",
        "recorded_at": _now(),
    })
    cp.set_entry(key, state="updating", intent_snapshot=store.rel(intent_path),
                 write_started_at=_now())
    cp.save()

    try:
        client.call(WRITE_OPERATION,
                    path={"project_id": manifest.project_id, "issue_id": item.id},
                    body={"description": planned}, write=True)
    except cr.UnknownOutcome as exc:
        cp.set_entry(key, state="unknown_outcome",
                     write={"result": "unknown_outcome", "detail": str(exc), "at": _now()})
        cp.save()
        return {"result": "unknown_outcome", "abort": True, "detail": str(exc)}
    except cr.HcloudError as exc:
        cp.set_entry(key, state="pending",
                     write={"result": "write_rejected", "detail": str(exc), "at": _now()})
        cp.save()
        return {"result": "write_rejected", "detail": str(exc)}

    after = _show_issue(client, manifest.project_id, item.id)
    if after is None:
        cp.set_entry(key, state="verify_failed", reasons=["post_read_empty"],
                     write={"result": "verify_failed", "at": _now()})
        cp.save()
        return {"result": "verify_failed", "abort": True, "reasons": ["post_read_empty"]}

    after_path = store.write_json(f"snapshots/after-{key}-{run}.json", after)
    diffs = _diff_fields(issue, after)
    description_ok = after.get("description") == planned
    source_key_ok = cr.extract_source_key(after.get("description")) == fresh.get("source_key")
    missing = _check_paths(verifier, fresh.get("fixed_paths") or [], spec_cache)
    verify_payload = {
        "key": key, "issue_id": item.id, "verified_at": _now(),
        "field_diffs": diffs, "description_exactly_planned": description_ok,
        "source_key_preserved": source_key_ok, "fixed_paths_missing_at_revision": missing,
        "after_snapshot": store.rel(after_path),
    }
    store.write_json(f"snapshots/verify-{key}-{run}.json", verify_payload)

    problems = []
    if diffs:
        problems.append("non_description_field_drift")
    if not description_ok:
        problems.append("description_not_exactly_planned")
    if not source_key_ok:
        problems.append("source_key_changed")
    if missing:
        problems.append("fixed_path_missing_at_revision")
    if problems:
        cp.set_entry(key, state="verify_failed", reasons=problems, field_diffs=diffs,
                     after_snapshot=store.rel(after_path),
                     prewrite_snapshot=store.rel(prewrite_path),
                     verify_snapshot=f"snapshots/verify-{key}-{run}.json",
                     write={"result": "verify_failed", "at": _now()})
        cp.save()
        return {"result": "verify_failed", "abort": True, "reasons": problems,
                "field_diffs": diffs}

    cp.set_entry(key, state="applied", blocked=False, reasons=[], field_diffs=[],
                 after_snapshot=store.rel(after_path),
                 prewrite_snapshot=store.rel(prewrite_path),
                 verify_snapshot=f"snapshots/verify-{key}-{run}.json",
                 write={"result": "applied", "at": _now(), "description_sha256": _sha256(planned)})
    cp.save()
    return {"result": "applied"}


def recover_item(*, client, manifest: Manifest, item: ItemEntry, store: RecordStore,
                 cp: MigrationCheckpoint) -> dict:
    """只读恢复：用一次 Show 判定未解决状态到底有没有落地，绝不重试写。"""
    key = item.key
    entry = cp.entry(key) or {}
    issue = _show_issue(client, manifest.project_id, item.id)
    if issue is None:
        return {"result": "recover_read_failed", "state": entry.get("state")}
    run = _run_id()
    recover_snapshot = store.rel(
        store.write_json(f"snapshots/recover-{key}-{run}.json", issue))

    before = None
    snapshot = entry.get("before_snapshot")
    if snapshot:
        try:
            before = store.read_json(snapshot)
        except (OSError, ValueError):
            before = None
    diffs = _diff_fields(before, issue) if isinstance(before, dict) else []
    description = issue.get("description")
    description_sha = _sha256(description) if isinstance(description, str) else None

    if diffs:
        new_state, result = "drift", "unresolved_field_drift"
    elif entry.get("expected_final_sha256") and description_sha == entry["expected_final_sha256"]:
        new_state, result = "applied", "resolved_applied"
    elif description_sha == entry.get("description_sha256"):
        new_state, result = "pending", "resolved_not_applied"
    else:
        new_state, result = "drift", "unresolved_unknown_content"

    cp.set_entry(key, state=new_state, blocked=(new_state == "drift"), field_diffs=diffs,
                 recover={"result": result, "at": _now(),
                          "recover_snapshot": recover_snapshot})
    cp.save()
    return {"result": result, "state": new_state, "field_diffs": diffs}


# --------------------------------------------------------------------------- #
# CLI
# --------------------------------------------------------------------------- #


def _manifest(args: argparse.Namespace) -> Manifest:
    return load_manifest(args.manifest, expected_count=args.expected_count,
                         expected_project_id=args.project_id)


def _store(args: argparse.Namespace) -> RecordStore:
    return RecordStore(Path(args.cache_dir) / LINK_SUBDIR)


def _checkpoint(args: argparse.Namespace,
                manifest: Optional[Manifest] = None) -> MigrationCheckpoint:
    project_id = manifest.project_id if manifest else args.project_id
    manifest_path = str(manifest.path) if manifest else str(args.manifest)
    return MigrationCheckpoint(Path(args.cache_dir) / LINK_SUBDIR / "checkpoint.json",
                               project_id=project_id, source_revision=FIXED_REVISION,
                               manifest_path=manifest_path)


def _selected_items(manifest: Manifest, keys_arg: Optional[str], limit: Optional[int]) -> list:
    keys = [k.strip() for k in (keys_arg or "").split(",") if k.strip()]
    order = list(manifest.items)
    if keys:
        unknown = [k for k in keys if k not in manifest.items]
        if unknown:
            raise cr.PreconditionError(f"--keys 含 manifest 之外的 key：{unknown[:5]}")
        wanted = set(keys)
        order = [k for k in order if k in wanted]
    if limit:
        order = order[:limit]
    return [manifest.items[k] for k in order]


def build_client(args: argparse.Namespace):
    return cr.HcloudClient(exe=args.exe, profile=args.profile, region=args.region,
                           timeout=args.timeout)


def build_verifier(args: argparse.Namespace) -> GitSpecVerifier:
    cache_path = Path(args.cache_dir) / LINK_SUBDIR / f"spec-paths-{FIXED_REVISION[:12]}.json"
    return GitSpecVerifier(repo_root=args.repo_root, revision=FIXED_REVISION,
                           git_exe=args.git, cache_path=cache_path)


def cmd_selfcheck(args: argparse.Namespace) -> int:
    """离线自检：不读 manifest、不触网、不写远端。"""
    cases = [
        ("single-old", f'<a href="{OLD_SPEC_PREFIX}backend--user/spec.md">x</a>',
         f'<a href="{FIXED_SPEC_PREFIX}backend--user/spec.md">x</a>', 1, 0),
        ("already-fixed", f'<a href="{FIXED_SPEC_PREFIX}backend--user/spec.md">x</a>',
         f'<a href="{FIXED_SPEC_PREFIX}backend--user/spec.md">x</a>', 0, 1),
        ("mixed", (f'<a href="{OLD_SPEC_PREFIX}a--b/spec.md">1</a>'
                   f'<a href="{FIXED_SPEC_PREFIX}c--d/spec.md">2</a>'),
         (f'<a href="{FIXED_SPEC_PREFIX}a--b/spec.md">1</a>'
          f'<a href="{FIXED_SPEC_PREFIX}c--d/spec.md">2</a>'), 1, 1),
        ("non-target-text", f"见 {OLD_BRANCH} 说明，无链接", f"见 {OLD_BRANCH} 说明，无链接", 0, 0),
        ("non-target-url", f'<a href="{OLD_REPO_URL}/README.md">r</a>',
         f'<a href="{OLD_REPO_URL}/README.md">r</a>', 0, 0),
    ]
    failures = []
    for name, source, expected, old_count, fixed_count in cases:
        outcome = rewrite_description(source)
        if outcome.new_description != expected:
            failures.append(f"{name}: 替换结果不符")
        if outcome.old_link_count != old_count or outcome.fixed_link_count != fixed_count:
            failures.append(f"{name}: 链接计数不符 {outcome.old_link_count}/{outcome.fixed_link_count}")
        if outcome.problems:
            failures.append(f"{name}: 不变量失败 {outcome.problems}")
    try:
        verify_only_url_replacement("abc", "abc")
        failures.append("verify_only_url_replacement 未拒绝空替换")
    except cr.PreconditionError:
        pass
    _print({"command": "selfcheck", "checks": len(cases) + 1, "failures": failures,
            "network": "none", "manifest_required": False})
    return 0 if not failures else 1


def cmd_manifest_status(args: argparse.Namespace) -> int:
    manifest = _manifest(args)
    specs = sorted({source.spec for item in manifest.items.values()
                    for source in item.sources})
    existence = None
    if args.check_specs:
        existence = build_verifier(args).check([f"{spec}/spec.md" for spec in specs])
    missing = None if existence is None else sorted(k for k, ok in existence.items() if not ok)
    _print({
        "command": "manifest-status",
        "manifest": str(manifest.path),
        "schema_version": SCHEMA_VERSION,
        "project": {"id": manifest.project_id, "name": manifest.project_name},
        "source_revision": manifest.source_revision,
        "modules": len(manifest.modules),
        "items": len(manifest.items),
        "plans": len(manifest.plans),
        "trackers": dict(sorted(Counter(i.tracker_id for i in manifest.items.values()).items())),
        "sources_total": sum(len(i.sources) for i in manifest.items.values()),
        "specs_referenced": len(specs),
        "specs_missing_at_revision": missing,
        "warnings": manifest.warnings[:10],
        "warning_count": len(manifest.warnings),
    })
    return 0 if not missing else 1


def cmd_status(args: argparse.Namespace) -> int:
    """离线：只读 checkpoint + manifest 摘要，不触网。"""
    manifest = None
    manifest_note = None
    try:
        manifest = _manifest(args)
    except ManifestError as exc:
        manifest_note = str(exc)
    cp = _checkpoint(args, manifest)
    _print({"command": "status", "checkpoint": str(cp.path), "manifest_error": manifest_note,
            "summary": summarize_checkpoint(cp, manifest)})
    return 0


def cmd_plan(args: argparse.Namespace) -> int:
    manifest = _manifest(args)
    verifier = build_verifier(args)
    store = _store(args)
    cp = _checkpoint(args, manifest)
    client = build_client(args)
    items = _selected_items(manifest, args.keys, args.limit)
    spec_cache: dict = {}
    results = []
    for item in items:
        entry = scan_item(client=client, verifier=verifier, manifest=manifest, item=item,
                          store=store, spec_cache=spec_cache)
        cp.set_entry(item.key, **entry)
        cp.save()
        results.append({"key": item.key, "state": entry.get("state"),
                        "blocked": entry.get("blocked"), "reasons": entry.get("reasons")})
    remaining = [k for k in manifest.items if k not in cp.data["items"]]
    scan_failed = [k for k, e in cp.data["items"].items() if e.get("state") == "scan_failed"]
    cp.data["scan"].update({
        "state": "complete" if not remaining and not scan_failed else "partial",
        "manifest": str(manifest.path), "expected_count": args.expected_count,
        "recorded": len(cp.data["items"]), "finished_at": _now(),
        "revision": FIXED_REVISION, "selected": len(items),
    })
    cp.save()
    payload = {"command": "plan", "generated_at": _now(), "revision": FIXED_REVISION,
               "manifest": str(manifest.path), "scan": cp.data["scan"],
               "summary": summarize_checkpoint(cp, manifest),
               "items": [_plan_row(e) for e in cp.data["items"].values()]}
    store.write_json("plan.json", payload)
    store.write_json(f"reports/plan-{_run_id()}.json", payload)
    _print({"command": "plan", "scan": cp.data["scan"], "summary": payload["summary"],
            "this_run": dict(Counter(r["state"] for r in results)),
            "this_run_blocked": [r["key"] for r in results if r["blocked"]][:10],
            "records": str(store.root)})
    return 0 if cp.data["scan"]["state"] == "complete" else 1


def cmd_apply(args: argparse.Namespace) -> int:
    manifest = _manifest(args)
    store = _store(args)
    cp = _checkpoint(args, manifest)
    items = _selected_items(manifest, args.keys, args.limit)

    if not args.write:
        # 离线 dry-run：只读 checkpoint，不触网
        rows = []
        for item in items:
            entry = cp.entry(item.key) or {}
            if entry.get("state") == "pending" and not entry.get("blocked"):
                rows.append({"key": item.key, "issue_id": item.id,
                             "old_link_count": entry.get("old_link_count"),
                             "fixed_link_count": entry.get("fixed_link_count"),
                             "expected_final_sha256": entry.get("expected_final_sha256")})
        payload = {"command": "apply-dry-run", "generated_at": _now(), "write": False,
                   "network": "none", "summary": summarize_checkpoint(cp, manifest),
                   "would_write": rows}
        store.write_json(f"reports/apply-dry-run-{_run_id()}.json", payload)
        _print({"command": "apply", "dry_run": True, "write": False,
                "manifest_items": len(manifest.items), "would_write": len(rows),
                "summary": payload["summary"]})
        return 0

    cp.require_complete(manifest, args.expected_count)
    verifier = build_verifier(args)
    client = build_client(args)
    spec_cache: dict = {}
    outcomes = []
    aborted = False
    for item in items:
        result = apply_item(client=client, verifier=verifier, manifest=manifest, item=item,
                            store=store, cp=cp, spec_cache=spec_cache)
        outcomes.append({"key": item.key, **result})
        if result.get("abort"):
            aborted = True
            break
    payload = {"command": "apply", "generated_at": _now(), "write": True,
               "revision": FIXED_REVISION, "aborted": aborted,
               "results": dict(Counter(o["result"] for o in outcomes)),
               "outcomes": outcomes, "summary": summarize_checkpoint(cp, manifest)}
    store.write_json(f"reports/apply-{_run_id()}.json", payload)
    _print({"command": "apply", "write": True, "aborted": aborted,
            "results": payload["results"],
            "abort_detail": [o for o in outcomes if o.get("abort")][:3],
            "summary": payload["summary"]})
    return 1 if aborted else 0


def cmd_recover(args: argparse.Namespace) -> int:
    manifest = _manifest(args)
    store = _store(args)
    cp = _checkpoint(args, manifest)
    client = build_client(args)
    keys = cp.unresolved()
    if args.keys:
        wanted = {k.strip() for k in args.keys.split(",") if k.strip()}
        keys = [k for k in keys if k in wanted]
    results = []
    for key in keys:
        item = manifest.items.get(key)
        if item is None:
            results.append({"key": key, "result": "not_in_manifest"})
            continue
        results.append({"key": key, **recover_item(client=client, manifest=manifest, item=item,
                                                   store=store, cp=cp)})
    payload = {"command": "recover", "generated_at": _now(), "write": False,
               "recovered": len(results), "results": results,
               "summary": summarize_checkpoint(cp, manifest)}
    store.write_json(f"reports/recover-{_run_id()}.json", payload)
    _print({"command": "recover", "write": False, "recovered": len(results),
            "results": dict(Counter(r["result"] for r in results)),
            "still_unresolved": cp.unresolved()[:10],
            "summary": payload["summary"]})
    return 0 if not cp.unresolved() else 1


def cmd_verify(args: argparse.Namespace) -> int:
    manifest = _manifest(args)
    verifier = build_verifier(args)
    store = _store(args)
    cp = _checkpoint(args, manifest)
    client = build_client(args)
    items = _selected_items(manifest, args.keys, args.limit)
    spec_cache: dict = {}
    rows = []
    failures = []
    for item in items:
        entry = cp.entry(item.key) or {}
        reasons = []
        issue = None
        try:
            issue = _show_issue(client, manifest.project_id, item.id)
        except cr.HcloudError as exc:
            reasons.append(f"show_failed: {exc}")
        if issue is None and not reasons:
            reasons.append("show_empty")
        if issue is not None:
            diffs = compare_issue_to_manifest(issue, manifest, item)
            if diffs:
                reasons.append("manifest_field_mismatch: " + ", ".join(diffs))
            snapshot = entry.get("before_snapshot")
            if snapshot:
                try:
                    before = store.read_json(snapshot)
                except (OSError, ValueError):
                    before = None
                if isinstance(before, dict):
                    drift = _diff_fields(before, issue)
                    if drift:
                        reasons.append("non_description_field_drift_since_before: "
                                       + ", ".join(drift[:5]))
            description = issue.get("description")
            if not isinstance(description, str):
                reasons.append("description_not_string")
            else:
                remaining = description.count(OLD_SPEC_PREFIX)
                if remaining:
                    reasons.append(f"old_prefix_remaining:{remaining}")
                if cr.extract_source_key(description) != item.key:
                    reasons.append("source_key_not_equal_manifest_key")
                expected = entry.get("expected_final_sha256")
                if expected and _sha256(description) != expected:
                    reasons.append("description_sha_mismatch")
                missing = _check_paths(verifier, _paths_with_prefix(description, FIXED_SPEC_PREFIX),
                                       spec_cache)
                if missing:
                    reasons.append("fixed_path_missing_at_revision: " + ", ".join(missing[:5]))
        rows.append({"key": item.key, "issue_id": item.id, "ok": not reasons, "reasons": reasons})
        if reasons:
            failures.append({"key": item.key, "reasons": reasons})
    payload = {"command": "verify", "generated_at": _now(), "revision": FIXED_REVISION,
               "checked": len(rows), "failed": len(failures),
               "field_drift_count": sum(1 for row in rows
                                        if any(r.startswith("non_description_field_drift")
                                               for r in row["reasons"])),
               "failures": failures, "items": rows}
    store.write_json("reports/verification.json", payload)
    store.write_json(f"reports/verify-{_run_id()}.json", payload)
    _print({"command": "verify", "checked": len(rows), "failed": len(failures),
            "field_drift_count": payload["field_drift_count"],
            "first_failures": failures[:5]})
    return 0 if not failures else 1


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        prog="stabilize_links",
        description="CodeArts 反向链接固定提交迁移（旧 spec-codearts-init 到固定 commit）")
    parser.add_argument("--manifest", default=str(DEFAULT_MANIFEST))
    parser.add_argument("--cache-dir", default=str(DEFAULT_CACHE_DIR))
    parser.add_argument("--repo-root", default=str(_REPO_ROOT))
    parser.add_argument("--git", default="git")
    parser.add_argument("--project-id", default=DEFAULT_PROJECT_ID)
    parser.add_argument("--expected-count", type=int, default=EXPECTED_ITEM_COUNT,
                        help="白名单条数（默认 205；仅离线测试或局部演练可调整）")
    parser.add_argument("--exe", default=cr.DEFAULT_EXE)
    parser.add_argument("--profile", default=cr.DEFAULT_PROFILE)
    parser.add_argument("--region", default=cr.DEFAULT_REGION)
    parser.add_argument("--timeout", type=int, default=120)
    parser.add_argument("--keys", default=None, help="逗号分隔的 item key 子集（会令扫描 partial）")
    parser.add_argument("--limit", type=int, default=None, help="只处理前 N 项（调试用）")
    sub = parser.add_subparsers(dest="command", required=True)

    def _add_selection(target: argparse.ArgumentParser) -> None:
        """让 --keys / --limit 也可写在子命令之后。"""
        target.add_argument("--keys", default=None,
                            help="逗号分隔的 item key 子集（会令扫描 partial）")
        target.add_argument("--limit", type=int, default=None, help="只处理前 N 项（调试用）")

    sub.add_parser("selfcheck", help="离线自检：不读 manifest、不触网").set_defaults(
        func=cmd_selfcheck)

    ms = sub.add_parser("manifest-status", help="离线：校验共同 manifest 与 SPEC 路径存在性")
    ms.add_argument("--check-specs", action="store_true",
                    help="用本地 git 批量核验 manifest sources 的 SPEC 路径")
    ms.set_defaults(func=cmd_manifest_status)

    sub.add_parser("status", help="离线：checkpoint 摘要，不触网").set_defaults(func=cmd_status)

    plan = sub.add_parser("plan", help="只读：ShowIssueV4 全量扫描并落迁移计划")
    _add_selection(plan)
    plan.set_defaults(func=cmd_plan)

    apply_parser = sub.add_parser(
        "apply", help="迁移写入：默认离线 dry-run；--write 才调用 UpdateIssueV4")
    apply_parser.add_argument("--write", action="store_true",
                              help="真正调用 UpdateIssueV4（仅 description）")
    _add_selection(apply_parser)
    apply_parser.set_defaults(func=cmd_apply)

    recover = sub.add_parser("recover", help="只读：核对未解决写状态，绝不重试写")
    _add_selection(recover)
    recover.set_defaults(func=cmd_recover)

    verify = sub.add_parser("verify", help="只读：全量回读核验最终链接与字段")
    _add_selection(verify)
    verify.set_defaults(func=cmd_verify)
    return parser


def main(argv: Optional[Sequence[str]] = None) -> int:
    for stream in (sys.stdout, sys.stderr):
        try:
            stream.reconfigure(encoding="utf-8", errors="replace")
        except (AttributeError, ValueError):
            pass
    args = build_parser().parse_args(argv)
    try:
        return args.func(args)
    except (ManifestError, CheckpointIncomplete, SpecCheckError, cr.HcloudError,
            cr.UnknownOutcome, cr.PreconditionError, cr.IncompleteScan,
            cr.CheckpointConflict) as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    raise SystemExit(main())