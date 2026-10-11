"""只读验收两个规划、既有层级和 12 个 Epic 日期。

运行输入是**本地完整基线**（``.cache/codearts/planning/api/remote-plans.json``）与轻量清单
``openspec/codearts/manifest.json``（12/56/137/205 完整校验）；输出只写
``.cache/codearts/planning/live-acceptance.json``（已 gitignore）。

约定：
* 只读：只查规划/工作项，绝不写日期、不改任何字段；
* 缺证据就报错：基线缺失直接返回 2，不写任何"通过"证据；基线里缺具体条目算失败，不静默跳过；
* fresh clone 没有缓存时**不能**伪造已验证状态。
"""
import argparse
import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE / "api"))
import plan_tool as plan  # noqa: E402


def load_inputs(*, cache_dir=None, baseline_path=None, manifest_path=None) -> dict:
    """读取本地完整基线 + 期望树；任何缺证据都抛 PreconditionError（明确报错）。"""
    cache = Path(cache_dir) if cache_dir else plan.CACHE_DIR
    baseline = Path(baseline_path) if baseline_path else plan.REMOTE_PLANS
    if not baseline.exists():
        raise plan.cr.PreconditionError(
            f"缺少本地完整基线 {baseline}：fresh clone 没有缓存，无法验收，更不能标记为已验证；"
            "请在联网且有授权时先运行 ensure-plan/assoc/dates 生成基线")
    try:
        checkpoint = json.loads(baseline.read_text(encoding="utf-8"))
    except (OSError, ValueError) as exc:
        raise plan.cr.PreconditionError(f"基线无法读取：{baseline}（{exc}）") from exc
    if not isinstance(checkpoint, dict):
        raise plan.cr.PreconditionError(f"基线不是 JSON 对象：{baseline}")
    if checkpoint.get("project_id") not in (None, plan.PROJECT_ID):
        raise plan.cr.PreconditionError(
            f"基线属于项目 {checkpoint.get('project_id')}，不是 {plan.PROJECT_ID}")
    if not checkpoint.get("items"):
        raise plan.cr.PreconditionError(f"基线没有任何 items，缺日期/规划证据：{baseline}")
    expected = plan.load_expected_tree(manifest_path=manifest_path, require_full=True)
    return {"cache_dir": cache, "baseline_path": baseline, "checkpoint": checkpoint,
            "expected": expected}


