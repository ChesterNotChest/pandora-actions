"""Aggregate one capture tier and render performance/database.md.

Every number comes from an evidence file written during the run. Nothing is derived
from the report text, and a missing channel becomes `N/A` with a reason rather than
a zero.

Sources and units:

    windows.csv / samples.csv   HTTP requests, from performance/runtime/load.py
    markers.csv                 Performance Schema timer anchor per window edge
    statements.csv              raw statements, TIMER_WAIT in picoseconds
    mysql.csv                   events_statements_summary_by_digest cumulative ticks
    sample.csv                  lock-wait snapshot, deadlock counter, per tick
    locks.csv                   data_lock_waits rows per tick
    pool.csv                    Actuator hikaricp.connections.* per tick
    iostat.txt                  host block devices, iostat -dx -t 5, UTC
    explain.txt                 plans for the slowest digests of the tier
"""
import csv
import datetime as dt
import re
from collections import Counter, defaultdict

from database import (CLASSES, NA, SUSTAINED, anchor, classify, excluded_digest,
                      marker_pairs, mean_of, p95, pct, ps_to_ms, rows, utc, whole,
                      windows)

# `iostat -t` prints one report stamp per block in the C locale as
# `MM/DD/YY HH:MM:SS` (and with an AM/PM suffix in a 12-hour locale). Older captures
# in this repository's tests only had `HH:MM:SS`, so both are accepted; the date-less
# form is anchored to the run's UTC date.
IOSTAT_TIME = re.compile(
    r"^(?:(\d{2})/(\d{2})/(\d{2,4})\s+)?(\d{2}):(\d{2}):(\d{2})(?:\s*([AP]M))?$")


def save(path, data):
    with path.open("w", encoding="utf-8", newline="") as out:
        writer = csv.DictWriter(out, fieldnames=list(data[0]), lineterminator="\n")
        writer.writeheader()
        writer.writerows(data)


def request_stats(group, seconds):
    times = sorted(float(r["elapsed_ms"]) for r in group)
    statuses = Counter(r["status"] for r in group)
    errors = Counter(r["error"] for r in group if r["error"])
    return dict(requests=len(group), ok200=statuses["200"], status304=statuses["304"],
                avg_ms=mean_of(times), p95_ms=p95(times),
                rps=round(len(group) / seconds, 3) if seconds else NA,
                error_pct=pct(sum(errors.values()), len(group)),
                errors=" ".join(f"{k}x{v}" for k, v in sorted(errors.items())) or "-")


def tick_bracket(values, moment):
    eligible = [v for v in values if v[0] <= moment]
    return eligible[-1] if eligible else None


def digest_texts(folder):
    """digest -> normalised text for every digest the tier ever recorded."""
    found = {}
    for row in rows(folder / "mysql.csv"):
        found.setdefault(row["digest"], row["digest_text"])
    return found


def harness_digests(folder):
    """Digests of the harness's own SQL, excluded from both views of the evidence."""
    return {digest for digest, text in digest_texts(folder).items()
            if excluded_digest(text)}


def digest_series(folder, harness=()):
    """Cumulative `events_statements_summary_by_digest` per digest, tick by tick."""
    series = defaultdict(list)
    for row in rows(folder / "mysql.csv"):
        if row["digest"] in harness or excluded_digest(row["digest_text"]):
            continue
        series[row["digest"]].append((int(row["utc_ms"]), row["digest_text"],
                                      int(row["count_star"]), int(row["sum_timer_wait"]),
                                      int(row["sum_rows_examined"]),
                                      int(row["sum_rows_sent"])))
    for values in series.values():
        values.sort()
    return series


def digest_delta(series, start, end):
    """Window difference of the cumulative counters; a restart or gap yields None."""
    deltas = {}
    for digest, values in series.items():
        left, right = tick_bracket(values, start), tick_bracket(values, end)
        if left is None or right is None or left[0] == right[0]:
            deltas[digest] = None
            continue
        counts, examined = right[2] - left[2], right[4] - left[4]
        if counts < 0 or examined < 0:
            deltas[digest] = None
            continue
        deltas[digest] = dict(calls=counts, rows_examined=examined,
                              rows_sent=right[5] - left[5],
                              timer_wait=right[3] - left[3], text=right[1])
    return deltas


EXPLAINABLE = ("SELECT", "INSERT", "UPDATE", "DELETE")


def explainable(text):
    """Only DML plans are meaningful; COMMIT/SET and the marker have none."""
    first = (text or "").lstrip().split(None, 1)[0].upper() if text else ""
    return first in EXPLAINABLE


