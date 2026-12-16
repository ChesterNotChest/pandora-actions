"""Rebuild the deterministic synthetic baseline for module A (auth/tasks).

Only runs against an empty, fully migrated database. The synthetic password is
read from PERF_PASSWORD so it is never written to captures or manifests.
"""
from __future__ import annotations

import argparse
import datetime as dt
import json
import os
from pathlib import Path

import bcrypt
import pymysql

DAY = dt.datetime.now(dt.timezone(dt.timedelta(hours=8))).date()
START = dt.datetime.combine(DAY, dt.time(1))
END = START + dt.timedelta(hours=2)
CREATED = dt.datetime(2026, 1, 1)

HISTORY = (20, 100, 500)
UNREAD = (5, 20, 100)
USER_COUNT = 200


def iso(value: dt.datetime) -> str:
    value = value.replace(tzinfo=dt.timezone(dt.timedelta(hours=8)))
    return value.astimezone(dt.timezone.utc).strftime("%Y-%m-%dT%H:%M:%S.") + \
        f"{value.microsecond // 1000:03d}Z"


def task_order(task):
    return (0 if task["status"] == "IN_PROGRESS" else 1,
            task["effective_end"], -task["created"].timestamp(), task["id"])


def build_manifest(user_count=USER_COUNT):
    tasks = []
    for i in range(user_count):
        uid, dept = i + 1, i // 10 + 1
        for j in range(60):
            tid = 60 * i + j + 1
            shift = dt.timedelta(days=0 if j < 24 else 90)
            tasks.append(dict(id=tid, creator=uid, dept=dept, j=j,
                              name=f"{'PERFMATCH' if j >= 30 else 'work'}-{tid}",
                              status="IN_PROGRESS", effective_end=END + shift,
                              created=CREATED))
    by_id = {t["id"]: t for t in tasks}
    month = DAY.replace(day=1)
    next_month = (month + dt.timedelta(days=32)).replace(day=1)
    range_start = dt.datetime.combine(month, dt.time()) - dt.timedelta(hours=8)
    range_end = dt.datetime.combine(next_month, dt.time()) - dt.timedelta(hours=8, milliseconds=1)
    accounts = {}
    for i in range(user_count):
        uid, dept = i + 1, i // 10 + 1
        head = i % 10 == 0
        visible = [t for t in tasks if (t["dept"] == dept if head else t["creator"] == uid)]
        default = sorted(visible, key=task_order)
        own = [t for t in tasks if t["creator"] == uid]
        filtered = sorted([t for t in own if "PERFMATCH" in t["name"]], key=task_order)
        page = 29 if head else 2
        deep = default[page * 20:(page + 1) * 20]
        calendar = sorted([t for t in own if t["j"] < 24], key=task_order)
        accounts[str(uid)] = dict(
            role="head" if head else "employee", bucket=i % 3, department=dept,
            default_ids=[t["id"] for t in default],
            filter_ids=[t["id"] for t in filtered],
            deep_page=page, deep_ids=[t["id"] for t in deep],
            calendar_ids=[t["id"] for t in calendar],
            calendar_task_id=calendar[0]["id"],
        )
    departments = (user_count + 9) // 10
    notification_total = sum(HISTORY[i % 3] for i in range(user_count))
    counts = dict(department=departments, team=departments * 2, app_user=user_count,
                  auth_session=0, journal=user_count, task=user_count * 60,
                  task_user=user_count * 60,
                  notification=notification_total, notification_user=notification_total)
    return dict(day=str(DAY), start_iso=iso(START), end_iso=iso(END),
                month_start=iso(range_start), month_end=iso(range_end),
                page_size=20, user_count=user_count, counts=counts,
                last_notification_id=notification_total, accounts=accounts)


