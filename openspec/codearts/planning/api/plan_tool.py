#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""CodeArts Req 需求规划（mind / gantt）落地工具。

范围与所有权：``openspec/codearts/planning/api/``。本文件**复用**（不修改）
``openspec/codearts/scripts/codearts_req.py`` 的 :class:`HcloudClient` / :class:`Checkpoint`：
传输层、结果分类、写操作单次尝试、未知结果阻断、checkpoint 原子落盘全部沿用同一实现。

本阶段职责（严格边界）：
* 只创建/复用**本项目**的规划（mind、gantt），绝不新建任何 Epic/Feature/Story/Task；
* 只把清单中既有的 Epic 关联进规划，不新建、不删除工作项；
* 甘特日期只写排期草稿明确列出的 Epic ``begin_time`` / ``end_time``；不写受派人、不改状态/标题/层级/描述；
* 每个 Epic 写日期前先 ``ShowIssueV4`` 快照，已存在其它起止值则**停下报告**，不覆盖；
* 写日期后用 ``ShowIssueV4`` 逐项比对**除日期以外的所有字段**，确认原样保留。

数据来源与证据：期望 ID 树**优先**读轻量清单 ``openspec/codearts/manifest.json``（只有可读 ID，
不需要仓库保留完整 ``remote.json``）；真实响应、基线与验收证据全部落在本地完整状态镜像
``.cache/codearts/``（已 gitignore）。清单是静态期望，**不能**当作实时核验：实时核对仍必须回读远端。

