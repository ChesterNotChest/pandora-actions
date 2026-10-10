#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""CodeArts Req 需求规划（mind / gantt）落地工具。

范围与所有权：``openspec/codearts/planning/api/``。本文件**复用**（不修改）
``openspec/codearts/scripts/codearts_req.py`` 的 :class:`HcloudClient` / :class:`Checkpoint`：
传输层、结果分类、写操作单次尝试、未知结果阻断、checkpoint 原子落盘全部沿用同一实现。

本阶段职责（严格边界）：
* 只创建/复用**本项目**的规划（mind、gantt），绝不新建任何 Epic/Feature/Story/Task；
* 只把**既有的 12 个 Epic**（真实 ID 白名单）关联进规划，不新建、不删除工作项；
* 甘特日期只写这 12 个 Epic 的 ``begin_time`` / ``end_time``；不写受派人、不改状态/标题/层级/描述；
* 每个 Epic 写日期前先 ``ShowIssueV4`` 快照，已存在其它起止值则**停下报告**，不覆盖；
* 写日期后用 ``ShowIssueV4`` 逐项比对**除日期以外的所有字段**，确认原样保留。

CLI 覆盖缺口（实测证据见 ``api-evidence.md``）：KooCLI 7.2.12 的 ProjectMan 元数据
**不含** ``ImportScrumIssueToPlan`` / ``ListIssuesInPlanByCondition`` / ``ListPlanInfo``
（``[USE_ERROR]不支持的operation``）。本工具可在**显式确认**下，把这三个**官方文档化**接口的
端点与参数写入本机 KooCLI 元数据缓存（``~/.hcloud/metaRepo/template/projectman/``），
以便继续用官方 CLI + 现有认证发起请求；不改认证配置、不读凭据、不输出 token。
``metadata revert`` 可一键还原（备份为 ``apis_cn.json.planning-backup``）。
"""

from __future__ import annotations

import argparse
import json
import shutil
import sys
import time
from datetime import datetime, timezone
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
PLANNING_DIR = _HERE.parents[1]                  # openspec/codearts/planning
MODULES_DIR = _HERE.parents[2] / "modules"       # openspec/codearts/modules
SCHEDULE_DRAFT = PLANNING_DIR / "schedule" / "schedule-draft.json"
REMOTE_PLANS = _HERE.parent / "remote-plans.json"

TRACKER_EPIC = 5
TRACKER_FEATURE = 6
TRACKER_STORY = 7

MIND_NAME = "项目需求总览"
GANTT_NAME = "四周整组走向（暂定）"
MAX_IMPORT_ISSUES = 100                          # 官方：关联数量最大上限 100

#: 写日期时要逐项比对的"非日期"字段之外，允许变化的易变字段。
VOLATILE_KEYS = {"updated_time", "begin_time", "end_time"}

# --------------------------------------------------------------------------- #
# KooCLI 元数据缺口：官方文档化接口（本机 CLI 未内置）
# --------------------------------------------------------------------------- #

META_DIR = Path.home() / ".hcloud" / "metaRepo" / "template" / "projectman"
META_APIS = META_DIR / "apis_cn.json"
META_BACKUP = META_DIR / "apis_cn.json.planning-backup"

#: 每个条目都逐字对应官方文档的 URI / Method（见 api-evidence.md §2）。
CLI_GAP_OPERATIONS: dict[str, dict[str, Any]] = {
    "ListPlanInfo": {
        "path": "/v3/plan/{{project_id}}/{{plan_id}}/info",
        "method": "GET",
        "params": [("project_id", "path"), ("plan_id", "path")],
        "has_body": False,
        "summary": "查询单个规划",
    },
    "ListIssuesInPlanByCondition": {
        "path": "/v3/plan/{{project_id}}/{{plan_id}}/issues",
        "method": "POST",
        "params": [("project_id", "path"), ("plan_id", "path"),
                   ("ListIssuesInPlanByConditionRequestBody", "body")],
        "has_body": True,
        "summary": "查询规划下的工作项",
    },
    "ImportScrumIssueToPlan": {
        "path": "/v3/plan/{{project_id}}/{{plan_id}}/issue",
        "method": "POST",
        "params": [("project_id", "path"), ("plan_id", "path"),
                   ("ImportScrumIssueToPlanRequestBody", "body")],
        "has_body": True,
        "summary": "建立工作项与规划的关联关系",
    },
}
META_GROUP_ID = "831a052f38064621a295a3717740c202"


def metadata_status() -> dict:
    installed = sorted(name for name in CLI_GAP_OPERATIONS
                       if (META_DIR / f"{name}_cn.yaml").exists())
    registered: list[str] = []
    if META_APIS.exists():
        try:
            api_list = json.loads(META_APIS.read_text(encoding="utf-8")).get("apiList", {})
        except (OSError, ValueError):
            api_list = {}
        registered = sorted(name for name in CLI_GAP_OPERATIONS if name.lower() in api_list)
    return {"meta_dir": str(META_DIR), "installed": installed, "registered": registered,
            "backup": META_BACKUP.exists()}


def ensure_local_api_metadata() -> dict:
    """把官方文档化的 3 个接口登记进本机 KooCLI 元数据缓存（幂等，先备份）。"""
    if not META_APIS.exists():
        raise cr.PreconditionError(f"未找到 KooCLI 元数据缓存：{META_APIS}")
    if not META_BACKUP.exists():
        shutil.copy2(META_APIS, META_BACKUP)
    api_list = json.loads(META_APIS.read_text(encoding="utf-8"))
    api_list.setdefault("apiList", {})
    added: list[str] = []
    for name, spec in CLI_GAP_OPERATIONS.items():
        params = []
        for pname, position in spec["params"]:
            param = {"Name": [pname], "Required": True, "Position": position,
                     "ParamType": "string", "Usage": pname if position != "body" else "",
                     "Format": "common"}
            if position == "body":
                param["IsPlaceholder"] = True
            params.append(param)
        doc = {
            "Params": params,
            "Description": spec["summary"],
            "Request": {"Scheme": "https", "Path": spec["path"], "Method": spec["method"],
                        "Query": "", "Body": None, "HasBodyParams": spec["has_body"],
                        "XApiExplorerAuth": True,
                        "ContentType": "application/json;charset=UTF-8"},
            "GroupId": META_GROUP_ID,
            "UpdateTime": int(time.time()),
            "CLIVersion": "7.2.12",
        }
        (META_DIR / f"{name}_cn.yaml").write_text(
            json.dumps(doc, ensure_ascii=False, indent="\t"), encoding="utf-8")
        if name.lower() not in api_list["apiList"]:
            api_list["apiList"][name.lower()] = {
                "Name": name, "Versions": ["v4"], "Suggests": {"v4": spec["summary"]}}
            added.append(name)
    META_APIS.write_text(json.dumps(api_list, ensure_ascii=False, indent="\t"),
                         encoding="utf-8")
    return {"added": added, "status": metadata_status()}


def revert_local_api_metadata() -> dict:
    """还原被扩展的元数据（删除模板 + 还原 apis_cn.json），便于审计与回到原生状态。"""
    removed = []
    for name in CLI_GAP_OPERATIONS:
        target = META_DIR / f"{name}_cn.yaml"
        if target.exists():
            target.unlink()
            removed.append(target.name)
    restored = False
    if META_BACKUP.exists():
        shutil.copy2(META_BACKUP, META_APIS)
        META_BACKUP.unlink()
        restored = True
    return {"removed": removed, "apis_restored": restored}


# --------------------------------------------------------------------------- #
# 期望数据（只读既有 checkpoint 与已接受的排期草稿）
# --------------------------------------------------------------------------- #


def load_expected_tree(modules_dir: Path = MODULES_DIR) -> dict:
    """从既有模块 checkpoint 重建 12 Epic → 56 Feature → 137 Story 的真实 ID 树。"""
    epics: dict[str, dict] = {}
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
            nodes[issue_id] = {
                "issue_id": issue_id,
                "source_key": key,
                "module": path.parent.name,
                "name": entry.get("name"),
                "tracker_id": entry.get("tracker_id") or (response.get("tracker") or {}).get("id"),
                "parent_id": parent,
            }
            if (entry.get("tracker_id") or (response.get("tracker") or {}).get("id")) == TRACKER_EPIC:
                epics[key] = nodes[issue_id]

    features: dict[int, list[int]] = {e["issue_id"]: [] for e in epics.values()}
    stories: dict[int, list[int]] = {}
    for node in nodes.values():
        if node["tracker_id"] == TRACKER_FEATURE and node["parent_id"] in features:
            features[node["parent_id"]].append(node["issue_id"])
            stories.setdefault(node["issue_id"], [])
    for node in nodes.values():
        if node["tracker_id"] == TRACKER_STORY and node["parent_id"] in stories:
            stories[node["parent_id"]].append(node["issue_id"])

    epic_ids = sorted(e["issue_id"] for e in epics.values())
    feature_ids = sorted(i for ids in features.values() for i in ids)
    story_ids = sorted(i for ids in stories.values() for i in ids)
    return {
        "epics": epics,
        "epic_ids": epic_ids,
        "feature_ids": feature_ids,
        "story_ids": story_ids,
        "features_by_epic": features,
        "stories_by_feature": stories,
        "all_ids": sorted(epic_ids + feature_ids + story_ids),
    }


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
        page = collect_issue_nodes(payload)
        if not page:
            break
        collected.extend(page)
        if len(page) < page_size:
            break
        page_no += 1
    return collected


def remote_workitem_index(client: cr.HcloudClient, project_id: str) -> dict:
    """真实回读项目工作项索引（Epic/Feature/Story），用于核对 12/56/137 层级。"""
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


def collect_issue_nodes(payload: Any) -> list[dict]:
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
            return
        if cr._is_int(node.get("id")):
            found.append(node)
        children = node.get("children")
        if isinstance(children, list):
            for child in children:
                walk(child)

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
    if not plan_id:
        raise cr.PreconditionError(f"{plan_key} 尚无真实 plan_id，先 ensure-plan")
    assoc_key = f"assoc.{plan_key}"
    blocked = cp.blocking_state(assoc_key)
    epic_ids = expected["epic_ids"]
    if blocked:
        raise cr.PreconditionError(f"{assoc_key} 处于 {blocked}：先查询确认，禁止盲目重试")
    if not apply:
        return {"action": "dry-run-import", "plan_id": plan_id, "issue_ids": epic_ids}
    cp.record_item(assoc_key, state="creating", plan_id=plan_id, issue_ids=epic_ids,
                   intent="import_issues_to_plan", intent_at=cr._now())
    try:
        result = import_issues(client, PROJECT_ID, str(plan_id), epic_ids,
                              allowed_ids=expected["all_ids"])
    except cr.UnknownOutcome as exc:
        cp.record_item(assoc_key, state="unknown_outcome", plan_id=plan_id,
                       issue_ids=epic_ids, problems=[str(exc)])
        raise
    cp.record_item(assoc_key, state="created_unverified", plan_id=plan_id, issue_ids=epic_ids,
                   response=result.parsed, created_at=cr._now())
    return {"action": "imported", "plan_id": plan_id, "issue_ids": epic_ids,
            "response": result.parsed}


def readback_association(client: cr.HcloudClient, cp: cr.Checkpoint, expected: dict, *,
                         plan_key: str) -> dict:
    """回读规划内工作项，并核对 12/56/137 层级真实引用。

    实测语义：``ImportScrumIssueToPlan`` 只把 **Epic** 作为规划项写入（本项目 12 条），
    Feature/Story 通过工作项自身的父子层级随 Epic 呈现（UI 的"移出Epic 连同子工作项"即此含义）。
    因此回读分两步：① 规划项应**恰好等于** 12 个 Epic 白名单；
    ② 这 12 个 Epic 在项目真实工作项层级中的后代应为 56 Feature + 137 Story。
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
    """最终只读回读：规划确实存在、规划项确实是 12 Epic、日期与快照一致。"""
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
        stored = (cp.item_entry(f"dates.epic.{issue_id}") or {}).get("before_non_date")
        if isinstance(stored, dict):
            drift = diff_non_date_fields(stored, snapshot)
            if drift:
                problems.append(f"{issue_id} 非日期字段漂移：{drift}")
    return {"checked_at": cr._now(), "problems": problems, "ok": not problems}


