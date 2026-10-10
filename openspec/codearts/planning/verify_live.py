"""只读验收两个规划、既有层级和12个Epic日期；仅写本地验收证据。"""
import json
import sys
from datetime import datetime, timezone
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE / "api"))
import plan_tool as plan


def main():
    checkpoint = json.loads((HERE / "api/remote-plans.json").read_text(encoding="utf-8"))
    expected = plan.load_expected_tree()
    schedule = plan.load_schedule()
    client = plan.cr.HcloudClient()
    failures, plans, dates = [], [], []
    all_items = client.list_issues(plan.PROJECT_ID)
    by_id = {plan.cr.issue_id_of(item): item for item in all_items}
    if set(by_id) != set(expected["all_ids"]):
        failures.append("项目工作项ID集合与原有205项不一致")
    parent_of = {child: parent for parent, children in expected["features_by_epic"].items()
                 for child in children}
    parent_of.update({child: parent for parent, children in expected["stories_by_feature"].items()
                      for child in children})
    for issue_id, parent_id in parent_of.items():
        item = by_id.get(issue_id, {})
        if plan.cr.nested_id_of(item, "parent_issue") != parent_id:
            failures.append(f"{issue_id}: 父子层级发生变化")
        if item.get("begin_time") or item.get("end_time"):
            failures.append(f"{issue_id}: Feature/Story 被设置日期")
    for key in ("plan.mind", "plan.gantt"):
        entry = checkpoint["items"][key]
        info = plan.plan_object_of(plan.plan_info(client, plan.PROJECT_ID, entry["plan_id"]))
        ids = sorted({plan.node_issue_id(node) for node in plan.list_issues_in_plan(
            client, plan.PROJECT_ID, entry["plan_id"])})
        ok = bool(info and info.get("name") == entry["name"]
                  and info.get("type") == entry["type"]
                  and info.get("project_id") == plan.PROJECT_ID
                  and ids == expected["epic_ids"])
        plans.append({"name": entry["name"], "plan_id": entry["plan_id"],
                      "type": entry["type"], "epic_ids": ids, "ok": ok})
        if not ok:
            failures.append(f"{key}: 规划身份或Epic关联不匹配")
    for issue_id in expected["epic_ids"]:
        item = client.show_issue(plan.PROJECT_ID, issue_id)
        entry = checkpoint["items"][f"dates.epic.{issue_id}"]
        target = schedule["dates"][issue_id]
        unchanged = {k: v for k, v in item.items()
                     if k not in {"begin_time", "end_time", "updated_time"}}
        ok = (item.get("begin_time") == target["start_date"]
              and item.get("end_time") == target["end_date"]
              and unchanged == entry["before_non_date"])
        dates.append({"issue_id": issue_id, "begin_time": item.get("begin_time"),
                      "end_time": item.get("end_time"), "other_fields_unchanged":
                      unchanged == entry["before_non_date"], "ok": ok})
        if not ok:
            failures.append(f"{issue_id}: 日期不匹配或其他字段发生变化")
    report = {"checked_at": datetime.now(timezone.utc).isoformat(),
              "project_id": plan.PROJECT_ID, "read_only": True,
              "work_items": len(by_id), "plans": plans, "epic_dates": dates,
              "failures": failures, "ok": not failures}
    (HERE / "live-acceptance.json").write_text(
        json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({"ok": report["ok"], "plans": len(plans),
                      "epic_dates": len(dates), "failures": failures}, ensure_ascii=False))
    return int(bool(failures))


if __name__ == "__main__":
    raise SystemExit(main())
