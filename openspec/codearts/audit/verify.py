#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""CodeArts 初始化跨模块验收器（公共能力协作代理：跨模块验收）。

只用 Python 标准库。核验对象是**真实当前草稿**，不写镜像实现测试：

证据来源（仓库只留轻量清单，完整证据在本地镜像）
------------------------------------------------
``modules/<key>/draft.json`` 与 ``modules/<key>/remote.json`` 的完整内容不进版本库，
镜像在 ``.cache/codearts/modules/``（已 gitignore）。本工具按**仓库 modules/ 优先、
本地镜像回退**的顺序读取：``--cache-dir`` 指定镜像目录（默认 ``.cache/codearts``，
也可用 ``CODEARTS_CACHE_DIR``），``--no-cache`` 表示只读仓库。缓存缺失时只能报告
「未实时核验」，绝不据此声称通过。

* draft 阶段（当前）：``modules/<key>/draft.json`` 的结构、key 唯一性、
  dependencies 合法性、来源 Requirement 精确存在、主规格 Requirement 覆盖、
  业务表一对一、前端多模块分段与重复行为人工审核、pending_questions 对应
  当前 ``QUESTIONS.md`` 编号。
* remote 阶段（可选）：
  - 非严格：``modules/<key>/remote.json`` 存在时核验其证据，缺失记 PENDING；
  - ``--require-remote`` 最终严格模式：12 个模块的每个草稿 Epic/Feature/Story 都必须有真实
    issue_id、``verified`` 状态、无 problems、远端模块 ID、确证详情 URL，并且纳入范围主 SPEC 的
    ``## CodeArts 关联`` 关联区符合 standard--codearts-traceability 的 norm；缺任一证据记 FAIL，
    **绝不因为「大部分已录入」而放行**。
* 轻量清单：``manifest.json`` 提供模块/工作项的永久映射与来源 Requirement；有 checkpoint 时
  逐条对照（ID、tracker、父级、名称），无 checkpoint 时只报告未实时核验。清单校验默认只做
  与规模无关的结构与「当前 SPEC inventory 完整覆盖」检查；要按历史快照核对规模，
  显式传 ``--manifest-baseline``。两种模式都只核对离线证据（checkpoint、清单与 SPEC 关联区），
  **不代替实时 API 回读**；线上回读由主代理调用 ``scripts/codearts_req.py verify``。
  字段与判据全部取自 ``scripts/codearts_req.py`` 的当前实现（Checkpoint.SCHEMA_VERSION=2、
  items 字段集、compare_issue、validate_detail_url、build_description），不猜测 schema。

显式迁移映射（仅离线历史兼容）
------------------------------
主规格改名/合并（``backend--<x>`` → ``standard--backend-<x>``、``backend--security`` 并入
``backend--user``、个别 Requirement 换挂）之后，**历史证据不会跟着变**：缓存里的旧草稿、
固定提交上的远端描述、冻结基线仍写着旧名字。``openspec/codearts/spec-migrations.json``
（``--spec-migrations`` 或 ``CODEARTS_SPEC_MIGRATIONS``；结构见 ``scripts/spec_migrations.py``）
是**唯一**登记来源。已登记的旧规格名 / 旧 Requirement 名只在**判定副本**里归一，用于来源
存在性、覆盖统计、关联区覆盖范围与冻结基线比对；**证据文本一律原样读取、原样比对**：
本工具不改写远端描述、旧草稿或冻结基线，也不代替实时回读。未登记的名字照旧判 FAIL ——
绝不因为「像旧名字」就放过，也绝不为了绿检查忽略证据。缺映射文件 = 未登记任何映射，
行为与迁移前完全一致。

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

    python openspec/codearts/audit/verify.py                  # 文本报告（含清单校验）
    python openspec/codearts/audit/verify.py --json           # 机器可读
    python openspec/codearts/audit/verify.py --markdown       # Markdown
    python openspec/codearts/audit/verify.py --write-report .cache/codearts/audit/coverage.md
    python openspec/codearts/audit/verify.py --cache-dir <镜像>    # 指定本地完整状态镜像
    python openspec/codearts/audit/verify.py --no-cache          # 只读仓库（缺证据即未实时核验）
    python openspec/codearts/audit/verify.py --modules-dir <临时目录>   # 故障注入探测
