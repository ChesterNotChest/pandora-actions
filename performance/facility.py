"""Local facility sampling shared by the module runners.

Collects MySQL performance_schema digest deltas and global status samples plus
the application's local JVM/Hikari/Tomcat snapshot endpoint. Missing channels
are written as N/A with a reason by the report renderer; no value is invented.
"""
from __future__ import annotations

import json
import time
import urllib.request
from pathlib import Path

import pymysql

STATUS_KEYS = (
    "Threads_connected", "Threads_running", "Questions", "Slow_queries",
    "Innodb_row_lock_current_waits", "Innodb_row_lock_waits", "Innodb_row_lock_time",
    "Innodb_deadlocks", "Innodb_data_reads", "Innodb_data_writes",
    "Innodb_buffer_pool_reads", "Innodb_buffer_pool_read_requests",
    "Innodb_log_waits", "Aborted_clients",
)


def admin_connect(host, port, user, password):
    return pymysql.connect(host=host, port=port, user=user, password=password,
                           charset="utf8mb4", autocommit=True)


def mysql_status(conn):
    with conn.cursor() as q:
        q.execute("show global status")
        values = {row[0]: row[1] for row in q.fetchall()}
    result = {}
    for key in STATUS_KEYS:
        result[key] = int(values[key]) if key in values else None
    try:
        with conn.cursor() as q:
            q.execute("select name,count from information_schema.innodb_metrics "
                      "where name in ('lock_deadlocks','lock_row_lock_waits')")
            metrics = {row[0]: int(row[1]) for row in q.fetchall()}
        result['Innodb_deadlocks'] = metrics.get('lock_deadlocks', result.get('Innodb_deadlocks'))
        if result.get('Innodb_row_lock_waits') is None:
            result['Innodb_row_lock_waits'] = metrics.get('lock_row_lock_waits')
    except Exception:
        pass
    return result


def mysql_digests(conn, schema):
    with conn.cursor() as q:
        q.execute("""select digest, digest_text, count_star, sum_timer_wait,
                            sum_rows_examined, sum_rows_sent, sum_no_index_used,
                            sum_select_scan, sum_lock_time, sum_errors
                     from performance_schema.events_statements_summary_by_digest
                     where schema_name=%s and digest is not null""", (schema,))
        rows = q.fetchall()
    result = {}
    for row in rows:
        digest = row[0]
        result[digest] = dict(digest=digest, text=row[1], count=int(row[2] or 0),
                              timer=float(row[3] or 0), rows_examined=float(row[4] or 0),
                              rows_sent=float(row[5] or 0), no_index=int(row[6] or 0),
                              select_scan=int(row[7] or 0), lock_time=float(row[8] or 0),
                              errors=int(row[9] or 0))
    return result


def digest_delta(before, after):
    deltas = []
    for digest, now in after.items():
        old = before.get(digest)
        if old is None:
            count = now["count"]
            timer = now["timer"]
            rows_examined = now["rows_examined"]
            rows_sent = now["rows_sent"]
            no_index = now["no_index"]
            select_scan = now["select_scan"]
            lock_time = now["lock_time"]
            errors = now["errors"]
        else:
            count = now["count"] - old["count"]
            if count <= 0:
                continue
            timer = now["timer"] - old["timer"]
            rows_examined = now["rows_examined"] - old["rows_examined"]
            rows_sent = now["rows_sent"] - old["rows_sent"]
            no_index = now["no_index"] - old["no_index"]
            select_scan = now["select_scan"] - old["select_scan"]
            lock_time = now["lock_time"] - old["lock_time"]
            errors = now["errors"] - old["errors"]
        if count <= 0:
            continue
        deltas.append(dict(
            digest=digest, text=(now["text"] or "").strip(), count=count,
            total_ms=round(timer / 1e9, 3), avg_ms=round(timer / 1e9 / count, 3),
            rows_examined=int(rows_examined), rows_sent=int(rows_sent),
            no_index=no_index, select_scan=select_scan,
            lock_ms=round(lock_time / 1e9, 3), errors=errors,
            window_p95_ms="N/A"))
    deltas.sort(key=lambda item: item["total_ms"], reverse=True)
    return deltas


def app_metrics(base_url):
    try:
        with urllib.request.urlopen(base_url + "/__loadtest/metrics", timeout=2) as response:
            return json.loads(response.read().decode("utf-8"))
    except Exception as error:
        return {"error": str(error)}


def jvm_phase_sample(jvm_samples, label, at_ms, metrics):
    jvm_samples.append({"window": label, "atMs": at_ms, **metrics})


def write_digest_rows(path: Path, window: str, deltas):
    existing = path.exists()
    with path.open("a", encoding="utf-8", newline="") as stream:
        if not existing:
            stream.write("window,digest,text,count,total_ms,avg_ms,rows_examined,rows_sent,"
                         "no_index,select_scan,lock_ms,errors,window_p95_ms\n")
        for row in deltas:
            fields = [window, row["digest"], row["text"].replace("\n", " "),
                      row["count"], row["total_ms"], row["avg_ms"], row["rows_examined"],
                      row["rows_sent"], row["no_index"], row["select_scan"], row["lock_ms"],
                      row["errors"], row["window_p95_ms"]]
            csv_text = []
            for value in fields:
                text = str(value)
                if "," in text or '"' in text:
                    text = '"' + text.replace('"', '""') + '"'
                csv_text.append(text)
            stream.write(",".join(csv_text) + "\n")