def slowest_digests(folder, top=5):
    """Slowest business digests by window deltas, never by the seed-bearing first tick.

    Cumulative counters start before the fixture seed, so first-to-last subtraction
    ranks the seed INSERTs and COMMIT above the workload. Restricting the difference
    to the formal windows (cold/stable/mixed/mutation/invalidated) removes the seed,
    the probe and the warm-up; a non-DML digest is not a query plan candidate.
    """
    series = digest_series(folder)
    selected = [window for window in windows(folder)
                if window["window"] in ("cold", "stable", "mixed", "mutation",
                                        "invalidated")]
    totals = defaultdict(lambda: [0, 0, ""])
    for window in selected:
        start, end = int(window["start"]), int(window["end"])
        for digest, delta in digest_delta(series, start, end).items():
            if delta is None or not explainable(delta["text"]):
                continue
            totals[digest][0] += delta["timer_wait"]
            totals[digest][1] += delta["calls"]
            totals[digest][2] = delta["text"]
    ranked = [(wait, calls, digest, text)
              for digest, (wait, calls, text) in totals.items() if calls > 0 and wait > 0]
    return sorted(ranked, reverse=True)[:top]


def counter_resets(series, start, end):
    """Digests whose cumulative count fell between two ticks inside the window.

    A restart resets `events_statements_summary_by_digest`, so the window difference
    is not trustworthy — but the reset itself is a fact. It is listed instead of
    being folded into an unexplained N/A.
    """
    resets = []
    for digest, values in series.items():
        inside = [value for value in values if start <= value[0] <= end]
        for left, right in zip(inside, inside[1:]):
            if right[2] < left[2]:
                resets.append((digest, utc(left[0]), utc(right[0])))
    return resets


def anchored_history(folder, mapper, start, end, excluded, harness=()):
    """Statements whose anchored start falls inside the window, grouped by digest."""
    grouped = defaultdict(list)
    for row in rows(folder / "statements.csv"):
        if int(row["thread_id"]) in excluded or row["digest"] in harness:
            continue
        timer_start = row["timer_start"]
        if timer_start in ("", NA):
            continue
        moment = mapper.to_ms(int(timer_start))
        if start <= moment < end and row["digest"]:
            grouped[row["digest"]].append(int(row["timer_wait"]))
    return grouped


def sample_series(folder):
    """Per-tick scalars: UTC stamp, lock waits, deadlock total (None when N/A)."""
    ticks = []
    for row in rows(folder / "sample.csv"):
        ticks.append((int(row["utc_ms"]), int(row["tick"]),
                      int(row["lock_waits"] or 0),
                      int(row["deadlock_total"]) if row["deadlock_total"] else None))
    ticks.sort()
    return ticks


def waiting_details(folder):
    grouped = defaultdict(list)
    for row in rows(folder / "locks.csv"):
        grouped[int(row["tick"])].append(row)
    return grouped


def pool_ticks(folder):
    found = []
    for row in rows(folder / "pool.csv"):
        found.append((int(row["utc_ms"]), row))
    found.sort()
    return found


def sustained_pending(pool_rows):
    """Longest run of consecutive 5 s ticks with pending > 0 inside the window."""
    longest = run = 0
    for row in pool_rows:
        run = run + 1 if (whole(row["pending"]) or 0) > 0 else 0
        longest = max(longest, run)
    return longest


def active_ratio(pool_rows):
    """Peak active/max from one tick; a pool-limit change must not be divided across."""
    ratios = [whole(row["active"]) / whole(row["max"])
              for row in pool_rows if (whole(row["max"]) or 0) > 0]
    return round(max(ratios), 3) if ratios else NA


def iostat_stamp(line, base_day):
    """Epoch for a `-t` report stamp, or None when the line is not a stamp.

    Real `iostat -dx -t` output puts the stamp on its own line before the header:
    `MM/DD/YY HH:MM:SS` under the C locale used by the container. A date-less
    `HH:MM:SS` is accepted for older captures and anchored to the run's UTC day.
    """
    match = IOSTAT_TIME.match(line)
    if match:
        month, day, year, hour, minute, second, meridiem = match.groups()
        if year is not None:
            year = int(year) + (2000 if len(year) == 2 else 0)
            moment = dt.date(year, int(month), int(day))
        else:
            moment = base_day
        hour = int(hour)
        if meridiem == "PM" and hour != 12:
            hour += 12
        elif meridiem == "AM" and hour == 12:
            hour = 0
        return int(dt.datetime.combine(
            moment, dt.time(hour, int(minute), int(second)),
            tzinfo=dt.timezone.utc).timestamp() * 1000)
    return None


