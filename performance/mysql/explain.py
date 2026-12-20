"""Execution plans for the slowest SQL digests of one capture tier.

`tasks.md` 1.2 asks for the plan of the most expensive statements per tier. The
evidence stores the plan, not the statement: digest text keeps `?` placeholders, so
no literal from the fixture ever reaches the report. `EXPLAIN` does not execute the
statement, so this step cannot change the workload it has just measured.

Representative SQL text comes from the tenant's own Performance Schema history, which
is why this must run against the same MySQL as the window it explains.
"""
import os
import sys
from pathlib import Path

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import pymysql                       # noqa: E402

from database import classify        # noqa: E402
from tables import slowest_digests   # noqa: E402

OUT = "/out"
SCHEMA = "runtime_test"


def readers():
    """Two accounts, because the read-only collector may not touch tenant tables."""
    collect = pymysql.connect(host="127.0.0.1", user="collector", autocommit=True,
                              password=os.environ["COLLECTOR_PASSWORD"])
    explain = pymysql.connect(host="127.0.0.1", user="fixture", database=SCHEMA,
                              autocommit=True, password=os.environ["DB_PASSWORD"])
    return collect, explain


def main():
    collect, explain = readers()
    lines = []
    for wait, calls, digest, digest_text in slowest_digests(Path(OUT)):
        with collect.cursor() as q:
            q.execute("""SELECT SQL_TEXT FROM performance_schema.events_statements_history_long
                          WHERE DIGEST = %s AND END_EVENT_ID IS NOT NULL LIMIT 1""", (digest,))
            found = q.fetchone()
        lines.append(f"digest {digest} class {classify(digest_text)} calls {calls} "
                     f"total_timer_ms {round(wait / 1_000_000_000, 3)}")
        lines.append(f"digest_text {digest_text}")
        if found is None:
            lines.append("plan N/A 语句原文已不在 history_long 缓冲")
            continue
        try:
            with explain.cursor() as q:
                q.execute("EXPLAIN " + found[0])
                plan = q.fetchall()
        except Exception as exc:                   # noqa: BLE001 - reason is the evidence
            lines.append(f"plan N/A {exc}")
            continue
        for row in plan:
            lines.append("plan " + " | ".join("" if value is None else str(value)
                                              for value in row))
    with open(f"{OUT}/explain.txt", "w", encoding="utf-8", newline="\n") as out:
        out.write("\n".join(lines).rstrip("\n") + "\n")
    collect.close()
    explain.close()


if __name__ == "__main__":
    main()
