"""Readers and joins for the isolated runtime capture, all times UTC milliseconds."""
import csv
import datetime as dt
import math
import re
from collections import Counter
from statistics import mean

NA = "N/A"


def rows(path):
    with path.open(encoding="utf-8", newline="") as source:
        return list(csv.DictReader(source))


def stamp(value):
    return round(dt.datetime.fromisoformat(value.replace("+0000", "+00:00")).timestamp()*1000)


def utc(value):
    return dt.datetime.fromtimestamp(value/1000, dt.timezone.utc).isoformat(timespec="milliseconds").replace("+00:00", "Z")


def os_metrics(directory):
    """pidstat -h -H and vmstat -t (skip the initial since-boot line)."""
    process, host = [], []
    for line in (directory/"pidstat.txt").read_text().splitlines():
        fields = line.split()
        if fields and fields[0].isdigit() and fields[-1] == "java" and fields[2] == "1":
            process.append((1000*int(fields[0]), float(fields[7]), int(fields[12])))
    for line in (directory/"vmstat.txt").read_text().splitlines():
        fields = line.split()
        if fields and fields[0].isdigit():
            host.append((stamp("T".join(fields[-2:])+"+00:00"), 100-int(fields[14])))
    return process, host[1:]


def gc_events(directory):
    path = directory/"gc.txt"
    lines = (path if path.exists() else directory/"gc.log").read_text().splitlines()
    events = []
    for line in lines:
        match = re.match(r"^\[([^]]+)\].*\[gc\s*\] GC\((\d+)\) Pause .* ([0-9.]+)ms$", line)
        if match:
            end = stamp(match[1])
            duration = float(match[3])
            events.append((end-duration, end, duration, int(match[2])))
    return events, [stamp(line[1:line.index("]")]) for line in [lines[0], lines[-1]]]


def rounded(number):
    return round(number, 3)


def stats(samples, seconds):
    times = sorted(float(r["elapsed_ms"]) for r in samples)
    n = len(times)
    errors = Counter(r["error"] for r in samples if r["error"])
    statuses = Counter(r["status"] for r in samples)
    return dict(n=n, ok200=statuses["200"], status304=statuses["304"],
                avg_ms=rounded(mean(times)) if n else NA,
                p95_ms=times[math.ceil(n*.95)-1] if n else NA,
                rps=rounded(n/seconds) if seconds > 0 else NA,
                error_pct=rounded(100*sum(errors.values())/n) if n else NA,
                errors=" ".join(f"{key}x{count}" for key, count in sorted(errors.items())) or "-")


def request_interval(row):
    start = int(row["utc_ms"])
    return start, start+float(row["elapsed_ms"])


def peak(samples):
    # Requests from one VU are sequential. Millisecond start stamps and
    # fractional elapsed times can otherwise count the same user twice.
    events = []
    for i, r in enumerate(samples):
        a, b = request_interval(r)
        if b > a:
            user = r.get("user", str(i))
            events.extend([(a, 1, user), (b, -1, user)])
    live = Counter()
    high = 0
    for _, delta, user in sorted(events):
        live[user] += delta
        if not live[user]:
            del live[user]
        high = max(high, len(live))
    return high


def average(values):
    return rounded(mean(values)) if values else NA


def resource(points, process, host, pauses, start, end):
    good = [r for r in points if r["kind"] != "failed"]
    first, last = good[0], good[-1]
    elapsed = int(last["utc_ms"])-int(first["utc_ms"])

    def delta(key):
        return int(last[key])-int(first[key])

    def maximum(key):
        return max((int(r[key]) for r in good if r[key] != NA), default=NA)

    # Only include full 5-second OS intervals. Login batches have separate JMX CPU boundaries.
    proc = [r for r in process if start+5000 <= r[0] <= end]
    machine = [r for r in host if start+5000 <= r[0] <= end]
    events = [r[2] for r in pauses if r[0] < end and r[1] > start]
    return dict(points=sum(r["kind"]=="tick" for r in good), failed=len(points)-len(good),
                busy=maximum("busy"), threads=maximum("threads"), recv_q=maximum("recv_q"),
                requests=delta("requests"), http_errors=delta("errors"),
                cpu_ms=rounded(delta("cpu_ns")/1e6), cpu_pct=rounded(delta("cpu_ns")/elapsed/10000) if elapsed else NA,
                pid_pct=average([r[1] for r in proc]), host_pct=average([r[1] for r in machine]),
                rss_KiB=max((r[2] for r in proc), default=NA), heap_B=maximum("heap_B"),
                heap_end_B=last["heap_B"], gc_count=delta("gc_count"), gc_ms=delta("gc_ms"),
                pauses=len(events), pause_ms=rounded(sum(events)), longest_ms=max(events, default=NA),
                pending=maximum("pending"), os_points=len(proc), host_points=len(machine))