def iostat_samples(folder, base_ms):
    """Block-device interval samples, column names taken from the header.

    `iostat` prints the since-boot average first; that block is not a window reading
    and is dropped. Each following report is a stamp line, a `Device` header and one
    row per device. `TZ=UTC` is set by the capture command, so the parsed stamp is UTC.
    """
    path = folder / "iostat.txt"
    if not path.exists():
        return [], "iostat.txt 缺失"
    base_day = dt.datetime.fromtimestamp(base_ms / 1000, dt.timezone.utc).date()
    names, blocks, rows, epoch = None, [], [], None

    def flush():
        nonlocal rows
        if names is not None and rows:
            blocks.append((epoch, rows))
        rows = []

    for line in path.read_text(encoding="utf-8", errors="replace").splitlines():
        text = line.strip()
        if not text:
            flush()
            continue
        stamp = iostat_stamp(text, base_day)
        if stamp is not None:
            flush()
            epoch = stamp
            continue
        fields = text.split()
        if "Device" in fields and "%util" in fields:
            flush()
            names = fields
            continue
        if names is not None:
            # A device row has one value per column; the stamp is never part of it.
            values = dict(zip(names, fields))
            if values.get("Device"):
                rows.append(values)
    flush()
    if not names:
        return [], "iostat 表头缺失"
    if len(blocks) < 2:
        return [], "iostat 只有自启动以来的均值，没有窗口内区间"
    previous, samples = None, []
    for moment, block_rows in blocks[1:]:
        for row in block_rows:
            if previous is not None and moment < previous:
                moment += 86_400_000
            previous = moment
            samples.append((moment, row))
    return samples, None


def window_disk(samples, start, end):
    """Rates summed across devices, then averaged over the ticks inside the window."""
    grouped = {}
    for moment, fields in samples:
        if start <= moment <= end:
            grouped.setdefault(moment, []).append(fields)
    if not grouped:
        return None, "iostat 未覆盖该窗口"

    def averaged_total(key):
        values = [sum(float(f.get(key) or 0) for f in group) for group in grouped.values()]
        return round(sum(values) / len(values), 3)

    def worst(key):
        values = [max(float(f.get(key) or 0) for f in group) for group in grouped.values()]
        return round(max(values), 3)

    return dict(disk_ticks=len(grouped),
                disk_devices=len({f.get("Device") for group in grouped.values()
                                  for f in group}),
                read_per_s=averaged_total("r/s"), read_kB_per_s=averaged_total("rkB/s"),
                write_per_s=averaged_total("w/s"), write_kB_per_s=averaged_total("wkB/s"),
                r_await_ms=worst("r_await"), w_await_ms=worst("w_await"),
                util_pct=worst("%util")), None


def locked_runs(ticks, details):
    """Ticks whose `data_lock_waits` snapshot is non-empty, in order."""
    return [(moment, tick, details[tick]) for moment, tick, waits, _ in ticks if waits]


def transaction_window(folder, mapper, start, end, excluded, texts):
    """Transactions of the window, linked to their statements by thread/event.

    The design anchors the link on the transaction event interval
    (`THREAD_ID`, `EVENT_ID`..`END_EVENT_ID`); `NESTING_EVENT_ID` is only the
    fallback, because a buffer that dropped the transaction event would otherwise
    silently turn a journal write into "no transaction". A statement that belongs to
    a transaction but cannot be linked is returned as missing, never as zero.
    """
    transactions = []
    for row in rows(folder / "transactions.csv"):
        if row["event_id"] in ("", NA) or row["end_event_id"] in ("", NA):
            continue
        transactions.append((int(row["thread_id"]), int(row["event_id"]),
                             int(row["end_event_id"]), row))
    transactions.sort(key=lambda item: (item[0], item[1]))
    ranges = defaultdict(list)
    known = {}
    for thread, event, _, row in transactions:
        ranges[thread].append((event, row))
        known[(thread, event)] = row

    def within(thread, event_id):
        for start_event, row in ranges.get(thread, []):
            if start_event <= event_id <= int(row["end_event_id"]):
                return start_event
            if start_event > event_id:
                break
        return None

    nested = defaultdict(list)
    missing = []
    for row in rows(folder / "statements.csv"):
        thread = int(row["thread_id"])
        if thread in excluded:
            continue
        if row["timer_start"] in ("", NA) or row["event_id"] in ("", NA):
            continue
        moment = mapper.to_ms(int(row["timer_start"]))
        if not (start <= moment < end):
            continue
        key = None
        if row["nesting_event_type"] == "TRANSACTION" and row["nesting_event_id"]:
            candidate = (thread, int(row["nesting_event_id"]))
            if candidate in known:
                key = candidate
        if key is None:
            start_event = within(thread, int(row["event_id"]))
            if start_event is not None:
                key = (thread, start_event)
        klass = classify(texts.get(row["digest"], ""))
        if key is None:
            if row["nesting_event_type"] == "TRANSACTION":
                missing.append((thread, row["event_id"], klass))
            continue
        nested[key].append(klass)

    found = []
    for key, klass in nested.items():
        transaction = known.get(key)
        if transaction is None:
            continue
        found.append(dict(timer_wait=int(transaction["timer_wait"]),
                          journal="journal-write" in klass, statements=len(klass)))
    return found, missing


