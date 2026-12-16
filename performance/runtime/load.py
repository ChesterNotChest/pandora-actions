"""Small shared JMeter driver for facility A/B office traffic.

The HTTP request mix lives in performance/runtime/load.jmx + load.groovy. This
module only orchestrates windows, window markers, database revision checks and
merges JMeter's per-request samples/JTL. mysql/traffic.py imports this module
and reuses the same driver with its Performance Schema Boundary marker.
"""
import csv
import os
import shutil
import socket
import subprocess
import sys
import tempfile
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent
JMX = HERE / "load.jmx"
FLOW = HERE / "load.groovy"
JMETER_BIN = os.environ.get("JMETER_BIN") or shutil.which("jmeter") or "/opt/jmeter/bin/jmeter"

from fixture import seed  # noqa: E402,F401 - reused by mysql/traffic.py

out_dir = Path("/out")
state_dir = None
db = None
mark = lambda name: None
samples = None
windows = None
password = None
phase = "init"


def ms():
    return time.time_ns() // 1000000


def require(ok, reason):
    if not ok:
        raise RuntimeError(reason)


def jmeter_command(args):
    if os.name == "nt" and JMETER_BIN.lower().endswith(".bat"):
        return ["cmd", "/c", JMETER_BIN] + args
    if os.name == "nt" and JMETER_BIN.lower().endswith(("jmeter", "jmeter.sh")):
        bash = os.environ.get("BASH_BIN") or shutil.which("bash") or "bash"
        return [bash, JMETER_BIN] + args
    return [JMETER_BIN] + args


def configure(out, cursor, mark_fn, password_value):
    global out_dir, db, mark, password, samples, windows, state_dir
    out_dir = Path(out)
    out_dir.mkdir(parents=True, exist_ok=True)
    db = cursor
    mark = mark_fn
    password = password_value
    state_dir = Path(tempfile.mkdtemp(prefix="runtime-load-state-"))
    sample_file = (out_dir / "samples.csv").open("w", buffering=1, newline="")
    window_file = (out_dir / "windows.csv").open("w", buffering=1, newline="")
    samples = _KeepOpen(sample_file, csv.writer(sample_file, lineterminator="\n"))
    windows = _KeepOpen(window_file, csv.writer(window_file, lineterminator="\n"))
    samples.writer.writerow(
        "window utc_ms elapsed_ms label role user bucket path page mode status error".split())
    windows.writer.writerow(
        "window vu start end authorization notifications tasks task_fetch notification_fetch".split())


class _KeepOpen:
    def __init__(self, stream, writer):
        self.stream = stream
        self.writer = writer

    def writerow(self, row):
        self.writer.writerow(row)
        self.stream.flush()


def reads():
    db.execute("""select object_name,count_fetch from performance_schema.table_io_waits_summary_by_table
                  where object_schema='runtime_test' and object_name in ('task','notification')""")
    return dict(db.fetchall())


def revisions():
    db.execute("select scope,revision from conditional_read_revision order by scope")
    return dict(db.fetchall())


def _read_capture_rows(work):
    found = []
    for path in sorted(work.glob("samples-*.csv")):
        with path.open(encoding="utf-8", newline="") as stream:
            found.extend(csv.DictReader(stream))
    return found


def _merge_jtl(jtl):
    if not jtl.exists():
        return
    merged = out_dir / "requests.jtl"
    with jtl.open(encoding="utf-8", newline="") as stream:
        reader = csv.reader(stream)
        head = next(reader, None)
        if head is None:
            return
        exists = merged.exists() and merged.stat().st_size > 0
        with merged.open("a" if exists else "w", encoding="utf-8", newline="") as out:
            writer = csv.writer(out, lineterminator="\n")
            if not exists:
                writer.writerow(head)
            for row in reader:
                writer.writerow(row)


