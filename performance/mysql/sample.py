"""Performance Schema and HikariCP sampler for one isolated capture tier.

Runs as its own container beside the load driver so that synchronous reads never
block the gevent request loop. Everything it reads is either a Performance Schema
table the read-only `collector` account was granted, or the loopback-only Actuator
management port. It writes no schema object and no application row.

Files written to /out:
    preflight.txt   one-off facts: server variables, consumers, instruments, grants,
                    Actuator metadata and the collection thread id
    sample.csv      one row per 5 s tick: clock pairing, lock waits, deadlock total
    mysql.csv       one row per 5 s tick per SQL digest: cumulative counters
    statements.csv  raw statements with Performance Schema timers, deduplicated
    transactions.csv raw transactions with identifier ranges, deduplicated
    locks.csv       per-tick `data_lock_waits` snapshot rows (only when non-empty)
    pool.csv        one row per 5 s tick: HikariCP gauges, acquire and timeout totals

Cumulative values are written as-is. The check takes window differences; a stored
delta here would hide a counter reset after a restart.
"""
import csv
import json
import os
import sys
import time
import urllib.request

import pymysql

OUT = os.environ.get("PERF_OUT", "/out")
SCHEMA = "runtime_test"
TICK_SECONDS = 5
POOL_METRICS = ("active", "idle", "pending", "max", "acquire", "timeout")


def utc_ms():
    return int(time.time() * 1000)


def management_port():
    return os.environ["PERF_MANAGEMENT_PORT"]


def connect():
    return pymysql.connect(host=os.environ.get("PERF_DB_HOST", "127.0.0.1"),
                           port=int(os.environ.get("PERF_DB_PORT", "3306")),
                           user="collector",
                           password=os.environ["COLLECTOR_PASSWORD"],
                           autocommit=True)


def actuator(name):
    host = os.environ.get("PERF_MANAGEMENT_HOST", "127.0.0.1")
    url = (f"http://{host}:{management_port()}/actuator/metrics/"
           f"hikaricp.connections.{name}")
    with urllib.request.urlopen(url, timeout=10) as response:
        return json.load(response)


def pooled(name):
    """The single pool tag this run records, or (N/A, reason)."""
    try:
        payload = actuator(name)
    except Exception as exc:                      # noqa: BLE001 - reason is the evidence
        return None, f"actuator {name} 不可读：{exc}"
    tags = {tag["tag"]: tag["values"] for tag in payload.get("availableTags", [])}
    names = tags.get("pool") or []
    if len(names) != 1:
        return None, f"hikaricp.connections.{name} 的 pool 标签为 {names}"
    values = {item["statistic"]: item["value"] for item in payload["measurements"]}
    return (names[0], payload.get("baseUnit"), values), None


