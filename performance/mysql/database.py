"""Shared readers and arithmetic for the isolated MySQL / HikariCP capture.

All wall-clock values are UTC milliseconds. Two foreign time bases appear here and
are converted at the boundary instead of inside the formulas:

* Performance Schema timers (`TIMER_START`, `TIMER_END`, `TIMER_WAIT`) are
  **picoseconds** since an arbitrary server start point. They are never compared
  with wall clock directly; `anchor()` maps them through a window marker.
* Actuator `hikaricp.connections.acquire` is a Micrometer timer in **seconds**.
  `hikaricp.connections.timeout` is a plain counter.

A missing channel is reported as `N/A` with a reason. It is never replaced by 0.
"""
import csv
import datetime as dt
import math
from collections import defaultdict
from statistics import mean

NA = "N/A"


def whole(value):
    """Integer from Actuator/CSV numeric text, including `0.0`, `30.0` and 232.0.

    Micrometer serialises gauges and counters as floating-point strings even when the
    value is integral. `int("30.0")` raises, so every count read from pool.csv or
    preflight.txt goes through this one conversion.
    """
    if value is None or value == "" or value == NA:
        return None
    return int(float(value))

# Performance Schema TIMER_* columns are picoseconds.
PS_PER_MS = 1_000_000_000

# Windows produced by performance/runtime/load.py. Sustained windows are the ones
# the design calls 预热 (warm) and 采样 (mixed); recovery is the 50 VU 降载 control.
SUSTAINED = ("warm", "mixed", "recovery")

# Digest texts that belong to the measurement apparatus rather than to the workload.
# `SELECT ?` covers the window marker and the pooled-connection validation query, which
# carry no table access. Design: 按测试库 schema 和 digest 清单筛选，排除采集、标记、
# 预检及健康检查。
EXCLUDED_DIGEST_TEXT = ("SELECT ?",)


def excluded_digest(digest_text):
    """True for SQL the harness issues itself, so it never becomes workload.

    Two mechanisms, because the two sources do not offer the same handle:
      * the cumulative digest table has no thread column, so it can only be filtered
        by digest text and schema;
      * the per-statement history can additionally be filtered by thread, which is how
        the marker connection is dropped (its thread id is in markers.csv).

    The one statement that defeats a plain text list is the driver's own revision
    readback in performance/runtime/load.py: `select scope,revision from
    conditional_read_revision order by scope`, run twice at every window boundary. It
    reads the same table as the application's revision SELECT, so the table name alone
    would over-exclude; what separates them is that the application always binds a
    parameter (`WHERE scope = ?`) while the driver writes a literal-free full scan. A
    digest for that table with no placeholder is therefore the driver, never a request.
    """
    if digest_text in EXCLUDED_DIGEST_TEXT:
        return True
    # The application never reads Performance Schema, so any statement that names it
    # came from the harness: the sampler and the driver's table-readback both run with
    # runtime_test as their default schema, which would otherwise let them through the
    # per-schema filter.
    if "performance_schema" in (digest_text or "").lower():
        return True
    return "conditional_read_revision" in (digest_text or "") and "?" not in digest_text


# One statement class per digest, keyed off its normalised text. The design asks for
# complete versus associated list SQL, authentication/authorisation SQL, and the
# revision SELECT/UPDATE pair to be reported separately.
CLASSES = ("revision-select", "revision-update", "auth", "journal-write",
           "notification", "task-linked", "task-list", "other")


def classify(digest_text):
    text = (digest_text or "").lower()
    if "conditional_read_revision" in text:
        return "revision-update" if text.startswith(("update", "insert", "replace")) \
            else "revision-select"
    if "app_user" in text or "auth_session" in text:
        return "auth"
    if "notification" in text:
        return "notification"
    if text.startswith(("insert", "update", "delete", "replace")) and "journal" in text:
        return "journal-write"
    if "task_user" in text:
        return "task-linked"
    if "task" in text:
        return "task-list"
    return "other"


def rows(path):
    with path.open(encoding="utf-8", newline="") as source:
        return list(csv.DictReader(source))


def utc(ms):
    return dt.datetime.fromtimestamp(ms / 1000, dt.timezone.utc).isoformat(
        timespec="milliseconds").replace("+00:00", "Z")


def number(value):
    return NA if value in ("", None, NA) else float(value)


def p95(values):
    """Design decision: ascending raw samples, item ceil(0.95 x n), 1-based."""
    ordered = sorted(values)
    return ordered[math.ceil(0.95 * len(ordered)) - 1] if ordered else NA


def mean_of(values):
    return round(mean(values), 3) if values else NA


def pct(part, whole):
    return round(100 * part / whole, 3) if whole else NA


def ps_to_ms(value):
    return round(value / PS_PER_MS, 3) if value != NA else NA


def windows(folder):
    """Window boundaries in run order, `start`/`end` as UTC milliseconds."""
    return rows(folder / "windows.csv")


def within(window):
    return int(window["start"]), int(window["end"])


def join_os(series, start, end):
    """Keep only readings whose interval lies inside the window."""
    return [r for r in series if start <= r[0] <= end]


class Anchor:
    """Maps a Performance Schema picosecond timer onto UTC milliseconds.

    Each window edge carries a marker statement whose `TIMER_START`/`TIMER_END`
    and the UTC stamps recorded around it bound the same interval. Two markers per
    edge expose drift: if the repeats disagree the window is reported as N/A rather
    than silently averaged.
    """

    def __init__(self, offset_ps, drift_ps, basis):
        self.offset_ps = offset_ps
        self.drift_ps = drift_ps
        self.basis = basis

    def to_ms(self, timer_start_ps):
        return (timer_start_ps + self.offset_ps) / PS_PER_MS

    @property
    def drift_ms(self):
        return round(self.drift_ps / PS_PER_MS, 3)


def marker_pairs(folder):
    """Group marker rows by (window, edge) in execution order."""
    groups = defaultdict(list)
    for row in rows(folder / "markers.csv"):
        groups[(row["window"], row["edge"])].append(row)
    for key in groups:
        groups[key].sort(key=lambda r: int(r["seq"]))
    return groups


def anchor(groups, window, edge):
    """Offset for one window edge, or (None, reason) when unusable.

    `t0_ms`/`t1_ms` are the UTC stamps taken immediately before and after the
    marker statement, so `t0 - TIMER_START` and `t1 - TIMER_END` estimate the same
    offset from both ends. Their spread is the marker's own overhead, and the
    spread between repeats is the drift.
    """
    found = groups.get((window, edge)) or []
    if not found:
        return None, f"缺少 {window}/{edge} 标记"
    offsets = []
    for row in found:
        start, end = number(row["timer_start"]), number(row["timer_end"])
        if start == NA or end == NA:
            return None, f"{window}/{edge} 标记计时未开启"
        offsets.append((float(row["t0_ms"]) * PS_PER_MS - start,
                        float(row["t1_ms"]) * PS_PER_MS - end))
    starts = [a for a, _ in offsets]
    ends = [b for _, b in offsets]
    basis = round(mean(starts + ends))
    drift = max(max(starts) - min(starts), max(ends) - min(ends))
    return Anchor(basis, drift, len(found)), None