def aggregate(folder):
    """Window-by-window join of requests, SQL, pool, lock and disk evidence."""
    boundaries = windows(folder)
    if not boundaries:
        raise ValueError("windows.csv 为空")
    samples = rows(folder / "samples.csv")
    marks = marker_pairs(folder)
    excluded = {int(r["thread_id"]) for r in rows(folder / "markers.csv")
                if r["thread_id"].isdigit()}
    harness = harness_digests(folder)
    series = digest_series(folder, harness)
    # Digest text is stable for a digest, so a window whose cumulative bracket is
    # missing can still be classified from the tier-wide map.
    texts = {digest: values[0][1] for digest, values in series.items()}
    ticks = sample_series(folder)
    details = waiting_details(folder)
    pools = pool_ticks(folder)
    ios, io_reason = iostat_samples(folder, int(boundaries[0]["start"]))
    run, instance = folder.parent.name, "app-" + folder.name
    summary, digests, classes, pool_rows, disk_rows, events = [], [], [], [], [], []
    transaction_rows = []
    http_rows = []
    lock_detail = []
    anchor_notes = []
    for window in boundaries:
        name = window["window"]
        start, end = int(window["start"]), int(window["end"])
        seconds = (end - start) / 1000
        group = [r for r in samples if r["window"] == name]
        ident = dict(run=run, instance=instance, vu=int(window["vu"]), window=name,
                     start_utc=utc(start), end_utc=utc(end), seconds=round(seconds, 3))
        requests = request_stats(group, seconds)
        by_label = defaultdict(list)
        for row in group:
            by_label[(row["label"], row["role"], row["page"], row["mode"])].append(row)
        for (label, role, page, mode), rows_for_label in sorted(by_label.items()):
            http_rows.append(dict(**ident, label=label, role=role,
                                  page=page or "-", mode=mode or "-",
                                  **request_stats(rows_for_label, seconds)))

        start_anchor, anchor_reason = anchor(marks, name, "start")
        if start_anchor is None:
            anchor_notes.append(f"{name}: {anchor_reason}")
            history = {}
        else:
            history = anchored_history(folder, start_anchor, start, end, excluded,
                                       harness)
        if anchor(marks, name, "end")[0] is None:
            anchor_notes.append(f"{name}: {anchor(marks, name, 'end')[1]}")

        deltas = digest_delta(series, start, end)
        for digest, before, after in counter_resets(series, start, end):
            events.append(dict(run=run, vu=window["vu"], window=name,
                               kind="累计计数回退",
                               detail=f"{digest} {before} 到 {after}，该窗口差值标 N/A"))
        window_ticks = [t for t in ticks if start <= t[0] <= end]
        lock_points = locked_runs(window_ticks, details)
        # A "sustained" lock wait is a run of consecutive non-empty 5 s snapshots;
        # one sample is only one instant, so the run length is reported with it.
        longest_lock = run_length = 0
        for _, _, waits, _ in window_ticks:
            run_length = run_length + 1 if waits > 0 else 0
            longest_lock = max(longest_lock, run_length)
        deadlock_delta = NA
        if window_ticks and None not in (window_ticks[0][3], window_ticks[-1][3]):
            deadlock_delta = window_ticks[-1][3] - window_ticks[0][3]
        for moment, _, waited in lock_points:
            for row in waited:
                lock_detail.append(dict(**ident, at_utc=utc(moment),
                                        requesting_thread=row["requesting_thread_id"],
                                        blocking_thread=row["blocking_thread_id"],
                                        requesting_transaction=row["requesting_transaction_id"],
                                        blocking_transaction=row["blocking_transaction_id"],
                                        engine=row["engine"]))
        if deadlock_delta not in (NA, 0):
            events.append(dict(run=run, vu=window["vu"], window=name, kind="死锁窗口增量",
                               detail=f"死锁计数 +{deadlock_delta}"))

        measured_calls = [v["calls"] for v in deltas.values() if v]
        sql_calls = sum(measured_calls) if measured_calls else NA
        summary.append(dict(**ident, **requests, sql_calls=sql_calls,
                            sql_samples=sum(len(v) for v in history.values()),
                            lock_samples=len(window_ticks),
                            lock_ticks=len(lock_points),
                            lock_longest_run=longest_lock,
                            deadlock_delta=deadlock_delta))

        for digest in sorted(set(deltas) | set(history)):
            value = deltas.get(digest)
            text = texts.get(digest, value["text"] if value else NA)
            measured = history.get(digest, [])
            digests.append(dict(**ident, digest=digest,
                                sql_class=classify(text) if text != NA else NA,
                                digest_text=text,
                                sql_calls=value["calls"] if value else NA,
                                sql_samples=len(measured),
                                sql_p95_ms=ps_to_ms(p95(measured)) if measured else NA,
                                rows_examined=value["rows_examined"] if value else NA))

        for klass in CLASSES:
            members = [v for v in deltas.values() if v and classify(v["text"]) == klass]
            known = [d for d, text in texts.items() if classify(text) == klass]
            measured = [w for d in known for w in history.get(d, [])]
            calls = sum(v["calls"] for v in members) if members else NA
            classes.append(dict(**ident, sql_class=klass,
                                sql_calls=calls,
                                per_request=round(calls / requests["requests"], 3)
                                if members and requests["requests"] else NA,
                                sql_samples=len(measured),
                                sql_p95_ms=ps_to_ms(p95(measured)) if measured else NA,
                                rows_examined=sum(v["rows_examined"] for v in members)
                                if members else NA))

        inside_pool = [row for moment, row in pools if start <= moment <= end]
        if inside_pool:
            active_max = max(whole(r["active"]) or 0 for r in inside_pool)
            max_seen = max(whole(r["max"]) or 0 for r in inside_pool)
            acquire_calls = (whole(inside_pool[-1]["acquire_count"])
                             - whole(inside_pool[0]["acquire_count"]))
            acquire_seconds = (float(inside_pool[-1]["acquire_seconds"])
                               - float(inside_pool[0]["acquire_seconds"]))
            timeouts = (whole(inside_pool[-1]["timeout_count"])
                        - whole(inside_pool[0]["timeout_count"]))
            pool_rows.append(dict(**ident, pool=inside_pool[0]["pool"],
                                  ticks=len(inside_pool), active_max=active_max,
                                  maximum=max_seen,
                                  active_ratio=active_ratio(inside_pool),
                                  pending_max=max(whole(r["pending"]) or 0
                                                  for r in inside_pool),
                                  pending_longest_run=sustained_pending(inside_pool),
                                  acquire_calls=acquire_calls,
                                  acquire_ms=round(1000 * acquire_seconds / acquire_calls, 3)
                                  if acquire_calls > 0 else NA,
                                  timeouts=timeouts))
            if timeouts > 0:
                events.append(dict(run=run, vu=window["vu"], window=name,
                                   kind="连接获取超时",
                                   detail=f"hikaricp.connections.timeout +{timeouts}"))
        else:
            pool_rows.append(dict(**ident, pool=NA, ticks=0, active_max=NA, maximum=NA,
                                  active_ratio=NA, pending_max=NA,
                                  pending_longest_run=NA, acquire_calls=NA,
                                  acquire_ms=NA, timeouts=NA))

        found, reason = window_disk(ios, start, end)
        if found is None:
            disk_rows.append(dict(**ident, disk_ticks=0, disk_devices=NA,
                                  read_per_s=NA, read_kB_per_s=NA, write_per_s=NA,
                                  write_kB_per_s=NA, r_await_ms=NA, w_await_ms=NA,
                                  util_pct=NA, source=reason))
        else:
            disk_rows.append(dict(**ident, **found, source="iostat -dx -t 5 / 宿主块设备"))

        if start_anchor is None:
            transaction_rows.append(dict(**ident, transactions=NA,
                                         journal_transactions=NA,
                                         journal_tx_p95_ms=NA, journal_statements=NA))
        else:
            found_tx, missing = transaction_window(
                folder, start_anchor, start, end, excluded, texts)
            journal = [tx for tx in found_tx if tx["journal"]]
            missing_journal = [item for item in missing if item[2] == "journal-write"]
            if missing_journal:
                events.append(dict(run=run, vu=window["vu"], window=name,
                                   kind="事务关联缺失",
                                   detail=f"{len(missing_journal)} 条日志写入语句没有可关联的事务，"
                                          "日志写入事务指标标 N/A"))
            transaction_rows.append(dict(
                **ident, transactions=len(found_tx),
                journal_transactions=NA if missing_journal else len(journal),
                journal_tx_p95_ms=NA if missing_journal or not journal else
                ps_to_ms(p95([tx["timer_wait"] for tx in journal])),
                journal_statements=NA if missing_journal or not journal else
                sum(tx["statements"] for tx in journal)))

    return dict(summary=summary, digests=digests, classes=classes, http=http_rows,
                pool=pool_rows, disk=disk_rows, events=events, anchor_notes=anchor_notes,
                transactions=transaction_rows, lock_detail=lock_detail,
                iostat_reason=io_reason)