def write_facts(db, thread_id):
    facts = []
    with db.cursor() as q:
        q.execute("""SELECT VERSION(), @@performance_schema, @@max_connections,
                            @@performance_schema_events_statements_history_long_size,
                            @@performance_schema_events_transactions_history_long_size,
                            @@performance_schema_max_sql_text_length,
                            @@performance_schema_max_digest_length,
                            @@performance_schema_max_digest_sample_age,
                            @@wait_timeout, @@transaction_isolation""")
        keys = ("version", "performance_schema", "max_connections",
                "statements_history_long_size", "transactions_history_long_size",
                "max_sql_text_length", "max_digest_length", "max_digest_sample_age",
                "wait_timeout", "transaction_isolation")
        facts.append(("mysql", " ".join(f"{k}={v}" for k, v in zip(keys, q.fetchone()))))

        q.execute("SELECT NAME, ENABLED FROM performance_schema.setup_consumers ORDER BY NAME")
        for name, enabled in q.fetchall():
            facts.append(("consumer", f"{name} {enabled}"))

        q.execute("""SELECT ENABLED, TIMED, COUNT(*)
                       FROM performance_schema.setup_instruments
                      WHERE NAME = 'transaction' OR NAME LIKE 'statement/%'
                      GROUP BY ENABLED, TIMED""")
        for enabled, timed, count in q.fetchall():
            facts.append(("instrument", f"enabled={enabled} timed={timed} count={count}"))

        q.execute("SHOW GRANTS")
        for (grant,) in q.fetchall():
            if "performance_schema" in grant.lower() or "PROCESS" in grant:
                facts.append(("grant", grant))

        q.execute("SELECT COUNT(*) FROM performance_schema.threads")
        facts.append(("threads", f"visible={q.fetchone()[0]}"))

        # Recorded so a report reader can see where 死锁 Δ comes from and whether the
        # counter was live: MySQL 8.4 has no `Innodb_deadlocks` status variable.
        q.execute("""SELECT COUNT, STATUS FROM information_schema.INNODB_METRICS
                      WHERE NAME = 'lock_deadlocks'""")
        count, monitor = q.fetchone()
        facts.append(("deadlock", f"source=information_schema.INNODB_METRICS "
                                  f"name=lock_deadlocks status={monitor} start={count}"))

    for name in POOL_METRICS:
        found, reason = pooled(name)
        if reason:
            facts.append(("pool", f"{name} {reason}"))
            continue
        pool, unit, values = found
        rendered = " ".join(f"{k}={v}" for k, v in sorted(values.items()))
        facts.append(("pool", f"{name} pool={pool} baseUnit={unit or 'count'} {rendered}"))

    facts.append(("collector", f"sampler_thread={thread_id} tick_seconds={TICK_SECONDS}"))
    facts.append(("timer", "performance_schema TIMER_* are picoseconds; "
                           "actuator acquire is a timer (SUM/COUNT), timeout a counter"))
    with open(f"{OUT}/preflight.txt", "w", encoding="utf-8", newline="\n") as out:
        for section, text in facts:
            out.write(f"{section} {text}\n")


def deadlock_value(deadlocks):
    """The InnoDB deadlock counter, or an empty cell when the monitor is not enabled.

    An unenabled monitor returns 0 forever; writing that 0 would claim "no deadlock"
    with no evidence behind it, so the value is left blank and the reading becomes N/A
    downstream.
    """
    if not deadlocks:
        return ""
    count, status = deadlocks
    return count if status == "enabled" else ""


def snapshot_status(db):
    with db.cursor() as q:
        q.execute("SELECT unix_timestamp(now(3))")
        mysql_utc = int(round(float(q.fetchone()[0]) * 1000))
        # `events_statements_history_long` names the session's default schema
        # CURRENT_SCHEMA; only `events_statements_summary_by_digest` has SCHEMA_NAME.
        q.execute("""SELECT
              (SELECT COUNT(*) FROM performance_schema.data_lock_waits),
              (SELECT COUNT(*) FROM performance_schema.events_statements_history_long
                WHERE OBJECT_SCHEMA = %s OR CURRENT_SCHEMA = %s),
              (SELECT COUNT(*) FROM performance_schema.events_transactions_history_long)""",
                  (SCHEMA, SCHEMA))
        waits, statements, transactions = q.fetchone()
        # MySQL 8.4 no longer exposes `Innodb_deadlocks` in SHOW GLOBAL STATUS; the
        # InnoDB monitor counters are the real source. A counter that is not enabled
        # reads 0 forever, which would be a fabricated "no deadlock", so the status
        # travels with the value and a disabled monitor is recorded as N/A.
        q.execute("""SELECT COUNT, STATUS FROM information_schema.INNODB_METRICS
                      WHERE NAME = 'lock_deadlocks'""")
        deadlocks = q.fetchone()
        q.execute("SHOW GLOBAL STATUS WHERE Variable_name IN "
                  "('Threads_connected','Threads_running','Queries')")
        status = dict(q.fetchall())
    return mysql_utc, waits, statements, transactions, status, deadlocks


