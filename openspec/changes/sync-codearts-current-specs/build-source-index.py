#!/usr/bin/env python3
"""Build a mechanical index of manifest sources and current specification scenarios."""
import hashlib
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
MANIFEST = ROOT / "openspec/codearts/manifest.json"
OUTPUT = Path(__file__).with_name("source-index.json")
BASELINE = Path(__file__).with_name("baseline-differences.json")


def canonical_text_bytes(path):
    """Hash versioned UTF-8 text with LF regardless of checkout line endings."""
    return path.read_text(encoding="utf-8").encode("utf-8")


manifest = json.loads(MANIFEST.read_text(encoding="utf-8"))
baseline_raw = canonical_text_bytes(BASELINE)
baseline = json.loads(baseline_raw)
baseline_ids = {item["id"] for item in baseline["items"]}
if len(baseline_ids) != baseline["manifest_count"]:
    raise ValueError("baseline IDs are not unique or the baseline is incomplete")
specs = {}
refs = {}
for path in sorted((ROOT / "openspec/specs").glob("*/spec.md")):
    raw = canonical_text_bytes(path)
    sections = re.split(r"(?m)^### Requirement:\s*", raw.decode("utf-8"))[1:]
    requirements = {}
    for section in sections:
        title, _, body = section.partition("\n")
        title = title.strip()
        if title in requirements:
            raise ValueError(f"duplicate requirement: {path} {title}")
        # A standalone level-1/2/3 section ends the requirement; only level-4
        # scenario headings belong to its body.
        body = re.split(r"(?m)^#{1,3}\s+", body, maxsplit=1)[0]
        requirements[title] = {
            "scenarios": re.findall(r"(?m)^#### Scenario:\s*(.+?)\s*$", body),
            "questions": sorted(set(re.findall(r"\bQ-\d+\b", body))),
        }
    specs[path.parent.name] = {"sha256": hashlib.sha256(raw).hexdigest(),
                               "requirements": requirements}

modules = {module["key"]: {"name": module["name"], "items": []}
           for module in manifest["modules"]}
for item in manifest["items"]:
    if item.get("retired"):
        continue
    sources = []
    for source in item.get("sources", []):
        for title in source.get("requirements", []):
            key = (source["spec"], title)
            requirement = specs.get(key[0], {}).get("requirements", {}).get(title)
            refs.setdefault(key, []).append(item["id"])
            sources.append({"spec": key[0], "requirement": title,
                            "scenarios": requirement["scenarios"] if requirement else None,
                            "questions": requirement["questions"] if requirement else None})
    modules[item["module"]]["items"].append({
        "id": item["id"], "name": item["name"], "tracker_id": item["tracker_id"],
        "parent_id": item["parent_id"], "in_prior_baseline": item["id"] in baseline_ids,
        "sources": sources})

unmapped = [{"spec": spec, "requirement": title}
            for spec, data in specs.items() for title in data["requirements"]
            if (spec, title) not in refs]
stale = [{"spec": spec, "requirement": title, "item_ids": ids}
         for (spec, title), ids in refs.items()
         if title not in specs.get(spec, {}).get("requirements", {})]
result = {
    "purpose": "清单来源与规格的机械索引；不代表语义复核、远端当前状态或历史写前证据。in_prior_baseline 只表示 ID 是否在更新前清单，不单独证明后续创建过程。问题编号仅提取 Requirement 正文和场景内的 Q-数字。",
    "hash_convention": "UTF-8 文本按 LF 换行计算 SHA256；与本地原始缓存的字节哈希不同。",
    "manifest_sha256": hashlib.sha256(canonical_text_bytes(MANIFEST)).hexdigest(),
    "baseline_index_sha256": hashlib.sha256(baseline_raw).hexdigest(),
    "spec_sha256": {key: value["sha256"] for key, value in specs.items()},
    "modules": modules,
    "unmapped_requirements": unmapped,
    "stale_source_titles": stale,
    "excluded_retired_ids": [item["id"] for item in manifest["items"] if item.get("retired")],
}
OUTPUT.write_text(json.dumps(result, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
print(f"wrote {OUTPUT}: {len(modules)} modules, {len(specs)} specs, "
      f"{len(unmapped)} unmapped, {len(stale)} stale")
