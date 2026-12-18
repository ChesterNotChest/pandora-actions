#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""CodeArts Req 录入支持模块（官方 KooCLI ``hcloud``）。

设计约束（与 ``openspec/codearts/README.md``、``standard--codearts-traceability`` 一致）：

* 只用官方 CLI 与 Python 标准库；不依赖 pip，不读取、不打印、不落盘任何密钥。
* 请求统一走 UTF-8 JSON 文件 + ``--cli-jsonInput``；外层必须是 ``path`` / ``query`` / ``body`` 分区。
* **响应字段严格读取**（依官方响应表）：模块响应取顶层 ``module_id``；
  工作项取顶层 ``id``，嵌套一律走 ``tracker.id`` / ``parent_issue.id`` / ``module.id`` 等具名路径，
  **绝不做"递归任取一个 id"**（响应里还有 ``owner.user_num_id``、``creator.id`` 等干扰项）。
* 写操作**绝不盲目重试**；结果不明确先查询；写前先落 ``creating`` 意图，崩溃/超时后阻断盲目重建。
* 查重按**解析 description 后的精确 source key**（不做整体 JSON 子串匹配），其次按顶层名称，
  同名多项且无法区分时**拒绝自动复用**。
* 复用/回读 verified 必须逐项比对 ``tracker.id``、``parent_issue.id``、``module.id``、``name`` 与完整
  ``description``；任何"非空响应"都不算验证通过。
