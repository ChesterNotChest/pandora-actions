"""Replay independent checks or publish an allow-listed, reproducible local run."""
import argparse
from pathlib import Path
import sys

from checks import preflight, check_windows, require
from tables import aggregate, publish, table

ROOT = Path(__file__).resolve().parents[1]
ARCHIVE = ROOT/"evidence"/"runtime"
FILES = ("network.txt", "images.txt", "baseline.txt", "beans.txt", "preflight.txt",
         "pidstat.txt", "vmstat.txt", "jmx.csv", "windows.csv", "samples.csv", "gc.log")


def validate(folder, command):
    preflight(folder)
    if command != "runtime-preflight":
        check_windows(folder, command)
    print(folder.parent.name, folder.name, command, "OK")


def compare(captures, command):
    """Show the same measurements on replay as in the handoff, independent of Markdown."""
    data = []
    for directory in captures:
        summary, _, _, pauses = aggregate(directory)
        for row in summary:
            name = row["window"]
            if name in ("cold", "stable", "invalidated", "mixed", "recovery", "last-minute") or name.startswith("login-"):
                row["tail_gc"] = sum(1 for p in pauses if p["window"] == name and p["at_or_above_p95"])
                if name == "last-minute":
                    row["tail_gc"] = "see pauses.csv"
                data.append(row)
    common = ["instance", "window", "vu", "n", "p95_ms", "points", "failed"]
    fields = (["peak","busy","threads","recv_q","requests","http_errors","errors"] if command == "http"
              else ["cpu_ms","cpu_pct","host_pct","heap_B","rss_KiB","gc_count","pause_ms","tail_gc"])
    print(table(data, {key:key for key in common+fields}))


def copy_capture(source, dest, sizes=("2", "10", "30", "50")):
    for size in sizes:
        directory = source/size
        if not directory.exists():
            continue
        for check in ("http", "jvm"):
            validate(directory, check)
        target = dest/size
        target.mkdir(parents=True, exist_ok=True)
        for name in FILES:
            lines = (directory/name).read_text().splitlines()
            if name == "gc.log":
                # Keep event lines and clock bounds, omit address ranges.
                lines = [lines[0]] + [line for line in lines[1:-1] if " Pause " in line] + [lines[-1]]
                name = "gc.txt"
            if name == "pidstat.txt":
                lines[0] = "Linux pidstat UTC"
            if name == "preflight.txt":
                lines = [s.replace("\x00"," ") for s in lines]
            (target/name).write_text("\n".join(s.rstrip() for s in lines).rstrip()+"\n", newline="\n")
    (dest/"version.txt").write_text((source/"version.txt").read_text().strip()+"\n", newline="\n")


def main():
    cli = argparse.ArgumentParser()
    cli.add_argument("command", choices=("runtime-preflight", "http", "jvm", "publish", "render"))
    cli.add_argument("runs", type=Path, nargs="*")
    args = cli.parse_args()
    if args.command == "publish":
        require(len(args.runs) == 2, "provide calibration and measurement directories")
        for source in args.runs:
            copy_capture(source, ARCHIVE/source.name)
        (ARCHIVE/"runs.txt").write_text("".join(p.name+"\n" for p in args.runs), newline="\n")
        args.runs = []
    runs = args.runs or [ARCHIVE/r for r in (ARCHIVE/"runs.txt").read_text().splitlines()]
    captures = [run/size for run in runs for size in ("2","10","30","50") if (run/size).is_dir()]
    require(captures, "no captures")
    if not args.runs:
        require([d.name for d in captures] == ["2","10","30","50"], "missing run tiers")
        require(len({(d.parent/"version.txt").read_text().strip() for d in captures}) == 1, "mixed builds")
        for name in ("network.txt","images.txt","baseline.txt","preflight.txt"):
            records = [(d/name).read_text().splitlines() for d in captures]
            if name == "baseline.txt":
                records = [r[:-1] for r in records]
            if name == "preflight.txt":
                records = [r[-1] for r in records]  # SHA-256 and path of the server jar
            require(all(item == records[0] for item in records), "baseline differs: "+name)
    for directory in captures:
        if args.command in ("publish","render"):
            validate(directory, "http")
            validate(directory, "jvm")
        else:
            validate(directory, args.command)
    if args.command in ("publish","render"):
        require(not args.runs, "render reads the published runs")
        publish(ROOT, captures)
    elif args.command in ("http", "jvm"):
        compare(captures, args.command)


if __name__ == "__main__":
    try:
        main()
    except (OSError, KeyError, ValueError, IndexError) as exc:
        sys.exit(f"runtime evidence N/A: {exc}")