def apply_epic_dates(client: cr.HcloudClient, cp: cr.Checkpoint, expected: dict, schedule: dict,
                     *, apply: bool, only: Optional[Sequence[int]] = None) -> list[dict]:
    """只给白名单内、且真实类型是 Epic 的工作项写 begin_time/end_time。"""
    dates = schedule["dates"]
    epic_ids = [i for i in expected["epic_ids"] if only is None or i in set(only)]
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
        decision = plan_date_write(before, start=target["start_date"], end=target["end_date"])
        record = {"issue_id": issue_id, "date_decision": decision,
                  "before_non_date": {k: v for k, v in before.items() if k not in VOLATILE_KEYS}}
        if decision["action"] == "stop":
            cp.record_item(key, state="conflict", issue_id=issue_id,
                           problems=[decision["reason"]], snapshot=before, checked_at=cr._now())
            record.update(action="stop", reason=decision["reason"])
            results.append(record)
            continue
        if decision["action"] == "skip":
            cp.record_item(key, state="verified", issue_id=issue_id, issue_type=tracker_id,
                           skipped=True, begin_time=target["start_date"],
                           end_time=target["end_date"], checked_at=cr._now())
            record.update(action="skip")
            results.append(record)
            continue
        if not apply:
            record.update(action="dry-run-write")
            results.append(record)
            continue
        cp.record_item(key, state="creating", issue_id=issue_id, issue_type=tracker_id,
                       intent="update_issue_dates", intent_at=cr._now(),
                       target=decision["target"], before_non_date=record["before_non_date"])
        try:
            result = update_issue_dates(client, PROJECT_ID, issue_id,
                                        start=target["start_date"], end=target["end_date"],
                                        snapshot=before)
        except cr.UnknownOutcome as exc:
            cp.record_item(key, state="unknown_outcome", issue_id=issue_id,
                           problems=[str(exc)], intent_at=cr._now())
            record.update(action="unknown", reason=str(exc))
            results.append(record)
            continue
        after = snapshot_issue(client, PROJECT_ID, issue_id)
        problems = diff_non_date_fields(before, after)
        if _date_value(after.get("begin_time")) != target["start_date"]:
            problems.append(f"begin_time 回读为 {after.get('begin_time')!r}，期望 {target['start_date']}")
        if _date_value(after.get("end_time")) != target["end_date"]:
            problems.append(f"end_time 回读为 {after.get('end_time')!r}，期望 {target['end_date']}")
        cp.record_item(key, state="verified" if not problems else "conflict", issue_id=issue_id,
                       issue_type=tracker_id, response=result.parsed,
                       begin_time=after.get("begin_time"), end_time=after.get("end_time"),
                       before_non_date=record["before_non_date"],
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


def cmd_metadata(args: argparse.Namespace) -> int:
    if args.action == "ensure":
        print(json.dumps(ensure_local_api_metadata(), ensure_ascii=False, indent=2))
    elif args.action == "revert":
        print(json.dumps(revert_local_api_metadata(), ensure_ascii=False, indent=2))
    else:
        print(json.dumps(metadata_status(), ensure_ascii=False, indent=2))
    return 0


def cmd_status(args: argparse.Namespace) -> int:
    client = _client(args)
    expected = load_expected_tree()
    plans = list_plans(client, PROJECT_ID)
    summary = [{"id": p.get("id"), "name": p.get("name"), "type": p.get("type"),
                "creator": (p.get("creator") or {}).get("nick_name")} for p in plans]
    print(json.dumps({"project_id": PROJECT_ID,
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
    client = _client(args)
    cp = _checkpoint()
    expected = load_expected_tree()
    result = associate_epics(client, cp, expected, plan_key=args.key, apply=args.apply)
    print(json.dumps(result, ensure_ascii=False, indent=2, default=str))
    return 0


def cmd_readback(args: argparse.Namespace) -> int:
    client = _client(args)
    cp = _checkpoint()
    expected = load_expected_tree()
    report = readback_association(client, cp, expected, plan_key=args.key)
    print(json.dumps(report, ensure_ascii=False, indent=2, default=str))
    return 0 if report["ok"] else 3


def cmd_dates(args: argparse.Namespace) -> int:
    client = _client(args)
    cp = _checkpoint()
    expected = load_expected_tree()
    schedule = load_schedule()
    only = [int(x) for x in args.only.split(",")] if args.only else None
    results = apply_epic_dates(client, cp, expected, schedule, apply=args.apply, only=only)
    print(json.dumps(results, ensure_ascii=False, indent=2, default=str))
    return 0 if all(r.get("action") in ("written", "skip", "dry-run-write") for r in results) else 3


def cmd_report(args: argparse.Namespace) -> int:
    cp = _checkpoint()
    summary = build_summary(cp, load_expected_tree(), load_schedule())
    cp.data["summary"] = summary
    cp.save()
    print(json.dumps(summary, ensure_ascii=False, indent=2, default=str))
    return 0


def cmd_verify(args: argparse.Namespace) -> int:
    client = _client(args)
    cp = _checkpoint()
    result = verify_everything(client, cp, load_expected_tree(), load_schedule())
    print(json.dumps(result, ensure_ascii=False, indent=2, default=str))
    return 0 if result["ok"] else 3


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(description="CodeArts Req 需求规划（mind/gantt）工具")
    sub = parser.add_subparsers(dest="command", required=True)

    p_meta = sub.add_parser("metadata", help="管理 KooCLI 元数据缺口扩展")
    p_meta.add_argument("action", choices=["ensure", "status", "revert"], nargs="?", default="status")
    p_meta.set_defaults(func=cmd_metadata)

    p_status = sub.add_parser("status", help="只读：项目规划列表与期望树规模")
    p_status.set_defaults(func=cmd_status)

    p_plan = sub.add_parser("ensure-plan", help="创建或复用规划")
    p_plan.add_argument("--type", choices=["mind", "gantt"], required=True)
    p_plan.add_argument("--name")
    p_plan.add_argument("--key")
    p_plan.add_argument("--apply", action="store_true")
    p_plan.set_defaults(func=cmd_ensure_plan)

    p_assoc = sub.add_parser("assoc", help="把 12 个既有 Epic 关联进规划")
    p_assoc.add_argument("--key", required=True)
    p_assoc.add_argument("--apply", action="store_true")
    p_assoc.set_defaults(func=cmd_assoc)

    p_read = sub.add_parser("readback", help="回读规划内工作项并与期望核对")
    p_read.add_argument("--key", required=True)
    p_read.set_defaults(func=cmd_readback)

    p_dates = sub.add_parser("dates", help="写入 12 个 Epic 的暂定起止日期")
    p_dates.add_argument("--apply", action="store_true")
    p_dates.add_argument("--only", help="逗号分隔的 issue id 子集（仅用于分批/复跑）")
    p_dates.set_defaults(func=cmd_dates)

    p_report = sub.add_parser("report", help="把真实结果汇总写入 remote-plans.json 的 summary")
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
        return 2


if __name__ == "__main__":
    raise SystemExit(main())
