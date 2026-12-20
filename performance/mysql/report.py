"""Replay the three facility-A checks, compare tiers, publish and render.

    python report.py mysql-preflight <capture>...
    python report.py mysql <capture>...
    python report.py pool <capture>...
    python report.py publish <calibration> <measurement>
    python report.py render

A capture is `performance/.database/<run>/<vu>`. `publish` copies an allow-listed set
of files into `performance/evidence/database/`, and `render` writes
`performance/database.md` from those published copies, so the report can only ever
describe committed evidence.
"""
import argparse
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from checks import check_windows, preflight, require   # noqa: E402
from tables import aggregate, render, table           # noqa: E402

ROOT = Path(__file__).resolve().parents[1]
ARCHIVE = ROOT / "evidence" / "database"
FILES = ("preflight.txt", "profile.txt", "cmdline.txt", "network.txt",
         "affiliation.txt", "baseline.txt", "windows.csv", "samples.csv",
         "markers.csv", "mysql.csv", "statements.csv", "transactions.csv",
         "sample.csv", "locks.csv", "pool.csv", "iostat.txt", "explain.txt",
         "requests.jtl")
OPTIONAL = {"requests.jtl"}


def validate(folder, command):
    peaks = preflight(folder)
    if command != "mysql-preflight":
        check_windows(folder, command)
    return peaks


def compare(captures, command):
    """Print the same measurements the report carries, straight from the evidence."""
    if command == "mysql":
        summary, classes, transactions, http = [], [], [], []
        for folder in captures:
            data = aggregate(folder)
            summary.extend(data["summary"])
            classes.extend(data["classes"])
            transactions.extend(data["transactions"])
            http.extend(data["http"])
        print(table(summary, dict(vu="人数", window="窗口", requests="请求数",
                                  p95_ms="接口 P95 ms", avg_ms="平均 ms",
                                  rps="请求/s", error_pct="错误 %",
                                  sql_calls="SQL 次数",
                                  sql_samples="SQL 样本", lock_samples="锁采样点",
                                  lock_ticks="有等待点", deadlock_delta="死锁 Δ")))
        print(table(http, dict(vu="人数", window="窗口", label="标签", role="角色",
                               page="页面", mode="模式", requests="请求数",
                               avg_ms="平均 ms", p95_ms="P95 ms", rps="请求/s",
                               error_pct="错误 %")))
        print(table(classes, dict(vu="人数", window="窗口", sql_class="类型",
                                  sql_calls="次数", per_request="每请求",
                                  sql_p95_ms="SQL P95 ms", rows_examined="扫描行")))
        print(table(transactions, dict(vu="人数", window="窗口", transactions="事务数",
                                       journal_transactions="含日志写入",
                                       journal_statements="其中语句数",
                                       journal_tx_p95_ms="事务 P95 ms")))
        return
    if command == "pool":
        pool = []
        for folder in captures:
            pool.extend(aggregate(folder)["pool"])
        print(table(pool, dict(vu="人数", window="窗口", pool="pool", ticks="5s 点",
                               active_max="active 峰值", maximum="max",
                               active_ratio="active/max", pending_max="pending 峰值",
                               pending_longest_run="连续等待点",
                               acquire_ms="获取均值 ms", timeouts="超时")))


def tier_dirs(run):
    return sorted([p for p in run.iterdir() if p.is_dir() and p.name.isdigit()],
                  key=lambda p: int(p.name))


def copy_capture(source, dest, sizes=None):
    chosen = [str(v) for v in sizes] if sizes else [p.name for p in tier_dirs(source)]
    for size in chosen:
        folder = source / size
        if not folder.exists():
            continue
        for command in ("mysql", "pool"):
            validate(folder, command)
        target = dest / size
        target.mkdir(parents=True, exist_ok=True)
        for name in FILES:
            if not (folder / name).exists():
                if name in OPTIONAL:
                    continue
                raise FileNotFoundError(folder / name)
            lines = (folder / name).read_text(encoding="utf-8").splitlines()
            if name == "iostat.txt":
                # Drop the kernel banner: it carries the machine hostname, not a reading.
                lines = ["Linux iostat UTC"] + lines[1:]
            if name == "cmdline.txt":
                lines = [" ".join(line.split()) for line in lines]
            (target / name).write_text("\n".join(line.rstrip() for line in lines).rstrip()
                                       + "\n", encoding="utf-8", newline="\n")
    (dest / "version.txt").write_text((source / "version.txt").read_text().strip() + "\n",
                                      encoding="utf-8", newline="\n")
    (dest / "service.txt").write_text((source / "service.txt").read_text(), encoding="utf-8",
                                      newline="\n")