def digest_rows(db):
    with db.cursor() as q:
        q.execute("""SELECT DIGEST, DIGEST_TEXT, COUNT_STAR,
                            COALESCE(SUM_TIMER_WAIT, 0), COALESCE(SUM_LOCK_TIME, 0),
                            COALESCE(SUM_ROWS_EXAMINED, 0), COALESCE(SUM_ROWS_SENT, 0)
                       FROM performance_schema.events_statements_summary_by_digest
                      WHERE SCHEMA_NAME = %s""", (SCHEMA,))
        return q.fetchall()


def statement_rows(db, excluded):
    with db.cursor() as q:
        q.execute("""SELECT THREAD_ID, EVENT_ID, DIGEST, OBJECT_SCHEMA, CURRENT_SCHEMA,
                            TIMER_START, TIMER_END, TIMER_WAIT, LOCK_TIME,
                            ROWS_EXAMINED, ROWS_SENT, ROWS_AFFECTED, NO_INDEX_USED,
                            CREATED_TMP_TABLES, CREATED_TMP_DISK_TABLES,
                            NESTING_EVENT_ID, NESTING_EVENT_TYPE
                       FROM performance_schema.events_statements_history_long
                      WHERE END_EVENT_ID IS NOT NULL
                        AND (OBJECT_SCHEMA = %s OR CURRENT_SCHEMA = %s)""",
                  (SCHEMA, SCHEMA))
        return [row for row in q.fetchall() if row[0] not in excluded]


def transaction_rows(db, excluded):
    with db.cursor() as q:
        q.execute("""SELECT THREAD_ID, EVENT_ID, END_EVENT_ID, STATE, TRX_ID, GTID,
                            AUTOCOMMIT, ISOLATION_LEVEL, ACCESS_MODE, TIMER_WAIT,
                            NESTING_EVENT_ID, NESTING_EVENT_TYPE
                       FROM performance_schema.events_transactions_history_long
                      WHERE END_EVENT_ID IS NOT NULL""")
        return [row for row in q.fetchall() if row[0] not in excluded]


def lock_rows(db):
    with db.cursor() as q:
        q.execute("""SELECT REQUESTING_THREAD_ID, REQUESTING_EVENT_ID,
                            BLOCKING_THREAD_ID, BLOCKING_EVENT_ID, ENGINE,
                            REQUESTING_ENGINE_TRANSACTION_ID,
                            BLOCKING_ENGINE_TRANSACTION_ID
                       FROM performance_schema.data_lock_waits""")
        return q.fetchall()


def pool_row():
    values, reason = {}, None
    for name in POOL_METRICS:
        found, why = pooled(name)
        if why:
            return None, why
        pool, _, measured = found
        values["pool"] = pool
        if name == "acquire":
            values["acquire_count"] = measured.get("COUNT", 0)
            values["acquire_seconds"] = measured.get("TOTAL_TIME", 0)
        elif name == "timeout":
            values["timeout_count"] = measured.get("COUNT", 0)
        else:
            values[name] = measured.get("VALUE", 0)
    return values, reason