"""

from __future__ import annotations

import argparse
import difflib
import hashlib
import importlib.util
import json
import os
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
MANIFEST_SCRIPT = CODEARTS_DIR / "scripts" / "manifest_store.py"
DEFAULT_MANIFEST = CODEARTS_DIR / "manifest.json"
PROJECT_ID = "63a38a7675b34b5a8dfec42659837fe6"  # README 记录的项目 ID

#: 本地完整状态镜像：仓库只留轻量清单，draft/checkpoint 等运行证据默认从这里读回。
#: 可用 ``--cache-dir`` 或环境变量 ``CODEARTS_CACHE_DIR`` 覆盖。
DEFAULT_CACHE_DIR = Path(os.environ.get("CODEARTS_CACHE_DIR")
                         or (REPO_ROOT / ".cache" / "codearts"))

#: 显式迁移映射解析器（``openspec/codearts/scripts/spec_migrations.py``）。
#: 映射文件默认 ``openspec/codearts/spec-migrations.json``，可用 ``--spec-migrations``
#: 或环境变量 ``CODEARTS_SPEC_MIGRATIONS`` 覆盖。解析器缺失时**不静默假装有映射**：
#: ``load_migrations`` 会如实报告，未登记名字照旧判失败。
SCRIPTS_DIR = CODEARTS_DIR / "scripts"
if str(SCRIPTS_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPTS_DIR))
try:
    import spec_migrations  # noqa: E402  （同仓库脚本，只读解析迁移映射）
except Exception:            # pragma: no cover - 解析器随仓库提交，缺失即环境不完整
    spec_migrations = None

# --------------------------------------------------------------------------- #
# 模块登记（README「模块与责任」＋本轮公共协作分工）
# --------------------------------------------------------------------------- #

MODULES: list[dict[str, Any]] = [
    dict(key="user", name="用户", table="用户", primary="backend--user",
         frontend=["frontend--admin-personnel", "frontend--field-profile",
                   "frontend--admin-organization", "frontend--people-lookup",
                   "frontend--field-person-calendar"]),
    dict(key="task", name="任务", table="任务", primary="backend--task",
         frontend=["frontend--admin-home", "frontend--admin-task", "frontend--field-task",
                   "frontend--field-task-detail", "frontend--field-calendar",
                   "frontend--field-home", "frontend--field-person-calendar",
                   "frontend--field-personal-top-tasks", "frontend--field-task-overview"]),
    dict(key="journal", name="日志", table="日志", primary="backend--journal",
         frontend=["frontend--field-journal"]),
    dict(key="goal", name="目标", table="目标", primary="backend--goal",
         frontend=["frontend--field-home"]),
    dict(key="task-user", name="任务—用户关系", table="任务—用户关系", primary="backend--task-user",
         frontend=["frontend--field-home", "frontend--field-task",
                   "frontend--field-task-detail", "frontend--field-personal-top-tasks",
                   "frontend--field-task-overview"]),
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
    dict(key="audit-log", name="操作审计", table="操作审计", primary="backend--admin-audit-log",
         frontend=["frontend--admin-operation-audit"]),
    dict(key="comment", name="评论", table="评论", primary="backend--comment",
         frontend=["frontend--field-task-detail", "frontend--field-journal"]),
    dict(key="daily-item", name="每日事项", table="每日事项", primary="backend--daily-item",
         frontend=["frontend--field-daily-plans"]),
    dict(key="notification", name="通知", table="通知", primary="backend--notification",
         frontend=["frontend--field-notification"]),
    dict(key="tag", name="标签", table="标签", primary="backend--tag",
         frontend=["frontend--field-tag-management"]),
    dict(key="tag-target", name="标签目标关系", table="标签目标关系", primary="backend--tag-target",
         frontend=["frontend--field-task-detail", "frontend--field-journal"]),
    dict(key="task-history", name="任务历史", table="任务历史", primary="backend--task-history",
         frontend=["frontend--admin-task-history"]),
    dict(key="customer", name="客户", table="客户", primary="backend--customer",
         frontend=["frontend--field-customer-list", "frontend--field-customer-detail", "frontend--field-navigation", "frontend--field-profile"]),
    dict(key="membership", name="会员定义", table="会员定义", primary="backend--membership",
         frontend=["frontend--field-customer-list"]),
    dict(key="customer-membership", name="客户会员关系", table="客户会员关系", primary="backend--customer-membership",
         frontend=["frontend--field-customer-detail"]),
    dict(key="customer-task", name="客户任务关系", table="客户任务关系", primary="backend--customer-task",
         frontend=["frontend--field-task-detail"]),
    dict(key="customer-user", name="客户用户授权", table="客户用户授权", primary="backend--customer-user",
         frontend=["frontend--field-customer-detail"]),
    dict(key="employee-contract", name="劳动合同", table="劳动合同", primary="backend--employee-contract",
         frontend=["frontend--admin-personnel"]),
    dict(key="common", name="公共能力（非业务表）", table=None, primary=None,
         frontend=["frontend--admin-shell", "frontend--field-home",
                   "frontend--field-navigation", "frontend--design-language",
                   "frontend--client-entrypoints", "frontend--admin-system",
                   "frontend--field-holiday-calendar"],
         nonbiz=["standard--backend-api-contract", "standard--backend-data-access",
                 "standard--backend-data-model-common", "standard--backend-server-foundation",
                 "standard--backend-transport-security", "standard--backend-containerized-deployment",
                 "standard--backend-admin-web-hosting", "backend--holiday-calendar"]),
]

MODULE_BY_KEY = {m["key"]: m for m in MODULES}
MODULE_KEYS = set(MODULE_BY_KEY)
BUSINESS_PRIMARY = {m["primary"]: m["key"] for m in MODULES if m.get("primary")}
NONBIZ_SPECS = {s: "common" for s in MODULE_BY_KEY["common"]["nonbiz"]}

#: 已决策的**跨模块聚合**：模块对这些业务主规格承担横切要求（计数、统一错误族等），
#: 不夺表所有权 —— 主规格的全部 Requirement 仍由 owner 覆盖。显式登记才豁免 1:1 复核。
CROSS_MODULE_AGGREGATES: dict[str, set[str]] = {
    "common": {m["primary"] for m in MODULES if m.get("primary")},
}

#: 迁移后**保留的历史 source key**（改父级/模块但来源标识不重命名，保证可追溯）。
LEGACY_NODE_KEYS: dict[str, set[str]] = {
    "common": {"task.story.admin-home-stats"},
}

# 历史工作项仍需核对真实 ID、父级和远端描述，但不承担当前 Requirement。
RETIRED_STORY = {
    "key": "task.story.source-derivation",
    "id": 71163464,
    "module": "task",
    "spec": "backend--task",
    "summary_marker": "旧任务来源分类已清退",
}


def is_registered_retired_story(module: str, story: dict[str, Any]) -> bool:
    """仅承认有明确退役说明且不宣称当前覆盖的已登记历史项。"""
    return (module == RETIRED_STORY["module"]
            and story.get("key") == RETIRED_STORY["key"]
            and story.get("retired") is True
            and RETIRED_STORY["summary_marker"] in str(story.get("summary") or "")
            and story.get("acceptance") == []
            and story.get("sources") == [{"spec": RETIRED_STORY["spec"], "requirements": []}])


def reviewed_distinct_organization_segments(
        spec: str, requirement: str, first: str, second: str,
        sources: dict[str, set[tuple[str, str]]]) -> bool:
    """部门和团队查询各自读取独立的当前归属事实，共用组织树页面。"""
    department = "user-department.story.query-and-tree"
    team = "user-team.story.key-query-tree"
    return (spec == "frontend--admin-organization"
            and requirement == "组织架构以树形结构呈现"
            and {first, second} == {department, team}
            and ("backend--user-department", "部门成员当前事实查询") in sources.get(department, set())
            and ("backend--user-team", "团队成员当前事实查询") in sources.get(team, set()))


def check_retired_manifest_consistency(audit: "Audit", manifest: dict[str, Any]) -> None:
    """退役豁免须同时存在于草稿和永久清单，并指向约定的真实工作项。"""
    record = audit.drafts.get(RETIRED_STORY["module"]) or {}
    if not record.get("parse_ok"):
        return
    stories = [s for s in iter_stories(record.get("json") or {})
               if s.get("key") == RETIRED_STORY["key"]]
    entries = [e for e in manifest.get("items", [])
               if isinstance(e, dict) and e.get("key") == RETIRED_STORY["key"]]
    draft_retired = len(stories) == 1 and is_registered_retired_story(RETIRED_STORY["module"], stories[0])
    manifest_retired = (len(entries) == 1 and entries[0].get("id") == RETIRED_STORY["id"]
                        and entries[0].get("retired") is True and entries[0].get("sources") == [])
    if draft_retired != manifest_retired:
        audit.add("FAIL", "retired_manifest_mismatch", RETIRED_STORY["module"],
                  "退役 Story 的草稿与永久清单标记或真实 ID 不一致")

#: 前端规格的分段归属（来自 README 与主代理本轮分工；仅用于归因与人工审核提示）
FRONTEND_SEGMENT_OWNERS: dict[str, list[str]] = {
    "frontend--admin-home": ["common"],
    "frontend--admin-shell": ["role-permission", "common"],
    "frontend--admin-organization": ["user", "department", "user-department",
                                     "team", "user-team"],
    "frontend--admin-personnel": ["user", "employee-contract"],
    "frontend--admin-operation-audit": ["audit-log"],
    "frontend--admin-task-history": ["task-history"],
    "frontend--field-customer-list": ["customer", "membership"],
    "frontend--field-customer-detail": ["customer", "customer-membership", "customer-user"],
    "frontend--admin-task": ["task"],
    "frontend--admin-system": ["common"],
    "frontend--field-ai": ["ai-report"],
    "frontend--field-calendar": ["task"],
    "frontend--field-person-calendar": ["user", "task"],
    "frontend--people-lookup": ["user"],
    "frontend--field-daily-plans": ["daily-item"],
    "frontend--field-home": ["goal", "task", "task-user", "common"],
    "frontend--field-holiday-calendar": ["common"],
    "frontend--field-journal": ["journal", "comment", "tag-target"],
    "frontend--field-navigation": ["common", "notification", "customer"],
    "frontend--field-notification": ["notification"],
    "frontend--field-tag-management": ["tag"],
    "frontend--field-profile": ["user", "customer"],
    "frontend--field-personal-top-tasks": ["task", "task-user"],
    "frontend--field-task": ["task", "task-user"],
    "frontend--field-task-overview": ["task", "task-user"],
    "frontend--field-task-detail": ["task", "task-user", "comment", "tag-target", "customer-task"],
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
    spec_footers: dict[str, Any] = field(default_factory=dict)
    started_at: str = ""
    auxiliary_probes: list[str] = field(default_factory=list)
    #: 显式迁移映射（spec-migrations.json）：**只**用于把已登记的旧规格名/旧 Requirement 名
    #: 归一成当前名字来判定覆盖与归属；证据文本本身始终原样读取、原样比对。
    migrations: Any = None
    #: 迁移映射本身的问题（结构非法/读不了）：必须报出来，不能静默当「未登记」。
    migration_problems: list[str] = field(default_factory=list)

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


# --------------------------------------------------------------------------- #
# 显式迁移映射：离线历史兼容（不改写任何历史证据）
# --------------------------------------------------------------------------- #
#
# 必须分清两种「名字」，否则会把历史证据读坏：
#
#   * **证据文本**：``draft.sources``、``remote.json`` 的 ``expected_description`` /
#     ``response.description``、冻结基线 ``items``/``specs``、主 SPEC 关联区里**已写下**的行。
#     这些是固定提交上的历史事实，一律**原样读取、原样比对**——本模块绝不把远端文本
#     或旧草稿改写成新规格名（否则就是伪造证据）。
#   * **判定用副本**：覆盖核验、footer 覆盖范围、关联区计划、冻结基线比对使用规范化副本：
#     旧规格名/旧 Requirement 名按 ``spec-migrations.json`` **显式登记**翻译成当前名字后
#     再与 ``openspec/specs`` 比对，避免改名/合并造成「假的不存在 / 覆盖缺失」。
#
# 未登记的名字原样返回，照旧判失败；合并进同一 SPEC 的重复来源在这里去重。

#: 登记表里出现过的全部规格名（用于「当前名 → 登记名」的回查短路，避免目标名歧义）。
REGISTRY_SPEC_NAMES: frozenset[str] = frozenset(
    {m["primary"] for m in MODULES if m.get("primary")}
    | {s for m in MODULES for s in (m.get("frontend") or [])}
    | {s for m in MODULES for s in (m.get("nonbiz") or [])}
    | set(FRONTEND_SEGMENT_OWNERS) | set(NONBIZ_SPECS) | set(BUSINESS_PRIMARY)
)


def load_migrations(path: Optional[Path] = None) -> tuple[Any, list[str]]:
    """读取显式迁移映射；返回 ``(映射或 None, 问题列表)``。

    文件不存在 = 没有登记任何映射（不是问题）；文件存在但读不了/结构非法 = 如实报告。
    """
    if spec_migrations is None:
        return None, [f"迁移映射解析器不可用：{SCRIPTS_DIR / 'spec_migrations.py'}"
                      "（旧规格名将按未登记处理，不会自动当合法）"]
    return spec_migrations.load_or_report(path)


def spec_alias(spec: Any, migrations: Any = None) -> Any:
    """规格名归一（旧 → 当前）；未登记原样返回。"""
    if migrations is None or not isinstance(spec, str):
        return spec
    return migrations.spec(spec)


def requirement_alias(spec: Any, requirement: Any, migrations: Any = None) -> tuple[Any, Any]:
    """``(规格, Requirement)`` 归一；``requirement_aliases`` 优先于 ``spec_aliases``。"""
    if migrations is None:
        return (spec, requirement)
    return migrations.requirement(spec, requirement)


def requirement_targets(spec: Any, requirement: Any, migrations: Any = None) -> list[tuple[Any, Any]]:
    """一条旧合同可拆入多条当前要求，验证与覆盖必须检查全部落点。"""
    if migrations is None:
        return [(spec, requirement)]
    return migrations.pairs(spec, [requirement])


def resolve_spec_reference(audit: Audit, spec: Any) -> tuple[Optional[dict], str]:
    """按当前 ``openspec/specs`` 解析规格引用（含已登记旧名）。

    返回 ``(规格信息, 解析后的规格名)``；未登记或目标不存在时信息为 ``None``（调用方判失败）。
    """
    if isinstance(spec, str) and spec in audit.specs:
        return audit.specs[spec], spec
    mapped = spec_alias(spec, getattr(audit, "migrations", None))
    if isinstance(mapped, str) and mapped != spec and mapped in audit.specs:
        return audit.specs[mapped], mapped
    return None, spec if isinstance(spec, str) else ""


def registry_spec_name(spec: str, migrations: Any = None) -> str:
    """当前规格名 → 登记表里的名字（只用于类别/归属判断，不用于证据文本）。

    本身就在登记表里的名字不做回查：``backend--user`` 可能同时是某个别名的**目标**，
    回查会把它错认成 ``backend--security``。
    """
    if migrations is None or not isinstance(spec, str) or spec in REGISTRY_SPEC_NAMES:
        return spec
    mapped = migrations.spec(spec)
    if mapped in REGISTRY_SPEC_NAMES:
        return mapped
    return migrations.registry_name(spec)


def business_primary_owner(spec: str, migrations: Any = None) -> Optional[str]:
    """业务主规格（含已登记旧名）的责任模块；不重议归属，只做名字归一。"""
    if not isinstance(spec, str):
        return None
    if spec in BUSINESS_PRIMARY:
        return BUSINESS_PRIMARY[spec]
    registered = registry_spec_name(spec, migrations)
    return BUSINESS_PRIMARY.get(registered) if registered != spec else None


def frontend_segment_owners(spec: str, migrations: Any = None) -> list[str]:
    if not isinstance(spec, str):
        return []
    if spec in FRONTEND_SEGMENT_OWNERS:
        return FRONTEND_SEGMENT_OWNERS[spec]
    return FRONTEND_SEGMENT_OWNERS.get(registry_spec_name(spec, migrations), [])


def aggregate_covers(module: str, spec: str, migrations: Any = None) -> bool:
    """``spec``（可能是改名后的当前名）是否在该模块已登记的跨模块聚合里。"""
    if not isinstance(spec, str):
        return False
    aggregates = CROSS_MODULE_AGGREGATES.get(module) or set()
    return spec in aggregates or registry_spec_name(spec, migrations) in aggregates


def note_legacy_spec(audit: Audit, key: str, spec: str) -> None:
    record = audit.drafts.get(key)
    if record is not None:
        record.setdefault("legacy_specs", set()).add(spec)


def note_legacy_requirement(audit: Audit, key: str, spec: str, requirement: str) -> None:
    record = audit.drafts.get(key)
    if record is not None:
        record.setdefault("legacy_requirements", set()).add(f"{spec}／{requirement}")


def migration_evidence(audit: Audit) -> dict[str, Any]:
    """报告用：本次运行的迁移兼容事实（离线，未实时回读）。"""
    migrations = getattr(audit, "migrations", None)
    problems = list(getattr(audit, "migration_problems", None) or [])
    legacy_specs = sorted({spec for record in audit.drafts.values()
                           for spec in (record.get("legacy_specs") or ())})
    legacy_requirements = sorted({item for record in audit.drafts.values()
                                  for item in (record.get("legacy_requirements") or ())})
    if migrations is None:
        return {"available": False, "source": "", "spec_aliases": 0,
                "requirement_aliases": 0, "legacy_specs": legacy_specs,
                "legacy_requirements": legacy_requirements, "problems": problems,
                "note": "迁移映射解析器不可用：旧规格名按未登记处理（未自动当合法）"}
    summary = dict(migrations.summary())
    summary.update({"available": True, "legacy_specs": legacy_specs,
                    "legacy_requirements": legacy_requirements, "problems": problems})
    return summary


def migration_summary_line(audit: Audit) -> str:
    evidence = migration_evidence(audit)
    if not evidence.get("available"):
        return f"迁移映射：不可用（{evidence['note']}）"
    if evidence.get("problems"):
        return ("迁移映射：**结构非法，已按未登记处理**（"
                + "；".join(evidence["problems"]) + "）")
    if evidence["spec_aliases"] == 0 and evidence["requirement_aliases"] == 0:
        return "迁移映射：未登记（spec-migrations.json 不存在或为空；旧规格名一律按未登记判失败）"
    used = (len(evidence["legacy_specs"]) + len(evidence["legacy_requirements"]))
    return (f"迁移映射：{evidence['source']}｜规格 {evidence['spec_aliases']} 条 / "
            f"Requirement {evidence['requirement_aliases']} 条；本次实际用到 {used} 处"
            "（**仅离线历史兼容**：只归一判定副本，不改写远端文本、旧草稿或冻结基线；"
            "不代替实时 API 回读）")


def note_migrations(audit: Audit) -> None:
    """把「本次用了哪些离线迁移兼容」写进报告（INFO，不改变任何判定）。"""
    evidence = migration_evidence(audit)
    if not evidence.get("available"):
        return
    if not (evidence["spec_aliases"] or evidence["requirement_aliases"]):
        return
    evidence_text = "；".join(evidence["spec_pairs"][:4] + evidence["requirement_pairs"][:2])
    audit.add("INFO", "spec_migrations_applied", "-", migration_summary_line(audit),
              evidence=evidence_text or "（已登记但本次未用到）")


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
            "category": spec_category(spec_dir.name, getattr(audit, "migrations", None)),
        }


def spec_category(spec: str, migrations: Any = None) -> str:
    """规格类别。改名后的规格按**登记表里的名字**判类别（不因改名换政策）。"""
    registered = registry_spec_name(spec, migrations)
    if registered in BUSINESS_PRIMARY:
        return "业务表后端"
    if registered.startswith("standard--"):
        return "标准"
    if registered in NONBIZ_SPECS:
        return "非业务后端"
    if registered.startswith("frontend--"):
        return "前端页面"
    if registered.startswith("standard--"):
        return "标准"
    if registered.startswith("procedure--"):
        return "流程"
    if registered.startswith("backend--"):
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
    if key.startswith(f"{module_key}.{level}."):
        return True
    # 迁移项保留历史 source key，避免「来源标识」漂移（登记为 legacy 才豁免前缀约定）
    return key in LEGACY_NODE_KEYS.get(module_key, ())


def load_drafts(modules_dir: Path, audit: Audit, problems: list[str],
                cache_dir: Optional[Path] = None) -> None:
    """读取 draft.json 并记录取证信息。

    草稿里的 ``specs`` / ``sources`` 一律**原样**保留（它们是历史证据，可能仍是改名前的
    旧规格名）；旧名字只在判定覆盖/归属时按显式登记映射归一，见本文件「显式迁移映射」一节。
    """
    roots = _evidence_roots(modules_dir, cache_dir)
    dir_keys = sorted({p.name for root, _ in roots if root.is_dir()
                       for p in root.iterdir() if p.is_dir()})
    for key in dir_keys:
        if key not in MODULE_KEYS:
            audit.add("REVIEW", "unknown_module_dir", key, "模块目录不在登记表中，归属需人工确认")
    for key in [m["key"] for m in MODULES]:
        record: dict[str, Any] = {
            "module_key": key, "dir_key": key, "exists": False, "parse_ok": False,
            "error": "", "json": None, "path": modules_dir / key / "draft.json",
            "evidence_source": "", "sha256": "", "mtime": "", "declared_specs": [],
            "source_specs": {}, "legacy_specs": set(), "legacy_requirements": set(),
            "story_keys": [], "feature_keys": [], "epic_key": "",
            "pending": [], "pending_story_level": [],
            "dep_missing_labels": {},
            "features": 0, "stories": 0, "acceptance": 0,
            "covered": {}, "uncovered": {},
        }
        draft_path, source_label = _resolve_evidence(modules_dir, cache_dir, key, "draft.json")
        source_exists = any((root / key / "review.md").is_file() for root, _ in roots)
        if draft_path is not None:
            record["path"] = draft_path
            record["evidence_source"] = source_label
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
            continue
        audit.drafts[key] = record
        if key in dir_keys or source_exists:
            audit.add("PENDING", "module_draft_missing", key,
                      "模块目录存在但没有 draft.json（未生成稿）",
                      evidence=f"{draft_path or (modules_dir / key / 'draft.json')} 不存在；"
                               f"review.md {'存在' if source_exists else '不存在'}")
        else:
            audit.add("PENDING", "module_draft_missing", key,
                      "仓库与本地镜像都没有 draft.json：未实时核验，不是通过",
                      evidence=f"检查位置：{'、'.join(str(r / key / 'draft.json') for r, _ in roots)}")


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

    # specs 声明（已登记的旧规格名按显式映射归一后仍要求真实存在）
    if not isinstance(declared, list) or not declared:
        audit.add("FAIL", "specs_declared_missing", key, "specs 声明缺失或为空")
    else:
        for spec in declared:
            info, resolved = resolve_spec_reference(audit, spec)
            if info is None:
                mapped = spec_alias(spec, getattr(audit, "migrations", None))
                hint = (f"；已登记迁移映射 → {mapped!r}，但该规格也不存在（映射本身需修）"
                        if isinstance(mapped, str) and mapped != spec else "")
                audit.add("FAIL", "spec_missing", key,
                          f"specs 声明的规格不存在：{spec!r}（假 source）{hint}")
            elif resolved != spec:
                note_legacy_spec(audit, key, spec)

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
    retired = is_registered_retired_story(key, story)
    if not isinstance(acceptance, list) or (not acceptance and not retired):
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
    elif retired:
        spec = RETIRED_STORY["spec"]
        if spec not in audit.specs:
            audit.add("FAIL", "source_spec_fake", key, f"{label}.spec={spec!r} 不存在")
        else:
            record["source_specs"][spec] = record["source_specs"].get(spec, 0) + 1
            audit.add("INFO", "retired_story_history", key,
                      f"{skey} 保留退役历史，不计入当前 Requirement 覆盖")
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
    """来源引用校验：规格与 Requirement 都必须真实存在。

    已登记的旧规格名/旧 Requirement 名按显式映射归一后再核对（改名/合并前写下的草稿
    不会变成「假 source」）；**未登记**的名字照旧判 FAIL，绝不因为「像旧名字」而放过。
    """
    if not isinstance(source, dict):
        audit.add("FAIL", "source_not_object", key, f"{label} 不是对象")
        return
    spec = source.get("spec")
    if not isinstance(spec, str) or not spec:
        audit.add("FAIL", "source_spec_missing", key, f"{label}.spec 缺失")
        return
    record["source_specs"][spec] = record["source_specs"].get(spec, 0) + 1
    migrations = getattr(audit, "migrations", None)
    spec_info, resolved_spec = resolve_spec_reference(audit, spec)
    if spec_info is None:
        mapped = spec_alias(spec, migrations)
        hint = (f"；已登记迁移映射 → {mapped!r}，但该规格也不存在（映射本身需修）"
                if isinstance(mapped, str) and mapped != spec else "")
        audit.add("FAIL", "source_spec_fake", key,
                  f"{label}.spec={spec!r} 在 openspec/specs 下不存在（假 source）{hint}")
        return
    if resolved_spec != spec:
        note_legacy_spec(audit, key, spec)
    requirements = source.get("requirements")
    if not isinstance(requirements, list) or not requirements:
        audit.add("FAIL", "source_requirements_missing", key, f"{label}.requirements 缺失或为空")
        return
    for req in requirements:
        if not isinstance(req, str) or not req.strip():
            audit.add("FAIL", "source_requirement_type", key, f"{label}.requirements 含非字符串项")
            continue
        for target_spec, target_req in requirement_targets(spec, req, migrations):
            target_info = audit.specs.get(target_spec)
            if target_info is not None and target_req in target_info["titles"]:
                if target_spec != spec or target_req != req:
                    note_legacy_requirement(audit, key, spec, req)
                continue
            near = difflib.get_close_matches(target_req, target_info["titles"] if target_info else [], n=2, cutoff=0.55)
            hint = f"；相近标题：{near}" if near else ""
            if target_spec != spec or target_req != req:
                hint += (f"；已登记迁移映射 → {target_spec}／{target_req!r}，"
                         "但该标题或规格也不存在（映射本身需修）")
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


def check_source_key_validity(audit: Audit, key: str) -> None:
    """来源标识必须能作为支持脚本的 source key 使用（ASCII、≤64、首字符字母数字）。

    证据：scripts/codearts_req.py 的 validate_source_key / ASCII_NAME_RE / MAX_SOURCE_KEY_CHARS。
    """
    record = audit.drafts[key]
    if not record["parse_ok"]:
        return
    pattern = re.compile(r"^[A-Za-z0-9][A-Za-z0-9._-]*$")
    for node in draft_nodes(audit, key):
        skey = node["key"]
        if not skey:
            continue
        if len(skey) > 64:
            audit.add("FAIL", "source_key_too_long", key,
                      f"{node['level']} key 超过 64 字符：{skey[:80]!r}")
        elif not pattern.match(skey):
            audit.add("FAIL", "source_key_invalid", key,
                      f"{node['level']} key 不能作为来源标识（需 ASCII 字母数字开头，仅 . _ -）：{skey!r}")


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
    migrations = getattr(audit, "migrations", None)
    # 两边都归一后再比：声明用旧名、sources 用新名（或反之）不应被误报为不一致。
    declared = {spec_alias(spec, migrations) for spec in record["declared_specs"]}
    used = {spec_alias(spec, migrations) for spec in record["source_specs"]}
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
    migrations = getattr(audit, "migrations", None)
    declared_targets: set[str] = set()
    for raw_spec in record["declared_specs"]:
        moved_targets = {
            target_spec
            for story in iter_stories(record["json"])
            for source in story.get("sources") or []
            if isinstance(source, dict) and source.get("spec") == raw_spec
            for req in source.get("requirements") or []
            if isinstance(req, str)
            for target_spec, _ in requirement_targets(raw_spec, req, migrations)
        }
        declared_targets.update(moved_targets or {spec_alias(raw_spec, migrations)})
    for spec in sorted(declared_targets):
        owner = business_primary_owner(spec, migrations)
        if owner and owner != key:
            if aggregate_covers(key, spec, migrations):
                audit.add("INFO", "declared_aggregate_business_primary", key,
                          f"declared specs 含 {owner} 的业务主规格 {spec}"
                          "（已登记的跨模块聚合：只承担横切要求，不夺表所有权）")
                continue
            audit.add("REVIEW", "declared_other_business_primary", key,
                      f"declared specs 含其它模块的业务主规格 {spec}（业务表一对一，须人工确认）",
                      evidence=f"该主规格归属：{owner}")
        registered = registry_spec_name(spec, migrations)
        if registered.startswith("standard--") or registered.startswith("procedure--"):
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
    """按**规范化后**的 ``(规格, Requirement)`` 统计覆盖。

    草稿里的来源文本原样保留；这里只用判定副本：旧规格名/旧 Requirement 名按显式登记映射
    归一，改名/合并（含 ``backend--security`` 并入 ``backend--user``）才不会显示成未覆盖。
    同一 ``(模块, Story)`` 对同一条 Requirement 只登记一次：合并后同一个 SPEC 的重复来源
    去重，避免被 ``check_duplicate_behaviour`` 误判成「重复建设」。
    """
    for spec in audit.specs:
        audit.coverage[spec] = {title: [] for title in audit.specs[spec]["titles"]}
    migrations = getattr(audit, "migrations", None)
    for key, record in audit.drafts.items():
        if not record["parse_ok"]:
            continue
        for story in iter_stories(record["json"]):
            skey = story.get("key") or "?"
            for source in story.get("sources") or []:
                if not isinstance(source, dict):
                    continue
                raw_spec = source.get("spec")
                if not isinstance(raw_spec, str) or not raw_spec:
                    continue
                for req in source.get("requirements") or []:
                    if not isinstance(req, str) or not req:
                        continue
                    for spec, requirement in requirement_targets(raw_spec, req, migrations):
                        if spec not in audit.coverage or requirement not in audit.coverage[spec]:
                            continue
                        owners = audit.coverage[spec][requirement]
                        if (key, skey) not in owners:
                            owners.append((key, skey))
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
        owner = business_primary_owner(spec, audit.migrations)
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
                unregistered = [c for c in extra
                                if not aggregate_covers(c, spec, audit.migrations)]
                if not unregistered:
                    status = "已覆盖（含已登记聚合）"
                    for c in extra:
                        audit.add("INFO", "cross_module_aggregate_coverage", c,
                                  f"已登记的跨模块聚合：{c} 覆盖主规格 {spec} 的横切要求"
                                  "（owner 覆盖全部 Requirement，归属不变）")
                else:
                    status = "跨模块重复"
                    for c in unregistered:
                        audit.add("REVIEW", "cross_module_backend_coverage", c,
                                  f"{c} 覆盖了其它模块的主规格 {spec}（同一后端 Requirement "
                                  "多模块覆盖，须人工确认归属）")
            else:
                status = "已覆盖"
        elif category == "前端页面":
            if not total:
                status = "无 Requirement"
            elif not coverers:
                owners = frontend_segment_owners(spec, audit.migrations)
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
                owners = frontend_segment_owners(spec, audit.migrations)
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
    for owner in frontend_segment_owners(spec, getattr(audit, "migrations", None)):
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
            if business_primary_owner(spec, getattr(audit, "migrations", None)):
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
                                if reviewed_distinct_organization_segments(
                                        spec, req, ka, kb, story_source_map(audit)):
                                    audit.add("INFO", "reviewed_distinct_segments",
                                              f"{module_a},{module_b}",
                                              "组织树的部门与团队查询分别承载不同的当前归属事实",
                                              evidence=f"{ka} vs {kb}")
                                    continue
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
# remote 阶段（证据驱动；最终严格模式 --require-remote）
# --------------------------------------------------------------------------- #
#
# 证据来源：openspec/codearts/scripts/codearts_req.py 的当前版本，不猜测 schema：
#   * Checkpoint.SCHEMA_VERSION = 2；顶层 schema_version/module_key/project_id/
#     updated_at/modules/items（modules 为 {远端模块名: 条目}，items 为 {来源标识: 条目}）。
#   * items 条目字段：source_key / state / tracker_id / name / parent_source_key /
#     module_remote_name / expected_description / response / problems / issue_id /
#     detail_url / detail_url_checked_at / verified_at。
#   * modules 条目字段：remote_name / state / module_id / display_name / response / problems。
#   * 状态集合：planned / creating / verified / created_unverified / unknown_outcome / conflict；
#     只有 verified 才算通过（`verified_issue_id` 只认 verified）。
#   * 回读判据直接复用支持脚本的 compare_issue（name/tracker.id/parent_issue.id/module.id/
#     description 等价/来源标识/验收条件），不自造第二套规则。
#
# 本模块只核对 checkpoint 与 SPEC 关联区的**离线证据**，不代替实时 API 回读：
# 主代理验收时仍须调用 `codearts_req.py verify` 做线上回读。

CHECKPOINT_SCHEMA_VERSION = 2
REMOTE_STATES = ("planned", "creating", "verified", "created_unverified",
                 "unknown_outcome", "conflict")
VERIFIED_STATE = "verified"
TRACKER_BY_LEVEL = {"epic": 5, "feature": 6, "story": 7}
TRACKER_LABEL = {2: "Task", 3: "Bug", 5: "Epic", 6: "Feature", 7: "Story"}
SOURCE_KEY_LABEL = "来源标识"
SOURCE_KEY_RE = re.compile(SOURCE_KEY_LABEL + r"[：:]\s*([A-Za-z0-9._\-]+)")
FOOTER_SECTION = "## CodeArts 关联"
FOOTER_HEADING_RE = re.compile(r"^##\s+CodeArts 关联\s*$", re.MULTILINE)
FOOTER_COLUMNS = ["模块", "层级", "CodeArts 链接", "本 SPEC 覆盖范围"]
LEVEL_LABEL = {"Epic": "epic", "Feature": "feature", "Story": "story"}

#: 最终阶段需要补齐的证据（--require-remote 门槛）到人类可读桶的映射
GAP_BUCKETS = {
    "remote_missing_final": "模块缺 remote.json",
    "remote_items_empty": "模块 items 为空",
    "remote_modules_empty": "模块 modules 为空",
    "remote_module_entry_missing": "缺远端模块条目",
    "remote_module_not_verified": "远端模块未 verified",
    "remote_module_id_missing": "远端模块缺 module_id",
    "remote_item_missing": "草稿节点缺 items 条目",
    "remote_item_not_verified": "条目未达 verified",
    "remote_issue_id_missing": "条目缺 issue_id",
    "remote_item_problems": "条目 problems 非空",
    "remote_description_missing": "条目缺 expected_description",
    "remote_response_missing": "条目缺 response（无回读证据）",
    "remote_detail_url_missing": "条目缺详情 URL",
    "remote_detail_url_unchecked": "详情 URL 未记录核对时间",
    "spec_footer_missing": "主 SPEC 缺 CodeArts 关联区",
    "spec_footer_pending_marked": "关联区标注尚未录入",
}


def _load_py_module(path: Path, name: str) -> Any:
    """按真实存在的脚本加载其校验函数；失败则返回 None（不猜规则）。

    必须先注册到 ``sys.modules``：脚本用 ``@dataclass``，dataclasses 反查
    ``sys.modules[cls.__module__]``，直接 exec_module 会抛 AttributeError。
    """
    if not Path(path).is_file():
        return None
    try:
        spec = importlib.util.spec_from_file_location(name, path)
        if spec is None or spec.loader is None:
            return None
        module = importlib.util.module_from_spec(spec)
        sys.modules[name] = module
        try:
            spec.loader.exec_module(module)
        except Exception:
            sys.modules.pop(name, None)
            raise
        return module
    except Exception:  # 脚本不可导入时不阻断核验
        return None


def _load_support_module() -> Any:
    return _load_py_module(SUPPORT_SCRIPT, "codearts_req_support")


def _load_manifest_module() -> Any:
    return _load_py_module(MANIFEST_SCRIPT, "codearts_manifest_store")


# --------------------------------------------------------------------------- #
# 证据来源解析：仓库 modules/（若有）优先，其次本地镜像 .cache/codearts/modules
# --------------------------------------------------------------------------- #


def _evidence_roots(modules_dir: Path, cache_dir: Optional[Path]) -> list[tuple[Path, str]]:
    roots: list[tuple[Path, str]] = [(Path(modules_dir), "modules")]
    if cache_dir:
        roots.append((Path(cache_dir) / "modules", "cache"))
    return roots


def _resolve_evidence(modules_dir: Path, cache_dir: Optional[Path], key: str,
                      filename: str) -> tuple[Optional[Path], str]:
    """返回 ``(路径, 来源标签)``；两处都没有时返回 ``(None, "")``。"""
    for root, label in _evidence_roots(modules_dir, cache_dir):
        path = root / key / filename
        if path.is_file():
            return path, label
    return None, ""


def _collect_checkpoints(modules_dir: Path,
                         cache_dir: Optional[Path]) -> dict[str, tuple[Path, str]]:
    """``{module_key: (remote.json 路径, 来源标签)}``；仓库副本优先于本地镜像。"""
    found: dict[str, tuple[Path, str]] = {}
    for root, label in reversed(_evidence_roots(modules_dir, cache_dir)):
        for path in sorted(root.glob("*/remote.json")):
            if path.is_file():
                found[path.parent.name] = (path, label)
    return found


def _escape(text: Any) -> str:
    import html as _html
    return _html.escape(str(text if text is not None else ""), quote=True)


def _extract_source_key(description: Any) -> Optional[str]:
    if not isinstance(description, str):
        return None
    match = SOURCE_KEY_RE.search(description)
    return match.group(1) if match else None


def _is_int(value: Any) -> bool:
    return isinstance(value, int) and not isinstance(value, bool)


# --------------------------------------------------------------------------- #
# 草稿侧期望（与支持脚本 ensure_draft 一一对应）
# --------------------------------------------------------------------------- #


def draft_nodes(audit: Audit, key: str) -> list[dict[str, Any]]:
    """把草稿摊平成录入顺序的节点列表：epic → feature → story，含期望父级与来源。"""
    record = audit.drafts.get(key) or {}
    if not record.get("parse_ok"):
        return []
    data = record["json"]
    epic = data.get("epic") if isinstance(data.get("epic"), dict) else None
    if not epic:
        return []
    epic_key = epic.get("key") or f"{key}.epic"
    nodes: list[dict[str, Any]] = [{"level": "epic", "key": epic_key, "name": epic.get("name") or epic_key,
                                    "parent_key": None, "node": epic, "feature_key": None}]
    for feature in epic.get("features") or []:
        if not isinstance(feature, dict):
            continue
        fkey = feature.get("key") or ""
        nodes.append({"level": "feature", "key": fkey, "name": feature.get("name") or fkey,
                      "parent_key": epic_key, "node": feature, "feature_key": None})
        for story in feature.get("stories") or []:
            if not isinstance(story, dict):
                continue
            skey = story.get("key") or ""
            nodes.append({"level": "story", "key": skey, "name": story.get("name") or skey,
                          "parent_key": fkey, "node": story, "feature_key": fkey})
    return nodes


def draft_conditions(node: dict[str, Any]) -> tuple[list[str], list[tuple[str, str]]]:
    """与支持脚本 _sources_of 同构：specs 列表与 (spec, requirement) 对。"""
    sources = node["node"].get("sources") or []
    specs: list[str] = []
    pairs: list[tuple[str, str]] = []
    for source in sources:
        if not isinstance(source, dict):
            continue
        spec = source.get("spec")
        if not isinstance(spec, str) or not spec:
            continue
        if spec not in specs:
            specs.append(spec)
        for req in source.get("requirements") or []:
            if isinstance(req, str) and req:
                pairs.append((spec, req))
    return specs, pairs


def recorded_repo_url(description: Optional[str], support: Any) -> Optional[str]:
    """从已记录的描述里取回反向引用所用的仓库基址（owner/repo + ``blob/<ref>``）。

    ``DEFAULT_REPO_URL`` 已把 ref 固定到共同基线的提交，旧记录可能仍指向当时的分支名。
    重建期望描述时沿用**记录自身的 ref**，只对正文内容漂移判定失败；否则「分支名 → 提交」
    这次稳定化会被误报成 205 条漂移，而本轮不读写远端、无法回改远端描述。
    记录中的 ref 与当前基线不同时另有 INFO 观察项，不隐藏事实；显式 ``--repo-url`` 仍然优先。
    """
    base = getattr(support, "DEFAULT_REPO_URL", None) if support is not None else None
    if not isinstance(base, str) or "/blob/" not in base or not isinstance(description, str):
        return None
    prefix = base.rsplit("/blob/", 1)[0]
    match = re.search(re.escape(prefix) + r"/blob/([0-9A-Za-z._\-]+)", description)
    return f"{prefix}/blob/{match.group(1)}" if match else None


def expected_description_for(audit: Audit, key: str, node: dict[str, Any],
                             support: Any, repo_url: Optional[str]) -> Optional[str]:
    """按支持脚本 build_description 重建期望描述；支持脚本不可用时返回 None（不猜格式）。

    **刻意不做规格名归一**：这里要证明的是「固定提交上写下的远端描述与**当时的草稿**一致」。
    归一后重建会得到新规格名，反而把历史证据判成漂移（等同于静默要求远端文本跟着改名）——
    而本轮不读写远端，改不了远端描述。归一后的副本只用于覆盖与关联区判定。
    """
    if support is None or not hasattr(support, "build_description"):
        return None
    record = audit.drafts.get(key) or {}
    draft_specs = list(record.get("declared_specs") or [])
    draft_deps = list((record.get("json") or {}).get("dependencies") or [])
    specs, pairs = draft_conditions(node)
    if not specs:
        specs = draft_specs
    kwargs: dict[str, Any] = {}
    try:
        kwargs["repo_url"] = repo_url if repo_url is not None else support.DEFAULT_REPO_URL
    except AttributeError:
        pass
    body = node["node"]
    try:
        return support.build_description(
            source_key=node["key"], specs=specs, requirement_pairs=pairs,
            summary=body.get("summary") or body.get("description"),
            confirmed=body.get("confirmed") or [],
            acceptance=body.get("acceptance") or [],
            dependencies=(body.get("dependencies") or []) + (draft_deps if node["level"] == "epic" else []),
            pending=body.get("pending_questions") or [], **kwargs)
    except Exception:
        return None


def check_description_content(description: Any, node: dict[str, Any]) -> list[str]:
    """反向引用与内容保留：来源标识、可点击仓库规格链接、逐 spec 的 Requirement、验收条件。

    **刻意不做规格名归一**：``description`` 是固定提交上的历史文本，草稿来源也是当时写下的
    旧规格名；两边都用原样文本比对，才能证明「远端描述没有被改过」。用归一后的新名字去要求
    旧文本，等于把改名当成证据漂移，并隐含要求改写远端文本——本工具没有这个权限。
    """
    problems: list[str] = []
    if not isinstance(description, str) or not description.strip():
        return ["缺少 expected_description"]
    if _extract_source_key(description) != node["key"]:
        problems.append(f"来源标识不符：描述中为 {_extract_source_key(description)!r}，"
                        f"期望 {node['key']!r}")
    urls = re.findall(r'href="([^"]+)"', description)
    specs, pairs = draft_conditions(node)
    for spec in specs:
        needle = f"openspec/specs/{spec}/spec.md"
        if not any(needle in url for url in urls):
            problems.append(f"缺少可点击仓库链接：{spec}（期望含 {needle} 的 <a href>）")
    for spec, requirement in pairs:
        if requirement not in description and _escape(requirement) not in description:
            problems.append(f"描述未保留 {spec} 的 Requirement：{requirement!r}")
    for item in node["node"].get("acceptance") or []:
        if item and str(item) not in description and _escape(item) not in description:
            problems.append(f"描述未保留验收条件：{item!r}")
    return problems


def _fallback_compare_issue(response: Any, *, name: str, tracker_id: int,
                            parent_issue_id: Optional[int], module_id: Optional[int],
                            description: Optional[str], source_key: str,
                            acceptance: list[str]) -> list[str]:
    if not isinstance(response, dict):
        return ["response 不是对象"]
    problems: list[str] = []

    def nested(obj: dict, field: str) -> Optional[int]:
        value = obj.get(field)
        return value.get("id") if isinstance(value, dict) else None

    if response.get("name") != name:
        problems.append(f"name 不一致：远端={response.get('name')!r} 期望={name!r}")
    if nested(response, "tracker") != tracker_id:
        problems.append(f"tracker.id 不一致：远端={nested(response, 'tracker')} 期望={tracker_id}")
    if nested(response, "parent_issue") != (parent_issue_id or None):
        problems.append(f"parent_issue.id 不一致：远端={nested(response, 'parent_issue')} "
                        f"期望={parent_issue_id}")
    if nested(response, "module") != (module_id or None):
        problems.append(f"module.id 不一致：远端={nested(response, 'module')} 期望={module_id}")
    if description is None:
        problems.append("缺少期望 description，无法判定等价")
    elif response.get("description") != description:
        problems.append("description 与期望不一致")
    if _extract_source_key(response.get("description")) != source_key:
        problems.append(f"来源标识不一致：远端={_extract_source_key(response.get('description'))!r} "
                        f"期望={source_key!r}")
    remote_text = response.get("description") or ""
    for item in acceptance:
        if item and _escape(item) not in remote_text:
            problems.append(f"验收条件未出现在远端描述中：{item!r}")
    return problems


def compare_issue_problems(response: Any, node: dict[str, Any], *, module_id: Optional[int],
                           parent_issue_id: Optional[int], description: Optional[str],
                           support: Any) -> list[str]:
    """优先用支持脚本自己的 compare_issue（同一判据），否则用等价回退实现。"""
    acceptance = [str(x) for x in (node["node"].get("acceptance") or [])]
    if support is not None and hasattr(support, "compare_issue"):
        try:
            return list(support.compare_issue(
                response, name=node["name"], tracker_id=TRACKER_BY_LEVEL[node["level"]],
                parent_issue_id=parent_issue_id, module_id=module_id,
                description=description, source_key=node["key"], acceptance=acceptance))
        except Exception as exc:  # 支持脚本内部异常按未通过处理（不静默放过）
            return [f"compare_issue 无法执行：{exc}"]
    return _fallback_compare_issue(
        response, name=node["name"], tracker_id=TRACKER_BY_LEVEL[node["level"]],
        parent_issue_id=parent_issue_id, module_id=module_id, description=description,
        source_key=node["key"], acceptance=acceptance)


def _issue_id_of(payload: Any, support: Any) -> Optional[int]:
    if support is not None and hasattr(support, "issue_id_of"):
        try:
            return support.issue_id_of(payload)
        except Exception:
            return None
    value = payload.get("id") if isinstance(payload, dict) else None
    return value if _is_int(value) else None


def _check_detail_url(url: str, project_id: Optional[str], support: Any,
                      issue_id: Optional[int] = None) -> dict:
    """详情链接校验：**本地精确判据为准**，再叠加支持脚本的判据（两者都必须通过）。

    本地判据（不放松、无 fallback 放宽）：
      * https + 官方控制台主机精确匹配（主机名取自支持脚本常量，取不到则用已确证主机）；
      * 不得带用户名/密码/端口/片段，不得带疑似凭据参数；
      * 路径必须与**已确证详情路由**逐段一致（``projectman/scrum/<pid>/task/detail/<id>``，
        路由模板优先取支持脚本的 ``DETAIL_ROUTE_TEMPLATE``）——入口列表等页面不通过；
      * 给了 ``issue_id`` 时，路径最后一段必须是该 **完整** 数字（``123`` 不接受 ``91234``/``1234``）。
    """
    problems = detail_url_problems(url, project_id=project_id, issue_id=issue_id, support=support)
    source = ["exact"]
    if support is not None and hasattr(support, "validate_detail_url"):
        try:
            script = _support_validate_detail_url(support, url, project_id=project_id,
                                                  issue_id=issue_id)
        except Exception as exc:  # 支持脚本判据不可用：如实记录，不放宽本地判据
            script = {"ok": False, "problems": [f"支持脚本 validate_detail_url 调用失败：{exc}"]}
        if isinstance(script, dict):
            source.append("support")
            for problem in script.get("problems") or []:
                if problem not in problems:
                    problems.append(problem)
            if script.get("ok") is False and not (script.get("problems") or []):
                problems.append("支持脚本判定链接不合法（未给出原因）")
            # 支持脚本若在返回值里回带 ID，则与期望 ID 交叉核对
            if issue_id is not None:
                for field in ("issue_id", "detail_issue_id", "path_issue_id"):
                    value = script.get(field)
                    if value is not None and value != issue_id:
                        problems.append(f"支持脚本回带的 {field}={value!r} 与期望 ID {issue_id} 不一致")
    return {"url": url, "ok": not problems, "problems": problems, "source": "+".join(source),
            "issue_id": issue_id}


def _support_validate_detail_url(support: Any, url: str, *, project_id: Optional[str],
                                 issue_id: Optional[int]) -> dict:
    """按支持脚本的**当前签名**调用：新签名收 ``issue_id``，旧签名只收 ``project_id``。"""
    import inspect
    keywords: dict[str, Any] = {"project_id": project_id}
    if issue_id is not None:
        try:
            parameters = inspect.signature(support.validate_detail_url).parameters
        except (TypeError, ValueError):
            parameters = {}
        if "issue_id" in parameters:
            keywords["issue_id"] = issue_id
    return support.validate_detail_url(url, **keywords)


def _expected_remote_module_name(audit: Audit, key: str, support: Any,
                                 result: dict[str, Any]) -> str:
    record = audit.drafts.get(key) or {}
    display = str((record.get("json") or {}).get("module_name") or key)
    if support is not None and hasattr(support, "normalize_module_name"):
        try:
            return support.normalize_module_name(display, key)
        except Exception as exc:
            audit.add("REVIEW", "remote_module_name_unverifiable", key,
                      f"module_name 无法按支持脚本规则归一：{exc}")
    return display


# --------------------------------------------------------------------------- #
# 单模块 checkpoint 核验
# --------------------------------------------------------------------------- #


def audit_remote(audit: Audit, modules_dir: Path, *, strict: bool = False,
                 project_id: str = PROJECT_ID, specs_dir: Path = DEFAULT_SPECS_DIR,
                 repo_url: Optional[str] = None,
                 cache_dir: Optional[Path] = None) -> None:
    support = _load_support_module()
    files = _collect_checkpoints(modules_dir, cache_dir)
    if files and not strict:
        stage = "draft+remote"
    elif files and strict:
        stage = "remote-final-strict"
    elif strict:
        stage = "remote-final-strict（证据未就绪）"
    else:
        stage = "draft-only"
    result: dict[str, Any] = {
        "stage": stage, "strict": strict, "project_id": project_id,
        "evidence": (f"支持脚本 {'存在' if SUPPORT_SCRIPT.is_file() else '不存在'}：{SUPPORT_SCRIPT}；"
                     "Checkpoint SCHEMA_VERSION=2 / modules+items / compare_issue / "
                     "validate_detail_url 均取自该文件（不猜 schema）；"
                     f"运行证据来源：{'仓库 modules/ 与本地镜像 .cache/codearts/modules' if cache_dir else '仅仓库 modules/'}"
                     "（仓库优先）；缓存缺失时只能报告未实时核验"),
        "support_module_loaded": support is not None,
        "detail_route_template": detail_route_template_of(support),
        "console_host": console_host_of(support),
        "files": [], "modules": {}, "project_ids": {}, "notes": [],
    }
    if not files:
        result["notes"].append("无 remote.json：远端覆盖结论未知"
                               + ("；--require-remote 下记为 FAIL（最终证据缺失）" if strict else "")
                               + "；缓存缺失即未实时核验，不得声称完成")

    for module in MODULES:
        key = module["key"]
        entry: dict[str, Any] = {"module_dir": key, "exists": key in files, "shape": None,
                                 "project_id": None, "module_remote_name": None,
                                 "module_id": None, "items": 0, "verified": 0,
                                 "detail_urls": 0, "problems": [], "path": None,
                                 "evidence_source": "", "sha256": "", "mtime": ""}
        result["modules"][key] = entry
        if key not in files:
            severity = "FAIL" if strict else "PENDING"
            message = ("--require-remote：模块缺 remote.json，最终验收证据缺失"
                       if strict else "remote.json 未生成：远端模块与工作项 ID、详情链接、核验结果尚未录入")
            audit.add(severity, "remote_missing_final" if strict else "remote_json_missing", key, message)
            continue
        path, source_label = files[key]
        entry["path"] = str(path)
        entry["evidence_source"] = source_label
        entry["sha256"] = _sha256_prefix(path)
        entry["mtime"] = _mtime(path)
        try:
            data = json.loads(path.read_text(encoding="utf-8"))
        except json.JSONDecodeError as exc:
            entry["shape"] = "invalid-json"
            audit.add("FAIL", "remote_json_invalid", key, f"remote.json 不是合法 JSON：{exc}")
            result["files"].append(entry)
            continue
        if not isinstance(data, dict):
            entry["shape"] = "non-object"
            audit.add("FAIL", "remote_json_shape", key, "remote.json 顶层不是对象")
            result["files"].append(entry)
            continue
        if not (isinstance(data.get("items"), dict) and isinstance(data.get("modules"), dict)):
            entry["shape"] = "未在支持脚本中找到对应形状"
            audit.add("FAIL" if strict else "REVIEW", "remote_json_schema_unconfirmed", key,
                      "remote.json 形状与支持脚本 Checkpoint 不一致，不判定通过/失败",
                      evidence=f"顶层键：{sorted(data)}")
            result["files"].append(entry)
            continue
        entry["shape"] = "checkpoint-like（Checkpoint SCHEMA_VERSION=2）"
        check_remote_module(audit, key, data, entry, support, strict, project_id, repo_url)
        result["files"].append(entry)

    check_remote_cross_module(audit, result, project_id)
    check_spec_associations(audit, specs_dir, result, strict, project_id, support)
    result["gaps"] = collect_final_gaps(audit)
    audit.remote = result


def check_remote_module(audit: Audit, key: str, data: dict, entry: dict[str, Any],
                        support: Any, strict: bool, project_id: str,
                        repo_url: Optional[str]) -> None:
    missing = "FAIL" if strict else "PENDING"  # 证据缺失：最终模式记 FAIL，草稿模式记 PENDING

    if data.get("schema_version") != CHECKPOINT_SCHEMA_VERSION:
        audit.add("FAIL" if strict else "REVIEW", "remote_schema_version", key,
                  f"remote.json schema_version={data.get('schema_version')!r}，"
                  f"支持脚本 Checkpoint.SCHEMA_VERSION={CHECKPOINT_SCHEMA_VERSION}")
    if data.get("module_key") and data["module_key"] != key:
        audit.add("FAIL", "remote_module_key_mismatch", key,
                  f"remote.json module_key={data['module_key']!r} 与目录不一致")
    entry["project_id"] = data.get("project_id")
    if data.get("project_id") != project_id:
        audit.add("FAIL", "remote_project_mismatch", key,
                  f"remote.json project_id={data.get('project_id')!r} 与项目 {project_id!r} 不一致")

    modules = data.get("modules") if isinstance(data.get("modules"), dict) else {}
    items = data.get("items") if isinstance(data.get("items"), dict) else {}
    if not modules:
        audit.add(missing, "remote_modules_empty", key, "checkpoint modules 为空，没有远端模块证据")
    if not items:
        audit.add(missing, "remote_items_empty", key, "checkpoint items 为空，没有工作项证据")

    remote_name = _expected_remote_module_name(audit, key, support, entry)
    entry["module_remote_name"] = remote_name
    module_entry = modules.get(remote_name) if isinstance(modules, dict) else None
    if module_entry is None:
        audit.add(missing, "remote_module_entry_missing", key,
                  f"modules 中没有期望的远端模块名 {remote_name!r}",
                  evidence=f"modules 键：{sorted(modules)}")
    elif not isinstance(module_entry, dict):
        audit.add("FAIL", "remote_module_entry_shape", key, f"modules[{remote_name!r}] 不是对象")
    else:
        if module_entry.get("state") != VERIFIED_STATE:
            audit.add(missing, "remote_module_not_verified", key,
                      f"远端模块 {remote_name!r} 状态 {module_entry.get('state')!r}，非 verified")
        if not _is_int(module_entry.get("module_id")):
            audit.add(missing, "remote_module_id_missing", key,
                      f"远端模块 {remote_name!r} 缺整数 module_id")
        else:
            entry["module_id"] = module_entry["module_id"]
        problems = module_entry.get("problems")
        if isinstance(problems, list) and problems:
            audit.add("FAIL", "remote_module_problems", key,
                      f"远端模块 {remote_name!r} 的 problems 非空", evidence="；".join(map(str, problems)))

    nodes = draft_nodes(audit, key)
    level_by_key = {node["key"]: node["level"] for node in nodes}
    entry["items"] = len(items)
    item_keys = set(items)
    for node in nodes:
        item = items.get(node["key"])
        if item is None:
            audit.add(missing, "remote_item_missing", key,
                      f"{node['level']} {node['key']!r} 在 items 中没有条目（未录入或未验证）")
            continue
        check_remote_item(audit, key, node, item, entry, support, strict, project_id,
                          repo_url, items, level_by_key)
    for source_key in sorted(item_keys - {n["key"] for n in nodes}):
        audit.add("REVIEW", "remote_extra_item", key,
                  f"items 存在草稿中没有的 source_key：{source_key!r}（可能是旧录入或键漂移）")


def check_remote_item(audit: Audit, key: str, node: dict[str, Any], item: Any,
                      entry: dict[str, Any], support: Any, strict: bool,
                      project_id: str, repo_url: Optional[str],
                      items: dict[str, Any], level_by_key: dict[str, str]) -> None:
    missing = "FAIL" if strict else "PENDING"
    source_key = node["key"]
    if not isinstance(item, dict):
        audit.add("FAIL", "remote_item_shape", key, f"items[{source_key!r}] 不是对象")
        return

    state = item.get("state")
    verified = state == VERIFIED_STATE
    # 未达 verified 的条目属于「证据未完成」，内容差异记为待补证据；
    # 只有 verified 条目出现矛盾（回读不符、字段不符）才判 FAIL。
    content = "FAIL" if verified else missing
    if state == "conflict":
        audit.add("FAIL", "remote_item_conflict", key,
                  f"{source_key} 状态 conflict：支持脚本判定复用内容冲突",
                  evidence="；".join(map(str, item.get("problems") or [])))
    elif not verified:
        audit.add(missing, "remote_item_not_verified", key,
                  f"{source_key} 状态 {state!r}，非 verified（不得当作已验收）")
    problems = item.get("problems")
    if isinstance(problems, list) and problems:
        audit.add("FAIL" if verified else missing, "remote_item_problems", key,
                  f"{source_key} 的 problems 非空（支持脚本回读未通过）",
                  evidence="；".join(map(str, problems)))

    issue_id = item.get("issue_id")
    if not _is_int(issue_id):
        audit.add(missing, "remote_issue_id_missing", key, f"{source_key} 缺整数 issue_id")
        issue_id = None
    else:
        entry["verified"] = entry["verified"] + 1

    tracker_id = item.get("tracker_id")
    expected_tracker = TRACKER_BY_LEVEL[node["level"]]
    if tracker_id != expected_tracker:
        audit.add(content, "remote_tracker_mismatch", key,
                  f"{source_key} tracker_id={tracker_id!r}，按草稿层级应为 "
                  f"{expected_tracker}（{TRACKER_LABEL[expected_tracker]}）")
    if item.get("parent_source_key") != node["parent_key"]:
        audit.add(content, "remote_parent_mismatch", key,
                  f"{source_key} parent_source_key={item.get('parent_source_key')!r}，"
                  f"期望 {node['parent_key']!r}")
    parent_issue_id: Optional[int] = None
    if node["parent_key"]:
        parent_item = items.get(node["parent_key"])
        if not isinstance(parent_item, dict):
            audit.add(content, "remote_parent_missing", key,
                      f"{source_key} 的父级 {node['parent_key']!r} 不在 items 中")
        else:
            if parent_item.get("state") != VERIFIED_STATE:
                audit.add(content, "remote_parent_not_verified", key,
                          f"{source_key} 的父级 {node['parent_key']!r} 状态 "
                          f"{parent_item.get('state')!r}，非 verified")
            if _is_int(parent_item.get("issue_id")):
                parent_issue_id = parent_item["issue_id"]
            else:
                audit.add(content, "remote_parent_issue_id_missing", key,
                          f"{source_key} 的父级 {node['parent_key']!r} 缺 issue_id")
    if item.get("module_remote_name") != entry.get("module_remote_name"):
        audit.add(content, "remote_module_classification_mismatch", key,
                  f"{source_key} module_remote_name={item.get('module_remote_name')!r}，"
                  f"期望 {entry.get('module_remote_name')!r}")

    description = item.get("expected_description")
    if not isinstance(description, str) or not description.strip():
        audit.add(missing, "remote_description_missing", key,
                  f"{source_key} 缺 expected_description（无法核对反向引用与验收保留）")
        description = None
    else:
        for problem in check_description_content(description, node):
            audit.add("FAIL", "remote_description_reverse_reference", key,
                      f"{source_key} 描述反向引用不合规：{problem}")
        effective_repo = repo_url or recorded_repo_url(description, support)
        rebuilt = expected_description_for(audit, key, node, support, effective_repo)
        baseline_repo = getattr(support, "DEFAULT_REPO_URL", None)
        if (effective_repo and isinstance(baseline_repo, str) and effective_repo != baseline_repo):
            audit.add("INFO", "reverse_reference_ref_legacy", key,
                      f"{source_key} 反向引用仍指向 "
                      f"{effective_repo.rsplit('/blob/', 1)[-1]}；当前基线为 "
                      f"{baseline_repo.rsplit('/blob/', 1)[-1]}（本轮不改远端描述）")
        if rebuilt is not None and rebuilt != description:
            severity = "FAIL" if strict else "REVIEW"
            first = next((i for i, (a, b) in enumerate(zip(rebuilt, description)) if a != b),
                         min(len(rebuilt), len(description)))
            audit.add(severity, "remote_description_drift", key,
                      f"{source_key} 描述与支持脚本 build_description 重建结果不一致"
                      "（需重新录入或更新记录）",
                      evidence=f"差异位置 {first}：重建…{rebuilt[max(0, first - 40):first + 40]!r} / "
                               f"记录…{description[max(0, first - 40):first + 40]!r}")

    response = item.get("response")
    if not isinstance(response, dict):
        audit.add(missing, "remote_response_missing", key,
                  f"{source_key} 缺 response（没有回读证据）")
    else:
        if issue_id is not None and _issue_id_of(response, support) != issue_id:
            audit.add("FAIL", "remote_issue_id_mismatch", key,
                      f"{source_key} response.id={_issue_id_of(response, support)!r} 与 "
                      f"issue_id={issue_id!r} 不一致")
        readback = compare_issue_problems(response, node, module_id=entry.get("module_id"),
                                          parent_issue_id=parent_issue_id,
                                          description=description, support=support)
        if entry.get("module_id") is None:
            # 模块条目本身未达 verified：模块级缺口已单独报告，此处不重复判失败
            readback = [p for p in readback if not p.startswith("module.id 不一致")]
        if parent_issue_id is None and node["parent_key"]:
            readback = [p for p in readback if not p.startswith("parent_issue.id 不一致")]
        for problem in readback:
            audit.add("FAIL", "remote_readback_mismatch", key, f"{source_key}：{problem}")

    url = str(item.get("detail_url") or "").strip()
    if not url:
        audit.add(missing, "remote_detail_url_missing", key,
                  f"{source_key} 缺 detail_url（详情链接未确证补入）")
    else:
        entry["detail_urls"] = entry["detail_urls"] + 1
        check = _check_detail_url(url, project_id, support, issue_id=issue_id)
        if not check.get("ok"):
            audit.add("FAIL", "remote_detail_url_invalid", key,
                      f"{source_key} 的 detail_url 未通过校验：" + "；".join(check.get("problems") or []),
                      evidence=url)
        if not str(item.get("detail_url_checked_at") or "").strip():
            audit.add(missing, "remote_detail_url_unchecked", key,
                      f"{source_key} 的 detail_url 未记录 detail_url_checked_at（未确证）")


def check_remote_cross_module(audit: Audit, result: dict[str, Any], project_id: str) -> None:
    issue_owner: dict[int, list[str]] = {}
    key_owner: dict[str, list[str]] = {}
    module_name_owner: dict[str, list[str]] = {}
    module_id_owner: dict[int, list[str]] = {}
    for key, entry in result["modules"].items():
        if not entry.get("exists"):
            continue
        pid = entry.get("project_id")
        if pid is not None:
            result["project_ids"][key] = pid
        name = entry.get("module_remote_name")
        if name:
            module_name_owner.setdefault(name, []).append(key)
        mid = entry.get("module_id")
        if _is_int(mid):
            module_id_owner.setdefault(mid, []).append(key)
    # items 由各模块条目在此汇总（path 已记录，重新读同一文件即可避免二次解析歧义）
    for key, entry in result["modules"].items():
        path = entry.get("path")
        if not path:
            continue
        try:
            data = json.loads(Path(path).read_text(encoding="utf-8"))
        except (OSError, json.JSONDecodeError):
            continue
        if not isinstance(data, dict):
            continue
        items = data.get("items") if isinstance(data.get("items"), dict) else {}
        for source_key, item in items.items():
            if isinstance(item, dict) and _is_int(item.get("issue_id")):
                issue_owner.setdefault(item["issue_id"], []).append(f"{key}:{source_key}")
            key_owner.setdefault(source_key, []).append(key)
    for issue_id, holders in sorted(issue_owner.items()):
        if len(holders) > 1:
            audit.add("FAIL", "remote_issue_id_duplicate", ",".join(sorted({h.split(':')[0] for h in holders})),
                      f"工作项 ID {issue_id} 被多个来源标识共用：{holders}（同 ID 不能对应两个 Story）")
    for source_key, holders in sorted(key_owner.items()):
        if len(set(holders)) > 1:
            owner_modules = sorted(set(holders))
            audit.add("FAIL", "remote_source_key_duplicate_ownership",
                      ",".join(owner_modules),
                      f"来源标识 {source_key!r} 同时出现在多个模块的 checkpoint：{owner_modules}；"
                      "共享前端来源分段必须保持原归属，禁止重复创建同一来源 key",
                      evidence=f"出现位置：{holders}")
    for name, holders in sorted(module_name_owner.items()):
        if len(set(holders)) > 1:
            audit.add("FAIL", "remote_module_name_duplicate", ",".join(sorted(set(holders))),
                      f"远端模块名 {name!r} 被多个模块共用：{sorted(set(holders))}（分类模块必须唯一）")
    for module_id, holders in sorted(module_id_owner.items()):
        if len(set(holders)) > 1:
            audit.add("FAIL", "remote_module_id_duplicate", ",".join(sorted(set(holders))),
                      f"远端模块 ID {module_id} 被多个模块共用：{sorted(set(holders))}")
    distinct = {pid for pid in result["project_ids"].values()}
    if len(distinct) > 1:
        audit.add("FAIL", "remote_project_inconsistent", "-",
                  f"各 remote.json 的项目不一致：{sorted(distinct)}")
    elif distinct and project_id not in distinct:
        audit.add("FAIL", "remote_project_mismatch", "-",
                  f"远端证据项目 {sorted(distinct)} 与项目 {project_id!r} 不一致")


# --------------------------------------------------------------------------- #
# 轻量清单（manifest.json）核验：永久映射 + SPEC 覆盖
# --------------------------------------------------------------------------- #


def _checkpoint_summary(modules_dir: Optional[Path],
                        cache_dir: Optional[Path]) -> dict[str, dict[str, Any]]:
    """把本地 checkpoint 归一成清单对照所需的形状（只读）。"""
    out: dict[str, dict[str, Any]] = {}
    if modules_dir is None:
        return out
    for key, (path, label) in _collect_checkpoints(modules_dir, cache_dir).items():
        try:
            data = json.loads(path.read_text(encoding="utf-8"))
        except (OSError, json.JSONDecodeError):
            continue
        if not isinstance(data, dict):
            continue
        modules = data.get("modules") if isinstance(data.get("modules"), dict) else {}
        module_entry = next(iter(modules.values()), {}) if len(modules) == 1 else {}
        items_raw = data.get("items") if isinstance(data.get("items"), dict) else {}
        key_to_id = {k: v.get("issue_id") for k, v in items_raw.items() if isinstance(v, dict)}
        items: dict[str, dict[str, Any]] = {}
        for source_key, value in items_raw.items():
            if not isinstance(value, dict):
                continue
            parent_key = value.get("parent_source_key")
            parent_id = key_to_id.get(parent_key) if parent_key else None
            if parent_id is None:
                response = value.get("response") if isinstance(value.get("response"), dict) else {}
                parent_id = (response.get("parent_issue") or {}).get("id")
            items[source_key] = {"issue_id": value.get("issue_id"),
                                 "tracker_id": value.get("tracker_id"),
                                 "parent_id": parent_id, "name": value.get("name")}
        out[key] = {"module_id": module_entry.get("module_id"),
                    "module_name": (module_entry.get("remote_name_actual")
                                    or module_entry.get("remote_name")),
                    "items": items, "source": label}
    return out


def check_manifest(audit: Audit, manifest_path: Path, *,
                   modules_dir: Optional[Path] = None, cache_dir: Optional[Path] = None,
                   specs_dir: Path = DEFAULT_SPECS_DIR,
                   baseline: Optional[Path] = None) -> None:
    """用 manifest 校验永久映射（ID/层级/tracker）、当前 SPEC 覆盖与可选冻结基线。

    规模（12/205/44/243 之类）**不是常量契约**：默认只做与规模无关的硬校验
    （ID 唯一、层级闭合、模块↔Epic、当前 SPEC inventory 完整覆盖）；需要按历史快照
    核对规模时显式传 ``baseline``（冻结基线路径）。清单只提供静态期望；只有同时存在真实
    checkpoint 时才核对「永久映射」。缺清单或缺 checkpoint 都只报告未核验，绝不据此声称完成。
    """
    module = _load_manifest_module()
    if module is None:
        audit.add("REVIEW", "manifest_checker_unavailable", "-",
                  f"清单校验脚本不可用：{MANIFEST_SCRIPT}（无法核对永久映射与 SPEC 覆盖）")
        return
    path = Path(manifest_path)
    if not path.is_file():
        audit.add("REVIEW", "manifest_missing", "-",
                  f"缺少轻量清单 {path}：永久映射与 SPEC 覆盖无法核对")
        return
    try:
        data = module.load(path, specs_dir=specs_dir, strict_counts=False,
                           migrations=getattr(audit, "migrations", None))
        summary = module.validate(data, specs_dir=specs_dir, strict_counts=False,
                                  baseline=baseline,
                                  migrations=getattr(audit, "migrations", None))
    except Exception as exc:  # ManifestError 及任何解析错误都算清单不可用
        audit.add("FAIL", "manifest_invalid", "-", f"清单校验失败：{exc}")
        return
    check_retired_manifest_consistency(audit, data)
    baseline_note = ""
    if baseline:
        migrations = getattr(audit, "migrations", None)
        migrated = bool(migrations is not None and not migrations.is_empty())
        baseline_note = (f"；已与冻结基线比对通过（{baseline}）"
                         + ("，冻结时的旧规格名按 spec-migrations.json 归一后比对"
                            "（仅离线历史兼容）" if migrated else ""))
    audit.add("INFO", "manifest_ok", "-",
              f"清单结构通过：{summary['modules']} 模块 / {summary['items']} 工作项 / "
              f"{summary['plans']} 规划；当前 SPEC 覆盖 {summary['specs']} 份 / "
              f"{summary['requirements']} 条 Requirement" + baseline_note)

    checkpoints = _checkpoint_summary(modules_dir, cache_dir)
    if not checkpoints:
        audit.add("REVIEW", "manifest_not_live_checked", "-",
                  "仓库 modules/ 与本地镜像都缺 remote.json：清单只能证明静态期望与 SPEC 覆盖，"
                  "不能证明永久映射已实时核验（缓存缺失即未核验）")
        return
    problems = module.cross_check_checkpoints(data, checkpoints)
    if problems:
        for problem in problems:
            audit.add("FAIL", "manifest_checkpoint_mismatch", "-", problem)
    else:
        audit.add("INFO", "manifest_checkpoint_ok", "-",
                  f"清单永久映射与 {len(checkpoints)} 个真实 checkpoint 完全一致"
                  f"（来源：{'、'.join(sorted({c['source'] for c in checkpoints.values()}))}）")


# --------------------------------------------------------------------------- #
# 主 SPEC 关联区（standard--codearts-traceability norm）
# --------------------------------------------------------------------------- #


def strip_code_fences(text: str) -> str:
    """去掉 ``` 围栏代码块：模板示例不是真实关联区。"""
    return re.sub(r"^[ \t]*```.*?^[ \t]*```[ \t]*$", "", text, flags=re.MULTILINE | re.DOTALL)


FENCE_RE = re.compile(r"^[ \t]*```.*?^[ \t]*```[ \t]*\r?$", re.MULTILINE | re.DOTALL)


def code_fence_spans(text: str) -> list[tuple[int, int]]:
    """围栏代码块在**原文**中的偏移区间（用于证明写入没有改动正文）。"""
    return [(m.start(), m.end()) for m in FENCE_RE.finditer(text)]


def mask_code_fences(text: str) -> str:
    """把围栏代码块内容替换为空格（保留换行与长度）：解析表格时跳过示例。"""
    spans = code_fence_spans(text)
    if not spans:
        return text
    chars = list(text)
    for start, end in spans:
        for index in range(start, end):
            if chars[index] != "\n":
                chars[index] = " "
    return "".join(chars)


def real_footer_matches(text: str) -> list[re.Match]:
    """原文中**不在围栏内**的 `## CodeArts 关联` 标题（保持原文偏移，可安全切片）。"""
    spans = code_fence_spans(text)
    out: list[re.Match] = []
    for match in FOOTER_HEADING_RE.finditer(text):
        if not any(start <= match.start() < end for start, end in spans):
            out.append(match)
    return out


