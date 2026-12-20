"""Replay module A checks and render performance/auth-tasks.md from committed evidence."""
from __future__ import annotations

import csv
import math
import sys
from collections import defaultdict
from pathlib import Path

from checks import LABELS, check_label, check_samples, rows, require

ROOT = Path(__file__).resolve().parents[2]
EVIDENCE = ROOT / "performance" / "evidence" / "auth-tasks"


def stats(values, seconds, errors=0):
    if not values:
        return dict(n=0, avg_ms="N/A", p95_ms="N/A", rps="N/A", error_pct="N/A")
    ordered = sorted(values)
    p95 = ordered[max(0, math.ceil(0.95 * len(ordered)) - 1)]
    return dict(n=len(values), avg_ms=round(sum(values) / len(values), 3),
                p95_ms=round(p95, 3), rps=round(len(values) / seconds, 3) if seconds else "N/A",
                error_pct=round(100.0 * errors / len(values), 3))


def actual_seconds(group):
    """Samples store utc_ms at completion: start = utc_ms - elapsed_ms."""
    ends = [int(r["utc_ms"]) for r in group]
    starts = [int(r["utc_ms"]) - float(r["elapsed_ms"]) for r in group]
    return max(0.001, (max(ends) - min(starts)) / 1000)


def table(data, cols):
    return "\n".join(["|" + "|".join(cols.values()) + "|", "|" + "---|" * len(cols)] +
                     ["|" + "|".join(str(row.get(k, "")) for k in cols) + "|" for row in data])


def run_dirs():
    runs_txt = EVIDENCE / "runs.txt"
    runs = [line.strip() for line in runs_txt.read_text(encoding="utf-8").splitlines() if line.strip()]
    return [(name, EVIDENCE / name) for name in runs]


def validate_all():
    runs = run_dirs()
    require(len(runs) >= 2, "runs.txt must list calibration and measurement")
    for name, run in runs:
        tiers = [p for p in sorted(run.iterdir(), key=lambda x: int(x.name) if x.name.isdigit() else 999)
                 if p.is_dir() and (p / "samples.csv").exists()]
        require(tiers, f"no tiers in {name}")
        for tier in tiers:
            check_samples(tier)
            print(name, tier.name, "OK")
    return runs