def run():
    db = connect()
    with db.cursor() as q:
        q.execute("""SELECT THREAD_ID FROM performance_schema.threads
                      WHERE PROCESSLIST_ID = CONNECTION_ID()""")
        thread_id = q.fetchone()[0]
    write_facts(db, thread_id)

    # The sampler's own thread is the only one excluded at capture time. Marker and
    # probe threads are excluded when the evidence is read, because their identifiers
    # are recorded in markers.csv and their statement shapes are a known digest list.
    excluded = {thread_id}
    seen_statements, seen_transactions = set(), set()
    tick = 0
    with open(f"{OUT}/sample.csv", "w", encoding="utf-8", newline="\n") as sample_file, \
            open(f"{OUT}/mysql.csv", "w", encoding="utf-8", newline="\n") as digest_file, \
            open(f"{OUT}/statements.csv", "w", encoding="utf-8", newline="\n") as statement_file, \
            open(f"{OUT}/transactions.csv", "w", encoding="utf-8", newline="\n") as transaction_file, \
            open(f"{OUT}/locks.csv", "w", encoding="utf-8", newline="\n") as lock_file, \
            open(f"{OUT}/pool.csv", "w", encoding="utf-8", newline="\n") as pool_file:
        sample = csv.writer(sample_file, lineterminator="\n")
        digest = csv.writer(digest_file, lineterminator="\n")
        statement = csv.writer(statement_file, lineterminator="\n")
        transaction = csv.writer(transaction_file, lineterminator="\n")
        lock = csv.writer(lock_file, lineterminator="\n")
        pool = csv.writer(pool_file, lineterminator="\n")
        sample.writerow("tick utc_ms mysql_utc_ms lock_waits deadlock_total "
                        "threads_connected threads_running queries history_statements "
                        "history_transactions".split())
        digest.writerow("tick utc_ms digest digest_text count_star sum_timer_wait "
                        "sum_lock_time sum_rows_examined sum_rows_sent".split())
        statement.writerow("thread_id event_id digest object_schema current_schema "
                           "timer_start timer_end timer_wait lock_time rows_examined "
                           "rows_sent rows_affected no_index_used created_tmp_tables "
                           "created_tmp_disk_tables nesting_event_id "
                           "nesting_event_type".split())
        transaction.writerow("thread_id event_id end_event_id state trx_id gtid "
                             "autocommit isolation_level access_mode timer_wait "
                             "nesting_event_id nesting_event_type".split())
        lock.writerow("tick utc_ms requesting_thread_id requesting_event_id "
                      "blocking_thread_id blocking_event_id engine "
                      "requesting_transaction_id blocking_transaction_id".split())
        pool.writerow("tick utc_ms pool active idle pending max acquire_count "
                      "acquire_seconds timeout_count".split())

        # Ticks are scheduled against one origin, so a tick that overruns does not
        # shift every later one: the interval stays 5 s or the point is simply missed.
        origin = time.monotonic()
        while True:
            tick += 1
            stamp = utc_ms()
            mysql_utc, waits, statements, transactions, status, deadlocks = snapshot_status(db)
            sample.writerow([tick, stamp, mysql_utc, waits, deadlock_value(deadlocks),
                             status.get("Threads_connected", ""),
                             status.get("Threads_running", ""),
                             status.get("Queries", ""), statements, transactions])

            for row in digest_rows(db):
                digest.writerow([tick, stamp, *row])
            for row in statement_rows(db, excluded):
                key = (row[0], row[1])
                if key not in seen_statements:
                    seen_statements.add(key)
                    statement.writerow(row)
            for row in transaction_rows(db, excluded):
                key = (row[0], row[1])
                if key not in seen_transactions:
                    seen_transactions.add(key)
                    transaction.writerow(row)
            for row in lock_rows(db):
                lock.writerow([tick, stamp, *row])

            values, reason = pool_row()
            if reason:
                print(f"{stamp} pool N/A {reason}", flush=True)
            else:
                pool.writerow([tick, stamp, values["pool"], values["active"],
                               values["idle"], values["pending"], values["max"],
                               values["acquire_count"], values["acquire_seconds"],
                               values["timeout_count"]])
                pool_file.flush()
            for handle in (sample_file, digest_file, statement_file,
                           transaction_file, lock_file):
                handle.flush()
            # `stop` is written when traffic finishes. Read one more tick before
            # exiting so the last 5 s of history is written, not lost with the stop.
            if os.path.exists(f"{OUT}/stop"):
                break
            due = origin + tick * TICK_SECONDS
            time.sleep(max(0.0, due - time.monotonic()))
    db.close()


if __name__ == "__main__":
    command = sys.argv[1] if len(sys.argv) > 1 else "run"
    if command != "run":
        sys.exit(f"usage: sample.py [run]，收到 {command}")
    run()