def unescape_md_cell(text: str) -> str:
    """还原 Markdown 单元格里的转义管线：``\\|`` → ``|``。"""
    return text.replace("\\|", "|")


def split_md_row(line: str) -> list[str]:
    """按**未转义**的 ``|`` 切分 Markdown 表格行，并还原 ``\\|``（单元格合法管线）。

    生成端把单元格内的 ``|`` 转义为 ``\\|``、换行折叠为空格；解析端必须用同一规则，
    否则转义管线会被当成列分隔符，导致列数错位。
    """
    body = line.strip()
    if body.startswith("|"):
        body = body[1:]
    if body.endswith("|") and not body.endswith("\\|"):
        body = body[:-1]
    cells: list[str] = []
    buf: list[str] = []
    i = 0
    while i < len(body):
        char = body[i]
        if char == "\\" and i + 1 < len(body) and body[i + 1] == "|":
            buf.append("|")
            i += 2
            continue
        if char == "|":
            cells.append("".join(buf))
            buf = []
            i += 1
            continue
        buf.append(char)
        i += 1
    cells.append("".join(buf))
    return [cell.strip() for cell in cells]


def parse_spec_footer(text: str) -> dict[str, Any]:
    """解析末尾 `## CodeArts 关联`：项目行、四列表头与关联行（忽略围栏示例）。"""
    footer: dict[str, Any] = {"present": False, "project_name": "", "project_id": None,
                              "columns": [], "rows": [], "problems": []}
    body = mask_code_fences(text)
    matches = real_footer_matches(text)
    if not matches:
        return footer
    footer["present"] = True
    section = body[matches[-1].start():]
    project = re.search(r"项目[：:]\s*([^（(\n]*)[（(]\s*([A-Za-z0-9]+)\s*[）)]", section)
    if project:
        footer["project_name"] = project.group(1).strip()
        footer["project_id"] = project.group(2)
    else:
        footer["problems"].append("缺少「项目：<名称>（<项目 ID>）」行")
    header_seen = False
    for raw in section.splitlines():
        line = raw.strip()
        if not line.startswith("|"):
            continue
        cells = split_md_row(line)
        if not header_seen:
            footer["columns"] = cells
            header_seen = True
            continue
        if all(set(cell) <= set("-: ") for cell in cells):
            continue
        if len(cells) < 4:
            footer["problems"].append(f"关联行列数不足 4：{line}")
            continue
        link = re.search(r"\[([^\]]*)\]\(([^)]+)\)", cells[2])
        footer["rows"].append({
            "module": cells[0], "level": cells[1],
            "link_text": link.group(1).strip() if link else "",
            "url": link.group(2).strip() if link else "",
            "coverage": cells[3], "raw": line,
            "has_link": bool(link),
        })
    if not footer["columns"]:
        footer["problems"].append("缺少关联表表头")
    return footer