CLI 覆盖缺口（实测证据见 ``.cache/codearts/planning/api/api-evidence.md``）：KooCLI 7.2.12 的
ProjectMan 元数据 **不含** ``ImportScrumIssueToPlan`` / ``ListIssuesInPlanByCondition`` /
``ListPlanInfo``（``[USE_ERROR]不支持的operation``）。本仓库工具**不再改动本机 KooCLI 缓存**：
缺操作时只给提示；若本机安装了独立的 skill 工具，可使用该工具登记/回滚。
本文件不改认证配置、不读凭据、不输出 token。
"""

from __future__ import annotations

import argparse
import json
import os
import re
import sys
from pathlib import Path
from typing import Any, Iterable, Optional, Sequence

# --------------------------------------------------------------------------- #
# 复用既有 CLI 支持（scripts/codearts_req.py）：只导入，不修改
# --------------------------------------------------------------------------- #

_HERE = Path(__file__).resolve()
_SCRIPTS = _HERE.parents[2] / "scripts"          # openspec/codearts/scripts
if str(_SCRIPTS) not in sys.path:
    sys.path.insert(0, str(_SCRIPTS))

import codearts_req as cr  # noqa: E402  (path 注入后再导入)

PROJECT_ID = cr.DEFAULT_PROJECT_ID
REPO_ROOT = _HERE.parents[4]                     # 仓库根
PLANNING_DIR = _HERE.parents[1]                  # openspec/codearts/planning
MODULES_DIR = _HERE.parents[2] / "modules"       # openspec/codearts/modules（只读回退来源）
SCHEDULE_DRAFT = PLANNING_DIR / "schedule" / "schedule-draft.json"   # 简化排期 JSON：位置不变

#: 本地完整状态镜像（.gitignore）：轻量清单只放可读 ID，真实响应/基线/证据全部落这里。
CACHE_DIR = Path(os.environ.get("CODEARTS_CACHE_DIR") or (REPO_ROOT / ".cache" / "codearts"))
CACHE_MODULES_DIR = CACHE_DIR / "modules"
MANIFEST = REPO_ROOT / "openspec" / "codearts" / "manifest.json"
MANIFEST_SCHEMA_VERSION = 1
REMOTE_PLANS = CACHE_DIR / "planning" / "api" / "remote-plans.json"

#: 完整期望树的既定规模：任何一条对不上都拒绝把该基线当验收依据。
#: 初始化批次的**冻结规模快照**（历史基线，可显式验证；不再作为默认永久上限）。
#: 默认校验只做与规模无关的完整性检查；需要比对时显式传 ``expect=INITIALIZATION_COUNTS``。
INITIALIZATION_COUNTS = {"epic": 12, "feature": 56, "story": 137, "total": 205}

#: 参数默认值哨兵：``manifest_path=_UNSET`` 用仓库清单，显式 ``None`` 表示跳过清单。
_UNSET = object()

TRACKER_EPIC = 5
TRACKER_FEATURE = 6
TRACKER_STORY = 7

MIND_NAME = "项目需求总览"
GANTT_NAME = "四周整组走向（暂定）"
MAX_IMPORT_ISSUES = 100                          # 官方：关联数量最大上限 100

#: 写日期时要逐项比对的"非日期"字段之外，允许变化的易变字段。
VOLATILE_KEYS = {"updated_time", "begin_time", "end_time"}

# --------------------------------------------------------------------------- #
# KooCLI 元数据缺口：本仓库工具只**只读上报 + 提示**，绝不改动本机缓存
# --------------------------------------------------------------------------- #

META_DIR = Path.home() / ".hcloud" / "metaRepo" / "template" / "projectman"
META_APIS = META_DIR / "apis_cn.json"

#: 官方文档化、但 KooCLI 7.2.12 未内置的规划接口
#: （见 ``.cache/codearts/planning/api/api-evidence.md`` §2）。
CLI_GAP_OPERATIONS: tuple[str, ...] = (
    "ListPlanInfo", "ListIssuesInPlanByCondition", "ImportScrumIssueToPlan",
)

#: 本机 skill 工具：登记/回滚这些接口（先备份、逐文件哈希归属、CLI 版本保护）。
LOCAL_METADATA_TOOL = (Path.home() / ".codex" / "skills" / "codearts-req-setup"
                       / "scripts" / "planning_metadata.py")


def metadata_status() -> dict:
    """只读：这三个接口是否已在 KooCLI 元数据里登记（不备份、不写、不改本机缓存）。"""
    registered: list[str] = []
    if META_APIS.exists():
        try:
            api_list = json.loads(META_APIS.read_text(encoding="utf-8")).get("apiList") or {}
        except (OSError, ValueError):
            api_list = {}
        registered = sorted(name for name in CLI_GAP_OPERATIONS if name.lower() in api_list)
    incomplete = sorted(name for name in registered
                        if not (META_DIR / f"{name}_cn.yaml").is_file())
    return {"meta_dir": str(META_DIR), "registered": registered,
            "missing": sorted(set(CLI_GAP_OPERATIONS) - set(registered)),
            "missing_template": incomplete,
            "local_tool": str(LOCAL_METADATA_TOOL),
            "local_tool_available": LOCAL_METADATA_TOOL.is_file(),
            "note": "本工具不修改本机 KooCLI 缓存；registered 仅表示索引存在"}


def metadata_hint(operation: Optional[str] = None) -> str:
    """缺 CLI 操作时的接入提示：交给本机 skill 工具，本仓库工具不动本机缓存。"""
    names = [operation] if operation else list(CLI_GAP_OPERATIONS)
    prefix = "KooCLI 缺少规划接口 " + "、".join(names)
    if LOCAL_METADATA_TOOL.is_file():
        return prefix + f"；可使用本机元数据登记工具：{LOCAL_METADATA_TOOL} ensure"
    return (prefix + "；本机未安装规划元数据登记工具。请参照华为云 API 文档及 KooCLI "
            "元数据配置处理，或使用已支持这些接口的客户端；本工具不会修改本机缓存。")


def is_unsupported_operation_error(exc: BaseException) -> bool:
    """识别 KooCLI 的 ``[USE_ERROR]不支持的operation`` 一类失败，用于给出准确提示。"""
    text = str(exc)
    return "不支持的operation" in text or "unsupported operation" in text.lower()


# --------------------------------------------------------------------------- #
# 期望数据（只读既有 checkpoint 与已接受的排期草稿）
# --------------------------------------------------------------------------- #


def _manifest_snapshot(path: Path) -> dict:
    """读取轻量清单并做结构校验；清单只提供 ID/层级，不是实时核验。"""
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, ValueError) as exc:
        raise cr.PreconditionError(f"manifest 无法读取：{path}（{exc}）") from exc
    if not isinstance(data, dict):
        raise cr.PreconditionError(f"manifest 不是 JSON 对象：{path}")
    if data.get("schema_version") != MANIFEST_SCHEMA_VERSION:
        raise cr.PreconditionError(
            f"manifest schema_version={data.get('schema_version')!r}，"
            f"期望 {MANIFEST_SCHEMA_VERSION}：{path}")
    project = data.get("project") or {}
    if isinstance(project, dict) and project.get("id") and project["id"] != PROJECT_ID:
        raise cr.PreconditionError(
            f"manifest 属于项目 {project['id']}，与 {PROJECT_ID} 不一致：拒绝作为基线")
    if not isinstance(data.get("items"), list):
        raise cr.PreconditionError(f"manifest 缺少 items 数组：{path}")
    return data


def _nodes_from_manifest(data: dict) -> dict[int, dict]:
    nodes: dict[int, dict] = {}
    for entry in data["items"]:
        if not isinstance(entry, dict):
            raise cr.PreconditionError(f"manifest item 不是对象：{entry!r}")
        issue_id = entry.get("id")
        if not cr._is_int(issue_id):
            raise cr.PreconditionError(f"manifest item {entry.get('key')!r} 缺少整数 id")
        tracker_id = entry.get("tracker_id")
        if not cr._is_int(tracker_id):
            raise cr.PreconditionError(f"manifest item {entry.get('key')!r} 缺少 tracker_id")
        parent = entry.get("parent_id")
        value = int(issue_id)
        if value in nodes:
            raise cr.PreconditionError(f"manifest 出现重复 id：{value}")
        nodes[value] = {
            "issue_id": value, "source_key": entry.get("key"), "module": entry.get("module"),
            "name": entry.get("name"), "tracker_id": int(tracker_id),
            "parent_id": int(parent) if cr._is_int(parent) else None,
        }
    return nodes


def _nodes_from_modules(modules_dir: Path) -> dict[int, dict]:
    nodes: dict[int, dict] = {}
    for path in sorted(modules_dir.glob("*/remote.json")):
        data = json.loads(path.read_text(encoding="utf-8"))
        for key, entry in (data.get("items") or {}).items():
            if entry.get("state") != "verified":
                continue
            issue_id = entry.get("issue_id")
            if not cr._is_int(issue_id):
                continue
            response = entry.get("response") or {}
            parent = (response.get("parent_issue") or {}).get("id")
            nodes[int(issue_id)] = {
                "issue_id": int(issue_id),
                "source_key": key,
                "module": path.parent.name,
                "name": entry.get("name"),
                "tracker_id": entry.get("tracker_id") or (response.get("tracker") or {}).get("id"),
                "parent_id": parent,
            }
    return nodes


def _tree_from_nodes(nodes: dict[int, dict], *, origin: str,
                     source_revision: Optional[str] = None,
                     project: Optional[dict] = None) -> dict:
    epics = {n["source_key"]: n for n in nodes.values() if n["tracker_id"] == TRACKER_EPIC}
    epic_ids = sorted(n["issue_id"] for n in nodes.values() if n["tracker_id"] == TRACKER_EPIC)
    feature_nodes = [n for n in nodes.values() if n["tracker_id"] == TRACKER_FEATURE]
    story_nodes = [n for n in nodes.values() if n["tracker_id"] == TRACKER_STORY]

    features: dict[int, list[int]] = {epic_id: [] for epic_id in epic_ids}
    for node in feature_nodes:
        if node["parent_id"] in features:
            features[node["parent_id"]].append(node["issue_id"])
    stories: dict[int, list[int]] = {node["issue_id"]: [] for node in feature_nodes}
    for node in story_nodes:
        if node["parent_id"] in stories:
            stories[node["parent_id"]].append(node["issue_id"])

    feature_ids = sorted(node["issue_id"] for node in feature_nodes)
    story_ids = sorted(node["issue_id"] for node in story_nodes)
    placed = (set(epic_ids) | {i for ids in features.values() for i in ids}
              | {i for ids in stories.values() for i in ids})
    return {
        "epics": epics,
        "epic_ids": epic_ids,
        "feature_ids": feature_ids,
        "story_ids": story_ids,
        "features_by_epic": features,
        "stories_by_feature": stories,
        # all_ids 取**全部节点**：有条目没挂进层级时不会被静默丢掉，而是被下面的校验抓到。
        "all_ids": sorted(nodes),
        "unattached_ids": sorted(i for i in feature_ids + story_ids if i not in placed),
        "origin": origin,
        "source_revision": source_revision,
        "project": project,
    }


def tree_counts(expected: dict) -> dict[str, int]:
    """从期望树**派生**规模（不读常量）。"""
    return {"epic": len(expected["epic_ids"]), "feature": len(expected["feature_ids"]),
            "story": len(expected["story_ids"]), "total": len(expected["all_ids"])}


def tree_problems(expected: dict, *, module_count: Optional[int] = None,
                  module_epic_ids: Optional[Iterable[int]] = None,
                  module_epic_pairs: Optional[Iterable[tuple[str, int]]] = None) -> list[str]:
    """与规模无关的完整性判据：层级闭合、Epic→Feature→Story 逐级齐全、模块↔Epic 一致。"""
    problems: list[str] = []
    if expected.get("unattached_ids"):
        problems.append(f"层级不闭合：{len(expected['unattached_ids'])} 条 Feature/Story 未挂到 "
                        f"Epic/Feature 层级，例如 {expected['unattached_ids'][:5]}")
    empty_epics = sorted(e for e, kids in (expected.get("features_by_epic") or {}).items()
                         if not kids)
    if empty_epics:
        problems.append(f"{len(empty_epics)} 个 Epic 下没有 Feature，例如 {empty_epics[:5]}")
    empty_features = sorted(f for f, kids in (expected.get("stories_by_feature") or {}).items()
                            if not kids)
    if empty_features:
        problems.append(f"{len(empty_features)} 个 Feature 下没有 Story，例如 {empty_features[:5]}")
    if module_count is not None and len(expected["epic_ids"]) != module_count:
        problems.append(f"Epic 数 {len(expected['epic_ids'])} != 清单模块数 {module_count}"
                        "（每个模块必须恰好承载一个 Epic）")
    if module_epic_ids is not None:
        declared = set(module_epic_ids)
        actual = set(expected["epic_ids"])
        if declared != actual:
            problems.append(f"模块声明的 epic_id 与工作项 Epic 不一致："
                            f"{sorted(declared ^ actual)[:5]}")
    if module_epic_pairs is not None:
        # 每个模块恰好一个 Epic：登记 epic_id 唯一、每个登记 Epic 归属正确、
        # 且**所有 Epic 都能对应到某个模块的登记 Epic**（同模块额外 Epic 也拒绝）。
        declared_map: dict[int, str] = {}
        for key, epic_id in ((str(k), int(e)) for k, e in module_epic_pairs):
            previous = declared_map.get(epic_id)
            if previous is not None:
                problems.append(f"epic_id={epic_id} 被多个模块登记：{previous} 与 {key}")
            else:
                declared_map[epic_id] = key
        by_id = {node.get("issue_id"): node
                 for node in (expected.get("epics") or {}).values()}
        extra = sorted(set(expected["epic_ids"]) - set(declared_map))
        if extra:
            problems.append(f"存在未登记为任何模块 Epic 的额外 Epic：{extra[:5]}"
                            "（每个模块只允许一个 Epic）")
        for key, epic_id in ((str(k), int(e)) for k, e in module_epic_pairs):
            node = by_id.get(epic_id)
            if node is None:
                problems.append(f"模块 {key} 登记的 Epic {epic_id} 不在期望树中")
            elif node.get("module") != key:
                problems.append(f"模块 {key} 登记的 Epic {epic_id} 归属模块 "
                                f"{node.get('module')!r}")
    return problems


def validate_full_tree(expected: dict, *, expect: Optional[dict] = None,
                       module_count: Optional[int] = None,
                       module_epic_ids: Optional[Iterable[int]] = None,
                       module_epic_pairs: Optional[Iterable[tuple[str, int]]] = None) -> None:
    """完整基线校验：层级闭合 + 每级齐全（Epic→Feature→Story）+ 模块↔Epic 一致。

    规模**不是常量契约**：默认不比对 12/56/137/205；需要按冻结快照核对时显式传
    ``expect``（例如 ``INITIALIZATION_COUNTS``）。任何一条不满足都直接报错——
    不把层级悬空或规模不符的树当验收依据。
    """
    problems = tree_problems(expected, module_count=module_count,
                             module_epic_ids=module_epic_ids,
                             module_epic_pairs=module_epic_pairs)
    if expect:
        derived = tree_counts(expected)
        for key, want in expect.items():
            if derived.get(key) != want:
                problems.append(f"{key} 规模 {derived.get(key)} != 期望 {want}")
    if problems:
        raise cr.PreconditionError("拒绝作为验收基线：" + "；".join(problems))


def load_expected_tree(modules_dir: Optional[Path] = None, *, manifest_path: Any = _UNSET,
                       require_full: bool = True,
                       expect: Optional[dict] = None) -> dict:
    """重建 Epic → Feature → Story 的 ID 树。

    来源优先级：轻量清单 ``manifest.json`` → 本地镜像 ``.cache/codearts/modules`` →
    仓库 ``modules/``。真实使用（``require_full=True``）必须通过**完整性**校验：
    层级闭合、每个模块恰好一个 Epic、每个 Epic/Feature 逐级有子项；规模不写死，
    需要按冻结快照核对时显式传 ``expect``（例如 ``INITIALIZATION_COUNTS``）。
    显式传 ``manifest_path=None`` 可跳过清单，只用模块镜像。
    """
    module_count: Optional[int] = None
    module_epic_ids: Optional[list[int]] = None
    module_epic_pairs: Optional[list[tuple[str, int]]] = None
    if manifest_path is _UNSET:
        manifest_path = MANIFEST
    if manifest_path and Path(manifest_path).exists():
        data = _manifest_snapshot(Path(manifest_path))
        modules = data.get("modules") or []
        module_count = len(modules)
        declared = [m.get("epic_id") for m in modules if cr._is_int(m.get("epic_id"))]
        module_epic_ids = declared if len(declared) == len(modules) else None
        pairs = [(str(m.get("key")), m["epic_id"]) for m in modules
                 if m.get("key") and cr._is_int(m.get("epic_id"))]
        module_epic_pairs = pairs if len(pairs) == len(modules) else None
        expected = _tree_from_nodes(_nodes_from_manifest(data), origin=str(manifest_path),
                                    source_revision=data.get("source_revision"),
                                    project=data.get("project"))
    else:
        root = Path(modules_dir) if modules_dir is not None else None
        if root is None:
            for candidate in (CACHE_MODULES_DIR, MODULES_DIR):
                if candidate.exists() and list(candidate.glob("*/remote.json")):
                    root = candidate
                    break
        if root is None or not list(root.glob("*/remote.json")):
            raise cr.PreconditionError(
                "没有可用的期望树来源：缺少包含 source_revision 的完整清单（manifest 缺失或被显式跳过），"
                "且本地镜像/仓库模块均无 remote.json；"
                f"先运行清单生成或恢复 {CACHE_MODULES_DIR}")
        module_count = len(list(root.glob("*/remote.json")))
        expected = _tree_from_nodes(_nodes_from_modules(root), origin=str(root))
    if require_full:
        if not module_count:
            raise cr.PreconditionError(
                "拒绝作为验收基线：清单/模块镜像没有声明任何模块，无法核对模块↔Epic")
        validate_full_tree(expected, expect=expect, module_count=module_count,
                           module_epic_ids=module_epic_ids,
                           module_epic_pairs=module_epic_pairs)
    return expected


def load_schedule(path: Path = SCHEDULE_DRAFT) -> dict:
    """读取父代理已接受的排期草稿（只读），取得 12 Epic 的暂定起止日期。"""
    data = json.loads(path.read_text(encoding="utf-8"))
    window = data.get("planning_window") or {}
    dates: dict[int, dict] = {}
    for epic in data.get("epics") or []:
        issue_id = epic.get("issue_id")
        if not cr._is_int(issue_id):
            continue
        dates[issue_id] = {"start_date": epic.get("start_date"), "end_date": epic.get("end_date"),
                           "weeks": epic.get("weeks"), "epic_key": epic.get("epic_key")}
    return {"window": window, "dates": dates, "title": data.get("title"),
            "status": data.get("status"), "path": str(path)}


# --------------------------------------------------------------------------- #
# 规划 API 封装（全部经 cr.HcloudClient，复用其分类与写语义）
# --------------------------------------------------------------------------- #


def list_plans(client: cr.HcloudClient, project_id: str, *, plan_type: Optional[str] = None,
               search: Optional[str] = None, page_size: int = 200) -> list[dict]:
    body: dict[str, Any] = {"page_no": 1, "page_size": page_size}
    if plan_type:
        body["type"] = plan_type
    if search:
        body["search"] = search
    payload = client.call("ShowScrumPlansByCondition", path={"project_id": project_id},
                          body=body, attempts=2).parsed
    _ensure_success(payload, "ShowScrumPlansByCondition")
    plans = _plans_of(payload)
    return plans


def _plans_of(payload: Any) -> list[dict]:
    """从规划列表响应中取出规划对象（兼容 result/plans/list 等外壳）。"""
    if isinstance(payload, dict):
        for key in ("result", "plans", "managements", "data"):
            value = payload.get(key)
            if isinstance(value, list):
                return [p for p in value if isinstance(p, dict)]
            if isinstance(value, dict):
                found = _plans_of(value)
                if found:
                    return found
        for value in payload.values():
            if isinstance(value, list) and value and isinstance(value[0], dict):
                return [p for p in value if isinstance(p, dict)]
    return []


def plan_object_of(payload: Any) -> Optional[dict]:
    """从创建/详情响应中取**规划对象**（官方：``result`` 既可能是对象也可能是 ``{plans:[...]}``）。"""
    if isinstance(payload, dict):
        result = payload.get("result")
        if isinstance(result, dict):
            found = plan_object_of(result)
            if found:
                return found
        for key in ("plans", "managements"):
            value = payload.get(key)
            if isinstance(value, list) and value and isinstance(value[0], dict):
                return value[0]
        if payload.get("id") and payload.get("name") and "type" in payload:
            return payload
    return None


def find_plan_by_name(plans: Sequence[dict], name: str) -> Optional[dict]:
    """同名唯一才复用；同名多条拒绝自动选择。"""
    hits = [p for p in plans if str(p.get("name", "")) == name]
    if not hits:
        return None
    if len(hits) > 1:
        raise cr.PreconditionError(f"同名规划 {name!r} 有 {len(hits)} 条，拒绝自动复用")
    return hits[0]


def create_plan(client: cr.HcloudClient, project_id: str, *, name: str,
                plan_type: str) -> cr.CallResult:
    if plan_type not in ("mind", "gantt"):
        raise cr.PreconditionError("type 只能是 mind 或 gantt")
    result = client.call("CreateScrumPlanToProject", path={"project_id": project_id},
                         body={"name": name, "type": plan_type}, write=True)
    _ensure_success(result.parsed, "CreateScrumPlanToProject")
    return result


def plan_info(client: cr.HcloudClient, project_id: str, plan_id: str) -> Any:
    payload = client.call("ListPlanInfo", path={"project_id": project_id, "plan_id": plan_id},
                          attempts=2).parsed
    return _ensure_success(payload, "ListPlanInfo")


def require_plan_identity(payload: Any, *, plan_id: str, name: str, plan_type: str) -> None:
    obj = plan_object_of(payload)
    if (not obj or str(obj.get("id")) != str(plan_id)
            or obj.get("name") != name or obj.get("type") != plan_type
            or obj.get("project_id", PROJECT_ID) != PROJECT_ID):
        raise cr.PreconditionError("规划回读身份不匹配，不能标记为已验证或继续关联")


def import_issues(client: cr.HcloudClient, project_id: str, plan_id: str,
                  issue_ids: Sequence[int], *, allowed_ids: Optional[Iterable[int]] = None) -> cr.CallResult:
    """把既有工作项关联进规划：**原始数组 body**（官方：Array of integers，上限 100）。"""
    ids: list[int] = []
    for raw in issue_ids:
        if not cr._is_int(raw):
            raise cr.PreconditionError(f"关联列表含非整数：{raw!r}")
        value = int(raw)
        if value not in ids:
            ids.append(value)
    if not ids:
        raise cr.PreconditionError("关联列表为空，拒绝调用")
    if len(ids) > MAX_IMPORT_ISSUES:
        raise cr.PreconditionError(f"关联数量 {len(ids)} 超过官方上限 {MAX_IMPORT_ISSUES}")
    if allowed_ids is not None:
        allowed = {int(i) for i in allowed_ids}
        outsiders = [i for i in ids if i not in allowed]
        if outsiders:
            raise cr.PreconditionError(f"关联列表含白名单外工作项，拒绝调用：{outsiders}")
    result = client.call("ImportScrumIssueToPlan",
                         path={"project_id": project_id, "plan_id": plan_id},
                         body=ids, write=True)
    _ensure_success(result.parsed, "ImportScrumIssueToPlan")
    return result


def _ensure_success(payload: Any, context: str) -> Any:
    """规划类新接口用 ``{"status":"error","error":{...}}`` 表达业务失败（HTTP 仍是 200）。"""
    if isinstance(payload, dict):
        status = payload.get("status")
        error = payload.get("error")
        if error or status == "error":
            reason = ""
            if isinstance(error, dict):
                reason = f"{error.get('code', '')}: {error.get('reason', '')}"
            raise cr.PreconditionError(f"{context} 被服务拒绝：{reason or payload}")
    return payload


def list_issues_in_plan(client: cr.HcloudClient, project_id: str, plan_id: str, *,
                        show_type: str = "tree", page_size: int = 100) -> list[dict]:
    """分页回读规划内工作项。官方 pageSize 上限实测为 100（200 起报 DEV_21_401001）。"""
    if not 1 <= page_size <= 100:
        raise cr.PreconditionError("pageSize 必须在 1..100（实测上限 100）")
    collected: list[dict] = []
    page_no = 1
    while page_no <= 50:
        payload = _ensure_success(
            client.call("ListIssuesInPlanByCondition",
                        path={"project_id": project_id, "plan_id": plan_id},
                        body={"show_type": show_type, "pageNo": str(page_no),
                              "pageSize": str(page_size)},
                        attempts=2).parsed,
            "ListIssuesInPlanByCondition")
        result = payload.get("result") if isinstance(payload, dict) else None
        containers = ([result.get(k) for k in ("issues", "issue_list", "items", "data")]
                      if isinstance(result, dict) else [result])
        if isinstance(payload, dict):
            containers.append(payload.get("issues"))
        if not any(isinstance(value, list) for value in containers):
            raise cr.PreconditionError("规划工作项回读缺少列表，不能当作空规划")
        page = collect_issue_nodes(payload, strict=True)
        if not page:
            break
        collected.extend(page)
        if len(page) < page_size:
            break
        page_no += 1
    return collected


def remote_workitem_index(client: cr.HcloudClient, project_id: str) -> dict:
    """真实回读项目工作项索引（Epic/Feature/Story），用于核对期望树层级（规模由清单派生）。"""
    items = client.list_issues(project_id, tracker_ids=[TRACKER_EPIC, TRACKER_FEATURE, TRACKER_STORY])
    by_id: dict[int, dict] = {}
    parent_of: dict[int, Optional[int]] = {}
    tracker_of: dict[int, Optional[int]] = {}
    for item in items:
        issue_id = cr.issue_id_of(item)
        if issue_id is None:
            continue
        by_id[issue_id] = item
        parent_of[issue_id] = cr.nested_id_of(item, "parent_issue")
        tracker_of[issue_id] = cr.nested_id_of(item, "tracker")
    return {"by_id": by_id, "parent_of": parent_of, "tracker_of": tracker_of, "total": len(by_id)}


def collect_issue_nodes(payload: Any, *, strict: bool = False) -> list[dict]:
    """取出规划内工作项节点：只认 ``result.issues``（及其 ``children``）这类**声明列表**。

    不做"任意递归找 id"——真实响应里 ``assigned_to`` / ``author`` / ``order`` 也含整数 ``id``，
    递归会把它们误当成工作项（这是本工具与既有 CLI 支持一致的反干扰原则）。
    """
    roots: Optional[list] = None
    if isinstance(payload, dict):
        result = payload.get("result")
        candidates = []
        if isinstance(result, dict):
            candidates = [result.get(k) for k in ("issues", "issue_list", "items", "data")]
        elif isinstance(result, list):
            candidates = [result]
        candidates.append(payload.get("issues"))
        for value in candidates:
            if isinstance(value, list):
                roots = value
                break
    if roots is None:
        return []

    found: list[dict] = []

    def walk(node: Any) -> None:
        if not isinstance(node, dict):
            if strict:
                raise cr.PreconditionError("规划工作项回读包含非对象节点，不能判断关联状态")
            return
        if cr._is_int(node.get("id")):
            found.append(node)
        elif strict:
            raise cr.PreconditionError("规划工作项回读包含无有效 ID 的节点，不能判断关联状态")
        children = node.get("children")
        if isinstance(children, list):
            for child in children:
                walk(child)
        elif strict and children is not None:
            raise cr.PreconditionError("规划工作项的 children 不是列表，不能判断关联状态")

    for root in roots:
        walk(root)
    return found


def node_issue_id(node: dict) -> Optional[int]:
    value = node.get("id")
    return int(value) if cr._is_int(value) else None


def node_tracker_id(node: dict) -> Optional[int]:
    tracker = node.get("tracker")
    if isinstance(tracker, dict) and cr._is_int(tracker.get("id")):
        return int(tracker["id"])
    if cr._is_int(node.get("tracker_id")):
        return int(node["tracker_id"])
    return None


# --------------------------------------------------------------------------- #
# 工作项快照 / 日期写入
# --------------------------------------------------------------------------- #


def snapshot_issue(client: cr.HcloudClient, project_id: str, issue_id: int) -> dict:
    detail = client.show_issue(project_id, issue_id)
    if not isinstance(detail, dict):
        raise cr.PreconditionError(f"ShowIssueV4 未返回工作项对象：{issue_id}")
    return detail


def _date_value(value: Any) -> Optional[str]:
    if value is None:
        return None
    text = str(value).strip()
    return text or None


def plan_date_write(snapshot: dict, *, start: str, end: str) -> dict:
    """决定是否可写日期：已存在其它值 → 停下报告；已等于目标 → 跳过。"""
    current_start = _date_value(snapshot.get("begin_time"))
    current_end = _date_value(snapshot.get("end_time"))
    decision: dict[str, Any] = {"current": {"begin_time": current_start, "end_time": current_end},
                                "target": {"begin_time": start, "end_time": end}}
    if current_start and current_start != start:
        decision.update(action="stop", reason=f"已有开始时间 {current_start}，与目标 {start} 不同，拒绝覆盖")
        return decision
    if current_end and current_end != end:
        decision.update(action="stop", reason=f"已有结束时间 {current_end}，与目标 {end} 不同，拒绝覆盖")
        return decision
    if current_start == start and current_end == end:
        decision.update(action="skip", reason="起止日期已等于目标值")
        return decision
    decision.update(action="write", reason="起止日期为空或与目标一致，可写")
    return decision


def update_issue_dates(client: cr.HcloudClient, project_id: str, issue_id: int, *,
                       start: str, end: str, snapshot: dict) -> cr.CallResult:
    """最小 payload 只带 begin_time/end_time；其它字段一概不传。"""
    return client.call("UpdateIssueV4", path={"project_id": project_id, "issue_id": issue_id},
                       body={"begin_time": start, "end_time": end}, write=True)


def diff_non_date_fields(before: dict, after: dict) -> list[str]:
    """逐项比对除日期外的所有字段，返回差异描述（空列表 = 完全保留）。"""
    problems: list[str] = []
    keys = sorted(set(before) | set(after))
    for key in keys:
        if key in VOLATILE_KEYS:
            continue
        if before.get(key) != after.get(key):
            problems.append(f"{key}: {before.get(key)!r} -> {after.get(key)!r}")
    return problems


# --------------------------------------------------------------------------- #
# checkpoint 编排
# --------------------------------------------------------------------------- #


def _checkpoint() -> cr.Checkpoint:
    return cr.Checkpoint(REMOTE_PLANS, project_id=PROJECT_ID)


def require_baseline(path: Optional[Path] = None) -> Path:
    """本地完整基线必须存在才能谈"已验证"：fresh clone 缺缓存时明确报错，不伪造状态。"""
    target = Path(path) if path is not None else REMOTE_PLANS
    if not target.exists():
        raise cr.PreconditionError(
            f"缺少本地完整基线 {target}：fresh clone 没有缓存，无法证明任何已验证状态；"
            "请在联网且有授权时先运行 ensure-plan/assoc/dates 生成基线，再执行只读核对")
    return target


def _baseline_of(entry: dict) -> Optional[dict]:
    """取首次观测到的非日期基线；只有 dict 才有效（绝不把缺失当通过）。"""
    stored = entry.get("before_non_date")
    return stored if isinstance(stored, dict) else None


def non_date_advance_of(entry: dict) -> dict:
    """取"有记录地推进非日期基线"的批准记录（``non_date_advance``）。

    仅用于**只读展示**：判定仍严格按 ``before_non_date`` 与实时取值比对；首次基线
    永不覆盖，推进时原值写入 ``non_date_history``，未记录的漂移一律算失败。
    """
    record = entry.get("non_date_advance")
    return record if isinstance(record, dict) else {}


def ensure_plan(client: cr.HcloudClient, cp: cr.Checkpoint, *, key: str, name: str,
                plan_type: str, apply: bool) -> dict:
    """先查后写：优先复用同名规划；否则在 ``creating`` 意图落盘后再单次创建并回读。"""
    entry = cp.item_entry(key) or {}
    plan_id = entry.get("plan_id")
    if not plan_id:
        # 创建响应已落盘但当时未解析出 id：先按已存响应恢复，禁止盲目重建。
        recorded = plan_object_of(entry.get("response"))
        if recorded and recorded.get("id"):
            plan_id = recorded["id"]
            cp.record_item(key, state="created_unverified", plan_id=plan_id)

    if plan_id:
        info = plan_info(client, PROJECT_ID, str(plan_id))
        require_plan_identity(info, plan_id=str(plan_id), name=name, plan_type=plan_type)
        cp.record_item(key, state="verified", plan_id=plan_id, name=name, type=plan_type,
                       verified_at=cr._now(), info_response=info)
        return {"action": "reused_by_id", "plan_id": plan_id, "info": info}

    blocking = cp.blocking_state(key)
    existing = find_plan_by_name(list_plans(client, PROJECT_ID, plan_type=plan_type), name)
    if existing is not None:
        new_id = existing.get("id")
        info = plan_info(client, PROJECT_ID, str(new_id))
        require_plan_identity(info, plan_id=str(new_id), name=name, plan_type=plan_type)
        cp.record_item(key, state="verified", plan_id=new_id, name=existing.get("name"),
                       type=existing.get("type") or plan_type, reused_from="list",
                       verified_at=cr._now(), response=existing, info_response=info)
        return {"action": "reused_from_list", "plan_id": new_id, "plan": existing}

    if blocking:
        raise cr.PreconditionError(
            f"{key} 处于 {blocking}，且列表中未找到同名规划：先查询确认，禁止盲目重建")
    if not apply:
        return {"action": "dry-run-create", "name": name, "type": plan_type}

    cp.record_item(key, state="creating", name=name, type=plan_type, intent="create_plan",
                   intent_at=cr._now(), project_id=PROJECT_ID)
    try:
        result = create_plan(client, PROJECT_ID, name=name, plan_type=plan_type)
    except cr.UnknownOutcome as exc:
        cp.record_item(key, state="unknown_outcome", problems=[str(exc)], intent_at=cr._now())
        raise
    payload = result.parsed
    plan_obj = plan_object_of(payload) or {}
    new_id = plan_obj.get("id")
    cp.record_item(key, state="created_unverified", plan_id=new_id, name=plan_obj.get("name", name),
                   type=plan_obj.get("type", plan_type), response=payload, created_at=cr._now())
    if not new_id:
        raise cr.PreconditionError("创建响应中没有规划 id，已落盘 created_unverified 供人工核对")
    info = plan_info(client, PROJECT_ID, str(new_id))
    require_plan_identity(info, plan_id=str(new_id), name=name, plan_type=plan_type)
    cp.record_item(key, state="verified", plan_id=new_id, name=plan_obj.get("name", name),
                   type=plan_obj.get("type", plan_type), info_response=info, verified_at=cr._now())
    return {"action": "created", "plan_id": new_id, "response": payload, "info": info}


def associate_epics(client: cr.HcloudClient, cp: cr.Checkpoint, expected: dict, *, plan_key: str,
                    apply: bool) -> dict:
    entry = cp.item_entry(plan_key) or {}
    plan_id = entry.get("plan_id")
    if not plan_id or entry.get("state") != "verified":
        raise cr.PreconditionError(f"{plan_key} 尚无已验证的真实 plan_id，先 ensure-plan")
    assoc_key = f"assoc.{plan_key}"
    blocked = cp.blocking_state(assoc_key)
    epic_ids = expected["epic_ids"]
    if blocked:
        raise cr.PreconditionError(f"{assoc_key} 处于 {blocked}：先查询确认，禁止盲目重试")
    info = plan_info(client, PROJECT_ID, str(plan_id))
    require_plan_identity(info, plan_id=str(plan_id), name=entry.get("name"),
                          plan_type=entry.get("type"))
    current = list_issues_in_plan(client, PROJECT_ID, str(plan_id))
    current_ids = {node_issue_id(node) for node in current}
    if None in current_ids or current_ids - set(epic_ids):
        raise cr.PreconditionError("规划包含无法确认的项目或清单外根项，拒绝关联")
    missing = [issue_id for issue_id in epic_ids if issue_id not in current_ids]
    if not apply:
        return {"action": "dry-run-import", "plan_id": plan_id, "issue_ids": missing,
                "existing_ids": sorted(current_ids)}
    if not missing:
        cp.record_item(assoc_key, state="verified", plan_id=plan_id,
                       issue_ids=epic_ids, verified_at=cr._now())
        return {"action": "already-associated", "plan_id": plan_id, "issue_ids": []}
    cp.record_item(assoc_key, state="creating", plan_id=plan_id, issue_ids=missing,
                   existing_ids=sorted(current_ids),
                   intent="import_issues_to_plan", intent_at=cr._now())
    try:
        result = import_issues(client, PROJECT_ID, str(plan_id), missing,
                              allowed_ids=epic_ids)
    except cr.UnknownOutcome as exc:
        cp.record_item(assoc_key, state="unknown_outcome", plan_id=plan_id,
                       issue_ids=missing, problems=[str(exc)])
        raise
    cp.record_item(assoc_key, state="created_unverified", plan_id=plan_id, issue_ids=missing,
                   response=result.parsed, created_at=cr._now())
    observed = list_issues_in_plan(client, PROJECT_ID, str(plan_id))
    observed_ids = {node_issue_id(node) for node in observed}
    if observed_ids != set(epic_ids):
        cp.record_item(assoc_key, state="created_unverified", plan_id=plan_id,
                       observed_ids=sorted(i for i in observed_ids if i is not None),
                       problems=["规划回读与预期 Epic 集合不一致"])
        raise cr.PreconditionError("规划回读与预期 Epic 集合不一致，停止后续写入")
    cp.record_item(assoc_key, state="verified", plan_id=plan_id, issue_ids=epic_ids,
                   observed_ids=sorted(observed_ids), problems=[], verified_at=cr._now())
    return {"action": "imported", "plan_id": plan_id, "issue_ids": missing,
            "response": result.parsed}


def readback_association(client: cr.HcloudClient, cp: cr.Checkpoint, expected: dict, *,
                         plan_key: str) -> dict:
    """回读规划内工作项，并核对其与期望树（由清单派生）的层级真实引用。

    实测语义：``ImportScrumIssueToPlan`` 只把 **Epic** 作为规划项写入（本项目当前 12 条，
    数量以期望树 ``expected["epic_ids"]`` 为准），Feature/Story 通过工作项自身的父子层级随
    Epic 呈现（UI 的"移出Epic 连同子工作项"即此含义）。
    因此回读分两步：① 规划项应**恰好等于**期望树里的 Epic 集合；
    ② 这些 Epic 在项目真实工作项层级中的后代应与期望树的 Feature/Story 集合相等。
    """
    entry = cp.item_entry(plan_key) or {}
    plan_id = entry.get("plan_id")
    if not plan_id:
        raise cr.PreconditionError(f"{plan_key} 尚无真实 plan_id")
    nodes = list_issues_in_plan(client, PROJECT_ID, str(plan_id), show_type="tree")
    plan_ids = sorted({node_issue_id(n) for n in nodes if node_issue_id(n) is not None})
    index = remote_workitem_index(client, PROJECT_ID)
    parent_of, tracker_of = index["parent_of"], index["tracker_of"]

    children: dict[int, list[int]] = {}
    for child, parent in parent_of.items():
        if parent is not None:
            children.setdefault(parent, []).append(child)

    def descendants(root: int) -> list[int]:
        seen: list[int] = []
        stack = list(children.get(root, []))
        while stack:
            node = stack.pop()
            if node in seen:
                continue
            seen.append(node)
            stack.extend(children.get(node, []))
        return seen

    reachable: list[int] = []
    for epic_id in plan_ids:
        reachable.extend(descendants(epic_id))
    reachable = sorted(set(reachable))
    reach_features = [i for i in reachable if tracker_of.get(i) == TRACKER_FEATURE]
    reach_stories = [i for i in reachable if tracker_of.get(i) == TRACKER_STORY]

    report = {
        "plan_id": plan_id,
        "read_at": cr._now(),
        "plan_item_ids": plan_ids,
        "plan_item_trackers": {str(i): tracker_of.get(i) for i in plan_ids},
        "expected_epic_ids": expected["epic_ids"],
        "missing_epic_ids": sorted(set(expected["epic_ids"]) - set(plan_ids)),
        "unexpected_plan_ids": sorted(set(plan_ids) - set(expected["epic_ids"])),
        "hierarchy": {
            "project_total_epic_feature_story": index["total"],
            "reachable_from_plan_epics": {"feature": len(reach_features), "story": len(reach_stories),
                                          "total": len(reach_features) + len(reach_stories)},
            "expected": {"feature": len(expected["feature_ids"]), "story": len(expected["story_ids"]),
                         "total": len(expected["feature_ids"]) + len(expected["story_ids"])},
        },
    }
    report["ok"] = (
        not report["missing_epic_ids"] and not report["unexpected_plan_ids"]
        and len(reach_features) == len(expected["feature_ids"])
        and len(reach_stories) == len(expected["story_ids"])
        and index["total"] == len(expected["all_ids"])
    )
    cp.record_item(f"readback.{plan_key}", state="verified" if report["ok"] else "conflict",
                   read_at=report["read_at"], plan_id=plan_id,
                   plan_item_ids=plan_ids,
                   missing_epic_ids=report["missing_epic_ids"],
                   unexpected_plan_ids=report["unexpected_plan_ids"],
                   hierarchy=report["hierarchy"])
    return report


def build_summary(cp: cr.Checkpoint, expected: dict, schedule: dict) -> dict:
    """把 checkpoint 里的真实结果整理成可读摘要，写回 ``remote-plans.json`` 的 ``summary``。"""
    module_of = {e["issue_id"]: e["module"] for e in expected["epics"].values()}
    name_of = {e["issue_id"]: e["name"] for e in expected["epics"].values()}
    plans = []
    for key in ("plan.mind", "plan.gantt"):
        entry = cp.item_entry(key)
        if entry:
            plans.append({"key": key, "name": entry.get("name"), "type": entry.get("type"),
                          "plan_id": entry.get("plan_id"), "state": entry.get("state"),
                          "verified_at": entry.get("verified_at")})
    associations = []
    for key in ("readback.plan.mind", "readback.plan.gantt"):
        entry = cp.item_entry(key)
        if entry:
            associations.append({"key": key, "state": entry.get("state"),
                                 "plan_id": entry.get("plan_id"),
                                 "plan_item_ids": entry.get("plan_item_ids"),
                                 "missing_epic_ids": entry.get("missing_epic_ids"),
                                 "unexpected_plan_ids": entry.get("unexpected_plan_ids"),
                                 "hierarchy": entry.get("hierarchy"),
                                 "read_at": entry.get("read_at")})
    dates = []
    for issue_id in expected["epic_ids"]:
        entry = cp.item_entry(f"dates.epic.{issue_id}") or {}
        dates.append({
            "issue_id": issue_id,
            "module": module_of.get(issue_id),
            "name": name_of.get(issue_id),
            "state": entry.get("state"),
            "begin_time": entry.get("begin_time"),
            "end_time": entry.get("end_time"),
            "problems": entry.get("problems", []),
            "verified_at": entry.get("verified_at"),
        })
    return {
        "generated_at": cr._now(),
        "project_id": PROJECT_ID,
        "scope_statement": {
            "created_work_items": 0,
            "deleted_work_items": 0,
            "assignee_changes": 0,
            "status_or_title_or_description_changes": 0,
            "date_writes": [d["issue_id"] for d in dates if d["state"] == "verified"],
            "date_scope": "仅 12 个既有 Epic 的 begin_time / end_time",
            "dates_are": "暂定周区间，仅代表整组四周走向；60 人天是可用容量，不是估算或承诺",
        },
        "plans": plans,
        "associations": associations,
        "dates": dates,
    }


def verify_everything(client: cr.HcloudClient, cp: cr.Checkpoint, expected: dict,
                      schedule: dict) -> dict:
    """最终只读回读：规划确实存在、规划项确实是 12 Epic、日期与快照一致。

    基线缺失（``dates.epic.*.before_non_date`` 没有记录）**必须**算问题：
    没有首次基线就无法判断非日期字段是否漂移，不能默默跳过当成功。
    """
    problems: list[str] = []
    plans = list_plans(client, PROJECT_ID)
    by_id = {p.get("id"): p for p in plans}
    for key, plan_type, name in (("plan.mind", "mind", MIND_NAME),
                                 ("plan.gantt", "gantt", GANTT_NAME)):
        entry = cp.item_entry(key) or {}
        plan_id = entry.get("plan_id")
        remote = by_id.get(plan_id)
        if not remote:
            problems.append(f"{key} 的规划 {plan_id} 不在远端规划列表中")
            continue
        if remote.get("type") != plan_type or remote.get("name") != name:
            problems.append(f"{key} 远端为 {remote.get('type')}/{remote.get('name')}，与期望不符")
    for key in ("plan.mind", "plan.gantt"):
        try:
            report = readback_association(client, cp, expected, plan_key=key)
            if not report["ok"]:
                problems.append(f"{key} 规划项/层级核对未通过")
        except (cr.HcloudError, cr.PreconditionError) as exc:
            problems.append(f"{key} 回读失败：{exc}")
    dates = schedule["dates"]
    for issue_id in expected["epic_ids"]:
        target = dates.get(issue_id) or {}
        snapshot = snapshot_issue(client, PROJECT_ID, issue_id)
        if _date_value(snapshot.get("begin_time")) != target.get("start_date"):
            problems.append(f"{issue_id} begin_time 漂移")
        if _date_value(snapshot.get("end_time")) != target.get("end_date"):
            problems.append(f"{issue_id} end_time 漂移")
        stored = _baseline_of(cp.item_entry(f"dates.epic.{issue_id}") or {})
        if stored is None:
            problems.append(f"{issue_id} 缺少非日期基线（dates.epic.{issue_id} 无 before_non_date）："
                            "无法判断是否漂移，拒绝当通过")
            continue
        drift = diff_non_date_fields(stored, snapshot)
        if drift:
            problems.append(f"{issue_id} 非日期字段相对首次基线漂移：{drift}")
    return {"checked_at": cr._now(), "problems": problems, "ok": not problems}


_ONLY_TOKEN_RE = re.compile(r"^[1-9][0-9]*$")


def _validate_only_ids(values: Sequence[Any], allowed_ids: Iterable[int], *,
                       option: str = "--only") -> list[int]:
    """`--only` 的严格白名单校验：正整数、非空、必须**全部**落在 12 Epic 白名单内。"""
    allowed = {int(i) for i in allowed_ids}
    if not values:
        raise cr.PreconditionError(f"{option} 不能为空：需要逗号分隔的正整数工作项 ID")
    unique: list[int] = []
    for raw in values:
        if not cr._is_int(raw):
            raise cr.PreconditionError(f"{option} 含非整数 ID：{raw!r}")
        value = int(raw)
        if value <= 0:
            raise cr.PreconditionError(f"{option} 只接受正整数 ID（收到 {value}）")
        if value not in unique:
            unique.append(value)
    outsiders = [i for i in unique if i not in allowed]
    if outsiders:
        raise cr.PreconditionError(
            f"{option} 含 12 Epic 白名单外的 ID，拒绝任何远端请求：{outsiders}")
    return unique


def parse_only_spec(text: Any, allowed_ids: Iterable[int], *, option: str = "--only") -> list[int]:
    """解析 `--only` 文本：空串、空段、非正整数一律失败；返回去重后的白名单子集。"""
    if text is None:
        raise cr.PreconditionError(f"{option} 需要一个正整数 ID 列表")
    tokens = [token.strip() for token in str(text).split(",")]
    if not str(text).strip() or any(not token for token in tokens):
        raise cr.PreconditionError(f"{option} 不能为空：需要逗号分隔的正整数工作项 ID")
    values: list[int] = []
    for token in tokens:
        if not _ONLY_TOKEN_RE.match(token):
            raise cr.PreconditionError(f"{option} 含非正整数 ID：{token!r}")
        values.append(int(token))
    return _validate_only_ids(values, allowed_ids, option=option)


def apply_epic_dates(client: cr.HcloudClient, cp: cr.Checkpoint, expected: dict, schedule: dict,
                     *, apply: bool, only: Optional[Sequence[int]] = None) -> list[dict]:
    """只给白名单内、且真实类型是 Epic 的工作项写 begin_time/end_time。

    规则：
    * ``--only`` 必须是 12 Epic 的正整数子集，校验在任何远端请求之前完成；
    * ``dry-run``（``apply=False``）**不写 checkpoint**，只报告决定；
    * ``skip`` 也核验基线：首次保存当时快照为基线，之后只读比对，**不覆盖**原基线掩盖漂移。
    """
    dates = schedule["dates"]
    epic_ids = list(expected["epic_ids"])
    if only is not None:
        requested = _validate_only_ids(only, epic_ids)
        selected = [i for i in epic_ids if i in set(requested)]
        if not selected:
            raise cr.PreconditionError("--only 过滤后为空：拒绝把空结果当成功")
        epic_ids = selected
    results: list[dict] = []
    for issue_id in epic_ids:
        target = dates.get(issue_id)
        key = f"dates.epic.{issue_id}"
        if not target or not (target.get("start_date") and target.get("end_date")):
            results.append({"issue_id": issue_id, "action": "stop",
                            "reason": "排期草稿中没有该 Epic 的起止日期"})
            continue
        before = snapshot_issue(client, PROJECT_ID, issue_id)
        tracker_id = node_tracker_id(before) or cr.nested_id_of(before, "tracker")
        if tracker_id != TRACKER_EPIC:
            results.append({"issue_id": issue_id, "action": "stop",
                            "reason": f"远端类型 {tracker_id} 不是 Epic，拒绝写日期"})
            continue
        if issue_id not in expected["epic_ids"]:
            results.append({"issue_id": issue_id, "action": "stop", "reason": "不在 12 Epic 白名单"})
            continue
        current_non_date = {k: v for k, v in before.items() if k not in VOLATILE_KEYS}
        stored = _baseline_of(cp.item_entry(key) or {})
        baseline = stored if stored is not None else current_non_date
        baseline_drift = diff_non_date_fields(stored, before) if stored is not None else []
        decision = plan_date_write(before, start=target["start_date"], end=target["end_date"])
        record = {"issue_id": issue_id, "date_decision": decision,
                  "before_non_date": baseline,
                  "baseline_source": "existing" if stored is not None else "captured",
                  "baseline_drift": baseline_drift}
        if decision["action"] == "stop":
            if apply:
                cp.record_item(key, state="conflict", issue_id=issue_id,
                               problems=[decision["reason"]] + baseline_drift,
                               before_non_date=baseline, snapshot=before, checked_at=cr._now())
            record.update(action="stop", reason=decision["reason"])
            results.append(record)
            continue
        if decision["action"] == "skip":
            problems = list(baseline_drift)
            if apply:
                cp.record_item(key, state="conflict" if problems else "verified",
                               issue_id=issue_id, issue_type=tracker_id, skipped=True,
                               begin_time=target["start_date"], end_time=target["end_date"],
                               before_non_date=baseline, problems=problems, checked_at=cr._now())
            record.update(action="skip", problems=problems,
                          reason="起止日期已等于目标值" + ("；但与首次基线相比非日期字段已漂移"
                                                          if problems else ""))
            results.append(record)
            continue
        if not apply:
            record.update(action="dry-run-write")
            results.append(record)
            continue
        cp.record_item(key, state="creating", issue_id=issue_id, issue_type=tracker_id,
                       intent="update_issue_dates", intent_at=cr._now(),
                       target=decision["target"], before_non_date=baseline)
        try:
            result = update_issue_dates(client, PROJECT_ID, issue_id,
                                        start=target["start_date"], end=target["end_date"],
                                        snapshot=before)
        except cr.UnknownOutcome as exc:
            cp.record_item(key, state="unknown_outcome", issue_id=issue_id,
                           problems=[str(exc)], before_non_date=baseline, intent_at=cr._now())
            record.update(action="unknown", reason=str(exc))
            results.append(record)
            continue
        after = snapshot_issue(client, PROJECT_ID, issue_id)
        problems = list(baseline_drift) + diff_non_date_fields(before, after)
        if _date_value(after.get("begin_time")) != target["start_date"]:
            problems.append(f"begin_time 回读为 {after.get('begin_time')!r}，期望 {target['start_date']}")
        if _date_value(after.get("end_time")) != target["end_date"]:
            problems.append(f"end_time 回读为 {after.get('end_time')!r}，期望 {target['end_date']}")
        cp.record_item(key, state="verified" if not problems else "conflict", issue_id=issue_id,
                       issue_type=tracker_id, response=result.parsed,
                       begin_time=after.get("begin_time"), end_time=after.get("end_time"),
                       before_non_date=baseline,
                       after_non_date={k: v for k, v in after.items() if k not in VOLATILE_KEYS},
                       problems=problems, verified_at=cr._now())
        record.update(action="written" if not problems else "drift", problems=problems,
                      after={"begin_time": after.get("begin_time"), "end_time": after.get("end_time")})
        results.append(record)
    return results


# --------------------------------------------------------------------------- #
# 命令
# --------------------------------------------------------------------------- #


def _client(args: argparse.Namespace) -> cr.HcloudClient:
    return cr.HcloudClient()


def cmd_status(args: argparse.Namespace) -> int:
    client = _client(args)
    expected = load_expected_tree()
    plans = list_plans(client, PROJECT_ID)
    summary = [{"id": p.get("id"), "name": p.get("name"), "type": p.get("type"),
                "creator": (p.get("creator") or {}).get("nick_name")} for p in plans]
    print(json.dumps({"project_id": PROJECT_ID,
                      "baseline": str(require_baseline()) if REMOTE_PLANS.exists() else None,
                      "expected": {"epic": len(expected["epic_ids"]),
                                   "feature": len(expected["feature_ids"]),
                                   "story": len(expected["story_ids"])},
                      "plans": summary,
                      "metadata": metadata_status()}, ensure_ascii=False, indent=2))
    return 0


def cmd_ensure_plan(args: argparse.Namespace) -> int:
    client = _client(args)
    cp = _checkpoint()
    kind = args.type
    name = args.name or (MIND_NAME if kind == "mind" else GANTT_NAME)
    result = ensure_plan(client, cp, key=args.key or f"plan.{kind}", name=name,
                         plan_type=kind, apply=args.apply)
    print(json.dumps(result, ensure_ascii=False, indent=2, default=str))
    return 0


def cmd_assoc(args: argparse.Namespace) -> int:
    checkpoint_path = Path(args.checkpoint) if getattr(args, "checkpoint", None) else REMOTE_PLANS
    require_baseline(checkpoint_path)
    client = _client(args)
    cp = cr.Checkpoint(checkpoint_path, project_id=PROJECT_ID)
    expected = load_expected_tree()
    result = associate_epics(client, cp, expected, plan_key=args.key, apply=args.apply)
    print(json.dumps(result, ensure_ascii=False, indent=2, default=str))
    return 0


def cmd_readback(args: argparse.Namespace) -> int:
    require_baseline()
    client = _client(args)
    cp = _checkpoint()
    expected = load_expected_tree()
    report = readback_association(client, cp, expected, plan_key=args.key)
    print(json.dumps(report, ensure_ascii=False, indent=2, default=str))
    return 0 if report["ok"] else 3


def cmd_dates(args: argparse.Namespace) -> int:
    # 校验全部在任何远端请求之前完成：期望树与排期都是本地只读来源。
    expected = load_expected_tree()
    schedule = load_schedule()
    only = parse_only_spec(args.only, expected["epic_ids"]) if args.only is not None else None
    client = _client(args)
    cp = _checkpoint()
    results = apply_epic_dates(client, cp, expected, schedule, apply=args.apply, only=only)
    print(json.dumps(results, ensure_ascii=False, indent=2, default=str))
    if not results:
        print("ERROR: dates 过滤后没有任何可处理项，空结果不算成功", file=sys.stderr)
        return 3
    return 0 if all(r.get("action") in ("written", "skip", "dry-run-write") for r in results) else 3


def cmd_report(args: argparse.Namespace) -> int:
    require_baseline()
    cp = _checkpoint()
    summary = build_summary(cp, load_expected_tree(), load_schedule())
    cp.data["summary"] = summary
    cp.save()
    print(json.dumps(summary, ensure_ascii=False, indent=2, default=str))
    return 0


def cmd_verify(args: argparse.Namespace) -> int:
    require_baseline()
    client = _client(args)
    cp = _checkpoint()
    result = verify_everything(client, cp, load_expected_tree(), load_schedule())
    print(json.dumps(result, ensure_ascii=False, indent=2, default=str))
    return 0 if result["ok"] else 3


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(description="CodeArts Req 需求规划（mind/gantt）工具")
    sub = parser.add_subparsers(dest="command", required=True)

    p_status = sub.add_parser("status", help="只读：项目规划列表与期望树规模")
    p_status.set_defaults(func=cmd_status)

    p_plan = sub.add_parser("ensure-plan", help="创建或复用规划")
    p_plan.add_argument("--type", choices=["mind", "gantt"], required=True)
    p_plan.add_argument("--name")
    p_plan.add_argument("--key")
    p_plan.add_argument("--apply", action="store_true")
    p_plan.set_defaults(func=cmd_ensure_plan)

    p_assoc = sub.add_parser("assoc", help="把清单中缺失的既有 Epic 关联进规划")
    p_assoc.add_argument("--key", required=True)
    p_assoc.add_argument("--checkpoint", help="显式指定已有规划关联 checkpoint；不替代日期基线")
    p_assoc.add_argument("--apply", action="store_true")
    p_assoc.set_defaults(func=cmd_assoc)

    p_read = sub.add_parser("readback", help="回读规划内工作项并与期望核对")
    p_read.add_argument("--key", required=True)
    p_read.set_defaults(func=cmd_readback)

    p_dates = sub.add_parser("dates", help="写入 12 个 Epic 的暂定起止日期")
    p_dates.add_argument("--apply", action="store_true")
    p_dates.add_argument("--only", help="逗号分隔的正整数 issue id 子集（必须是 12 Epic 白名单子集）")
    p_dates.set_defaults(func=cmd_dates)

    p_report = sub.add_parser("report", help="把真实结果汇总写入本地基线 remote-plans.json 的 summary")
    p_report.set_defaults(func=cmd_report)

    p_verify = sub.add_parser("verify", help="最终只读回读：规划存在性、规划项、日期与非日期字段")
    p_verify.set_defaults(func=cmd_verify)
    return parser


def main(argv: Optional[Sequence[str]] = None) -> int:
    args = build_parser().parse_args(argv)
    try:
        return args.func(args)
    except (cr.HcloudError, cr.PreconditionError, cr.UnknownOutcome,
            cr.CheckpointConflict) as exc:
        print(f"ERROR: {type(exc).__name__}: {exc}", file=sys.stderr)
        if is_unsupported_operation_error(exc):
            print(f"HINT: {metadata_hint()}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    raise SystemExit(main())
