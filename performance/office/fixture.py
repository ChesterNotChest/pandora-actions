"""Office baseline: module A synthetic data plus one active founder, per-VU customers,
and an independent unread probe account for notification read checks.

Runs only on an empty, fully migrated database. PERF_PASSWORD is passed by the
caller; no plaintext password is written to manifests or captures.
"""
from __future__ import annotations

import datetime as dt
import json
import sys
from pathlib import Path

import pymysql

ROOT = Path(__file__).resolve().parents[2]
AUTH = ROOT / "performance" / "auth-tasks"
sys.path.insert(0, str(AUTH))
import fixture as auth_fixture  # noqa: E402

HISTORY = auth_fixture.HISTORY
UNREAD = auth_fixture.UNREAD


def derive_ids(user_count):
    return user_count + 1, user_count + 2


def seed(host, port, user, password, database, password_hash, out_dir: Path,
         user_count=auth_fixture.USER_COUNT):
    manifest = auth_fixture.seed(host, port, user, password, database, password_hash,
                                 out_dir, user_count)
    base_day = auth_fixture.DAY
    start = auth_fixture.START
    user_count = int(manifest.get("user_count", len(manifest["accounts"])))
    founder_id, read_probe_id = derive_ids(user_count)
    auth_baseline = json.loads((out_dir / "baseline.json").read_text(encoding="utf-8"))
    auth_notification_total = int(auth_baseline["notification"])
    auth_comment_total = int(auth_baseline["comment"])
    conn = pymysql.connect(host=host, port=port, user=user, password=password,
                           database=database, charset="utf8mb4", autocommit=False)
    try:
        q = conn.cursor()
        # One active founder, no department/team affiliation.
        q.execute("""insert into app_user(user_id,username,password_hash,real_name,position_name,
                   phone,email,department_id,team_id) values (%s,%s,%s,%s,'创始人',%s,%s,NULL,NULL)""",
                  (founder_id, f"perf{founder_id}", password_hash, f"U{founder_id}",
                   f"1380000{founder_id:04}", f"u{founder_id}@example.test"))
        # Independent unread probe account: 100 preloaded unread journal-comment notifications.
        q.execute("""insert into app_user(user_id,username,password_hash,real_name,position_name,
                   phone,email,department_id,team_id) values (%s,%s,%s,%s,'员工',%s,%s,1,1)""",
                  (read_probe_id, f"perf{read_probe_id}", password_hash, f"U{read_probe_id}",
                   f"1380000{read_probe_id:04}", f"u{read_probe_id}@example.test"))
        q.execute("insert into journal(content,creator_id,business_date) values ('probe',%s,%s)",
                  (read_probe_id, base_day - dt.timedelta(days=1)))
        probe_journal = q.lastrowid
        probe_events, probe_inbox, probe_comments = [], [], []
        probe_start = auth_notification_total + 1
        for j in range(100):
            eid = probe_start + j
            when = start - dt.timedelta(seconds=86400 + j)
            probe_comments.append((eid, "probe", "JOURNAL", probe_journal, 1, when))
            probe_events.append((eid, "JOURNAL_COMMENT_CREATED", probe_journal, "JOURNAL",
                                 when, 1, eid, eid, when))
            probe_inbox.append((eid, read_probe_id, when, None))
        q.executemany("""insert into comment(comment_id,comment,target_type,target_id,creator_id,created_at)
                      values (%s,%s,%s,%s,%s,%s)""", probe_comments)
        q.executemany("""insert into notification(id,event_type,target_id,target_type,occurred_at,actor_id,
                     actor_name_snapshot,title,body_summary,target_name_snapshot,task_revision,
                     comment_id,resolution_state,created_at)
                     values (%s,%s,%s,%s,%s,%s,'actor','title','summary','target',%s,%s,'NOT_REQUIRED',%s)""",
                      probe_events)
        q.executemany("insert into notification_user(notification_id,user_id,delivered_at,read_at) values (%s,%s,%s,%s)",
                      probe_inbox)
        # One customer per user, granted to the matching view-only employee/department-head account.
        customers = {}
        for uid in range(1, user_count + 1):
            name = f"C{uid}"
            # These fixture names are uppercase ASCII and sort in directory group C.
            directory_key = name.encode("ascii")
            q.execute("""insert into customer(id,name,customer_type,created_at,updated_at,
                         directory_group,directory_key)
                         values (%s,%s,'ENTERPRISE',now(3),now(3),%s,%s)""",
                      (uid, name, ord("C") - ord("A"), directory_key))
            customers[str(uid)] = uid
            q.execute("""insert into customer_user(customer_id,user_id,can_view_contact,can_view_address,
                         can_view_notes,can_view_membership,can_view_activity_participation_count,
                         can_view_no_win_count,granted_by,created_at,updated_at,revoke_at)
                         values (%s,%s,0,0,0,0,0,0,%s,now(3),now(3),NULL)""",
                      (uid, uid, founder_id))
        conn.commit()
        # Merge notification expectations into the manifest.
        cursor = 1
        for i in range(user_count):
            uid = i + 1
            bucket = i % 3
            count = HISTORY[bucket]
            ids = list(range(cursor, cursor + count))
            cursor += count
            acc = manifest["accounts"][str(uid)]
            acc["history"] = count
            acc["unread"] = UNREAD[bucket]
            acc["notification_ids"] = ids
            acc["unread_ids"] = ids[:UNREAD[bucket]]
            acc["customer_id"] = uid
        probe_ids = list(range(probe_start, probe_start + 100))
        manifest["accounts"][str(founder_id)] = dict(role="founder", bucket=0, history=0, unread=0,
                                                     notification_ids=[], unread_ids=[])
        manifest["accounts"][str(read_probe_id)] = dict(role="read-probe", bucket=1, history=100,
                                                        unread=100, notification_ids=probe_ids,
                                                        unread_ids=probe_ids)
        manifest["founder_id"] = founder_id
        manifest["read_probe_id"] = read_probe_id
        manifest["customers"] = customers
        manifest["expected_trigger_recipients"] = [founder_id]
        notification_total = auth_notification_total + 100
        comment_total = auth_comment_total + 100
        baseline = dict(day=str(base_day), department=manifest["counts"]["department"],
                        team=manifest["counts"]["team"], app_user=user_count + 2,
                        auth_session=0, journal=user_count + 1, task=user_count * 60,
                        task_user=user_count * 60, comment=comment_total,
                        notification=notification_total, notification_user=notification_total,
                        customer=user_count, customer_user=user_count, liaison=0,
                        history=list(HISTORY), unread=list(UNREAD),
                        founder_id=founder_id, read_probe_id=read_probe_id,
                        unread_probe=100)
        for table, expected in [("department", manifest["counts"]["department"]),
                                ("team", manifest["counts"]["team"]),
                                ("app_user", user_count + 2),
                                ("journal", user_count + 1),
                                ("task", user_count * 60),
                                ("task_user", user_count * 60),
                                ("notification", notification_total),
                                ("notification_user", notification_total),
                                ("customer", user_count),
                                ("customer_user", user_count), ("liaison", 0)]:
            q.execute(f"select count(*) from {table}")
            count = q.fetchone()[0]
            if count != expected:
                raise RuntimeError(f"{table}: expected {expected}, got {count}")
        q.execute("select version()")
        baseline["mysql"] = q.fetchone()[0]
    finally:
        conn.close()
    (out_dir / "baseline.json").write_text(json.dumps(baseline, ensure_ascii=False, indent=2) + "\n",
                                            encoding="utf-8")
    (out_dir / "manifest.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n",
                                            encoding="utf-8")
    return manifest