def in_scope_specs(audit: Audit) -> list[str]:
    """纳入范围 = 各草稿声明的 specs ∪ 实际来源 specs ∪ 登记表主的业务/前端规格。

    登记表与草稿里的名字都可能是改名前的旧名：这里按显式迁移映射归一后再与当前
    ``openspec/specs`` 求交。**归一是必要步骤**——否则改名后的规格会整体掉出范围，
    关联区检查被静默跳过（等于放宽真正缺失）。
    """
    migrations = getattr(audit, "migrations", None)
    scope: set[str] = set()
    for key, record in audit.drafts.items():
        if record.get("parse_ok"):
            for spec in list(record.get("declared_specs") or []) + list(record.get("source_specs") or {}):
                scope.add(spec_alias(spec, migrations))
    for module in MODULES:
        for spec in ([module.get("primary")] + list(module.get("frontend") or [])
                     + list(module.get("nonbiz") or [])):
            if spec:
                scope.add(spec_alias(spec, migrations))
    return sorted(spec for spec in scope if spec in audit.specs)


def check_spec_associations(audit: Audit, specs_dir: Path, result: dict[str, Any],
                            strict: bool, project_id: str, support: Any) -> None:
    """核对每份纳入范围主 SPEC 末尾关联区是否符合 norm，并交叉核对 checkpoint。"""
    missing = "FAIL" if strict else "PENDING"
    issue_index: dict[int, list[str]] = {}
    url_index: dict[str, str] = {}
    for key, entry in result["modules"].items():
        for source_key, item in remote_items_of(result, key).items():
            if not isinstance(item, dict):
                continue
            issue_id = item.get("issue_id")
            if _is_int(issue_id):
                issue_index.setdefault(issue_id, []).append(f"{key}:{source_key}")
            url = str(item.get("detail_url") or "").strip()
            if url:
                url_index[url] = f"{key}:{source_key}"
    spec_summaries: dict[str, Any] = {}
    for spec in in_scope_specs(audit):
        spec_info = audit.specs[spec]
        footer = parse_spec_footer(spec_info["path"].read_text(encoding="utf-8"))
        summary: dict[str, Any] = {"present": footer["present"], "rows": len(footer["rows"]),
                                   "problems": list(footer["problems"]), "covered": [],
                                   "uncovered": []}
        spec_summaries[spec] = summary
        if not footer["present"]:
            audit.add(missing, "spec_footer_missing", spec,
                      f"{spec} 缺 `{FOOTER_SECTION}` 关联区（纳入范围主规格须在末尾记录关联）")
            summary["uncovered"] = list(spec_info["titles"])
            continue
        if footer["project_id"] != project_id:
            audit.add("FAIL", "spec_footer_project_mismatch", spec,
                      f"{spec} 关联区的项目 ID {footer['project_id']!r} 与项目 {project_id!r} 不一致")
        if footer["columns"] != FOOTER_COLUMNS:
            audit.add("FAIL", "spec_footer_columns", spec,
                      f"{spec} 关联区表头不符 norm：{footer['columns']}",
                      evidence=f"期望：{FOOTER_COLUMNS}")
        if not footer["rows"]:
            audit.add(missing, "spec_footer_empty", spec, f"{spec} 关联区没有关联行")
        covered_titles: set[str] = set()
        for row in footer["rows"]:
            problems: list[str] = []
            if re.search(r"<[^<>\n]{0,48}>", row["coverage"] + " " + row["link_text"]):
                problems.append("含尖括号模板占位")
            if "尚未录入" in row["coverage"] or "尚未录入" in row["link_text"]:
                audit.add(missing, "spec_footer_pending_marked", spec,
                          f"{spec} 关联区仍标注「尚未录入」：{row['module']} / {row['level']}")
            level = LEVEL_LABEL.get(row["level"])
            if level is None:
                problems.append(f"层级 {row['level']!r} 不是 Epic/Feature/Story")
            if not row["has_link"]:
                problems.append("CodeArts 链接不是 [ID 与标题](URL) 形式")
            elif not re.search(r"\d", row["link_text"]):
                problems.append("链接文字缺少需求项 ID")
            url = row["url"]
            owner: Optional[str] = None
            if url:
                # 先按 URL 与 checkpoint 的 detail_url 精确相等匹配，再按「完整末段 ID」匹配
                owner = url_index.get(url)
                if owner is None:
                    actual_id = detail_url_issue_id(url)
                    holders = issue_index.get(actual_id) if actual_id is not None else None
                    if holders:
                        owner = holders[0]
            owner_issue_id: Optional[int] = None
            recorded_url = ""
            if owner is not None:
                owner_module, owner_key = owner.split(":", 1)
                item = remote_items_of(result, owner_module).get(owner_key) or {}
                if _is_int(item.get("issue_id")):
                    owner_issue_id = item.get("issue_id")
                recorded_url = str(item.get("detail_url") or "").strip()
            if url:
                check = _check_detail_url(url, project_id, support, issue_id=owner_issue_id)
                if not check.get("ok"):
                    problems.append("链接未通过校验：" + "；".join(check.get("problems") or []))
                elif owner_issue_id is None:
                    # checkpoint 里没有该 ID：不冒充已确证（下面按「未对应工作项」报告）
                    pass
                elif detail_url_issue_id(url) != owner_issue_id:
                    problems.append(f"链接末段 ID 与 checkpoint 工作项 ID {owner_issue_id} 不一致")
                if recorded_url and url != recorded_url:
                    problems.append(f"链接与 checkpoint 记录的 detail_url 不一致：{recorded_url}")
                text_id = re.match(r"\s*(\d+)", row["link_text"] or "")
                if text_id and owner_issue_id is not None and int(text_id.group(1)) != owner_issue_id:
                    problems.append(f"链接文字 ID {text_id.group(1)} 与 URL/工作项 ID "
                                    f"{owner_issue_id} 不一致")
            if owner is None:
                audit.add(missing, "spec_footer_link_not_in_checkpoint", spec,
                          f"{spec} 关联行链接未对应任何 checkpoint 工作项："
                          f"{row['module']} / {row['level']} / {url or '（无 URL）'}",
                          evidence=row["raw"])
            else:
                owner_module, owner_key = owner.split(":", 1)
                expected_level = level_of_source_key(audit, owner_module, owner_key)
                if level and expected_level and level != expected_level:
                    problems.append(f"层级与 checkpoint 不一致：页面写 {row['level']}，"
                                    f"实际 {TRACKER_LABEL[TRACKER_BY_LEVEL[expected_level]]}")
                expected_module_name = (result["modules"].get(owner_module) or {}).get(
                    "module_remote_name")
                draft_name = ((audit.drafts.get(owner_module) or {}).get("json") or {}).get("module_name")
                if row["module"] not in {expected_module_name, draft_name}:
                    problems.append(f"模块列 {row['module']!r} 与归属模块 "
                                    f"{expected_module_name or draft_name!r} 不一致")
                for requirement in requirements_covered_by(audit, owner_module, owner_key, spec):
                    if requirement in row["coverage"]:
                        covered_titles.add(requirement)
                    else:
                        problems.append(f"覆盖范围未写出该行承载的 Requirement：{requirement!r}")
            if not row["coverage"].strip():
                problems.append("覆盖范围为空")
            if problems:
                audit.add("FAIL", "spec_footer_nonconforming", spec,
                          f"{spec} 关联行不符合 norm：" + "；".join(problems),
                          evidence=row["raw"][:200])
        summary["covered"] = sorted(covered_titles)
        summary["uncovered"] = [t for t in spec_info["titles"] if t not in covered_titles]
        for requirement in summary["uncovered"]:
            audit.add(missing, "spec_footer_requirement_missing", spec,
                      f"{spec} 的 Requirement 未被关联区任何行覆盖：{requirement}")
    audit.spec_footers = spec_summaries  # type: ignore[attr-defined]