def render():
    validation_error = None
    try:
        runs = validate_all()
    except ValueError as error:
        validation_error = error
        runs = run_dirs()
    calibration_name, calibration = runs[0]
    measure_name, measure = runs[-1]
    lines = []
    add = lines.append
    version = (measure / "version.txt").read_text(encoding="utf-8").strip()
    add("# 模块 A 登录与任务列表负载观测")
    add(f"正式运行 [{measure_name}](evidence/auth-tasks/{measure_name})，"
        f"校准 [{calibration_name}](evidence/auth-tasks/{calibration_name})。"
        f"采集版本 `{version}`。样本来自本机隔离测试库（MySQL 9.3）与单个应用实例，"
        "使用 JMeter 5.6.3 执行 `performance/auth-tasks.jmx`。结果仅反映本次机器与合成数据。")
    add("## 任务列表标签")
    add("每档先预热 60 秒，再以 `task_pace_ms` 独立节奏采样 10 分钟（校准为 60 秒）。"
        "员工与部门负责人分别按种子清单断言 total、有序 ID 与 last；样本按 label/role 分开统计。")
    task_rows = []
    login_rows = []
    conditional_rows = []
    index_rows = []
    for run_name, run in runs:
        for tier in sorted([p for p in run.iterdir() if p.is_dir() and p.name.isdigit()],
                           key=lambda p: int(p.name)):
            vu = int(tier.name)
            windows = {r["window"]: r for r in rows(tier / "windows.csv")}
            samples = rows(tier / "samples.csv")
            measured = [r for r in samples if r["window"] == "task-load"]
            for label in ("task-default", "task-filter", "task-deep"):
                for role in ("head", "employee"):
                    group = [r for r in measured if r["label"] == label and r["role"] == role]
                    if not group:
                        continue
                    seconds = actual_seconds(group)
                    values = [float(r["elapsed_ms"]) for r in group]
                    st = stats(values, seconds, sum(1 for r in group if r["error"]))
                    task_rows.append(dict(run=run_name, vu=vu, label=label, role=role,
                                          n=st["n"], ok200=sum(1 for r in group if r["code"] == "200"),
                                          avg_ms=st["avg_ms"], p95_ms=st["p95_ms"],
                                          rps=st["rps"], errors=sum(1 for r in group if r["error"]),
                                          error_pct=st["error_pct"]))
            login = [r for r in samples if r["label"] == "login-batch" and r["window"] == "login"]
            batches = defaultdict(list)
            for r in login:
                batches[int(r["batch"])].append(r)
            spans = [max(int(r["utc_ms"]) for r in g) -
                     min(int(r["utc_ms"]) - float(r["elapsed_ms"]) for r in g)
                     for g in batches.values()]
            seconds = sum(max(1, s) for s in spans) / 1000
            st = stats([float(r["elapsed_ms"]) for r in login], seconds,
                       sum(1 for r in login if r["error"]))
            login_rows.append(dict(run=run_name, vu=vu, batches=len(batches), seconds=round(seconds, 3),
                                   n=st["n"], ok200=sum(1 for r in login if r["code"] == "200"),
                                   avg_ms=st["avg_ms"], p95_ms=st["p95_ms"], rps=st["rps"],
                                   error_pct=st["error_pct"],
                                   probe=sum(1 for r in samples if r["window"] == "login"
                                             and r["label"] == "auth-me-probe"),
                                   probe_ok=sum(1 for r in samples if r["window"] == "login"
                                                and r["label"] == "auth-me-probe" and r["code"] == "200")))
            for window in ("prime", "stable", "mutate"):
                group = [r for r in samples if r["window"] == window and r["label"] != "session-setup"]
                by_label = defaultdict(list)
                for r in group:
                    by_label[r["label"]].append(r)
                for label, items in sorted(by_label.items()):
                    seconds = actual_seconds(items)
                    st = stats([float(r["elapsed_ms"]) for r in items], seconds,
                               sum(1 for r in items if r["error"]))
                    conditional_rows.append(dict(run=run_name, vu=vu, window=window, label=label,
                                                 n=st["n"],
                                                 ok200=sum(1 for r in items if r["code"] == "200"),
                                                 status304=sum(1 for r in items if r["code"] == "304"),
                                                 p95_ms=st["p95_ms"], error_pct=st["error_pct"],
                                                 task_fetch=windows[window]["task_fetch"]))
            for window in ("index-prime", "index-replay", "index-control"):
                group = [r for r in samples if r["window"] == window and r["label"] == "task-index-miss"]
                if group:
                    index_rows.append(dict(run=run_name, vu=vu, window=window,
                                           mode=group[0]["mode"], code=group[0]["code"],
                                           task_fetch=windows[window]["task_fetch"],
                                           elapsed_ms=group[0]["elapsed_ms"]))
    add(table(task_rows, dict(run="运行", vu="人数", label="标签", role="角色", n="样本", ok200="200",
                              avg_ms="均值 ms", p95_ms="P95 ms", rps="请求/s",
                              errors="错误", error_pct="错误率 %")))
    add("### 集中登录")
    add("每档 5 批，每批每人一次登录，批次通过同步定时器同时起跑；`auth-me-probe` 独立采样并核对账号身份，不计入登录耗时。")
    add(table(login_rows, dict(run="运行", vu="人数", batches="批次数", seconds="批次秒合计", n="登录样本",
                               ok200="登录 200", avg_ms="均值 ms", p95_ms="P95 ms", rps="批次请求/s",
                               error_pct="错误率 %", probe="探测样本", probe_ok="探测 200")))
    add("### 条件读取、失效与索引缺失")
    add("`stable` 窗口冻结写入，页面表示索引命中时返回 304 且任务表读取增量为 0；"
        "`mutate` 通过业务路径编辑任务并验证失效重算；`index-replay` 在受控重启后带原 ETag 重放，"
        "完整列表 SQL 导致 task 表读取增量 > 0；`index-control` 紧随其后命中提前 304，增量为 0。")
    add(table(conditional_rows, dict(run="运行", vu="人数", window="阶段", label="标签", n="样本",
                                     ok200="200", status304="304", p95_ms="P95 ms",
                                     error_pct="错误率 %", task_fetch="task 行读取 Δ")))
    add(table(index_rows, dict(run="运行", vu="人数", window="窗口", mode="模式", code="状态码",
                               task_fetch="task 行读取 Δ", elapsed_ms="耗时 ms")))
    add("### 复现与证据")
    add("```bash")
    add("bash performance/auth-tasks.sh calibrate")
    add("bash performance/auth-tasks.sh measure")
    add("bash performance/auth-tasks.sh publish <calibration> <measurement>")
    add("bash performance/auth-tasks.sh task-default   # 逐项机械检查，标签同 test-plan")
    add("```")
    add("原始样本见 `samples.csv`（window/batch/utc_ms/elapsed_ms/label/uid/role/query/page/mode/code/error/etag），"
        "阶段边界与 task 表读取增量见 `windows.csv`，JMeter 原始记录见 `requests.jtl`，"
        "数据基线见 `baseline.json` 与 `manifest.json`。所有账号、任务、通知与日志均为合成数据，未保存真实口令、令牌或正文。")
    method = ROOT / "performance" / "auth-tasks" / "method.md"
    if method.exists():
        add(method.read_text(encoding="utf-8").strip())
    (ROOT / "performance" / "auth-tasks.md").write_text("\n\n".join(lines) + "\n",
                                                        encoding="utf-8", newline="\n")
    if validation_error is not None:
        raise validation_error


def main():
    args = sys.argv[1:]
    if not args or args[0] in ("render", "publish"):
        render()
        return
    label = args[0]
    if label not in LABELS:
        raise SystemExit(f"unknown label {label}")
    runs = run_dirs()
    checked = 0
    for name, run in runs:
        for tier in sorted([p for p in run.iterdir() if p.is_dir() and (p / "samples.csv").exists()],
                           key=lambda p: int(p.name) if p.name.isdigit() else 999):
            check_samples(tier)
            require(any(r["label"] == label for r in rows(tier / "samples.csv")),
                    f"{name}/{tier.name} missing {label}")
            checked += 1
    print(label, "OK", f"({checked} tiers)")


if __name__ == "__main__":
    main()