def build_report(client, expected: dict, checkpoint: dict) -> dict:
    """只读回读并逐项核对；缺失的基线条目记为失败，绝不 KeyError。"""
    items = checkpoint.get("items") or {}
    failures: list[str] = []
    plans: list[dict] = []
    dates: list[dict] = []

    all_items = client.list_issues(plan.PROJECT_ID)
    by_id = {}
    for item in all_items:
        issue_id = plan.cr.issue_id_of(item)
        if issue_id is not None:
            by_id[issue_id] = item
    if set(by_id) != set(expected["all_ids"]):
        failures.append("项目工作项 ID 集合与原有 205 项不一致")

    parent_of = {child: parent for parent, children in expected["features_by_epic"].items()
                 for child in children}
    parent_of.update({child: parent for parent, children in expected["stories_by_feature"].items()
                      for child in children})
    for issue_id, parent_id in sorted(parent_of.items()):
        item = by_id.get(issue_id, {})
        if plan.cr.nested_id_of(item, "parent_issue") != parent_id:
            failures.append(f"{issue_id}: 父子层级发生变化")
        if item.get("begin_time") or item.get("end_time"):
            failures.append(f"{issue_id}: Feature/Story 被设置日期")

    for key in ("plan.mind", "plan.gantt"):
        entry = items.get(key) or {}
        plan_id = entry.get("plan_id")
        record = {"key": key, "name": entry.get("name"), "plan_id": plan_id,
                  "type": entry.get("type"), "epic_ids": [], "ok": False}
        if not plan_id:
            failures.append(f"{key}: 基线里没有 plan_id（缺证据）")
            plans.append(record)
            continue
        info = plan.plan_object_of(plan.plan_info(client, plan.PROJECT_ID, str(plan_id)))
        nodes = plan.list_issues_in_plan(client, plan.PROJECT_ID, str(plan_id))
        ids = sorted({plan.node_issue_id(node) for node in nodes
                      if plan.node_issue_id(node) is not None})
        record["epic_ids"] = ids
        record["ok"] = bool(info and info.get("name") == entry.get("name")
                            and info.get("type") == entry.get("type")
                            and info.get("project_id") == plan.PROJECT_ID
                            and ids == expected["epic_ids"])
        plans.append(record)
        if not record["ok"]:
            failures.append(f"{key}: 规划身份或 Epic 关联不匹配")

    schedule = plan.load_schedule()
    for issue_id in expected["epic_ids"]:
        item = client.show_issue(plan.PROJECT_ID, issue_id) or {}
        entry = items.get(f"dates.epic.{issue_id}") or {}
        target = schedule["dates"].get(issue_id) or {}
        baseline = plan._baseline_of(entry)
        if baseline is None:
            drift_note = f"基线缺 dates.epic.{issue_id}.before_non_date：无法判断非日期字段"
            other_ok = False
        else:
            drift = plan.diff_non_date_fields(baseline, item)
            drift_note = "" if not drift else f"非日期字段相对首次基线漂移：{drift}"
            other_ok = not drift
        date_ok = (plan._date_value(item.get("begin_time")) == target.get("start_date")
                   and plan._date_value(item.get("end_time")) == target.get("end_date"))
        ok = bool(date_ok and other_ok and target)
        dates.append({"issue_id": issue_id, "begin_time": item.get("begin_time"),
                      "end_time": item.get("end_time"), "expected_begin": target.get("start_date"),
                      "expected_end": target.get("end_date"),
                      "dates_match": date_ok, "other_fields_unchanged": other_ok,
                      "drift": drift_note, "ok": ok})
        if not target:
            failures.append(f"{issue_id}: 排期草稿没有该 Epic 的起止日期（缺证据）")
        if not date_ok:
            failures.append(f"{issue_id}: 日期与排期草稿不一致")
        if drift_note:
            failures.append(f"{issue_id}: {drift_note}")

    return {"checked_at": plan.cr._now(), "project_id": plan.PROJECT_ID, "read_only": True,
            "baseline_items": len(items),
            "source_revision": expected.get("source_revision"),
            "expected_tree_origin": expected.get("origin"),
            "work_items": len(by_id), "plans": plans, "epic_dates": dates,
            "failures": failures, "ok": not failures}


def main(argv=None) -> int:
    parser = argparse.ArgumentParser(description="只读验收两个规划、层级与 12 个 Epic 日期")
    parser.add_argument("--cache-dir", help="本地镜像目录（默认 .cache/codearts）")
    parser.add_argument("--baseline", help="本地完整基线 remote-plans.json 路径")
    parser.add_argument("--manifest", help="轻量清单 manifest.json 路径")
    args = parser.parse_args(argv)
    try:
        inputs = load_inputs(cache_dir=args.cache_dir, baseline_path=args.baseline,
                             manifest_path=args.manifest)
    except plan.cr.PreconditionError as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return 2
    client = plan.cr.HcloudClient()
    try:
        report = build_report(client, inputs["expected"], inputs["checkpoint"])
    except (plan.cr.HcloudError, plan.cr.PreconditionError) as exc:
        print(f"ERROR: 实时只读回读失败：{exc}", file=sys.stderr)
        return 2
    report["baseline"] = str(inputs["baseline_path"])
    output = inputs["cache_dir"] / "planning" / "live-acceptance.json"
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({"ok": report["ok"], "plans": len(report["plans"]),
                      "epic_dates": len(report["epic_dates"]), "failures": report["failures"],
                      "evidence": str(output)}, ensure_ascii=False))
    return 0 if report["ok"] else 3


if __name__ == "__main__":
    raise SystemExit(main())