def remote_items_of(result: dict[str, Any], key: str) -> dict[str, Any]:
    path = (result["modules"].get(key) or {}).get("path")
    if not path:
        return {}
    try:
        data = json.loads(Path(path).read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError):
        return {}
    items = data.get("items") if isinstance(data, dict) else None
    return items if isinstance(items, dict) else {}


def level_of_source_key(audit: Audit, module_key: str, source_key: str) -> Optional[str]:
    for node in draft_nodes(audit, module_key):
        if node["key"] == source_key:
            return node["level"]
    return None


def requirements_covered_by(audit: Audit, module_key: str, source_key: str, spec: str) -> list[str]:
    """该工作项按**当前规格名**承载的 Requirement（来源按显式映射归一后去重）。

    关联区是给人看的**当前**文档，所以这里用规范化副本：改名/合并前写下的草稿来源要算到
    改名后的规格上，否则每一行都会误报「覆盖范围未写出该行承载的 Requirement」。
    """
    migrations = getattr(audit, "migrations", None)
    for node in draft_nodes(audit, module_key):
        if node["key"] == source_key:
            _, pairs = draft_conditions(node)
            out: list[str] = []
            for source_spec, requirement in pairs:
                for target_spec, target_req in requirement_targets(source_spec, requirement, migrations):
                    if target_spec == spec and target_req not in out:
                        out.append(target_req)
            return out
    return []