def seed(host, port, user, password, database, password_hash, out_dir: Path,
         user_count=USER_COUNT):
    manifest = build_manifest(user_count)
    departments = manifest["counts"]["department"]
    conn = pymysql.connect(host=host, port=port, user=user, password=password,
                           database=database, charset="utf8mb4", autocommit=False)
    try:
        q = conn.cursor()
        q.execute("select count(*) from app_user")
        if q.fetchone()[0]:
            raise RuntimeError("Expected empty migrated database")
        for d in range(1, departments + 1):
            q.execute("insert into department(dept_name) values (%s)", (f"D{d}",))
            for t in range(2):
                q.execute("insert into team(team_name,dept_id) values (%s,%s)", (f"T{d}-{t}", d))
        tasks, members, comments, events, inbox = [], [], [], [], []
        for i in range(user_count):
            uid, dept = i + 1, i // 10 + 1
            head = i % 10 == 0
            q.execute("""insert into app_user(user_id,username,password_hash,real_name,position_name,
                       phone,email,department_id,team_id) values (%s,%s,%s,%s,%s,%s,%s,%s,%s)""",
                      (uid, f"perf{uid}", password_hash, f"U{uid}", "部门老总" if head else "员工",
                       f"1380000{uid:04}", f"u{uid}@example.test", dept, None if head else dept * 2 - i % 2))
            if head:
                q.execute("update department set leader_id=%s where dept_id=%s", (uid, dept))
            q.execute("insert into journal(content,creator_id,business_date) values ('prior',%s,%s)",
                      (uid, DAY - dt.timedelta(days=1)))
            journal = q.lastrowid
            for j in range(60):
                tid = 60 * i + j + 1
                shift = dt.timedelta(days=0 if j < 24 else 90)
                tasks.append((tid, f"{'PERFMATCH' if j >= 30 else 'work'}-{tid}", uid, dept,
                              uid, START + shift, END + shift, END + shift, CREATED))
                members.append((tid, uid))
            for j in range(HISTORY[i % 3]):
                eid = len(events) + 1
                when = START - dt.timedelta(seconds=86400 + j)
                is_task = j % 2 == 0
                actor = uid + 1 if head else dept * 10 - 9
                if not is_task:
                    comments.append((eid, journal, actor, when))
                events.append((eid, "TASK_CONTENT_UPDATED" if is_task else "JOURNAL_COMMENT_CREATED",
                               i * 60 + 1 if is_task else journal, "TASK" if is_task else "JOURNAL",
                               when, actor, eid, None if is_task else eid, when))
                inbox.append((eid, uid, when, None if j < UNREAD[i % 3] else when))
        q.executemany("""insert into task(id,name,creator_id,department_id,responsible_user_id,
                     start_time,end_time,effective_end_time,status,all_day,detail,created_time)
                     values (%s,%s,%s,%s,%s,%s,%s,%s,'IN_PROGRESS',0,'fixture',%s)""", tasks)
        q.executemany("insert into task_user(task_id,user_id) values (%s,%s)", members)
        q.executemany("""insert into comment(comment_id,comment,target_type,target_id,creator_id,created_at)
                      values (%s,'fixture','JOURNAL',%s,%s,%s)""", comments)
        q.executemany("""insert into notification(id,event_type,target_id,target_type,occurred_at,actor_id,
                     actor_name_snapshot,title,body_summary,target_name_snapshot,task_revision,
                     comment_id,resolution_state,created_at)
                     values (%s,%s,%s,%s,%s,%s,'actor','title','summary','target',%s,%s,'NOT_REQUIRED',%s)""", events)
        q.executemany("""insert into notification_user(notification_id,user_id,delivered_at,read_at)
                      values (%s,%s,%s,%s)""", inbox)
        baseline = dict(day=str(DAY), department=departments, team=departments * 2,
                        app_user=user_count, auth_session=0, journal=user_count,
                        task=user_count * 60, task_user=user_count * 60,
                        comment=len(comments), notification=len(events),
                        notification_user=len(inbox), history=list(HISTORY),
                        unread=list(UNREAD))
        for table, expected in [("department", departments), ("team", departments * 2),
                                ("app_user", user_count), ("auth_session", 0),
                                ("journal", user_count), ("task", user_count * 60),
                                ("task_user", user_count * 60),
                                ("notification", len(events)), ("notification_user", len(inbox))]:
            q.execute(f"select count(*) from {table}")
            count = q.fetchone()[0]
            if count != expected:
                raise RuntimeError(f"{table}: expected {expected}, got {count}")
        q.execute("select version()")
        baseline["mysql"] = q.fetchone()[0]
        conn.commit()
    finally:
        conn.close()
    out_dir.mkdir(parents=True, exist_ok=True)
    (out_dir / "baseline.json").write_text(json.dumps(baseline, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    (out_dir / "manifest.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    return manifest


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--out-dir", type=Path, required=True)
    args = parser.parse_args()
    password = os.environ.get("PERF_PASSWORD")
    if not password:
        raise SystemExit("PERF_PASSWORD must be configured")
    hashed = bcrypt.hashpw(password.encode(), bcrypt.gensalt(12, prefix=b"2a"))
    seed(os.environ.get("DB_HOST", "127.0.0.1"), int(os.environ.get("DB_PORT", "3306")),
         os.environ["DB_USER"], os.environ["DB_PASSWORD"], os.environ["DB_NAME"],
         hashed, args.out_dir)


if __name__ == "__main__":
    main()
