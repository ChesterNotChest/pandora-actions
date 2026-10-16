#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""CodeArts **显式迁移映射**（``openspec/codearts/spec-migrations.json``）的只读解析器。

为什么需要
----------
主规格正在做**改名与合并**：``backend--<x>`` → ``standard--backend-<x>``、
``backend--security`` 并入 ``backend--user``、个别 Requirement 换挂到别的规格。
规格改名后，**历史证据本身不会跟着变**：

* ``.cache/codearts/modules/*/draft.json`` 仍然是旧规格名与旧 Requirement 名；
* ``remote.json`` 的 ``expected_description`` / ``response.description`` 与固定提交上的
  远端正文，仍是旧规格名、旧反向引用路径；
* 冻结基线（``--baseline``）里的 SPEC / Requirement 名是**冻结当时**的写法。

没有映射时，只读审计工具会把「旧名字」判成假 source、把改名后的 SPEC 判成未覆盖，
把冻结基线判成「已无覆盖」——即**假的不存在 / 覆盖缺失**。

本模块只做一件事
----------------
把**已登记**的旧名字翻译成当前名字，供覆盖核验、关联区计划与冻结基线对比使用。它不做别的：

* **未登记的名字原样返回** —— 调用方照旧判失败，绝不因为「看起来像旧名字」就放过；
* 不读写远端、不改任何历史证据（调用方也不得用归一后的文本回写远端或旧草稿）；
* 反向映射只用于「按登记表判断类别/归属」，不改变真实证据的文本。

文件结构（``schema_version=1``）::

    {
      "schema_version": 1,
      "spec_aliases": {
        "backend--security": "backend--user",
        "backend--data-access": "standard--backend-data-access"
      },
      "requirement_aliases": [
        {"source_spec": "backend--data-access",
         "source_requirement": "密码的散列转换与持久化集中在一处",
         "target_spec": "backend--user",
         "target_requirement": "<当前 user 规格里的标题>"}
      ]
    }

判据优先级
----------
``requirement_aliases`` **优先于** ``spec_aliases``：先按 ``(source_spec, source_requirement)``
精确查表，命中就用它自己的 target；未命中才退回 ``spec_aliases`` 改规格名、Requirement 名不变。

环境变量
--------
``CODEARTS_SPEC_MIGRATIONS`` 可覆盖映射文件位置（与 ``CODEARTS_CACHE_DIR`` 同一约定）；
测试用空的隔离路径即可显式关掉迁移兼容。
"""

from __future__ import annotations

import json
import os
from pathlib import Path
from typing import Any, Iterable, Optional, Sequence

MIGRATIONS_SCHEMA_VERSION = 1
ENV_VAR = "CODEARTS_SPEC_MIGRATIONS"

_HERE = Path(__file__).resolve()
CODEARTS_DIR = _HERE.parents[1]                      # openspec/codearts
DEFAULT_MIGRATIONS_PATH = CODEARTS_DIR / "spec-migrations.json"

_REQUIREMENT_FIELDS = ("source_spec", "source_requirement",
                       "target_spec", "target_requirement")


class MigrationError(ValueError):
    """迁移映射结构不合法（文件缺失不算错误：缺文件 = 没有登记任何映射）。"""


def default_path() -> Path:
    """映射文件位置：``CODEARTS_SPEC_MIGRATIONS`` 优先，否则仓库内固定路径。"""
    override = os.environ.get(ENV_VAR)
    return Path(override) if override else DEFAULT_MIGRATIONS_PATH


def _resolve_spec_chains(aliases: dict[str, str]) -> dict[str, str]:
    """把 ``A→B→C`` 链解析成 ``A→C``；发现环则报错（不静默截断）。"""
    resolved: dict[str, str] = {}
    for start in aliases:
        seen: list[str] = []
        current = start
        while current in aliases:
            if current in seen:
                raise MigrationError("spec_aliases 存在环：" + " → ".join(seen + [current]))
            seen.append(current)
            current = aliases[current]
        resolved[start] = current
    return resolved


class SpecMigrations:
    """已登记的迁移映射；未登记的名字一律原样返回。"""

    def __init__(self, spec_aliases: Optional[dict[str, str]] = None,
                 requirement_aliases: Optional[Sequence[Sequence[str]]] = None,
                 source: str = "") -> None:
        self.source = str(source or "")
        self.spec_aliases = {str(k).strip(): str(v).strip()
                             for k, v in dict(spec_aliases or {}).items()}
        self._spec_map = _resolve_spec_chains(self.spec_aliases)
        #: 当前名字 → 登记（旧）名字；仅用于「按登记表判断类别/归属」，不用于证据文本。
        self._reverse: dict[str, str] = {}
        for old, new in self._spec_map.items():
            self._reverse.setdefault(new, old)

        raw: dict[tuple[str, str], list[tuple[str, str]]] = {}
        for entry in requirement_aliases or []:
            source_spec, source_req, target_spec, target_req = (str(x).strip() for x in entry)
            key = (source_spec, source_req)
            target = (self._spec_map.get(target_spec, target_spec), target_req)
            if target in raw.setdefault(key, []):
                raise MigrationError(f"requirement_aliases 重复登记同一来源与目标：{list(key)!r}")
            raw[key].append(target)
        self._requirement_map = raw
        self._normalized_requirement_map: dict[tuple[str, str], list[tuple[str, str]]] = {}
        for (spec, req), targets in raw.items():
            bucket = self._normalized_requirement_map.setdefault((self.spec(spec), req), [])
            for target in targets:
                if target not in bucket:
                    bucket.append(target)

    # ---- 前向：旧名字 → 当前名字 --------------------------------------- #
    def spec(self, name: Any) -> Any:
        """规格名归一；未登记或非字符串原样返回（调用方照旧判失败）。"""
        if not isinstance(name, str):
            return name
        return self._spec_map.get(name, name)

    def is_spec_alias(self, name: Any) -> bool:
        return isinstance(name, str) and name in self._spec_map

    def has_requirement_alias(self, spec: Any, requirement: Any) -> bool:
        if not isinstance(spec, str) or not isinstance(requirement, str):
            return False
        return (spec, requirement) in self._requirement_map

    def requirement(self, spec: Any, requirement: Any) -> tuple[Any, Any]:
        """返回首个登记落点；覆盖和来源校验使用 ``pairs()`` 保留一对多迁移。"""
        return self.targets(spec, requirement)[0]

    def targets(self, spec: Any, requirement: Any) -> list[tuple[Any, Any]]:
        """返回全部明确登记的落点；兼容只先迁了规格名的历史来源。"""
        if not isinstance(spec, str) or not isinstance(requirement, str):
            return [(spec, requirement)]
        direct = self._requirement_map.get((spec, requirement))
        if direct is not None:
            return list(direct)
        mapped = self.spec(spec)
        chained = self._normalized_requirement_map.get((mapped, requirement))
        if chained is not None:
            return list(chained)
        return [(mapped, requirement)]

    def pairs(self, spec: Any, requirements: Iterable[Any]) -> list[tuple[Any, Any]]:
        """把 ``(spec, requirement)`` 列表整体归一，并按归一结果去重（保序）。

        「合并后同一个 SPEC」的重复来源（例如 ``backend--security`` 与 ``backend--user``
        都指向同一条 Requirement）在这里合成一条，避免覆盖核验被算成两个不同来源。
        """
        out: list[tuple[Any, Any]] = []
        for requirement in requirements or []:
            for pair in self.targets(spec, requirement):
                if pair not in out:
                    out.append(pair)
        return out

    # ---- 反向：当前名字 → 登记表里的名字（仅用于成员/类别判断） --------- #
    def registry_name(self, name: Any) -> Any:
        """当前名 → 登记（旧）名。调用方必须先用真实登记表名短路，避免目标名歧义。"""
        if not isinstance(name, str):
            return name
        return self._reverse.get(name, name)

    # ---- 报告 ----------------------------------------------------------- #
    def spec_pairs(self) -> list[str]:
        return [f"{old} → {new}" for old, new in sorted(self._spec_map.items())]

    def requirement_pairs(self) -> list[str]:
        return [f"{spec}／{req} → {target[0]}／{target[1]}"
                for (spec, req), targets in sorted(self._requirement_map.items())
                for target in targets]

    def is_empty(self) -> bool:
        return not self._spec_map and not self._requirement_map

    def summary(self) -> dict[str, Any]:
        return {"source": self.source,
                "spec_aliases": len(self._spec_map),
                "requirement_aliases": sum(len(targets) for targets in self._requirement_map.values()),
                "spec_pairs": self.spec_pairs(),
                "requirement_pairs": self.requirement_pairs(),
                "scope": "仅离线历史兼容（旧 draft / 冻结基线 / 已写下的反链）；不代替实时回读"}


#: 没有映射时的空实例：所有归一都是恒等（未登记名字照旧失败）。
EMPTY = SpecMigrations(source="（未登记任何迁移映射）")


def parse_migrations(raw: Any, source: str = "") -> SpecMigrations:
    """校验并解析映射对象；结构不合法直接抛 :class:`MigrationError`。"""
    if not isinstance(raw, dict):
        raise MigrationError(f"映射顶层必须是 JSON 对象，实际 {type(raw).__name__}")
    version = raw.get("schema_version")
    if version != MIGRATIONS_SCHEMA_VERSION:
        raise MigrationError(
            f"schema_version 必须是 {MIGRATIONS_SCHEMA_VERSION}，实际 {version!r}")

    aliases = raw.get("spec_aliases")
    if aliases is None:
        aliases = {}
    if not isinstance(aliases, dict):
        raise MigrationError("spec_aliases 必须是对象（旧规格名 → 新规格名）")
    for old, new in aliases.items():
        if not isinstance(old, str) or not old.strip():
            raise MigrationError(f"spec_aliases 的旧规格名非法：{old!r}")
        if not isinstance(new, str) or not new.strip():
            raise MigrationError(f"spec_aliases[{old!r}] 的新规格名非法：{new!r}")

    entries = raw.get("requirement_aliases")
    if entries is None:
        entries = []
    if not isinstance(entries, list):
        raise MigrationError("requirement_aliases 必须是数组")
    pairs: list[tuple[str, str, str, str]] = []
    for index, entry in enumerate(entries):
        if not isinstance(entry, dict):
            raise MigrationError(f"requirement_aliases[{index}] 不是对象：{entry!r}")
        values: list[str] = []
        for field in _REQUIREMENT_FIELDS:
            value = entry.get(field)
            if not isinstance(value, str) or not value.strip():
                raise MigrationError(
                    f"requirement_aliases[{index}].{field} 必须是非空字符串：{value!r}")
            values.append(value.strip())
        pairs.append((values[0], values[1], values[2], values[3]))
    return SpecMigrations(aliases, pairs, source=source)


def load_or_report(path: Optional[Path | str] = None) -> tuple[SpecMigrations, list[str]]:
    """读取映射：返回 ``(映射, 问题列表)``。

    文件不存在 → 空映射 + 无问题（「没有登记」与「登记坏了」必须区分开）。
    文件存在但读不了/结构非法 → 空映射 + 问题（调用方须如实报告，不能静默当没登记）。
    """
    target = Path(path) if path else default_path()
    if not target.is_file():
        return SpecMigrations(source=f"{target}（未提供）"), []
    try:
        raw = json.loads(target.read_text(encoding="utf-8"))
    except (OSError, ValueError) as exc:
        return SpecMigrations(source=str(target)), [f"迁移映射无法读取：{target}（{exc}）"]
    try:
        return parse_migrations(raw, source=str(target)), []
    except MigrationError as exc:
        return SpecMigrations(source=str(target)), [f"迁移映射结构非法：{target}（{exc}）"]


def load_migrations(path: Optional[Path | str] = None) -> SpecMigrations:
    """只取映射（问题被丢弃）；需要如实报告时用 :func:`load_or_report`。"""
    return load_or_report(path)[0]