def collect_final_gaps(audit: Audit) -> dict[str, list[str]]:
    gaps: dict[str, list[str]] = {bucket: [] for bucket in GAP_BUCKETS.values()}
    for issue in audit.issues:
        bucket = GAP_BUCKETS.get(issue.code)
        if bucket and issue.severity in ("FAIL", "PENDING"):
            item = f"[{issue.module}] {issue.message}"
            if item not in gaps[bucket]:
                gaps[bucket].append(item)
    return {bucket: items for bucket, items in gaps.items() if items}


def _fallback_detail_url_check(url: str, project_id: Optional[str],
                               issue_id: Optional[int] = None) -> dict:
    """无支持脚本时的兜底：仍用与主判据同一套精确规则（不放宽）。"""
    problems = detail_url_problems(url, project_id=project_id, issue_id=issue_id, support=None)
    return {"url": url, "ok": not problems, "problems": problems, "source": "exact",
            "issue_id": issue_id}


#: 已确证详情路由（用户提供真实样例 71163314；支持脚本的 DETAIL_ROUTE_TEMPLATE 优先）
CONFIRMED_DETAIL_ROUTE = "projectman/scrum/{project_id}/task/detail/{issue_id}"
DEFAULT_CONSOLE_HOST = "devcloud.cn-north-4.huaweicloud.com"
BANNED_DETAIL_QUERY_KEYS = frozenset({"access_token", "token", "ak", "sk", "x-auth-token",
                                      "signature", "expires", "ticket", "auth"})