def captures_of(paths):
    """Accept either a run directory or one capture tier; both are named on the CLI."""
    found = []
    for path in paths:
        if (path / "windows.csv").exists():
            found.append(path)
            continue
        found.extend(candidate for candidate in tier_dirs(path)
                     if (candidate / "windows.csv").exists())
    return found


LIVE = ROOT / ".database"


def default_runs():
    """Newest capture on this machine, else the published pair.

    The three check commands are what a human runs right after a tier finishes, so
    they read the local capture unless there is none; `render` only ever reads the
    published copies.
    """
    if LIVE.is_dir():
        local = sorted(path for path in LIVE.iterdir() if path.is_dir())
        if local:
            return local[-1:], False
    require((ARCHIVE / "runs.txt").exists(), "还没有采集目录，也没有已发布的分档")
    return [ARCHIVE / name for name in
            (ARCHIVE / "runs.txt").read_text(encoding="utf-8").splitlines()], True


def network_baseline(text):
    """The checked listeners only: server and management ports.

    A capture also records unrelated loopback sockets (MySQL X, health probes, and
    kernel-chosen source ports); those must not make two tiers look like different
    baselines. The port map and the LISTEN rows for exactly those two ports are the
    baseline the preflight checks.
    """
    ports = {}
    for line in text.splitlines():
        if line.startswith("port "):
            _, _, rest = line.partition(" ")
            label, _, value = rest.partition(" ")
            ports[int(value)] = label
    kept = [f"port {label} {port}" for port, label in sorted(ports.items())]
    for line in text.splitlines():
        fields = line.split()
        if len(fields) != 2 or fields[1] != "0A":
            continue
        try:
            port = int(fields[0].partition(":")[2], 16)
        except ValueError:
            continue
        if port in ports:
            kept.append(f"{ports[port]} {fields[0]} {fields[1]}")
    return sorted(kept)


def main():
    cli = argparse.ArgumentParser()
    cli.add_argument("command", choices=("mysql-preflight", "mysql", "pool",
                                         "publish", "render"))
    cli.add_argument("runs", type=Path, nargs="*")
    args = cli.parse_args()

    if args.command == "publish":
        require(len(args.runs) == 2, "需要同时给出试跑与正式运行目录")
        for source in args.runs:
            copy_capture(source, ARCHIVE / source.name)
        (ARCHIVE / "runs.txt").write_text("".join(p.name + "\n" for p in args.runs),
                                          encoding="utf-8", newline="\n")
        return

    if args.command == "render":
        runs = [ARCHIVE / name for name in
                (ARCHIVE / "runs.txt").read_text(encoding="utf-8").splitlines()]
        require(runs, "没有已发布的分档")
        published = True
    elif args.runs:
        runs, published = args.runs, False
    else:
        runs, published = default_runs()

    captures = captures_of(runs)
    require(captures, "没有可用的采集目录")

    if published:
        names = [folder.name for folder in captures]
        require("2" in names and any(name in ("10", "30", "50", "100", "200")
                                     for name in names),
                "分档不完整：需要 2 人校准和至少一个正式档（10/30/50/100/200）")
        # Calibration and measurement may use different collector commits. What has
        # to match is the measured service: same jar SHA256 and same pandora_server
        # source tree. The original version.txt stays as each run's tool commit.
        service = set()
        for folder in captures:
            facts = (folder.parent / "service.txt").read_text(encoding="utf-8")
            require("service_jar_sha256=" in facts and "service_source_tree=" in facts,
                    f"{folder.parent.name}/service.txt 缺少服务包标识")
            service.add(facts.strip())
        require(len(service) == 1, "分档来自不同服务包：jar SHA256 或服务源码 tree 不一致")
        for name in ("network.txt", "profile.txt", "cmdline.txt"):
            records = [(folder / name).read_text(encoding="utf-8") for folder in captures]
            if name == "network.txt":
                records = [network_baseline(record) for record in records]
            require(all(record == records[0] for record in records),
                    f"分档基线不一致：{name}")

    for folder in captures:
        if args.command == "render":
            validate(folder, "mysql")
            validate(folder, "pool")
        else:
            validate(folder, args.command)

    if args.command == "render":
        render(ROOT, captures)
    elif args.command != "publish":
        compare(captures, args.command)


if __name__ == "__main__":
    try:
        main()
    except (OSError, KeyError, ValueError, IndexError) as exc:
        sys.exit(f"database evidence N/A: {exc}")