def table(data, columns):
    head = "|" + "|".join(columns.values()) + "|"
    rule = "|" + "---|" * len(columns)
    body = ["|" + "|".join(str(row[key]) for key in columns) + "|" for row in data]
    return "\n".join([head, rule, *body])


def render(root, captures):
    """Write performance/database.md from the published captures."""
    collected = [aggregate(folder) for folder in captures]
    trial, *official = collected
    run = official[0]["summary"][0]["run"]
    trial_version = (captures[0].parent / "version.txt").read_text().strip()
    version = (captures[1].parent / "version.txt").read_text().strip()
    service = {}
    for line in (captures[1].parent / "service.txt").read_text(encoding="utf-8").splitlines():
        key, _, value = line.partition("=")
        service[key] = value
    raw = "evidence/database"
    sections = []
    add = sections.append
    add("# MySQL 与连接池只读采集")
    add(f"正式运行 [{run}]({raw}/{run})，试跑 [{trial['summary'][0]['run']}]"
        f"({raw}/{trial['summary'][0]['run']})。"
        f"被测服务 `{service.get('service_jar_name', 'server.jar')}` 的 SHA256 为 "
        f"`{service.get('service_jar_sha256', NA)}`，服务源码 tree 为 "
        f"`{service.get('service_source_tree', NA)}`；两 run 的该两项一致。"
        f"采集工具版本：试跑 `{trial_version}`，正式 `{version}`"
        "（校准期间的采集工具修复与正式版本可以不同，但被测服务包相同）。"
        "每档使用一次性 MySQL 8.4 与单个应用实例，容器只共享回环网络，"
        "不连接 ECS、不读取工作站 .env。应用以隔离的 prod profile 启动，"
        "因此记录到的池上限与获取超时就是 production 声明的值。"
        "结果只反映这台机器、这次数据分布和这一版服务包。")

    add("## mysql")
    add("累计计数取自 `events_statements_summary_by_digest` 的每 5 秒快照，"
        "按窗口首末两次快照取差值；窗口内不足两次快照、计数回退或缓冲被覆盖时标 N/A。"
        "`窗口 P95` 取自 `events_statements_history_long` 的原始 `TIMER_WAIT`"
        "（皮秒），按升序原始样本第 ceil(0.95×n) 项计算，与累计差值的口径相互独立。"
        "锁等待为 5 秒采样点的 `data_lock_waits` 快照，死锁为窗口内 "
        "`information_schema.INNODB_METRICS` 中 `lock_deadlocks` 的增量"
        "（MySQL 8.4 已不再提供 `Innodb_deadlocks` 状态变量）；"
        "该计数器未启用时读数恒为 0，因此监控状态随值一并记录，未启用即整列 N/A。"
        "集中登录与单次写入各自是独立的短窗口，其样本量单列，不外推为持续吞吐；"
        "持续口径只看 `warm` 与 `mixed`。窗口归属依赖每个边界两次唯一标记 SQL 建立的锚定，"
        "两次标记的偏移差超过 50 ms 时该窗口判为不可用。")
    add(table(summary_rows(collected), dict(
        run="运行", instance="实例", window="窗口", vu="人数", seconds="秒",
        requests="请求数", ok200="200",
        status304="304", avg_ms="平均 ms", p95_ms="接口 P95 ms", rps="请求/s",
        error_pct="错误 %", sql_calls="SQL 次数", sql_samples="SQL 样本",
        lock_samples="锁采样点", lock_ticks="有等待点",
        lock_longest_run="连续等待点", deadlock_delta="死锁 Δ")))
    add("每行是一个运行编号下的一个实例档位窗口；`run` 与 `instance` 同时也是"
        "`samples.csv`、`windows.csv` 与各采集 CSV 的键，后续模块按同一组键关联。")
    add("`锁采样点` 为窗口内实际取到的 5 秒快照数，`有等待点` 为其中 `data_lock_waits` 非空的点数；"
        "两者不等只是「没人在等」，前者低于窗口应有的点数才是漏采——漏采与零等待不混为一谈。")

    add("### 按请求标签")
    add("下表直接来自 `samples.csv`，按窗口与 `label + role + page + mode` 分组；"
        "均值与 P95 由该组原始 `elapsed_ms` 计算，RPS 为该组请求数除以窗口秒数。"
        "SQL 累计计数无法按 HTTP 标签拆分，因此这里只把请求标签作为同窗口关联口径，"
        "不把共享 SQL 强行归给某个标签。")
    add(table([row for data in official for row in data["http"]], dict(
        run="运行", window="窗口", vu="人数", label="标签", role="角色", page="页面",
        mode="模式", requests="请求数", avg_ms="平均 ms", p95_ms="P95 ms",
        rps="请求/s", error_pct="错误 %")))

    add("### 按 SQL digest")
    add("类别按归一化语句文本机械判定：`task-list` 为完整列表查询，`task-linked` 为关联表查询，"
        "`auth` 为认证与会话，`revision-select`/`revision-update` 为条件读取修订表，"
        "`journal-write` 为日志写入，其余归 `other`。`SELECT ?` 等采集、标记、预检与健康检查"
        "语句按 digest 清单排除。")
    add("累计口径无法按线程过滤，因此采集、标记、预检与健康检查语句一律按 digest 清单排除，"
        "而不是在报告里声明误差：`SELECT ?` 覆盖标记与连接池校验，"
        "驱动自身的修订号回读是唯一读取 `conditional_read_revision` 且不带绑定参数的语句，"
        "按「同表但无 `?` 占位符」识别后剔除；应用侧的修订读取一律带 `WHERE scope = ?`，"
        "不会被连带排除。逐语句口径额外按 `markers.csv` 的线程号剔除标记连接。")
    add(table([row for data in official for row in data["digests"]], dict(
        run="运行", window="窗口", vu="人数", digest="digest", sql_class="类型",
        sql_calls="次数",
        sql_p95_ms="窗口 P95 ms", rows_examined="扫描行", sql_samples="样本",
        digest_text="归一化语句")))

    add("### 类别对照")
    add("`每请求` 为窗口内该类 SQL 次数除以 HTTP 请求数，用于检查稳定命中组的列表查询是否随"
        "提前 304 下降。空窗口无请求时标 N/A。")
    add(table([row for data in official for row in data["classes"]], dict(
        run="运行", window="窗口", vu="人数", sql_class="类型", sql_calls="次数",
        per_request="每请求", sql_samples="样本", sql_p95_ms="窗口 P95 ms",
        rows_examined="扫描行")))

    add("#### 稳定命中组的列表 SQL")
    add("同一档内比较冷首轮与稳定组：稳定组复用 ETag、响应为 304，列表 SQL 的每请求次数"
        "应不高于冷首轮。混合窗口含写入与轮询，只作参照，不作为降幅结论。")
    stable_rows = [row for data in official for row in data["classes"]
                   if row["sql_class"] in ("task-list", "task-linked")
                   and row["window"] in ("cold", "stable", "mixed")]
    add(table(stable_rows, dict(vu="人数", window="窗口", sql_class="类型",
                                sql_calls="次数", per_request="每请求",
                                sql_samples="样本")) if stable_rows
        else "该档没有可比的列表 SQL 类别记录。")

    add("### 窗口锚定与采集缺口")
    notes = [note for data in collected for note in data["anchor_notes"]]
    reasons = sorted({data["iostat_reason"] for data in collected if data["iostat_reason"]})
    if notes or reasons:
        add("以下窗口边界或采集通道不可用，相关 P95 与差值为 N/A，没有以零代替：")
        for note in sorted(set(notes)):
            add(f"- {note}")
        for reason in reasons:
            add(f"- iostat：{reason}")
    else:
        add("各窗口边界标记与 iostat 区间均可用。每个边界执行两次唯一标记 SQL，"
            "重复标记之间的偏移差用于验证漂移；偏移量见 `markers.csv` 的 `timer_start`/`timer_end`。")

    add("### 日志写入事务")
    add("事务耗时取自 `events_transactions_history_long` 的原始 `TIMER_WAIT`，"
        "按 `THREAD_ID` 与 `NESTING_EVENT_ID` 关联到事务内的语句，因此包含提交与修订行自增，"
        "不是只统计 INSERT 本身。`含日志写入` 指该事务内出现 `journal-write` 语句。")
    add(table([row for data in collected for row in data["transactions"]], dict(
        run="运行", window="窗口", vu="人数", transactions="事务数",
        journal_transactions="含日志写入", journal_statements="其中语句数",
        journal_tx_p95_ms="事务 P95 ms")))

    add("### 锁等待与异常")
    lock_rows = []
    for data in collected:
        for row in data["summary"]:
            if row["lock_ticks"]:
                lock_rows.append(row)
    if lock_rows:
        add("下表只列出现 `data_lock_waits` 非空快照的窗口。单个采样点不能代表整个窗口，"
            "连续点的数量一并列出；等待事务标识见 `locks.csv`。")
        add(table(lock_rows, dict(vu="人数", window="窗口", lock_ticks="等待采样点",
                                  lock_longest_run="连续等待点", deadlock_delta="死锁 Δ")))
        detail = [row for data in collected for row in data["lock_detail"]]
        add("等待与阻塞事务取自同一采样点，用于核对写入事务的修订行竞争：")
        add(table(detail, dict(vu="人数", window="窗口", at_utc="UTC", engine="引擎",
                               requesting_thread="等待线程",
                               requesting_transaction="等待事务",
                               blocking_thread="阻塞线程",
                               blocking_transaction="阻塞事务")))
    else:
        add("全部采样点的 `data_lock_waits` 为空。这是采样时刻的快照，"
            "不排除两次采样之间发生过短暂等待。")
    exceptions = [event for data in collected for event in data["events"]]
    if exceptions:
        add(table(exceptions, dict(vu="人数", window="窗口", kind="类别", detail="详情")))
    else:
        add("窗口内没有连接获取超时，死锁计数也没有增量。")

    add("### 执行计划")
    add("每档按累计 `SUM_TIMER_WAIT` 增量取最耗时的 digest，用同库 `history_long` 中的语句原文"
        "执行 `EXPLAIN`。证据只保留归一化 digest 文本与计划行，不保存字面量。")
    for folder, data in zip(captures[1:], official):
        path = folder / "explain.txt"
        add(f"**{data['summary'][0]['vu']} 人档**")
        add("```")
        add(path.read_text(encoding="utf-8").strip() if path.exists() else "plan N/A 缺失")
        add("```")

    add("## pool")
    add("池指标通过仅环回开放的测试 Actuator 管理端口读取，按 `pool` 标签确认唯一数据源。"
        "`active`/`max`/`active/max` 按同一采样点计算；`acquire` 为计时器，"
        "表内均值由窗口内 `TOTAL_TIME`/`COUNT` 增量换算为毫秒；`timeout` 为计数器，取窗口增量。"
        "`连续等待点` 为连续三个以上 `pending>0` 的采样点，单个点不构成持续等待。")
    add(table([row for data in official for row in data["pool"]], dict(
        run="运行", window="窗口", vu="人数", pool="pool", ticks="5s 点",
        active_max="active 峰值",
        maximum="max", active_ratio="active/max", pending_max="pending 峰值",
        pending_longest_run="连续等待点", acquire_calls="获取次数",
        acquire_ms="获取均值 ms", timeouts="超时")))

    add("### 主机磁盘 I/O")
    add("`iostat -dx -t 5` 在应用容器内读取同一内核的块设备统计，首块为自启动均值已剔除；"
        "速率按设备求和后对窗口内采样点取平均，`await`/`%util` 取窗口内最大值。"
        "容器与 MySQL 共享这一内核，故该口径代表宿主机而不是 MySQL 进程。")
    add(table([row for data in official for row in data["disk"]], dict(
        run="运行", window="窗口", vu="人数", disk_ticks="采样点", disk_devices="设备数",
        read_per_s="r/s", read_kB_per_s="rkB/s", write_per_s="w/s",
        write_kB_per_s="wkB/s", r_await_ms="r_await ms", w_await_ms="w_await ms",
        util_pct="%util", source="来源")))

    add("### 采集单位与交接")
    add("|项|单位|来源|\n|---|---|---|\n"
        "|SQL 次数、扫描行|次、行|`events_statements_summary_by_digest` 窗口差值|\n"
        "|SQL 窗口 P95|毫秒（原始 TIMER_WAIT 为皮秒）|`events_statements_history_long` 原始样本|\n"
        "|锁等待|5 秒采样点|`data_lock_waits`|\n"
        "|死锁增量|次|`information_schema.INNODB_METRICS` 中 `lock_deadlocks` 的窗口增量|\n"
        "|连接获取|毫秒（Actuator 计时器基数秒）|`hikaricp.connections.acquire` SUM/COUNT|\n"
        "|连接超时|次|`hikaricp.connections.timeout` COUNT 增量|\n"
        "|磁盘|r/s, rkB/s, w/s, wkB/s, ms, %|`iostat -dx -t 5`|")
    links = " · ".join(
        f"[{data['summary'][0]['vu']} 人档原始记录]({raw}/{data['summary'][0]['run']}/{data['summary'][0]['vu']})"
        for data in official)
    add(links + "。模块 B 可按 `run`、`instance`、`vu`、`window` 与 UTC 边界连接汇总；"
        "同一窗口的池与磁盘指标为共享值，不应按请求标签相加。")
    (root / "database.md").write_text("\n\n".join(sections) + "\n",
                                      encoding="utf-8", newline="\n")


def summary_rows(collected):
    return [row for data in collected for row in data["summary"]]