def console_host_of(support: Any) -> str:
    if support is not None:
        host = getattr(support, "CONSOLE_HOST", None)
        if isinstance(host, str) and host:
            return host
    return DEFAULT_CONSOLE_HOST


def detail_route_template_of(support: Any) -> str:
    """已确证详情路由模板：支持脚本有则用它的（CLI 代理独占确证），否则用本地已确证路由。"""
    if support is not None:
        route = getattr(support, "DETAIL_ROUTE_TEMPLATE", None)
        if isinstance(route, str) and route:
            return route
    return CONFIRMED_DETAIL_ROUTE


def detail_url_issue_id(url: str) -> Optional[int]:
    """详情链接**最后一段路径**的完整 ID；不是数字段则返回 None。

    绝不做子串匹配：``/detail/91234`` 对 ID 123 返回 91234，从而不可能被当成 123。
    """
    from urllib.parse import urlparse
    segments = [s for s in (urlparse(url or "").path or "").split("/") if s]
    if not segments or not segments[-1].isdigit():
        return None
    return int(segments[-1])


def detail_url_problems(url: str, *, project_id: Optional[str], issue_id: Optional[int],
                        support: Any) -> list[str]:
    """本地精确判据：主机、路由逐段一致、完整 ID、无凭据参数。"""
    from urllib.parse import parse_qs, urlparse
    problems: list[str] = []
    parsed = urlparse(url or "")
    if parsed.scheme != "https":
        problems.append("必须是 https 链接")
    host = (parsed.hostname or "").lower()
    expected_host = console_host_of(support).lower()
    if not host:
        problems.append("缺少域名")
    elif host != expected_host:
        problems.append(f"必须是官方控制台主机 {expected_host}（实际：{host}）")
    if parsed.username or parsed.password:
        problems.append("链接不得包含用户名/密码信息")
    if parsed.port not in (None, 443):
        problems.append(f"链接不得使用非标准端口（实际：{parsed.port}）")
    if parsed.fragment:
        problems.append("链接不得带 # 片段")
    hits = sorted({key.lower() for key in parse_qs(parsed.query)} & BANNED_DETAIL_QUERY_KEYS)
    if hits:
        problems.append("包含疑似凭据/临时授权参数：" + ", ".join(hits))
    segments = [s for s in (parsed.path or "").split("/") if s]
    template = detail_route_template_of(support)
    if project_id and issue_id is not None:
        expected = [s for s in template.format(project_id=project_id, issue_id=issue_id)
                    .split("/") if s]
        if segments != expected:
            problems.append("路径与已确证详情路由不一致：期望 /" + "/".join(expected)
                            + "，实际 /" + "/".join(segments))
    else:
        # 没有 ID 可比时仍要求「详情页路径」形状：…/<路由段>/detail/<数字 ID>
        if len(segments) < 2 or segments[-2] != "detail" or not segments[-1].isdigit():
            problems.append("路径不是详情页形状（应形如 …/detail/<工作项 ID>）")
        if project_id and not re.search(
                rf"(?:^|/)projectman/scrum/{re.escape(str(project_id))}(?:/|$)", parsed.path or ""):
            problems.append(f"路径必须精确包含 /projectman/scrum/{project_id}/")
    if issue_id is not None:
        actual = detail_url_issue_id(url)
        if actual != issue_id:
            problems.append(f"详情路径最后一段必须是完整的 {issue_id}"
                            f"（实际：{actual if actual is not None else '非数字段'}）")
    return problems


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


def collapse_pending(audit: Audit, keep: int = 3) -> None:
    """把同类 PENDING 按 (code, module) 合并展示；第 5.1 节仍保留逐条缺口明细。"""
    groups: dict[tuple[str, str], list[Issue]] = {}
    order: list[tuple[str, str]] = []
    others: list[Issue] = []
    for issue in audit.issues:
        if issue.severity != "PENDING":
            others.append(issue)
            continue
        gkey = (issue.code, issue.module)
        if gkey not in groups:
            groups[gkey] = []
            order.append(gkey)
        groups[gkey].append(issue)
    merged: list[Issue] = []
    for gkey in order:
        issues = groups[gkey]
        if len(issues) == 1:
            merged.append(issues[0])
            continue
        examples = "；".join(i.message for i in issues[:keep])
        evidence = " ｜ ".join(i.evidence for i in issues[:keep] if i.evidence)
        merged.append(Issue("PENDING", gkey[0], gkey[1],
                            f"{len(issues)} 条同类待补证据：{examples}"
                            + (f"；…另 {len(issues) - keep} 条" if len(issues) > keep else ""),
                            evidence))
    audit.issues = others + merged