def run_window(name, count, duration=0, props=None):
    global phase
    phase = name
    props = dict(props or {})
    before = revisions()
    old = reads()
    mark(name)
    work = out_dir / "work" / name.replace("/", "_")
    if work.exists():
        shutil.rmtree(work)
    work.mkdir(parents=True)
    jtl_dir = out_dir / "jtl"
    jtl_dir.mkdir(parents=True, exist_ok=True)
    jtl = jtl_dir / f"{name.replace('/', '_')}.jtl"
    if jtl.exists():
        jtl.unlink()
    log = out_dir / "jtl" / f"{name.replace('/', '_')}.log"
    manifest = out_dir / "manifest.json"
    all_props = dict(
        baseUrl=os.environ.get("APP_URL", "http://127.0.0.1:8080"),
        window=name, captureDir=str(work), stateDir=str(state_dir),
        manifestFile=str(manifest), flowScript=str(FLOW),
    )
    all_props.update(props)
    start_at = None
    if duration:
        all_props["duration_ms"] = duration * 1000
    args = [
        "-n", "-t", str(JMX), "-l", str(jtl), "-j", str(log),
        "-Jjmeter.save.saveservice.subresults=true",
        "-Jjmeter.save.saveservice.thread_counts=true",
    ] + [f"-J{k}={v}" for k, v in all_props.items()]
    env = os.environ.copy()
    env["PERF_PASSWORD"] = password
    env.pop("JMETER_BIN", None)
    barrier = work / "barrier"
    with open(out_dir / "jmeter.stdout", "ab") as stdout:
        proc = subprocess.Popen(jmeter_command(args), cwd=str(HERE.parents[1]), env=env,
                                stdout=stdout, stderr=subprocess.STDOUT)
        if duration:
            expected = sum(int(props.get(key, 0) or 0) for key in
                           ("poll_threads", "notify_threads", "browse_threads", "journal_threads"))
            deadline = time.time() + 180
            ready = []
            while time.time() < deadline and proc.poll() is None:
                if barrier.exists():
                    ready = [p for p in barrier.iterdir() if p.name != "go"]
                if len(ready) >= expected:
                    break
                time.sleep(0.2)
            if proc.poll() is not None or len(ready) < expected:
                proc.kill()
                proc.wait(timeout=15)
                require(False, f"JMeter {name} did not reach start barrier "
                               f"({len(ready)}/{expected}); see {log}")
            # All worker threads are compiled and waiting; align their first timers.
            start_at = ms() + 2500
            (barrier / "go").write_text(str(start_at), encoding="utf-8")
        limit = (duration + 120 if duration else 180)
        try:
            returncode = proc.wait(timeout=limit)
        except subprocess.TimeoutExpired:
            proc.kill()
            proc.wait(timeout=15)
            returncode = proc.returncode
    require(returncode == 0, f"JMeter {name} failed rc={returncode}; see {log}")
    rows = _read_capture_rows(work)
    require(rows, f"no runtime samples captured for window {name}")
    for row in rows:
        samples.writerow([
            row["window"], row["utc_ms"], row["elapsed_ms"], row["label"], row["role"],
            row["user"], row["bucket"], row["path"], row["page"], row["mode"],
            row["status"], row["error"],
        ])
    if duration:
        start, end = start_at, start_at + duration * 1000
    else:
        starts = [int(r["utc_ms"]) for r in rows]
        ends = [int(r["utc_ms"]) + float(r["elapsed_ms"]) for r in rows]
        start, end = min(starts), int(round(max(ends)))
    _merge_jtl(jtl)
    shutil.rmtree(work, ignore_errors=True)
    mark("end")
    after = revisions()
    new = reads()
    task_delta = new["task"] - old["task"] if "task" in old and "task" in new else "N/A"
    notification_delta = (new["notification"] - old["notification"]
                          if "notification" in old and "notification" in new else "N/A")
    windows.writerow([name, count, start, end, *[after[k] - before[k] for k in sorted(before)],
                      task_delta, notification_delta])
    if name in ("warm", "recovery", "stable"):
        require(before == after, "Shared revision changed inside stable group")
    if name == "mixed":
        require(after["notifications"] - before["notifications"] == count,
                "notification revision delta does not match mixed writers")
        require(all(before[k] == after[k] for k in ("tasks", "authorization")),
                "task/authorization revision changed inside mixed window")


def duration_windows(vu):
    windows = []
    for name, duration in [("warm", 60), ("mixed", 600), ("recovery", 180)]:
        if name == "recovery" and vu not in (50, 200):
            continue
        count = 10 if name == "recovery" else vu
        if vu < 10:
            duration = 60
        windows.append((name, count, duration,
                        count if name == "mixed" else 0))
    return windows


def exercise(vu):
    for n in range(1, 6 if vu >= 10 else 2):
        run_window(f"login-{n}", vu, props={"login_threads": vu})
        run_window(f"probe-{n}", vu, props={"probe_threads": vu})
    run_window("cold", vu, props={"cold_threads": vu})
    run_window("stable", vu, props={"stable_threads": vu})
    for name, count, duration, journal_threads in duration_windows(vu):
        props = {
            "poll_threads": count, "notify_threads": count, "browse_threads": count,
            "journal_threads": journal_threads,
            "poll_loops": duration // 15, "notify_loops": duration // 60,
            "browse_loops": duration // 60,
        }
        run_window(name, count, duration=duration, props=props)
    run_window("readback", vu, props={"readback_threads": vu})
    run_window("mutation", 1, props={"mutation_threads": 1, "userIndex": 1})
    run_window("invalidated", vu, props={"invalidated_threads": vu})


def socket_mark(control, channel):
    def mark_fn(name):
        control.sendall((name + "\n").encode())
        stamp = int(channel.readline())
        require(abs(stamp - ms()) < 1000, "Clock mismatch")
    return mark_fn


def main(vu):
    password_value = seed()
    with socket.create_connection(("127.0.0.1", 9191), timeout=30) as control, \
            control.makefile("rb") as channel:
        import pymysql
        with pymysql.connect(host="127.0.0.1", user="fixture", database="runtime_test",
                             password=os.environ["DB_PASSWORD"], autocommit=True) as conn:
            configure(out_dir, conn.cursor(), socket_mark(control, channel), password_value)
            exercise(vu)


if __name__ == "__main__":
    main(int(sys.argv[1]))
