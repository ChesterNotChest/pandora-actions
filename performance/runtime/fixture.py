"""Rebuild deterministic synthetic data only in a fresh compose database."""
import datetime as dt
import json
import os
import secrets

import bcrypt
import pymysql

DAY = dt.datetime.now(dt.timezone(dt.timedelta(hours=8))).date()
START = dt.datetime.combine(DAY, dt.time(1))
END = START + dt.timedelta(hours=2)
HISTORY = (20, 100, 500)
UNREAD = (5, 20, 100)
USER_COUNT = int(os.environ.get("PERF_USER_COUNT", "200"))


def iso(value):
    value = value.replace(tzinfo=dt.timezone(dt.timedelta(hours=8)))
    return value.astimezone(dt.timezone.utc).strftime("%Y-%m-%dT%H:%M:%S.") + \
        f"{value.microsecond // 1000:03d}Z"


def build_manifest(user_count=USER_COUNT):
    departments = (user_count + 9) // 10
    notification_total = sum(HISTORY[i % 3] for i in range(user_count))
    comment_total = sum(HISTORY[i % 3] // 2 for i in range(user_count))
    counts = dict(department=departments, team=departments * 2,
                  app_user=user_count, auth_session=0, comment=comment_total,
                  journal=user_count, task=user_count * 60,
                  task_user=user_count * 60, notification=notification_total,
                  notification_user=notification_total)
    month = DAY.replace(day=1)
    next_month = (month + dt.timedelta(days=32)).replace(day=1)
    return dict(
        day=str(DAY), start_iso=iso(START), end_iso=iso(END),
        month_start=iso(dt.datetime.combine(month, dt.time()) - dt.timedelta(hours=8)),
        month_end=iso(dt.datetime.combine(next_month, dt.time()) - dt.timedelta(hours=8, milliseconds=1)),
        page_size=20, user_count=user_count, counts=counts,
        last_notification_id=notification_total, history=list(HISTORY), unread=list(UNREAD),
    )


def seed():
    password = secrets.token_urlsafe(20)
    hashed = bcrypt.hashpw(password.encode(), bcrypt.gensalt(12, prefix=b"2a"))
    user_count = USER_COUNT
    manifest = build_manifest(user_count)
    departments = manifest["counts"]["department"]
    with pymysql.connect(host="127.0.0.1", user="fixture", database="runtime_test",
                         password=os.environ["DB_PASSWORD"]) as db:
        q = db.cursor()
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
                      (uid, f"perf{uid}", hashed, f"U{uid}", "部门老总" if head else "员工",
                       f"1380000{uid:04}", f"u{uid}@example.test", dept, None if head else dept*2-i%2))
            if head:
                q.execute("update department set leader_id=%s where dept_id=%s", (uid, dept))
            q.execute("insert into journal(content,creator_id,business_date) values ('prior',%s,%s)",
                      (uid, DAY - dt.timedelta(days=1)))
            journal = q.lastrowid
            for j in range(60):
                tid = 60*i+j+1
                shift = dt.timedelta(days=0 if j < 24 else 90)
                tasks.append((tid, f"{'PERFMATCH' if j>=30 else 'work'}-{tid}", uid, dept,
                              uid, START+shift, END+shift, END+shift))
                members.append((tid, uid))
            for j in range(HISTORY[i % 3]):
                eid = len(events)+1
                when = START - dt.timedelta(seconds=86400+j)
                task = j % 2 == 0
                actor = uid + 1 if head else dept*10-9
                if not task:
                    comments.append((eid, journal, actor, when))
                events.append((eid, "TASK_CONTENT_UPDATED" if task else "JOURNAL_COMMENT_CREATED",
                               i*60+1 if task else journal, "TASK" if task else "JOURNAL",
                               when, actor, eid, None if task else eid, when))
                inbox.append((eid, uid, when, None if j < UNREAD[i % 3] else when))
        q.executemany("""insert into task(id,name,creator_id,department_id,responsible_user_id,
                     start_time,end_time,effective_end_time,status,all_day,detail,created_time)
                     values (%s,%s,%s,%s,%s,%s,%s,%s,'IN_PROGRESS',0,'fixture',now(3))""", tasks)
        q.executemany("insert into task_user(task_id,user_id) values (%s,%s)", members)
        q.executemany("""insert into comment(comment_id,comment,target_type,target_id,creator_id,created_at)
                      values (%s,'fixture','JOURNAL',%s,%s,%s)""", comments)
        q.executemany("""insert into notification(id,event_type,target_id,target_type,occurred_at,actor_id,
                     actor_name_snapshot,title,body_summary,target_name_snapshot,task_revision,
                     comment_id,resolution_state,created_at)
                     values (%s,%s,%s,%s,%s,%s,'actor','title','summary','target',%s,%s,'NOT_REQUIRED',%s)""", events)
        q.executemany("""insert into notification_user(notification_id,user_id,delivered_at,read_at)
                      values (%s,%s,%s,%s)""", inbox)
        expected_counts = dict(manifest["counts"])
        expected_counts["comment"] = len(comments)
        expected_counts["notification"] = len(events)
        expected_counts["notification_user"] = len(inbox)
        with open("/out/baseline.txt", "w", encoding="utf-8") as out:
            print("day", DAY, file=out)
            for table, expected in expected_counts.items():
                q.execute(f"select count(*) from {table}")
                count = q.fetchone()[0]
                assert count == expected, table
                print(table, count, file=out)
            q.execute("select version(), unix_timestamp(now(3))")
            print("mysql", *q.fetchone(), file=out)
        manifest["counts"] = expected_counts
        manifest["last_notification_id"] = len(events)
        with open("/out/manifest.json", "w", encoding="utf-8") as out:
            json.dump(manifest, out, ensure_ascii=False, indent=2)
            out.write("\n")
        db.commit()
    return password
