"""Locust sessions on the shared loopback. No URL or credential inputs."""
from locust import HttpUser
from locust.env import Environment
import csv
import json
import socket
import sys
import time
from contextlib import contextmanager

import gevent
import pymysql
from fixture import DAY, START, END, HISTORY, UNREAD, seed
import datetime as dt
import os


def iso(t):
    return t.isoformat(timespec="milliseconds") + "Z"


month = DAY.replace(day=1)
next_month = (month + dt.timedelta(days=32)).replace(day=1)
calendar = dict(page=0, size=100, associatedOnly="true",
                status=["IN_PROGRESS", "TO_BE_CLOSED", "CLOSED"],
                rangeStart=iso(dt.datetime.combine(month, dt.time()) - dt.timedelta(hours=8)),
                rangeEnd=iso(dt.datetime.combine(next_month, dt.time()) - dt.timedelta(hours=8, milliseconds=1)))
inbox = dict(page=0, size=20, filter="ALL", category="ALL")


def ms():
    return time.time_ns() // 1000000


class Office(HttpUser):
    host = "http://127.0.0.1:8080/api"

    def __init__(self, environment, index):
        super().__init__(environment)
        self.client.trust_env = False
        self.index = index
        self.uid = index + 1
        self.role = "head" if index % 10 == 0 else "employee"
        self.tags = {}

    def hit(self, label, path, method="GET", params=None, body=None, mode=None, check=None):
        key = (path, json.dumps(params, sort_keys=True))
        old = self.tags.get(key)
        conditional = mode in ("stable", "changed", "recomputed")
        headers = {"If-None-Match": old} if conditional else {}
        start = ms()
        with self.client.request(method, path, name=label, params=params, json=body, headers=headers,
                                 timeout=30, allow_redirects=False, catch_response=True) as r:
            elapsed = round(r.request_meta["response_time"], 3)
            code = r.status_code
            tag = r.headers.get("ETag")
            error = ""
            data = None
            try:
                if not code:
                    error = "timeout" if "timeout" in str(r.error).lower() else "transport"
                elif code not in (200, 304):
                    error = f"http-{code}"
                elif code == 304:
                    assert conditional and old and tag == old and not r.content
                    if mode == "changed":
                        assert self.index != (1 if path == "/tasks" else 0)
                else:
                    payload = r.json()
                    if payload["success"] is not True:
                        error = "business-" + payload["error"]["code"]
                    else:
                        data = payload["data"]
                        assert mode not in ("stable", "recomputed")
                        if mode:
                            assert tag and (not conditional or old and old != tag)
                            self.tags[key] = tag
                        if check:
                            assert check(data)
            except (ValueError, KeyError, TypeError, AssertionError):
                error = "assertion"
            if error:
                r.failure(error)
                print(phase, label, self.index, code, error, flush=True)
            else:
                r.success()
            samples.writerow([phase, start, elapsed, label, self.role, self.index, HISTORY[self.index % 3],
                              path, params.get("page", "") if params else "", mode or "ordinary", code, error])
            return data if not error else None

    def login(self):
        data = self.hit("login", "/auth/login", "POST",
                        body=dict(username=f"perf{self.uid}", password=password), check=lambda d: d["token"])
        if data:
            self.client.headers["Authorization"] = "Bearer " + data["token"]

    def probe(self):
        self.hit("auth-me-probe", "/auth/me",
                 check=lambda d: d["user"]["userId"] == self.uid and d["user"]["username"] == f"perf{self.uid}")

    def poll(self, mode):
        self.hit("task-calendar-"+mode, "/tasks", params=calendar, mode=mode,
                 check=lambda d: d["last"] and d["total"] == (23 if mode == "changed" and self.index == 1 else 24)
                 and all(item["id"] != 61 for item in d["items"] if mode == "changed"))

    def notify(self, mode):
        if mode == "stable" and self.seen != Office.writes:
            mode = "recomputed"
        self.seen = Office.writes
        self.hit("notifications-"+mode, "/notifications", params=inbox, mode=mode,
                 check=lambda d: d["total"] == HISTORY[self.index % 3] + (mode == "changed" and self.index == 0)
                 and (mode != "changed" or self.index != 0 or d["items"][0]["id"] > 10040))

    def browse(self, n):
        label = ("default", "filter", "deep")[n % 3]
        total = 600 if self.role == "head" else 60
        params = dict(page=0, size=20)
        if label == "filter":
            params.update(keyword="PERFMATCH", mineOnly="true")
            total = 30
        if label == "deep":
            params["page"] = total // 20 - 1
        self.hit("task-"+label, "/tasks", params=params,
                 check=lambda d: d["total"] == total and d["page"] == params["page"]
                 and len(d["items"]) == 20 and d["last"] == (label == "deep"))

    def first(self):
        self.poll("full")
        self.notify("full")
        self.hit("unread", "/notifications/unread-count",
                 check=lambda d: d["unreadCount"] == UNREAD[self.index % 3])
        for n in range(3):
            self.browse(n)

    def write(self):
        self.hit("journal-create", "/journals/daily", "PUT",
                 body=dict(creatorId=self.uid, date=str(DAY), content="runtime"),
                 check=lambda d: d["saved"] and d["journal"]["content"] == "runtime")
        Office.writes += 1

    def readback(self):
        self.hit("journal-probe", "/journals", params=dict(creatorId=self.uid, start=str(DAY), end=str(DAY)),
                 check=lambda d: d["total"] == 1 and d["items"][0]["content"] == "runtime")

    def mix(self, start, duration, count, writing):
        # Deterministic offsets keep the same cadence in the 10-VU recovery window.
        offset = (self.index + 0.5) / count
        events = []
        for tick in range(0, duration, 15):
            events.append((tick + offset*15, self.poll, "stable"))
        for tick in range(0, duration, 60):
            events.append((tick + offset*60, self.notify, "stable"))
            events.append((tick + (offset+0.25) % 1*60, self.browse, tick//60+self.index))
        if writing:
            events.append((duration*offset+0.5, self.write, None))
        for at, operation, arg in sorted(events, key=lambda e: e[0]):
            gevent.sleep(max(0, start+at-time.monotonic()))
            operation() if arg is None else operation(arg)


def run(group, fn, *args):
    gevent.joinall([gevent.spawn(fn, user, *args) for user in group], raise_error=True)


def mark(name):
    control.sendall((name+"\n").encode())
    stamp = int(channel.readline())
    assert abs(stamp-ms()) < 1000, "Clock mismatch"


def reads():
    db.execute("""select object_name,count_fetch from performance_schema.table_io_waits_summary_by_table
                  where object_schema='runtime_test' and object_name in ('task','notification')""")
    return dict(db.fetchall())


@contextmanager
def window(name, group, duration=0):
    global phase
    phase = name
    db.execute("select scope,revision from conditional_read_revision order by scope")
    before = dict(db.fetchall())
    old = reads()
    mark(name)
    start = ms()
    origin = time.monotonic()
    print(start, name, len(group), flush=True)
    yield origin
    gevent.sleep(max(0, origin+duration-time.monotonic()))
    end = ms()
    mark("end")
    db.execute("select scope,revision from conditional_read_revision order by scope")
    after = dict(db.fetchall())
    new = reads()
    windows.writerow([name, len(group), start, end, *[after[k]-before[k] for k in sorted(before)],
                      *[new[k]-old[k] if k in old and k in new else "N/A" for k in ("task","notification")]])
    if name in ("warm", "recovery", "stable"):
        assert before == after, "Shared revision changed inside stable group"
    if name == "mixed":
        assert after["notifications"]-before["notifications"] == len(group)
        assert all(before[k] == after[k] for k in ("tasks", "authorization"))


def exercise(vu):
    Office.writes = 0
    users = [Office(env, i) for i in range(vu)]
    for n in range(1, 6 if vu >= 10 else 2):
        with window(f"login-{n}", users):
            run(users, Office.login)
        with window(f"probe-{n}", users):
            run(users, Office.probe)
    with window("cold", users):
        run(users, Office.first)
    with window("stable", users):
        run(users, Office.poll, "stable")
        run(users, Office.notify, "stable")
    for name, duration in [("warm", 60), ("mixed", 600), ("recovery", 180)]:
        if name == "recovery" and vu != 50:
            continue
        group = users[:10] if name == "recovery" else users
        if vu < 10:
            duration = 60
        with window(name, group, duration) as start:
            run(group, Office.mix, start, duration, len(group), name == "mixed")
    with window("readback", users):
        run(users, Office.readback)
    with window("mutation", [users[1]]):
        users[1].hit("edit", "/tasks/61", "PUT",
                     body=dict(name="changed", detail="fixture", startTime=iso(START), endTime=iso(END)))
    with window("invalidated", users):
        run(users, Office.poll, "changed")
        run(users, Office.notify, "changed")


if __name__ == "__main__":
    env = Environment(user_classes=[Office])
    password = seed()
    with socket.create_connection(("127.0.0.1", 9191), timeout=30) as control, \
            control.makefile("rb") as channel, \
            pymysql.connect(host="127.0.0.1", user="fixture", database="runtime_test",
                            password=os.environ["DB_PASSWORD"], autocommit=True) as conn, \
            open("/out/samples.csv", "w", buffering=1, newline="") as log, \
            open("/out/windows.csv", "w", buffering=1, newline="") as phases:
        db = conn.cursor()
        samples = csv.writer(log, lineterminator="\n")
        windows = csv.writer(phases, lineterminator="\n")
        samples.writerow("window utc_ms elapsed_ms label role user bucket path page mode status error".split())
        windows.writerow("window vu start end authorization notifications tasks task_fetch notification_fetch".split())
        exercise(int(sys.argv[1]))
