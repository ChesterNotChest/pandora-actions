"""Window boundary markers and the traffic driver for one capture tier.

The request mix is not reimplemented here: performance/runtime/load.py now drives
the shared JMeter plan (load.jmx + load.groovy) and exposes per-request samples and
windows that facility B joins on. This module supplies the one thing that facility
does not need — the Performance Schema anchor.

At every window boundary it executes a uniquely aliased marker statement on its own
connection and records the UTC stamps around it. `events_statements_history_long`
stores that marker with `TIMER_START`/`TIMER_END` in picoseconds, so the pair maps
the server-relative timer onto the UTC window the traffic ran in. The marker runs
twice per edge: the disagreement between the repeats is the drift, and a boundary
whose markers are missing or untimed is reported as N/A instead of being guessed.
"""
import csv
import os
import sys
import time
from pathlib import Path

sys.path.insert(0, "/perf")

import pymysql                       # noqa: E402
import load                          # noqa: E402 - performance/runtime/load.py

OUT = "/out"
MARKER_PREFIX = "SELECT 1 AS perfdb_marker_"
REPEATS = 2


def utc_ms():
    return int(time.time() * 1000)


class Boundary:
    """Executes the marker SQL and reads its Performance Schema timers back."""

    def __init__(self, connection):
        self.db = connection
        with self.db.cursor() as q:
            q.execute("""SELECT THREAD_ID FROM performance_schema.threads
                          WHERE PROCESSLIST_ID = CONNECTION_ID()""")
            self.thread_id = q.fetchone()[0]
        self.sequence = 0
        self.pending = None
        self.rows = []

    def marker(self, window, edge):
        for _ in range(REPEATS):
            self.sequence += 1
            statement = f"{MARKER_PREFIX}{self.sequence}"
            with self.db.cursor() as q:
                start = utc_ms()
                q.execute(statement)
                end = utc_ms()
                q.execute("""SELECT EVENT_ID, TIMER_START, TIMER_END, TIMER_WAIT
                               FROM performance_schema.events_statements_history_long
                              WHERE THREAD_ID = %s AND SQL_TEXT LIKE %s
                              ORDER BY EVENT_ID DESC LIMIT 1""",
                          (self.thread_id, MARKER_PREFIX + "%"))
                found = q.fetchone()
            if found is None:
                self.rows.append([window, edge, self.sequence, start, end,
                                  self.thread_id, "", "", "", ""])
                continue
            self.rows.append([window, edge, self.sequence, start, end,
                              self.thread_id, *found])

    def __call__(self, name):
        if name == "end":
            window, self.pending = self.pending, None
            self.marker(window, "end")
        else:
            self.pending = name
            self.marker(name, "start")


def main(vu):
    boundary_db = pymysql.connect(host="127.0.0.1", user="collector", autocommit=True,
                                  password=os.environ["COLLECTOR_PASSWORD"])
    boundary = Boundary(boundary_db)
    password = load.seed()
    with pymysql.connect(host="127.0.0.1", user="fixture", database="runtime_test",
                         password=os.environ["DB_PASSWORD"], autocommit=True) as connection:
        load.configure(Path(OUT), connection.cursor(), boundary, password)
        try:
            load.exercise(vu)
        finally:
            with open(f"{OUT}/markers.csv", "w", encoding="utf-8", newline="\n") as out:
                writer = csv.writer(out, lineterminator="\n")
                writer.writerow("window edge seq t0_ms t1_ms thread_id event_id "
                                "timer_start timer_end timer_wait".split())
                writer.writerows(boundary.rows)
    boundary_db.close()


if __name__ == "__main__":
    main(int(sys.argv[1]))