def run(specs_dir: Path, modules_dir: Path, questions_path: Path, *,
        strict_remote: bool = False, project_id: str = PROJECT_ID,
        repo_url: Optional[str] = None, cache_dir: Optional[Path] = None,
        manifest_path: Optional[Path] = None,
        manifest_baseline: Optional[Path] = None,
        spec_migrations_path: Optional[Path] = None) -> Audit:
    audit = Audit(started_at=datetime.now().astimezone().strftime("%Y-%m-%d %H:%M:%S %z"))
    problems: list[str] = []
    # 迁移映射必须在 load_specs 之前就绪（规格类别按登记表判定）
    audit.migrations, migration_problems = load_migrations(spec_migrations_path)
    audit.migration_problems = list(migration_problems)
    for problem in migration_problems:
        # 登记坏了必须报出来：否则已登记的旧规格名会静默退回「未登记」，报出一堆假的不存在
        audit.add("FAIL", "spec_migrations_invalid", "-", problem)
    load_specs(specs_dir, audit, problems)
    load_questions(questions_path, audit, problems)
    load_drafts(modules_dir, audit, problems, cache_dir)
    for key in [m["key"] for m in MODULES]:
        check_module_structure(audit, key)
        check_source_key_validity(audit, key)
        check_declarations_match_sources(audit, key)
        check_declared_business_primary(audit, key)
        check_story_dependency_missing(audit, key)
        check_pending_superset(audit, key)
    check_cross_module_keys(audit)
    build_coverage(audit)
    audit.coverage_summary = evaluate_coverage(audit)  # type: ignore[attr-defined]
    check_duplicate_behaviour(audit)
    audit_remote(audit, modules_dir, strict=strict_remote, project_id=project_id,
                 specs_dir=specs_dir, repo_url=repo_url, cache_dir=cache_dir)
    if manifest_path is not None:
        check_manifest(audit, Path(manifest_path), modules_dir=modules_dir,
                       cache_dir=cache_dir, specs_dir=specs_dir,
                       baseline=manifest_baseline)
    note_migrations(audit)
    for problem in problems:
        audit.add("FAIL", "environment", "-", problem)
    collapse_info(audit)
    collapse_pending(audit)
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
    lines.append(f"阶段：{audit.remote['stage']}｜模式："
                 f"{'最终严格（--require-remote）' if audit.remote.get('strict') else '草稿/draft+remote'}｜"
                 f"规格 {len(audit.specs)} 份｜模块目录 {len(audit.drafts)} 个｜"
                 f"QUESTIONS 编号 {len(audit.questions)} 条")
    lines.append(f"结论：FAIL {c['FAIL']}｜REVIEW {c['REVIEW']}｜PENDING {c['PENDING']}｜INFO {c['INFO']}")
    lines.append(migration_summary_line(audit))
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
    lines.append("")
    lines.append("remote 阶段证据：")
    for m in MODULES:
        entry = (audit.remote.get("modules") or {}).get(m["key"]) or {}
        lines.append(f"  {m['key']:<16} remote.json {'有' if entry.get('exists') else '无'} "
                     f"模块ID {entry.get('module_id') if entry.get('module_id') is not None else '—'} "
                     f"items {entry.get('items', 0)} verified {entry.get('verified', 0)} "
                     f"详情URL {entry.get('detail_urls', 0)}")
    footers = getattr(audit, "spec_footers", {}) or {}
    if footers:
        lines.append("")
        lines.append("主 SPEC 关联区（norm）：")
        for spec in sorted(footers):
            info = footers[spec]
            lines.append(f"  {spec:<34} 关联区={'有' if info['present'] else '无'} "
                         f"行数={info['rows']} 已覆盖Req={len(info['covered'])}/"
                         f"{len(info['covered']) + len(info['uncovered'])}")
    gaps = audit.remote.get("gaps") or {}
    if gaps:
        lines.append("")
        lines.append("最终阶段需补的证据：")
        for bucket, items in gaps.items():
            lines.append(f"  {bucket}（{len(items)}）")
            for item in items[:6]:
                lines.append(f"      · {item}")
            if len(items) > 6:
                lines.append(f"      · …另有 {len(items) - 6} 条")
    if audit.remote["files"]:
        lines.append("")
        lines.append("remote.json：")
        for f in audit.remote["files"]:
            lines.append(f"  {f.get('path')}  shape={f.get('shape')}  读取 {f.get('mtime')}")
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
        "spec_footers": getattr(audit, "spec_footers", {}),
        "spec_migrations": migration_evidence(audit),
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
    out.append(f"- 模式：**{'最终严格 `--require-remote`' if audit.remote.get('strict') else '草稿 / draft+remote'}**"
               f"；阶段：`{audit.remote['stage']}`")
    out.append("- 阶段说明：draft 模式只核验草稿；`remote.json` 存在时附带核验远端证据；"
               "`--require-remote` 要求 12 个模块的全部草稿节点都有真实 ID、verified、无 problems、"
               "模块 ID、确证详情 URL，且主 SPEC 关联区符合 norm——任一缺失即 FAIL。"
               "**本脚本只核对离线证据，不代替实时 API 回读**；线上回读由主代理调用 "
               "`codearts_req.py verify`。")
    out.append(f"- 结论计数：FAIL **{c['FAIL']}**｜REVIEW **{c['REVIEW']}**｜"
               f"PENDING **{c['PENDING']}**｜INFO {c['INFO']}")
    out.append(f"- 规格：`openspec/specs` 共 {len(audit.specs)} 份；模块草稿目录 {len(audit.drafts)} 个；"
               f"`QUESTIONS.md` 解析到编号 {len(audit.questions)} 条（一览合计 {audit.question_total}）")
    out.append(f"- remote 证据：{audit.remote['evidence']}")
    out.append(f"- {migration_summary_line(audit)}")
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
                       f"{'、'.join(frontend_segment_owners(spec, audit.migrations)) or info['owner'] or '—'}）："
                       + "；".join(info["uncovered"]))
    if not any_uncovered:
        out.append("- 无。")
    out.append("")
    out.append("非业务后端、`standard--` 与 `procedure--` 的 Requirement 不要求逐条挂到业务表，"
               "上表只作为观察值（`观察（不要求逐条挂表）` / `不在逐条挂表范围`）。")
    out.append("")
    out.append("### 3.2 remote 阶段证据（最终门槛）")
    out.append("")
    out.append("| 模块 | remote.json | 形状 | 模块 ID | items | verified | 详情 URL | 读取时间 |")
    out.append("|---|---|---|---|---|---|---|---|")
    for m in MODULES:
        entry = (audit.remote.get("modules") or {}).get(m["key"]) or {}
        out.append(f"| {m['key']} | {'有' if entry.get('exists') else '**无**'} | "
                   f"{entry.get('shape') or '—'} | "
                   f"{entry.get('module_id') if entry.get('module_id') is not None else '—'} | "
                   f"{entry.get('items', 0)} | {entry.get('verified', 0)} | "
                   f"{entry.get('detail_urls', 0)} | {entry.get('mtime') or '—'} |")
    out.append("")
    out.append(f"- 详情链接判据：主机 `{audit.remote.get('console_host')}`；"
               f"已确证路由模板 `{audit.remote.get('detail_route_template')}`；"
               "路径须与模板逐段一致、末段为该工作项**完整** ID（拒绝 `/detail/91234` 冒充 `123`），"
               "入口列表/错误主机/错误项目一律不通过。"
               + ("" if audit.remote.get("support_module_loaded")
                  else "⚠ 支持脚本未载入：判据由 audit 侧等价实现执行（不做放松）。"))
    out.append("")
    footers = getattr(audit, "spec_footers", {}) or {}
    out.append("### 3.3 主 SPEC 关联区（norm）")
    out.append("")
    if footers:
        out.append("| SPEC | 关联区 | 关联行 | 已覆盖 Requirement | 未覆盖 Requirement |")
        out.append("|---|---|---|---|---|")
        for spec in sorted(footers):
            info = footers[spec]
            out.append(f"| `{spec}` | {'有' if info['present'] else '**无**'} | {info['rows']} | "
                       f"{len(info['covered'])} | {len(info['uncovered'])} |")
        out.append("")
        out.append("未覆盖明细：")
        any_missing = False
        for spec in sorted(footers):
            if footers[spec]["uncovered"]:
                any_missing = True
                out.append(f"- `{spec}`：" + "；".join(footers[spec]["uncovered"]))
        if not any_missing:
            out.append("- 无。")
    else:
        out.append("- 未解析到关联区（无纳入范围规格或未运行）。")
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
    gaps = audit.remote.get("gaps") or {}
    if gaps:
        out.append("### 5.1 最终阶段（`--require-remote`）需补的证据")
        out.append("")
        for bucket, items in gaps.items():
            out.append(f"**{bucket}**（{len(items)}）")
            out.append("")
            for item in items:
                out.append(f"- {item}")
            out.append("")
    pending = audit.by_severity("PENDING")
    if pending:
        out.append("### 5.2 PENDING 明细")
        out.append("")
        for issue in pending:
            out.append(f"- [{issue.module}] `{issue.code}`：{issue.message}"
                       + (f"（{issue.evidence}）" if issue.evidence else ""))
    else:
        out.append("- PENDING：无。")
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
    out.append("python openspec/codearts/audit/verify.py --require-remote   # 最终严格模式（证据不全即 FAIL）")
    out.append("python openspec/codearts/audit/verify.py --require-remote --strict   # REVIEW 也退出码 1")
    out.append("python openspec/codearts/audit/verify.py --cache-dir .cache/codearts  # 指定本地完整状态镜像")
    out.append("python openspec/codearts/audit/verify.py --no-cache          # 只读仓库；缺证据只报告未实时核验")
    out.append("python openspec/codearts/audit/verify.py --write-report .cache/codearts/audit/coverage.md")
    out.append("python openspec/codearts/scripts/manifest_store.py check    # 清单结构 + SPEC 覆盖")
    out.append("python openspec/codearts/audit/test_remote_stage.py         # 离线 fixture 验证（audit 内）")
    out.append("python openspec/codearts/audit/assoc_footer.py plan --cache-dir .cache/codearts")
    out.append("python openspec/codearts/audit/test_assoc_footer.py        # 关联区助手 fixture 验证")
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
    parser.add_argument("--cache-dir", default=str(DEFAULT_CACHE_DIR),
                        help="本地完整状态镜像（默认 .cache/codearts，可用 CODEARTS_CACHE_DIR 覆盖）："
                             "仓库 modules/ 缺失的 draft/checkpoint 从这里读回")
    parser.add_argument("--no-cache", action="store_true",
                        help="只读仓库 modules/，不使用本地镜像；缺证据时只报告未实时核验")
    parser.add_argument("--manifest", default=str(DEFAULT_MANIFEST),
                        help="轻量清单路径：校验永久映射与 SPEC 覆盖；不存在时记 REVIEW")
    parser.add_argument("--no-manifest", action="store_true", help="跳过清单校验")
    parser.add_argument("--manifest-baseline", default=None,
                        help="可选：冻结基线路径，与清单逐项比对（缺失/新增/漂移即 FAIL）；"
                             "不给则默认不做固定规模比对")
    parser.add_argument("--questions", default=str(QUESTIONS_PATH))
    parser.add_argument("--spec-migrations", default=None,
                        help="显式迁移映射 JSON（旧规格名 / 旧 Requirement 名 → 当前名字）："
                             "默认 openspec/codearts/spec-migrations.json，"
                             "可用 CODEARTS_SPEC_MIGRATIONS 覆盖。**仅离线历史兼容**："
                             "只把已登记旧名归一后用于覆盖/归属/冻结基线判定，"
                             "不改写远端文本、旧草稿或冻结基线，也不代替实时 API 回读；"
                             "未登记的名字照旧判失败")
    parser.add_argument("--json", action="store_true", help="输出 JSON")
    parser.add_argument("--markdown", action="store_true", help="输出 Markdown")
    parser.add_argument("--write-report", default=None, help="把 Markdown 报告写入指定文件")
    parser.add_argument("--strict", action="store_true", help="REVIEW 也导致退出码 1")
    parser.add_argument("--require-remote", action="store_true",
                        help="最终严格模式：12 模块全部草稿节点须有真实 ID、verified、"
                             "无 problems、模块 ID、确证详情 URL，且主 SPEC 关联区符合 norm；"
                             "证据缺失记为 FAIL")
    parser.add_argument("--project-id", default=PROJECT_ID, help="期望的 CodeArts 项目 ID")
    parser.add_argument("--repo-url", default=None,
                        help="反向引用期望的仓库基址（默认取支持脚本 DEFAULT_REPO_URL）")
    parser.add_argument("--check-url", default=None,
                        help="只校验一个详情链接（不读草稿/不写任何文件）："
                             "配合 --issue-id 校验完整 ID、主机、项目与已确证路由")
    parser.add_argument("--issue-id", type=int, default=None,
                        help="--check-url 的期望工作项 ID（不给则只校验详情页形状与主机）")
    args = parser.parse_args(argv)

    if args.check_url:
        support = _load_support_module()
        check = _check_detail_url(args.check_url, args.project_id, support, issue_id=args.issue_id)
        payload = {"url": args.check_url, "project_id": args.project_id,
                   "issue_id": args.issue_id, "path_issue_id": detail_url_issue_id(args.check_url),
                   "ok": bool(check.get("ok")), "problems": check.get("problems") or [],
                   "source": check.get("source"),
                   "route_template": detail_route_template_of(support)}
        print(json.dumps(payload, ensure_ascii=False, indent=2))
        return 0 if payload["ok"] else 1

    audit = run(Path(args.specs_dir), Path(args.modules_dir), Path(args.questions),
                strict_remote=args.require_remote, project_id=args.project_id,
                repo_url=args.repo_url,
                cache_dir=None if args.no_cache else Path(args.cache_dir),
                manifest_path=None if args.no_manifest else Path(args.manifest),
                manifest_baseline=(Path(args.manifest_baseline)
                                   if args.manifest_baseline else None),
                spec_migrations_path=(Path(args.spec_migrations)
                                      if args.spec_migrations else None))

    markdown = render_markdown(audit)
    if args.write_report:
        target = Path(args.write_report)
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_text(markdown, encoding="utf-8", newline="\n")
        # 机器可读输出时提示必须走 stderr，stdout 只能有单一可解析载荷
        banner = sys.stderr if (args.json or args.markdown) else sys.stdout
        print(f"报告已写入：{target}", file=banner)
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