"""

from __future__ import annotations

import argparse
import html
import json
import os
import re
import subprocess
import sys
import tempfile
from dataclasses import dataclass, field
from datetime import datetime, timezone
from pathlib import Path
from typing import Any, Callable, Iterable, Iterator, Optional, Sequence

# --------------------------------------------------------------------------- #
# 常量
# --------------------------------------------------------------------------- #

SERVICE = "ProjectMan"

#: 完整状态（checkpoint/API 响应）的本地镜像：仓库只留轻量 manifest，
#: checkpoint 默认落在 ``.cache/codearts/modules/<key>/remote.json``（已 gitignore）。
#: 与规划工具使用同一个环境变量名，避免多套开关。
CODEARTS_DIR = Path(__file__).resolve().parents[1]          # openspec/codearts
REPO_ROOT = CODEARTS_DIR.parents[1]                         # 仓库根
DEFAULT_CACHE_DIR = Path(os.environ.get("CODEARTS_CACHE_DIR")
                         or (REPO_ROOT / ".cache" / "codearts"))

DEFAULT_PROJECT_ID = "63a38a7675b34b5a8dfec42659837fe6"  # 爱与正义的火箭队
DEFAULT_PROFILE = "default"
DEFAULT_REGION = "cn-north-4"

DEFAULT_EXE = str(Path(os.environ.get("LOCALAPPDATA", r"C:\Users\Default\AppData\Local"))
                  / "Programs" / "HuaweiCloudKooCLI" / "hcloud.exe")

TRACKER_TASK = 2
TRACKER_BUG = 3
TRACKER_EPIC = 5
TRACKER_FEATURE = 6
TRACKER_STORY = 7
TRACKER_NAMES = {2: "Task", 3: "Bug", 5: "Epic", 6: "Feature", 7: "Story"}

DEFAULT_STATUS_ID = 1      # 新建
DEFAULT_PRIORITY_ID = 2    # 中（官方：1 低 / 2 中 / 3 高）

#: 官方 CreateIssueV4 页：严格逐级 Epic → Feature → Story → Task/Bug
ALLOWED_PARENT_TRACKER = {TRACKER_FEATURE: TRACKER_EPIC, TRACKER_STORY: TRACKER_FEATURE,
                          TRACKER_TASK: TRACKER_STORY, TRACKER_BUG: TRACKER_STORY}

SOURCE_KEY_LABEL = "来源标识"
SOURCE_KEY_RE = re.compile(SOURCE_KEY_LABEL + r"[：:]\s*([A-Za-z0-9._\-]+)")

#: 反向引用固定到共同基线的提交，而不是会移动的分支名：SPEC 里的链接长期有效。
#: 维护说明：**不要在这里写死某个提交**。基线随同步演进，写死会重演「初始 90b anchor 被误当
#: 永久反链」。默认值改为按需从 ``openspec/codearts/manifest.json`` 的 ``source_revision``
#: 解析（见 :func:`current_repo_url`），显式 ``--repo-url`` / ``repo_url=`` 仍然最高优先。
REPO_BASE = "https://github.com/ChesterNotChest/pandora-actions"
DEFAULT_REPO_SPEC_DIR = "openspec/specs"
DEFAULT_MANIFEST_PATH = Path(__file__).resolve().parents[1] / "manifest.json"
_REPO_URL_CACHE: dict[str, str] = {}


def current_repo_url(manifest_path: Path | str | None = None) -> str:
    """反链基址 = 清单 ``source_revision``（40 位提交），不写死具体提交。

    顺序：显式传入的 ``repo_url``（调用方）→ 本函数。清单缺失或 revision 不是 40 位十六进制时
    直接报错，而不是悄悄退回某个旧 anchor——旧的固定提交会让「反链指向的内容」与当前合同脱节。
    """
    path = Path(manifest_path or DEFAULT_MANIFEST_PATH)
    key = str(path)
    if key in _REPO_URL_CACHE:
        return _REPO_URL_CACHE[key]
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, ValueError) as exc:
        raise PreconditionError(
            f"无法从清单解析反链基址：{path}（{exc}）；请在调用处显式传 repo_url") from exc
    revision = data.get("source_revision")
    if not isinstance(revision, str) or not re.fullmatch(r"[0-9a-fA-F]{40}", revision):
        raise PreconditionError(
            f"清单 {path} 的 source_revision={revision!r} 不是 40 位提交，"
            "拒绝用分支或不明确的基址生成反链")
    _REPO_URL_CACHE[key] = f"{REPO_BASE}/blob/{revision}"
    return _REPO_URL_CACHE[key]


def __getattr__(name: str) -> Any:
    """兼容旧调用 ``cr.DEFAULT_REPO_URL``：按清单**动态**解析，不再是写死常量。"""
    if name == "DEFAULT_REPO_URL":
        return current_repo_url()
    raise AttributeError(f"module {__name__!r} has no attribute {name!r}")

#: 校验上限。模块 description 是短字段（255），长内容一律放在工作项描述里。
MAX_MODULE_DESCRIPTION_CHARS = 255
MAX_MODULE_NAME_CHARS = 30          # 官方 module_name 长度 1..30
MAX_ASCII_NAME_CHARS = 64
MAX_SOURCE_KEY_CHARS = 64
ASCII_NAME_RE = re.compile(r"^[A-Za-z0-9][A-Za-z0-9._-]*$")
#: 官方 module_name：中英文/数字/-/_（**不含 '.'**），长度 1..30
MODULE_NAME_RE = re.compile(r"^[A-Za-z0-9_\-\u4e00-\u9fff]+$")

#: 控制台入口（真实）：<base>/projectman/scrum/<project_id>/workitem/list
CONSOLE_HOST = "devcloud.cn-north-4.huaweicloud.com"
CONSOLE_BASE = f"https://{CONSOLE_HOST}"
CONSOLE_LIST_ROUTE = "projectman/scrum/{project_id}/workitem/list"

#: 工作项详情路由：**已由用户真实样本确证**（2026-10-10 用户从 CodeArts 复制 Story 71163314）：
#: https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163314
#: → 详情路由参数是**工作项 id**，故可结合 API 返回的真实 id 批量构造；证据见 cli-evidence §5。
DETAIL_ROUTE_TEMPLATE: Optional[str] = "projectman/scrum/{project_id}/task/detail/{issue_id}"

#: 上述结论所依据的真实样本（只读，用于校验与回归）。
ROUTE_EVIDENCE_URL = ("https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/"
                      "63a38a7675b34b5a8dfec42659837fe6/task/detail/71163314")
ROUTE_EVIDENCE_ISSUE_ID = 71163314

# --------------------------------------------------------------------------- #
# 异常
# --------------------------------------------------------------------------- #


class HcloudError(RuntimeError):
    """调用被明确拒绝或参数错误（请求确定没有产生副作用）。"""


class UnknownOutcome(RuntimeError):
    """写操作结果不明确（超时/无输出/网络类错误）。禁止盲重试。"""


class PreconditionError(RuntimeError):
    """层级、查重、校验或前置条件不满足，操作未执行。"""


class IncompleteScan(RuntimeError):
    """分页未取全（达到 max_pages 或提前空页但 total 未尽）。"""


class CheckpointConflict(RuntimeError):
    """checkpoint 已属于其它项目，拒绝覆盖。"""


# --------------------------------------------------------------------------- #
# 结果与响应解析（严格）
# --------------------------------------------------------------------------- #


@dataclass
class CallResult:
    operation: str
    exit_code: int
    parsed: Any = None
    raw: str = ""
    request: dict = field(default_factory=dict)
    unknown: bool = False
    error: str = ""

    @property
    def ok(self) -> bool:
        return self.exit_code == 0 and not self.unknown and self.error == ""


def _decode(data: bytes) -> str:
    for enc in ("utf-8", "gbk", "cp936"):
        try:
            return data.decode(enc)
        except UnicodeDecodeError:
            continue
    return data.decode("utf-8", errors="replace")


def _scan_json(text: str) -> tuple[Any, int, int]:
    """返回 (值, 起始, 结束)：扫描**第一个合法 JSON 值**（raw_decode，容忍提示行前缀）。"""
    if not text:
        return None, -1, -1
    decoder = json.JSONDecoder()
    for index, char in enumerate(text):
        if char in "{[":
            try:
                value, end = decoder.raw_decode(text, index)
                return value, index, end
            except json.JSONDecodeError:
                continue
    return None, -1, -1


def parse_json_blob(text: str) -> Any:
    """从混有提示行的输出中取第一个合法 JSON 值。

    不采用"从最早的 ``[`` 截断"：那会在 ``[NOTICE] …`` 这类前缀上产生错误切片。
    """
    return _scan_json(text)[0]


def _is_int(value: Any) -> bool:
    return isinstance(value, int) and not isinstance(value, bool)


def _failure_summary(result: CallResult) -> str:
    """失败摘要：只给类别/退出码，**不回显原始输出**（可能含敏感数据）。"""
    return result.error or f"exit {result.exit_code}"


def _dict_of(node: Any, key: str) -> Optional[dict]:
    value = node.get(key) if isinstance(node, dict) else None
    return value if isinstance(value, dict) else None


# --- 模块响应（官方 CreateProjectModule 200：顶层 module_id / module_name） --- #

def module_id_of(payload: Any) -> Optional[int]:
    value = payload.get("module_id") if isinstance(payload, dict) else None
    return value if _is_int(value) else None


def module_name_of(payload: Any) -> Optional[str]:
    value = payload.get("module_name") if isinstance(payload, dict) else None
    return value if isinstance(value, str) else None


# --- 工作项对象（官方 ListIssuesV4 元素 / ShowIssueV4 响应体：顶层 id / name） --- #

def issue_object_of(payload: Any) -> Optional[dict]:
    """取工作项对象：官方直出（顶层 ``id``）或 ``{"issue": {...}}`` 外壳。

    **不递归**：响应里 ``creator.id``、``assigned_user.id``、``owner.user_num_id`` 都是干扰项。
    """
    if not isinstance(payload, dict):
        return None
    inner = payload.get("issue")
    if isinstance(inner, dict) and _is_int(inner.get("id")):
        return inner
    if _is_int(payload.get("id")):
        return payload
    return None


def issue_id_of(obj: Any) -> Optional[int]:
    value = obj.get("id") if isinstance(obj, dict) else None
    return value if _is_int(value) else None


def issue_name_of(obj: Any) -> Optional[str]:
    value = obj.get("name") if isinstance(obj, dict) else None
    return value if isinstance(value, str) else None


def nested_id_of(obj: Any, key: str) -> Optional[int]:
    """严格读 ``obj[key]["id"]``（``tracker`` / ``parent_issue`` / ``module`` / ``status`` …）。"""
    nested = _dict_of(obj, key)
    value = nested.get("id") if nested else None
    return value if _is_int(value) else None


def nested_name_of(obj: Any, key: str) -> Optional[str]:
    nested = _dict_of(obj, key)
    value = nested.get("name") if nested else None
    return value if isinstance(value, str) else None


def extract_source_key(description: Any) -> Optional[str]:
    if not isinstance(description, str):
        return None
    match = SOURCE_KEY_RE.search(description)
    return match.group(1) if match else None


# --------------------------------------------------------------------------- #
# 描述（HTML）构造
# --------------------------------------------------------------------------- #


class SafeHtml(str):
    """已正确转义的受控 HTML 片段：包装时不再二次转义（否则链接会变成字面 ``&lt;a&gt;``）。"""


def escape(text: Any) -> str:
    return html.escape(str(text if text is not None else ""), quote=True)


def html_paragraph(text: Any, *, strong: bool = False) -> str:
    body = text if isinstance(text, SafeHtml) else escape(text)
    if strong:
        body = f"<strong>{body}</strong>"
    return f"<p>{body}</p>"


def html_list_paragraphs(items: Iterable[Any]) -> str:
    return "".join(html_paragraph(f"{index}. {item}")
                   for index, item in enumerate(items, start=1))


def spec_reference(spec: str, *, repo_url: Optional[str] = None,
                   spec_dir: str = DEFAULT_REPO_SPEC_DIR) -> SafeHtml:
    rel = f"{spec_dir}/{spec}/spec.md"
    if repo_url:
        return SafeHtml(f'<a href="{escape(repo_url.rstrip("/"))}/{escape(rel)}">{escape(rel)}</a>')
    return SafeHtml(escape(rel))


def build_description(*, source_key: str, specs: Sequence[str] = (),
                      requirement_pairs: Sequence[tuple] = (), summary: Optional[str] = None,
                      confirmed: Sequence[str] = (), pending: Sequence[str] = (),
                      acceptance: Sequence[str] = (), dependencies: Sequence[str] = (),
                      repo_url: Optional[str] = None,
                      spec_dir: str = DEFAULT_REPO_SPEC_DIR) -> str:
    """工作项描述（HTML 段落）。完整消费 README 的 description / acceptance /
    sources(逐 spec.Requirement) / pending_questions / dependencies 与规格反向引用。"""
    if repo_url is None:
        repo_url = current_repo_url()
    parts: list[str] = [html_paragraph(f"{SOURCE_KEY_LABEL}：{source_key}", strong=True)]
    if summary:
        parts.append(html_paragraph(summary))
    if specs:
        parts.append(html_paragraph("来源规格", strong=True))
        for spec in specs:
            parts.append(html_paragraph(spec_reference(spec, repo_url=repo_url, spec_dir=spec_dir)))
    if requirement_pairs:
        parts.append(html_paragraph("覆盖 Requirement", strong=True))
        parts.append(html_list_paragraphs(
            f"{spec} :: {requirement}" if spec else requirement
            for spec, requirement in requirement_pairs))
    if confirmed:
        parts.append(html_paragraph("已确认范围", strong=True))
        parts.append(html_list_paragraphs(confirmed))
    if acceptance:
        parts.append(html_paragraph("验收条件", strong=True))
        parts.append(html_list_paragraphs(acceptance))
    if dependencies:
        parts.append(html_paragraph("跨模块依赖", strong=True))
        parts.append(html_list_paragraphs(sorted({str(d) for d in dependencies})))
    if pending:
        parts.append(html_paragraph("待确认事项（未定值）", strong=True))
        parts.append(html_list_paragraphs(pending))
    return "".join(parts)


# --------------------------------------------------------------------------- #
# 名称 / 长度校验
# --------------------------------------------------------------------------- #

_DASHES = "—–－‒―ー"


def normalize_module_name(display_name: Optional[str], module_key: Optional[str] = None) -> str:
    """官方 module_name 规则：中英文/数字/``-``/``_``，长度 1..30。

    只把 Unicode 破折号替换为 ASCII ``-``，**保留中文表名**（如 用户、用户-部门关系）；
    不把中文改成 module_key，也不套 ASCII/64 上限。``module_key`` 仅用于报错提示。
    """
    candidate = (display_name or "").strip()
    if not candidate:
        raise PreconditionError(
            f"模块名不能为空：请在 draft 中提供 module_name（module_key={module_key!r}）")
    for dash in _DASHES:
        candidate = candidate.replace(dash, "-")
    return validate_module_name(candidate)


def validate_module_name(name: str) -> str:
    if not 1 <= len(name) <= MAX_MODULE_NAME_CHARS:
        raise PreconditionError(
            f"module_name 长度必须为 1..{MAX_MODULE_NAME_CHARS}：当前 {len(name)}（{name!r}）")
    if not MODULE_NAME_RE.match(name):
        raise PreconditionError(f"module_name 只允许中英文/数字/-/_（不含 '.'）：{name!r}")
    return name


def validate_source_key(source_key: str) -> str:
    if not source_key or len(source_key) > MAX_SOURCE_KEY_CHARS or not ASCII_NAME_RE.match(source_key):
        raise PreconditionError(f"source key 非法（ASCII，≤{MAX_SOURCE_KEY_CHARS}）：{source_key!r}")
    return source_key


def validate_module_description(description: Optional[str]) -> Optional[str]:
    if description and len(description) > MAX_MODULE_DESCRIPTION_CHARS:
        raise PreconditionError(
            f"模块 description 超过 {MAX_MODULE_DESCRIPTION_CHARS} 字符：{len(description)}；"
            "长内容请放在工作项描述中")
    return description


# --------------------------------------------------------------------------- #
# 详情链接：只校验/记录；无路由证据时拒绝构造
# --------------------------------------------------------------------------- #


def validate_detail_url(url: str, *, project_id: Optional[str] = None,
                        issue_id: Optional[int] = None) -> dict:
    """按用户确证的详情路由校验链接：

    * https + **官方控制台主机**（精确匹配，且不得带用户名/密码）；
    * 给了 ``project_id`` → 路径必须精确出现 ``/projectman/scrum/<project_id>/``；
    * 路径必须精确匹配 ``/projectman/scrum/<project_id>/task/detail/<issue_id>``；
    * 给了 ``issue_id`` → 详情末段数字必须精确一致（拒绝 ``711633141`` 这类子串）；
    * 拒绝疑似凭据/临时授权参数。
    """
    from urllib.parse import parse_qs, urlparse

    parsed = urlparse(url or "")
    problems: list[str] = []
    if parsed.scheme != "https":
        problems.append("必须是 https 链接")
    host = (parsed.hostname or "").lower()
    if host != CONSOLE_HOST:
        problems.append(f"必须使用官方控制台主机 {CONSOLE_HOST}（实际：{host or '空'}）")
    if parsed.username or parsed.password:
        problems.append("链接不得包含用户名/密码信息")
    if parsed.netloc != CONSOLE_HOST or parsed.fragment:
        problems.append("详情链接不得含额外端口或片段")
    path = parsed.path or ""
    match = re.fullmatch(r"/projectman/scrum/([A-Za-z0-9]{32})/task/detail/([1-9][0-9]*)", path)
    if match is None:
        problems.append("路径必须是已确证的 /projectman/scrum/<project_id>/task/detail/<完整详情 ID>")
    if project_id:
        if match is None or match.group(1) != str(project_id):
            problems.append(f"路径必须精确包含 /projectman/scrum/{project_id}/")
    if issue_id is not None:
        if not _is_int(issue_id):
            problems.append("issue_id 必须是整数")
        elif match is None or match.group(2) != str(issue_id):
            problems.append(f"路径中必须出现完整的详情 ID {issue_id}（不接受子串或其它编号）")
    banned = {"access_token", "token", "ak", "sk", "x-auth-token", "signature",
              "expires", "ticket", "auth"}
    hits = sorted({key.lower() for key in parse_qs(parsed.query)} & banned)
    if hits:
        problems.append("包含疑似凭据/临时授权参数：" + ", ".join(hits))
    return {"url": url, "ok": not problems, "problems": problems,
            "issue_id": int(match.group(2)) if match else None}


_UNSET: Any = object()


def derive_detail_url(project_id: str, issue_id: int, template: Any = _UNSET) -> str:
    """按**已确证**的详情路由构造链接。

    ``template`` 不传则用模块默认模板；显式传 ``None`` 表示"没有路由证据" → 拒绝构造（不猜测）。
    """
    route = DETAIL_ROUTE_TEMPLATE if template is _UNSET else template
    if not route:
        raise PreconditionError(
            "尚无工作项详情路由证据，拒绝构造 URL；请提供真实详情链接样例或在确认后设置 "
            "DETAIL_ROUTE_TEMPLATE")
    url = f"{CONSOLE_BASE}/{route.format(project_id=project_id, issue_id=issue_id)}"
    check = validate_detail_url(url, project_id=project_id, issue_id=issue_id)
    if not check["ok"]:
        raise PreconditionError("构造出的链接未通过校验：" + "；".join(check["problems"]))
    return url


# --------------------------------------------------------------------------- #
# Checkpoint
# --------------------------------------------------------------------------- #

#: 这些状态说明"上一次写操作可能已生效/结果未知"，续跑时必须先查询核实，禁止直接重建。
BLOCKING_STATES = ("creating", "unknown_outcome")


class Checkpoint:
    """JSON 落盘：写入前记 intent，成功后回读校验；项目不同直接拒绝。"""

    SCHEMA_VERSION = 2

    def __init__(self, path: Path | str, *, module_key: Optional[str] = None,
                 project_id: Optional[str] = None):
        self.path = Path(path)
        self.data: dict = {
            "schema_version": self.SCHEMA_VERSION,
            "module_key": module_key,
            "project_id": project_id,
            "updated_at": None,
            "modules": {},
            "items": {},
        }
        if self.path.exists():
            loaded = json.loads(self.path.read_text(encoding="utf-8"))
            if not isinstance(loaded, dict):
                raise CheckpointConflict(f"checkpoint 不是 JSON 对象：{self.path}")
            existing_pid = loaded.get("project_id")
            if project_id and existing_pid and existing_pid != project_id:
                raise CheckpointConflict(
                    f"checkpoint 属于项目 {existing_pid}，拒绝用 {project_id} 覆盖：{self.path}")
            self.data.update(loaded)
            self.data.setdefault("modules", {})
            self.data.setdefault("items", {})
        if module_key:
            self.data["module_key"] = module_key
        if project_id:
            self.data["project_id"] = project_id

    # -- 读 ---------------------------------------------------------------- #
    def module_entry(self, remote_name: str) -> Optional[dict]:
        return self.data["modules"].get(remote_name)

    def item_entry(self, source_key: str) -> Optional[dict]:
        return self.data["items"].get(source_key)

    def verified_issue_id(self, source_key: str) -> Optional[int]:
        """只有 ``verified`` 才能作为上级（``created_unverified`` 不算）。"""
        entry = self.item_entry(source_key) or {}
        if entry.get("state") != "verified":
            return None
        issue_id = entry.get("issue_id")
        return issue_id if _is_int(issue_id) else None

    def verified_module_id(self, remote_name: str) -> Optional[int]:
        entry = self.module_entry(remote_name) or {}
        if entry.get("state") != "verified":
            return None
        module_id = entry.get("module_id")
        return module_id if _is_int(module_id) else None

    def blocking_state(self, source_key: str) -> Optional[str]:
        entry = self.item_entry(source_key)
        if entry and entry.get("state") in BLOCKING_STATES:
            return entry.get("state")
        return None

    # -- 写 ---------------------------------------------------------------- #
    def save(self) -> Path:
        self.data["updated_at"] = datetime.now(timezone.utc).isoformat(timespec="seconds")
        self.path.parent.mkdir(parents=True, exist_ok=True)
        payload = json.dumps(self.data, ensure_ascii=False, indent=2)
        tmp = self.path.with_suffix(self.path.suffix + ".tmp")
        tmp.write_text(payload, encoding="utf-8")
        os.replace(tmp, self.path)
        return self.path

    def record_module(self, remote_name: str, **fields: Any) -> dict:
        entry = self.data["modules"].setdefault(remote_name, {"remote_name": remote_name})
        entry.update(fields)
        self.save()
        return entry

    def record_item(self, source_key: str, **fields: Any) -> dict:
        entry = self.data["items"].setdefault(source_key, {"source_key": source_key})
        entry.update(fields)
        self.save()
        return entry

    def record_detail_url(self, source_key: str, url: str,
                          *, project_id: Optional[str] = None) -> dict:
        """记录真实详情链接：必须**已知该条的真实 issue_id**，且 URL 中的详情 ID 与之精确一致。

        不使用 ID 子串匹配，也不接受未知 key —— 避免把链接挂到错误的工作项上。
        """
        entry = self.item_entry(source_key)
        if entry is None:
            raise PreconditionError(f"checkpoint 中没有 {source_key!r}：未知条目，拒绝记录详情链接")
        issue_id = entry.get("issue_id")
        if not _is_int(issue_id):
            raise PreconditionError(f"{source_key!r} 尚无真实 issue_id：拒绝记录详情链接")
        check = validate_detail_url(url, project_id=project_id or self.data.get("project_id"),
                                    issue_id=issue_id)
        if not check["ok"]:
            raise PreconditionError("详情链接校验未通过：" + "；".join(check["problems"]))
        return self.record_item(source_key, detail_url=url, detail_url_issue_id=issue_id,
                                detail_url_checked_at=_now())


def _now() -> str:
    return datetime.now(timezone.utc).isoformat(timespec="seconds")


# --------------------------------------------------------------------------- #
# 客户端
# --------------------------------------------------------------------------- #


class HcloudClient:
    def __init__(self, *, exe: Optional[str] = None, profile: str = DEFAULT_PROFILE,
                 region: str = DEFAULT_REGION, timeout: int = 120,
                 runner: Optional[Callable[[str, dict, bool], CallResult]] = None):
        self.exe = str(exe or DEFAULT_EXE)
        self.profile = profile
        self.region = region
        self.timeout = timeout
        self._runner = runner or self._subprocess_runner

    # -- 传输层 ------------------------------------------------------------ #
    def build_argv(self, operation: str, request: dict,
                   json_path: Optional[str] = None) -> list:
        """构造 argv。**空 request 不带 ``--cli-jsonInput``**：

        KooCLI 7.2.12 对 ``{}`` 会回 ``[USE_ERROR] cli-jsonInput中位置不能为空``
        （无 path/query/body 的操作如 ``ShowCurUserInfo`` 必须走无 jsonInput 形态）。
        """
        argv = [self.exe, SERVICE, operation]
        if json_path:
            argv.append(f"--cli-jsonInput={json_path}")
        argv.extend([f"--cli-profile={self.profile}", f"--cli-region={self.region}"])
        return argv

    def _subprocess_runner(self, operation: str, request: dict, write: bool) -> CallResult:
        if not Path(self.exe).exists():
            raise HcloudError(f"未找到 hcloud.exe：{self.exe}")
        tmp_path: Optional[str] = None
        try:
            if request:
                fd, tmp_path = tempfile.mkstemp(prefix="codearts-req-", suffix=".json")
                os.close(fd)
                Path(tmp_path).write_text(json.dumps(request, ensure_ascii=False), encoding="utf-8")
            argv = self.build_argv(operation, request, tmp_path)
            try:
                proc = subprocess.run(argv, capture_output=True, timeout=self.timeout)
            except subprocess.TimeoutExpired:
                result = CallResult(operation, exit_code=-1, request=request,
                                    unknown=True, error="timeout")
                self._classify(result, write=write)
                return result
            raw = _decode(proc.stdout) + _decode(proc.stderr)
            result = CallResult(operation, exit_code=proc.returncode, raw=raw, request=request,
                                parsed=parse_json_blob(raw))
            self._classify(result, write=write)
            return result
        finally:
            if tmp_path:
                try:
                    os.unlink(tmp_path)
                except OSError:
                    pass

    @staticmethod
    def _classify(result: CallResult, *, write: bool) -> None:
        """结果分类。

        失败文本只在**合法 JSON 之外**的文本里识别，避免把工作项描述里的
        ``[API_ERROR]`` 之类字样误判为失败；错误信息只保留类别，**不回显原始输出**
        （可能含敏感数据）。
        """
        if result.unknown:
            return
        text = result.raw or ""
        value, start, end = _scan_json(text)
        outside = (text[:start] + text[end:]) if start >= 0 else text
        upper = outside.upper()
        has_json = isinstance(value, (dict, list))
        result.parsed = value if has_json else None

        if "[USE_ERROR]" in upper:
            result.error = "usage error ([USE_ERROR])"
            return
        if "[API_ERROR]" in upper:
            if write and re.search(r"(?i)\b5\d\d\b", outside):
                # 服务端 5xx：写请求可能已产生副作用 → 结果不明确，禁止自动重试
                result.unknown = True
                result.error = "api error with server-side status (outcome unknown)"
            else:
                result.error = "api error ([API_ERROR])"
            return
        if ("[NETWORK_ERROR]" in upper or "TIMEOUT" in upper
                or "CONNECTION" in upper or "NETWORK" in upper):
            result.unknown = True
            result.error = "network error (outcome unknown)"
            return
        if "[ERROR]" in upper:
            result.error = "cli error ([ERROR])"
            return
        if result.exit_code != 0:
            if write:
                result.unknown = True
                result.error = f"exit {result.exit_code} without a definitive error marker"
            else:
                result.error = f"exit {result.exit_code}"
            return
        if not has_json:
            # exit 0 但没有合法 JSON：绝不当成"成功空响应"
            result.error = "exit 0 but no parseable JSON body"
            if write:
                result.unknown = True

    # -- 调用 -------------------------------------------------------------- #
    def call(self, operation: str, *, path: Optional[dict] = None,
             query: Optional[dict] = None, body: Optional[dict] = None,
             write: bool = False, attempts: int = 1) -> CallResult:
        request: dict = {}
        if path:
            request["path"] = path
        if query:
            request["query"] = query
        if body is not None:
            request["body"] = body
        tries = 1 if write else max(1, attempts)
        last: Optional[CallResult] = None
        for _ in range(tries):
            last = self._runner(operation, request, write)
            if last.ok:
                return last
            if not write and not last.unknown:
                raise HcloudError(f"{operation} 失败：{_failure_summary(last)}")
        assert last is not None
        if write and last.unknown:
            # 写请求：结果不明确，绝不自动重试
            raise UnknownOutcome(f"{operation} 结果不明确（未重试）：{_failure_summary(last)}")
        raise HcloudError(f"{operation} 失败：{_failure_summary(last)}")

    # -- 只读 -------------------------------------------------------------- #
    def project_info(self, project_id: str) -> dict:
        payload = self.call("ShowProjectInfoV4", path={"project_id": project_id},
                            attempts=2).parsed or {}
        project = payload.get("project") if isinstance(payload, dict) else None
        return project if isinstance(project, dict) else {}

    def current_user(self) -> dict:
        payload = self.call("ShowCurUserInfo", attempts=2).parsed or {}
        return payload if isinstance(payload, dict) else {}

    def current_user_id(self) -> str:
        user_id = self.current_user().get("user_id")
        if not isinstance(user_id, str) or not re.fullmatch(r"[0-9a-fA-F]{32}", user_id):
            raise PreconditionError("ShowCurUserInfo.user_id 不是 32 位 UUID，不能用于 owner.user_id")
        return user_id

    def user_role(self, project_id: str) -> Any:
        payload = self.call("ShowCurUserRole", path={"project_id": project_id},
                            attempts=2).parsed or {}
        return payload.get("user_role")

    def all_pages(self, operation: str, *, path: Optional[dict] = None,
                  query: Optional[dict] = None, body: Optional[dict] = None,
                  page_in: str = "body", limit: int = 100, max_pages: int = 50) -> list:
        """全量分页。取不全时抛 :class:`IncompleteScan`，不假装查全。"""
        if page_in not in ("body", "query"):
            raise ValueError("page_in 只能是 'body' 或 'query'")
        collected: list = []
        offset = 0
        for page_index in range(max_pages):
            q = dict(query or {})
            b = dict(body or {})
            (q if page_in == "query" else b).update({"limit": limit, "offset": offset})
            payload = self.call(operation, path=path, query=q or None,
                                body=(b if page_in == "body" or body is not None else None),
                                attempts=2).parsed
            page = _first_list(payload) or []
            collected.extend(page)
            total = _int_field(payload, "total")
            offset += limit
            if not page:
                if total is None or len(collected) >= total:
                    return collected
                raise IncompleteScan(
                    f"{operation} 在 offset={offset - limit} 提前返回空页，但 total={total}，"
                    f"已取 {len(collected)} 条：结果不完整")
            if total is not None and len(collected) >= total:
                return collected
            if total is None and len(page) < limit:
                return collected
            if page_index == max_pages - 1:
                raise IncompleteScan(
                    f"{operation} 达到 max_pages={max_pages}（limit={limit}），仅取 {len(collected)} 条，"
                    f"total={total}：结果不完整")
        raise IncompleteScan(f"{operation} 分页未完成")

    def list_modules(self, project_id: str) -> list:
        return self.all_pages("ListProjectModules", path={"project_id": project_id},
                              page_in="query")

    def list_issues(self, project_id: str, *, tracker_ids: Optional[Sequence[int]] = None,
                    include_deleted: bool = False) -> list:
        body: dict = {}
        if tracker_ids:
            body["tracker_ids"] = list(tracker_ids)
        if include_deleted:
            body["include_deleted"] = True
        return self.all_pages("ListIssuesV4", path={"project_id": project_id},
                              body=body or None, page_in="body")

    def show_issue(self, project_id: str, issue_id: int) -> Optional[dict]:
        payload = self.call("ShowIssueV4", path={"project_id": project_id, "issue_id": issue_id},
                            attempts=2).parsed
        return issue_object_of(payload)

    # -- 写（单次尝试） ---------------------------------------------------- #
    def create_module(self, project_id: str, *, remote_name: str, owner_user_id: str,
                      description: Optional[str] = None,
                      parent_module_id: Optional[int] = None) -> CallResult:
        body: dict = {"module_name": remote_name, "owner": {"user_id": owner_user_id}}
        if description:
            body["description"] = description
        if parent_module_id is not None:
            body["parent_module_id"] = parent_module_id
        return self.call("CreateProjectModule", path={"project_id": project_id},
                         body=body, write=True)

    def create_issue(self, project_id: str, *, tracker_id: int, name: str,
                     priority_id: int = DEFAULT_PRIORITY_ID,
                     status_id: int = DEFAULT_STATUS_ID,
                     description: Optional[str] = None,
                     parent_issue_id: Optional[int] = None,
                     module_id: Optional[int] = None) -> CallResult:
        if tracker_id in (TRACKER_TASK, TRACKER_BUG):
            raise PreconditionError("本期不创建 Task/Bug 工作项")
        body: dict = {"tracker_id": tracker_id, "name": name,
                      "priority_id": priority_id, "status_id": status_id}
        if description:
            body["description"] = description
        if parent_issue_id is not None:
            body["parent_issue_id"] = parent_issue_id
        if module_id is not None:
            body["module_id"] = module_id
        return self.call("CreateIssueV4", path={"project_id": project_id}, body=body, write=True)


def _first_list(payload: Any) -> Optional[list]:
    if isinstance(payload, list):
        return payload
    if isinstance(payload, dict):
        for value in payload.values():
            if isinstance(value, list):
                return value
    return None


def _int_field(payload: Any, key: str) -> Optional[int]:
    value = payload.get(key) if isinstance(payload, dict) else None
    return value if _is_int(value) else None


# --------------------------------------------------------------------------- #
# 匹配（严格、可拒绝）
# --------------------------------------------------------------------------- #


def match_module_by_name(modules: Sequence[Any], remote_name: str) -> Optional[dict]:
    """只在**顶层 module_name** 上比较；多个同名 → 拒绝自动复用。"""
    hits = [m for m in modules if isinstance(m, dict) and module_name_of(m) == remote_name]
    if len(hits) > 1:
        raise PreconditionError(f"远端存在 {len(hits)} 个同名模块 {remote_name!r}，拒绝自动复用")
    return hits[0] if hits else None


def match_issue_by_source_key(issues: Sequence[Any], source_key: str) -> Optional[dict]:
    """解析每个工作项自己的 description 里的来源标识并**精确相等**。

    绝不把整段 JSON 当字符串做子串匹配 —— dependencies / 引用文本里出现别的 key 不算命中。
    """
    hits: list[dict] = []
    for item in issues:
        obj = issue_object_of(item)
        if obj and extract_source_key(obj.get("description")) == source_key:
            hits.append(obj)
    if len(hits) > 1:
        raise PreconditionError(f"有 {len(hits)} 个工作项的来源标识都是 {source_key!r}，拒绝自动复用")
    return hits[0] if hits else None


def match_issue_by_name(issues: Sequence[Any], name: str,
                        tracker_id: Optional[int]) -> Optional[dict]:
    """只在**顶层 name**（可加 tracker.id）上比较；同名且无法区分 → 拒绝。"""
    hits = []
    for item in issues:
        obj = issue_object_of(item)
        if not obj or issue_name_of(obj) != name:
            continue
        if tracker_id is not None and nested_id_of(obj, "tracker") != tracker_id:
            continue
        hits.append(obj)
    if len(hits) > 1:
        raise PreconditionError(f"远端存在 {len(hits)} 个同名工作项 {name!r}，且来源标识无法区分，"
                                "拒绝自动复用")
    return hits[0] if hits else None


def normalize_quote_entities(value: str) -> str:
    """CodeArts may decode quote entities while preserving HTML markup."""
    return value.replace("&quot;", '"').replace("&#x27;", "'")


def compare_issue(obj: dict, *, name: str, tracker_id: int,
                  parent_issue_id: Optional[int], module_id: Optional[int],
                  description: Optional[str], source_key: Optional[str] = None,
                  acceptance: Sequence[str] = ()) -> list[str]:
    """回读核对：任何一项不符即视为未通过验证（description 缺失也**不能**放过）。"""
    problems: list[str] = []
    if issue_name_of(obj) != name:
        problems.append(f"name 不一致：远端={issue_name_of(obj)!r} 期望={name!r}")
    if nested_id_of(obj, "tracker") != tracker_id:
        problems.append(f"tracker.id 不一致：远端={nested_id_of(obj, 'tracker')} 期望={tracker_id}")
    if nested_id_of(obj, "parent_issue") != (parent_issue_id or None):
        problems.append(f"parent_issue.id 不一致：远端={nested_id_of(obj, 'parent_issue')} "
                        f"期望={parent_issue_id}")
    if nested_id_of(obj, "module") != (module_id or None):
        problems.append(f"module.id 不一致：远端={nested_id_of(obj, 'module')} 期望={module_id}")
    if description is None:
        problems.append("缺少期望 description（checkpoint 无 expected_description），无法判定等价")
    elif normalize_quote_entities(obj.get("description") or "") != normalize_quote_entities(description):
        problems.append("description 与期望不一致")
    if source_key is not None and extract_source_key(obj.get("description")) != source_key:
        problems.append(f"来源标识不一致：远端={extract_source_key(obj.get('description'))!r} "
                        f"期望={source_key!r}")
    remote_text = obj.get("description") or ""
    for item in acceptance:
        if item and normalize_quote_entities(escape(str(item))) not in normalize_quote_entities(remote_text):
            problems.append(f"验收条件未出现在远端描述中：{item!r}")
    return problems


class IssueIndex:
    """一次进程内的真实列表 + 详情缓存。

    **实测：``ListIssuesV4`` 的列表对象不含 ``description``**（只有 id/name/tracker/
    parent_issue/module/project 等），所以来源标识只能靠 ``ShowIssueV4`` 取得。
    本类保证"同一次扫描每个 ID 最多 hydrate 一次"，避免"每条草稿都全量 Show"的 n² 网络往返。
    """

    def __init__(self, client: "HcloudClient", project_id: str):
        self._client = client
        self._project_id = project_id
        self._items: Optional[list] = None
        self._details: dict = {}

    def invalidate(self) -> None:
        """写结果不明确后调用：列表与详情缓存都**不能**再用来证明"远端不存在"。"""
        self._items = None
        self._details = {}

    def items(self, *, refresh: bool = False) -> list:
        if self._items is None or refresh:
            self._items = self._client.list_issues(self._project_id)
        return self._items

    def hydrate(self, issue_id: int) -> Optional[dict]:
        """取详情；同一 ID 在一次扫描内只取一次。"""
        if issue_id not in self._details:
            self._details[issue_id] = self._client.show_issue(self._project_id, issue_id)
        return self._details[issue_id]

    def candidates_by_name(self, name: str, tracker_id: Optional[int]) -> list:
        """列表里有 name，可先按同名候选缩小 Show 次数（不解引用 description）。"""
        hits = []
        for item in self.items():
            obj = issue_object_of(item)
            if not obj or issue_name_of(obj) != name:
                continue
            if tracker_id is not None and nested_id_of(obj, "tracker") != tracker_id:
                continue
            hits.append(obj)
        return hits

    def source_key_map(self) -> tuple[dict, list]:
        """返回 (来源标识 -> [id], 取不到详情的 id 列表)。每 ID 最多 hydrate 一次。"""
        keys: dict = {}
        gaps: list = []
        for item in self.items():
            issue_id = issue_id_of(issue_object_of(item))
            if not _is_int(issue_id):
                gaps.append(issue_id)
                continue
            detail = self.hydrate(issue_id)
            if detail is None:
                gaps.append(issue_id)
                continue
            key = extract_source_key(detail.get("description"))
            if key:
                keys.setdefault(key, []).append(issue_id)
        return keys, gaps


# --------------------------------------------------------------------------- #
# 创建流程
# --------------------------------------------------------------------------- #


def ensure_module(client: HcloudClient, checkpoint: Checkpoint, project_id: str, *,
                  display_name: str, module_key: Optional[str] = None,
                  owner_user_id: Optional[str] = None,
                  description: Optional[str] = None,
                  parent_module_id: Optional[int] = None,
                  apply: bool = False) -> dict:
    """建模块：远端名遵循官方规则（中文/ASCII/数字/-/_，1..30）；写前记 intent；写后回读比对 module_id/module_name。"""
    remote_name = normalize_module_name(display_name, module_key)
    validate_module_description(description)

    entry = checkpoint.module_entry(remote_name) or {}
    known_id = entry.get("module_id") if _is_int(entry.get("module_id")) else None

    def _by_id(modules: Sequence[Any], target_id: int) -> Optional[dict]:
        hits = [m for m in modules if isinstance(m, dict) and module_id_of(m) == target_id]
        if len(hits) > 1:
            raise PreconditionError(f"远端有 {len(hits)} 个 module_id={target_id} 的模块：停止")
        return hits[0] if hits else None

    # (a) checkpoint 已有 module_id：只按真实列表里的 **ID** 核对（改名/ID 不存在一律停止）
    if known_id is not None:
        listed = _by_id(client.list_modules(project_id), known_id)
        if listed is None:
            checkpoint.record_module(remote_name, state="conflict", module_id=known_id,
                                     display_name=display_name,
                                     problems=[f"远端列表找不到 module_id={known_id}"],
                                     conflict_at=_now())
            raise PreconditionError(
                f"模块 {remote_name!r} 的 checkpoint 记录 module_id={known_id}，但远端列表找不到："
                "停止（不新建）")
        actual_name = module_name_of(listed)
        if actual_name != remote_name:
            checkpoint.record_module(remote_name, state="conflict", module_id=known_id,
                                     display_name=display_name, remote_name_actual=actual_name,
                                     response=listed,
                                     problems=[f"module_name 不一致：远端={actual_name!r} "
                                               f"期望={remote_name!r}"],
                                     conflict_at=_now())
            raise PreconditionError(
                f"模块 {remote_name!r} 在远端已被改名为 {actual_name!r}：停止（不新建）")
        return checkpoint.record_module(
            remote_name, state="verified", module_id=known_id, display_name=display_name,
            remote_name_actual=actual_name, reused=True, response=listed, verified_at=_now())

    # (b) 尚无 module_id：按名称在真实列表中查找
    listed = match_module_by_name(client.list_modules(project_id), remote_name)
    if listed is not None:
        module_id = module_id_of(listed)
        if module_id is None:
            raise PreconditionError(f"远端模块 {remote_name!r} 缺少顶层 module_id，无法安全复用")
        return checkpoint.record_module(
            remote_name, state="verified", module_id=module_id, display_name=display_name,
            remote_name_actual=module_name_of(listed), reused=True, response=listed,
            verified_at=_now())

    if entry.get("state") in BLOCKING_STATES:
        # creating / unknown_outcome 且无 ID：只允许查询恢复，查不到就停，绝不新建
        raise PreconditionError(
            f"模块 {remote_name!r} 处于 {entry.get('state')!r} 且无 module_id，远端按名查不到："
            "禁止盲目重建，需人工确认后再录")

    if not apply:
        return {"remote_name": remote_name, "display_name": display_name, "state": "planned",
                "plan": {"operation": "CreateProjectModule", "module_name": remote_name,
                         "parent_module_id": parent_module_id}}

    owner = owner_user_id or client.current_user_id()
    checkpoint.record_module(remote_name, state="creating", display_name=display_name,
                             intent={"operation": "CreateProjectModule",
                                     "module_name": remote_name,
                                     "parent_module_id": parent_module_id},
                             intent_at=_now())
    try:
        created = client.create_module(project_id, remote_name=remote_name,
                                       owner_user_id=owner, description=description,
                                       parent_module_id=parent_module_id).parsed
    except UnknownOutcome as exc:
        found = match_module_by_name(client.list_modules(project_id), remote_name)
        if found is None:
            checkpoint.record_module(remote_name, state="unknown_outcome", error=str(exc),
                                     display_name=display_name)
            raise
        created = found

    created_id = module_id_of(created)
    if created_id is None:
        checkpoint.record_module(remote_name, state="created_unverified", display_name=display_name,
                                 response=created, problems=["创建响应缺少顶层 module_id"],
                                 verified_at=_now())
        raise PreconditionError(f"CreateProjectModule 响应缺少顶层 module_id：{remote_name!r}")

    # 先把创建响应里的真实 module_id 落盘，**再**做列表回读：回读失败也不丢 ID
    checkpoint.record_module(remote_name, state="created_unverified", module_id=created_id,
                             display_name=display_name, remote_name_actual=remote_name,
                             response=created, problems=["尚未完成列表回读"], created_at=_now())

    again = _by_id(client.list_modules(project_id), created_id)
    problems: list[str] = []
    if again is None:
        problems.append(f"回读模块列表未找到 module_id={created_id}")
    elif module_name_of(again) != remote_name:
        problems.append(f"module_name 不一致：回读={module_name_of(again)!r} 期望={remote_name!r}")
    state = "verified" if not problems else "created_unverified"
    return checkpoint.record_module(
        remote_name, state=state, module_id=created_id, display_name=display_name,
        remote_name_actual=module_name_of(again) if again is not None else remote_name,
        response=again if again is not None else created,
        problems=problems, verified_at=_now())


def ensure_issue(client: HcloudClient, checkpoint: Checkpoint, project_id: str, *,
                 source_key: str, name: str, tracker_id: int,
                 parent_source_key: Optional[str] = None,
                 module_remote_name: Optional[str] = None,
                 description: Optional[str] = None,
                 acceptance: Sequence[str] = (),
                 priority_id: int = DEFAULT_PRIORITY_ID,
                 status_id: int = DEFAULT_STATUS_ID,
                 apply: bool = False,
                 index: Optional[IssueIndex] = None) -> dict:
    validate_source_key(source_key)
    tracker_name = TRACKER_NAMES.get(tracker_id, str(tracker_id))
    expected_parent_tracker = ALLOWED_PARENT_TRACKER.get(tracker_id)
    if expected_parent_tracker is not None and not parent_source_key:
        raise PreconditionError(
            f"{tracker_name} 必须有上级（官方约束：父 tracker 必须为 "
            f"{TRACKER_NAMES[expected_parent_tracker]}）")

    parent_issue_id = None
    parent_resolved = True
    if parent_source_key:
        parent_issue_id = checkpoint.verified_issue_id(parent_source_key)
        if parent_issue_id is None:
            if apply:
                raise PreconditionError(f"上级 {parent_source_key} 不是 verified，不能作为父级")
            parent_resolved = False

    module_id = None
    module_resolved = True
    if module_remote_name:
        module_id = checkpoint.verified_module_id(module_remote_name)
        if module_id is None:
            if apply:
                raise PreconditionError(
                    f"模块 {module_remote_name!r} 不是 verified，拒绝录入无分类工作项")
            module_resolved = False

    index = index or IssueIndex(client, project_id)
    entry = checkpoint.item_entry(source_key) or {}
    known_id = entry.get("issue_id") if _is_int(entry.get("issue_id")) else None

    # (1) checkpoint 已有真实 ID：优先 Show 该 ID 核对全文/来源标识/父级。
    #     远端被改名或改动 → 记冲突并停止，**绝不新建**。
    if known_id is not None:
        detail = index.hydrate(known_id)
        if detail is None:
            raise PreconditionError(
                f"{source_key} 的 checkpoint 记录 issue_id={known_id}，但 ShowIssueV4 取不到详情："
                "停止（不新建、不覆盖）")
        return _verify_detail(checkpoint, detail, remote_id=known_id, source_key=source_key,
                              name=name, tracker_id=tracker_id,
                              parent_source_key=parent_source_key, parent_issue_id=parent_issue_id,
                              module_id=module_id, module_remote_name=module_remote_name,
                              description=description, prior_state="known_id",
                              acceptance=acceptance)

    # (2) 无 ID 的恢复（creating / unknown_outcome）：缓存不能证明"远端不存在"，先刷新真实列表
    blocking = checkpoint.blocking_state(source_key)
    if blocking:
        index.invalidate()
        found = _locate_existing(index, source_key, name=name, tracker_id=tracker_id)
        if found is None:
            raise PreconditionError(
                f"checkpoint 中 {source_key} 处于 {blocking}，刷新真实列表后仍无法确认"
                "（含被改名的情况）：禁止盲目重建，需人工确认后再录")
        return _verify_detail(checkpoint, found, remote_id=_detail_id(found, source_key),
                              source_key=source_key, name=name, tracker_id=tracker_id,
                              parent_source_key=parent_source_key, parent_issue_id=parent_issue_id,
                              module_id=module_id, module_remote_name=module_remote_name,
                              description=description, prior_state="recovered",
                              acceptance=acceptance)

    # (3) 常规查重：来源标识必须经真实 Show 取得后才能判定
    existing = _locate_existing(index, source_key, name=name, tracker_id=tracker_id)
    if existing is not None:
        return _verify_detail(checkpoint, existing, remote_id=_detail_id(existing, source_key),
                              source_key=source_key, name=name, tracker_id=tracker_id,
                              parent_source_key=parent_source_key, parent_issue_id=parent_issue_id,
                              module_id=module_id, module_remote_name=module_remote_name,
                              description=description, prior_state="reused",
                              acceptance=acceptance)

    if not apply:
        return {"source_key": source_key, "state": "planned",
                "plan": {"operation": "CreateIssueV4", "tracker_id": tracker_id, "name": name,
                         "priority_id": priority_id, "status_id": status_id,
                         "parent_source_key": parent_source_key,
                         "parent_resolved": parent_resolved,
                         "parent_issue_id": parent_issue_id,
                         "module_remote_name": module_remote_name,
                         "module_resolved": module_resolved, "module_id": module_id,
                         "description": description}}

    checkpoint.record_item(source_key, state="creating", tracker_id=tracker_id, name=name,
                           parent_source_key=parent_source_key, module_remote_name=module_remote_name,
                           expected_description=description,
                           intent={"operation": "CreateIssueV4", "tracker_id": tracker_id,
                                   "name": name, "parent_issue_id": parent_issue_id,
                                   "module_id": module_id},
                           intent_at=_now())
    try:
        created = client.create_issue(project_id, tracker_id=tracker_id, name=name,
                                      priority_id=priority_id, status_id=status_id,
                                      description=description, parent_issue_id=parent_issue_id,
                                      module_id=module_id).parsed
    except UnknownOutcome as exc:
        # 写结果不明确：作废缓存并**刷新真实列表**找新增项；找不到则停在 unknown_outcome
        index.invalidate()
        try:
            found = _locate_existing(index, source_key, name=name, tracker_id=tracker_id)
        except PreconditionError as inner:
            checkpoint.record_item(source_key, state="unknown_outcome", tracker_id=tracker_id,
                                   name=name, error=str(inner))
            raise
        if found is None:
            checkpoint.record_item(source_key, state="unknown_outcome", tracker_id=tracker_id,
                                   name=name, error=str(exc))
            raise
        return _verify_detail(checkpoint, found, remote_id=_detail_id(found, source_key),
                              source_key=source_key, name=name, tracker_id=tracker_id,
                              parent_source_key=parent_source_key, parent_issue_id=parent_issue_id,
                              module_id=module_id, module_remote_name=module_remote_name,
                              description=description, prior_state="recovered",
                              acceptance=acceptance)

    created_obj = issue_object_of(created)
    created_id = issue_id_of(created_obj)
    if created_id is None:
        checkpoint.record_item(source_key, state="created_unverified", tracker_id=tracker_id,
                               name=name, response=created,
                               problems=["创建响应缺少顶层 id"], verified_at=_now())
        raise PreconditionError(f"CreateIssueV4 响应缺少顶层 id：{source_key}")

    # 官方 CreateIssueV4 已回真实 id：**先落盘**再回读；Show 中断也不丢 id
    checkpoint.record_item(source_key, state="created_unverified", tracker_id=tracker_id,
                           name=name, issue_id=created_id,
                           expected_description=description,
                           response=created_obj, problems=["尚未完成回读核对"],
                           created_at=_now())

    detail = client.show_issue(project_id, created_id)
    if detail is None:
        return checkpoint.record_item(source_key, state="created_unverified", tracker_id=tracker_id,
                                      name=name, issue_id=created_id, response=created_obj,
                                      expected_description=description,
                                      problems=["ShowIssueV4 未返回工作项对象"], verified_at=_now())

    problems = compare_issue(detail, name=name, tracker_id=tracker_id,
                             parent_issue_id=parent_issue_id, module_id=module_id,
                             description=description, source_key=source_key,
                             acceptance=acceptance)
    return checkpoint.record_item(
        source_key, state="verified" if not problems else "created_unverified",
        tracker_id=tracker_id, name=name, issue_id=created_id,
        parent_source_key=parent_source_key, module_remote_name=module_remote_name,
        expected_description=description, response=detail, problems=problems, verified_at=_now())


def _detail_id(detail: Optional[dict], source_key: str) -> int:
    issue_id = issue_id_of(detail)
    if not _is_int(issue_id):
        raise PreconditionError(f"{source_key} 的远端详情缺少顶层 id：停止（不新建、不覆盖）")
    return issue_id


def _locate_existing(index: IssueIndex, source_key: str, *, name: str,
                     tracker_id: Optional[int]) -> Optional[dict]:
    """在真实远端定位属于本 source key 的工作项，返回**详情对象**或 ``None``。

    列表对象没有 ``description``，所以来源标识必须 hydrate 后才能判定。
    先做**一次全源扫描**（进程内缓存后不再产生额外 Show）再判唯一性 ——
    不能因为"首个同名候选相同"就宣称唯一，否则会漏掉另一个同 key 的工作项。
    任何"取不到详情/无法判定"的情形一律抛错停止 —— **绝不把"查不到"当成"不存在"去新建**。
    """
    keys, gaps = index.source_key_map()
    if gaps:
        raise PreconditionError(
            f"有 {len(gaps)} 个工作项取不到详情（id={gaps[:5]}），无法证明来源标识不存在：停止，不新建")
    hits = keys.get(source_key) or []
    if len(hits) > 1:
        raise PreconditionError(f"有 {len(hits)} 个工作项的来源标识都是 {source_key!r}：拒绝自动复用")

    for candidate in index.candidates_by_name(name, tracker_id):
        candidate_id = issue_id_of(candidate)
        detail = index.hydrate(candidate_id) if _is_int(candidate_id) else None
        if detail is None:
            raise PreconditionError(
                f"远端存在同名工作项 id={candidate_id}，但取不到详情（无法判定来源标识）：停止")
        remote_key = extract_source_key(detail.get("description"))
        if remote_key != source_key:
            raise PreconditionError(
                f"远端同名工作项 id={candidate_id} 的来源标识为 {remote_key!r}，与本条 "
                f"{source_key!r} 不同：拒绝自动复用，也不新建")

    return index.hydrate(hits[0]) if hits else None


def _verify_detail(checkpoint: Checkpoint, detail: dict, *, remote_id: int, source_key: str,
                   name: str, tracker_id: int, parent_source_key: Optional[str],
                   parent_issue_id: Optional[int], module_id: Optional[int],
                   module_remote_name: Optional[str], description: Optional[str],
                   prior_state: str, acceptance: Sequence[str] = ()) -> dict:
    """按**已取得的真实详情**核对（不再额外 Show）。冲突即停止，不新建、不覆盖。"""
    entry = checkpoint.item_entry(source_key) or {}
    expected = description if description is not None else entry.get("expected_description")
    problems = compare_issue(detail, name=name, tracker_id=tracker_id,
                             parent_issue_id=parent_issue_id, module_id=module_id,
                             description=expected, source_key=source_key, acceptance=acceptance)
    if problems and prior_state in ("reused", "known_id"):
        stop = True
    else:
        stop = False
    if problems and stop:
        checkpoint.record_item(source_key, state="conflict", tracker_id=tracker_id, name=name,
                               issue_id=remote_id, expected_description=expected,
                               response=detail, problems=problems, conflict_at=_now())
        raise PreconditionError(f"{source_key} 与远端既有对象（id={remote_id}）冲突，"
                                "已停止且未新建/未覆盖：" + "；".join(problems))
    state = "verified" if not problems else "created_unverified"
    return checkpoint.record_item(source_key, state=state, tracker_id=tracker_id, name=name,
                                  issue_id=remote_id, parent_source_key=parent_source_key,
                                  module_remote_name=module_remote_name,
                                  expected_description=expected,
                                  reused=prior_state == "reused", recovered_from=prior_state,
                                  response=detail, problems=problems, verified_at=_now())


# --------------------------------------------------------------------------- #
# draft.json 驱动
# --------------------------------------------------------------------------- #


def _sources_of(node: dict) -> tuple[list[str], list[tuple]]:
    """返回 (spec 列表, [(spec, requirement)])：保留"哪个 Requirement 属于哪个 spec"。"""
    specs: list[str] = []
    pairs: list[tuple] = []
    for source in node.get("sources", []) or []:
        spec = source.get("spec")
        if spec and spec not in specs:
            specs.append(spec)
        for requirement in source.get("requirements", []) or []:
            pairs.append((spec, requirement))
    return specs, pairs


def ensure_draft(client: HcloudClient, checkpoint: Checkpoint, project_id: str, draft: dict, *,
                 apply: bool = False, repo_url: Optional[str] = None) -> dict:
    """按 draft.json 录入：模块 → Epic → Feature → Story（严格逐级，Task 暂缓）。

    完整消费 README 字段：description/summary、acceptance、sources(逐 spec.Requirement)、
    pending_questions、dependencies，并写入规格反向引用链接。
    """
    module_key = draft.get("module_key") or "module"
    display_name = draft.get("module_name") or module_key
    draft_specs = draft.get("specs", []) or []
    draft_deps = draft.get("dependencies", []) or []
    epic = draft.get("epic") or {}

    validate_source_key(f"{module_key}.module")
    index = IssueIndex(client, project_id)   # 一次进程内共用：每个 ID 最多 Show 一次
    module_entry = ensure_module(
        client, checkpoint, project_id, display_name=display_name, module_key=module_key,
        apply=apply,
        description=validate_module_description(
            f"{display_name} / {', '.join(draft_specs)}"[:MAX_MODULE_DESCRIPTION_CHARS]))

    results = {"module": module_entry, "items": []}
    epic_key = epic.get("key") or f"{module_key}.epic"

    for level, node in _iter_levels(epic):
        source_key = validate_source_key(node.get("key") or f"{module_key}.{level}")
        tracker_id = {"epic": TRACKER_EPIC, "feature": TRACKER_FEATURE,
                      "story": TRACKER_STORY}[level]
        parent_source_key = epic_key if level == "feature" else (
            _parent_feature_key(epic, node) if level == "story" else None)

        specs, requirement_pairs = _sources_of(node)
        if not specs:
            specs = list(draft_specs)
        description = build_description(
            source_key=source_key,
            specs=specs,
            requirement_pairs=requirement_pairs,
            summary=node.get("summary") or node.get("description"),
            confirmed=node.get("confirmed", []) or [],
            acceptance=node.get("acceptance", []) or [],
            dependencies=(node.get("dependencies", []) or []) + (list(draft_deps) if level == "epic" else []),
            pending=node.get("pending_questions", []) or [],
            repo_url=repo_url)

        results["items"].append(ensure_issue(
            client, checkpoint, project_id, source_key=source_key,
            name=node.get("name") or source_key, tracker_id=tracker_id,
            parent_source_key=parent_source_key,
            module_remote_name=normalize_module_name(display_name, module_key),
            description=description, acceptance=node.get("acceptance", []) or [],
            apply=apply, index=index))
    return results


def _iter_levels(epic: dict) -> Iterator[tuple]:
    yield "epic", epic
    for feature in epic.get("features", []) or []:
        yield "feature", feature
        for story in feature.get("stories", []) or []:
            yield "story", story


def _parent_feature_key(epic: dict, story: dict) -> Optional[str]:
    for feature in epic.get("features", []) or []:
        for candidate in feature.get("stories", []) or []:
            if candidate is story:
                return feature.get("key")
    return None


# --------------------------------------------------------------------------- #
# 命令行
# --------------------------------------------------------------------------- #


def _client(args: argparse.Namespace) -> HcloudClient:
    return HcloudClient(exe=args.exe, profile=args.profile, region=args.region,
                        timeout=args.timeout)


def cmd_status(args: argparse.Namespace) -> int:
    client = _client(args)
    print(json.dumps({
        "project_id": args.project_id,
        "project": client.project_info(args.project_id),
        "user_role": client.user_role(args.project_id),
        "modules_total": len(client.list_modules(args.project_id)),
        "issues_total": len(client.list_issues(args.project_id)),
        "issues_by_tracker": {TRACKER_NAMES[t]: len(client.list_issues(
            args.project_id, tracker_ids=[t])) for t in
            (TRACKER_EPIC, TRACKER_FEATURE, TRACKER_STORY, TRACKER_TASK, TRACKER_BUG)},
    }, ensure_ascii=False, indent=2))
    return 0


def cmd_modules(args: argparse.Namespace) -> int:
    print(json.dumps(_client(args).list_modules(args.project_id), ensure_ascii=False, indent=2))
    return 0


def cmd_issues(args: argparse.Namespace) -> int:
    print(json.dumps(_client(args).list_issues(args.project_id, tracker_ids=args.tracker or None),
                     ensure_ascii=False, indent=2))
    return 0


def _default_checkpoint_path(codearts_dir: str, module_key: str) -> Path:
    """默认 checkpoint：仓库 ``modules/<key>/remote.json``；仓库没有时用本地镜像同构路径。

    仓库只保留轻量清单，完整 checkpoint 在 ``.cache/codearts``（可用 ``CODEARTS_CACHE_DIR``
    覆盖）；显式 ``--checkpoint`` 仍优先。恢复/续跑逻辑不因换目录而改变。
    """
    repo_path = Path(codearts_dir) / "modules" / module_key / "remote.json"
    if repo_path.exists():
        return repo_path
    return DEFAULT_CACHE_DIR / "modules" / module_key / "remote.json"


def cmd_ensure(args: argparse.Namespace) -> int:
    client = _client(args)
    draft = json.loads(Path(args.draft).read_text(encoding="utf-8"))
    module_key = draft.get("module_key") or "module"
    path = Path(args.checkpoint) if args.checkpoint else _default_checkpoint_path(
        args.codearts_dir, module_key)
    checkpoint = Checkpoint(path, module_key=module_key, project_id=args.project_id)
    result = ensure_draft(client, checkpoint, args.project_id, draft, apply=args.apply,
                          repo_url=args.repo_url)
    if not args.apply:
        print("DRY-RUN（未写入任何远端对象）")
    print(json.dumps(result, ensure_ascii=False, indent=2))
    print(f"checkpoint: {checkpoint.path}")
    return 0


def cmd_record_url(args: argparse.Namespace) -> int:
    checkpoint = Checkpoint(args.checkpoint, project_id=args.project_id)
    entry = checkpoint.record_detail_url(args.source_key, args.url, project_id=args.project_id)
    print(json.dumps({"source_key": args.source_key, "detail_url": entry["detail_url"]},
                     ensure_ascii=False, indent=2))
    return 0


def cmd_derive_url(args: argparse.Namespace) -> int:
    template: Any = _UNSET if args.template is None else (args.template or None)
    print(derive_detail_url(args.project_id, args.issue_id, template=template))
    return 0


def verify_checkpoint(client: HcloudClient, checkpoint: Checkpoint,
                      project_id: str) -> tuple[list, bool]:
    """回读核对 checkpoint（含 ``expected_description`` 与远端正文比对）。

    任何一项未 ``verified`` 或存在问题 → 返回 ``failed=True``（调用方非零退出）。
    """
    out: list = []
    failed = False
    for source_key, entry in (checkpoint.data.get("items") or {}).items():
        issue_id = entry.get("issue_id")
        if not _is_int(issue_id):
            out.append({"source_key": source_key, "state": entry.get("state"),
                        "verified": False, "problems": ["checkpoint 缺少 issue_id"]})
            failed = True
            continue
        detail = client.show_issue(project_id, issue_id)
        expected = entry.get("expected_description")
        if detail is None:
            problems = ["ShowIssueV4 未返回工作项对象"]
        else:
            problems = compare_issue(
                detail, name=entry.get("name"), tracker_id=entry.get("tracker_id"),
                parent_issue_id=checkpoint.verified_issue_id(entry.get("parent_source_key") or ""),
                module_id=checkpoint.verified_module_id(entry.get("module_remote_name") or ""),
                description=expected, source_key=source_key)
        if entry.get("state") != "verified":
            problems.append(f"checkpoint 状态为 {entry.get('state')!r}，非 verified")
        if problems:
            failed = True
        out.append({"source_key": source_key, "issue_id": issue_id, "state": entry.get("state"),
                    "remote_name": issue_name_of(detail) if detail else None,
                    "problems": problems, "verified": not problems})
    return out, failed


def cmd_verify(args: argparse.Namespace) -> int:
    client = _client(args)
    checkpoint = Checkpoint(args.checkpoint)
    out, failed = verify_checkpoint(client, checkpoint, args.project_id)
    print(json.dumps(out, ensure_ascii=False, indent=2))
    return 1 if failed else 0


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(prog="codearts_req",
                                     description="CodeArts Req 录入支持（官方 hcloud）")
    parser.add_argument("--exe", default=DEFAULT_EXE)
    parser.add_argument("--profile", default=DEFAULT_PROFILE)
    parser.add_argument("--region", default=DEFAULT_REGION)
    parser.add_argument("--project-id", default=DEFAULT_PROJECT_ID)
    parser.add_argument("--timeout", type=int, default=120)
    parser.add_argument("--codearts-dir", default=str(CODEARTS_DIR),
                        help="仓库 codearts 目录；默认 checkpoint 先看这里，缺失再回退 "
                             ".cache/codearts（CODEARTS_CACHE_DIR 可覆盖镜像位置）")
    sub = parser.add_subparsers(dest="command", required=True)

    sub.add_parser("status", help="只读：项目、角色、模块与工作项数量").set_defaults(func=cmd_status)
    sub.add_parser("modules", help="只读：全量模块列表").set_defaults(func=cmd_modules)

    issues = sub.add_parser("issues", help="只读：全量工作项列表")
    issues.add_argument("--tracker", type=int, action="append")
    issues.set_defaults(func=cmd_issues)

    ensure = sub.add_parser("ensure", help="按 draft.json 录入（默认 dry-run）")
    ensure.add_argument("--draft", required=True)
    ensure.add_argument("--apply", action="store_true")
    ensure.add_argument("--checkpoint", default=None)
    ensure.add_argument("--repo-url", default=None,
                        help="反向引用基址；默认取 manifest.source_revision（不写死提交）")
    ensure.set_defaults(func=cmd_ensure)

    record = sub.add_parser(
        "record-url",
        help="记录真实详情链接（人工复制或自动采集）；要求该条已有真实 issue_id 且与链接精确一致")
    record.add_argument("--checkpoint", required=True)
    record.add_argument("--source-key", required=True)
    record.add_argument("--url", required=True)
    record.set_defaults(func=cmd_record_url)

    derive = sub.add_parser(
        "derive-url",
        help=("按已确证路由构造详情链接："
              + (DETAIL_ROUTE_TEMPLATE or "<无证据>")
              + "（模板为 None 时拒绝构造）"))
    derive.add_argument("--issue-id", type=int, required=True)
    derive.add_argument("--template", default=None,
                        help="覆盖模板；传空字符串表示'无证据'，用于验证拒绝行为")
    derive.set_defaults(func=cmd_derive_url)

    verify = sub.add_parser("verify", help="按 checkpoint 回读核对")
    verify.add_argument("--checkpoint", required=True)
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
    except (HcloudError, UnknownOutcome, PreconditionError, IncompleteScan,
            CheckpointConflict) as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    raise SystemExit(main())
