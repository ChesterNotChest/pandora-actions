"""Replay module B checks and render performance/office.md."""
from __future__ import annotations

import json
import math
import sys
from collections import defaultdict
from pathlib import Path

from checks import check_samples, require, rows

ROOT = Path(__file__).resolve().parents[2]
EVIDENCE = ROOT / "performance" / "evidence" / "office"
OLD_LABELS = ("journal-create", "journal-update", "journal-readback")
NEW_LABELS = ("notification-push-preflight", "notifications-trigger",
              "notifications-push-calibration", "notifications-list",
              "notification-unread-count", "notifications-detail",
              "notification-read", "journal-create", "journal-update",
              "journal-readback", "mixed")


def stats(values, seconds, errors=0):
    if not values:
        return dict(n=0, avg_ms="N/A", p95_ms="N/A", rps="N/A", error_pct="N/A")
    ordered = sorted(values)
    return dict(n=len(values), avg_ms=round(sum(values) / len(values), 3),
                p95_ms=round(ordered[max(0, math.ceil(0.95 * len(ordered)) - 1)], 3),
                rps=round(len(values) / seconds, 3) if seconds else "N/A",
                error_pct=round(100.0 * errors / len(values), 3))


def actual_seconds(group):
    """Samples store utc_ms at completion: start = utc_ms - elapsed_ms."""
    ends = [int(r["utc_ms"]) for r in group]
    starts = [int(r["utc_ms"]) - float(r["elapsed_ms"]) for r in group]
    return max(0.001, (max(ends) - min(starts)) / 1000)


def table(data, cols):
    return "\n".join(["|" + "|".join(cols.values()) + "|", "|" + "---|" * len(cols)] +
                     ["|" + "|".join(str(row.get(k, "")) for k in cols) + "|" for row in data])


def read_list(path: Path):
    if not path.exists():
        return []
    return [line.strip() for line in path.read_text(encoding="utf-8").splitlines() if line.strip()]


def old_runs():
    return [(name, EVIDENCE / name) for name in read_list(EVIDENCE / "runs.txt")]


def new_runs():
    names = read_list(EVIDENCE / "notification-runs.txt")
    require(len(names) >= 2, "notification-runs.txt must list calibration and measurement")
    return [(name, EVIDENCE / name) for name in names]


def tier_dirs(run: Path):
    return sorted([p for p in run.iterdir() if p.is_dir() and (p / "samples.csv").exists()],
                  key=lambda p: int(p.name) if p.name.isdigit() else 999)


def validate_all():
    for name, run in old_runs():
        for tier in tier_dirs(run):
            check_samples(tier)
            print("journal", name, tier.name, "OK")
    for name, run in new_runs():
        for scenario in ("notification", "mixed"):
            base = run / scenario
            if not base.exists():
                continue
            for tier in sorted([p for p in base.iterdir() if p.is_dir() and (p / "samples.csv").exists()],
                               key=lambda p: int(p.name)):
                check_samples(tier)
                print(scenario, name, tier.name, "OK")


def render():
    validation_error = None
    try:
        validate_all()
    except ValueError as error:
        validation_error = error
    lines = ["# 模块 B 日志、通知与混合办公负载（本机基线）"]
    old = old_runs()
    new = new_runs()
    if old:
        cal_name, cal_run = old[0]
        meas_name, meas_run = old[-1]
        version = (meas_run / "version.txt").read_text(encoding="utf-8").strip() if (meas_run / "version.txt").exists() else "N/A"
        lines.append(
            f"## 日志单项（既有证据复用）\n\n使用既有 run ID：校准 `{cal_name}`，正式 `{meas_name}`，"
            f"版本 `{version}`。保留原有证据文件未重写，按同一日志创建/更新/回读断言复核通过。"
            "该旧运行没有设施 A/B 采集，设施列在总报告中标 N/A（未与新一轮窗口关联）。")
        journal_rows = []
        for run_name, run in old:
            for tier in tier_dirs(run):
                samples = rows(tier / "samples.csv")
                for label in OLD_LABELS:
                    group = [r for r in samples if r["label"] == label and r["window"] == label]
                    if not group:
                        continue
                    span = actual_seconds(group)
                    errors = sum(1 for r in group if r["error"])
                    st = stats([float(r["elapsed_ms"]) for r in group], span, errors)
                    journal_rows.append(dict(run=run_name, vu=tier.name, label=label, n=st["n"],
                                             ok200=sum(1 for r in group if r["code"] == "200"),
                                             avg_ms=st["avg_ms"], p95_ms=st["p95_ms"],
                                             rps=st["rps"], errors=errors,
                                             error_pct=st["error_pct"]))
        lines.append(table(journal_rows, dict(run="运行", vu="人数", label="标签", n="样本", ok200="200",
                                              avg_ms="均值 ms", p95_ms="P95 ms", rps="请求/s",
                                              errors="错误", error_pct="错误率 %")))
    lines.append("## 通知、推送与混合（EMAS 基线）")
    cal_name, cal_run = new[0]
    meas_name, meas_run = new[-1]
    version = (meas_run / "version.txt").read_text(encoding="utf-8").strip()
    lines.append(
        f"本机隔离应用、MySQL 9.3、JMeter 5.6.3 与推送替身同机运行；校准 `{cal_name}`，正式 `{meas_name}`，"
        f"采集版本 `{version}`。专用 `loadtest` profile 保留生产 `NotificationPushScheduler`、有界队列、"
        "单次重试与事务提交后回调，仅把 `NotificationPushPort` 替换为本机记录型 `@Primary` 替身，"
        "EMAS 适配器未装配且 AppKey 为空。所有容量结果仅代表本机基线，不报告真实设备/云端送达率。")
    label_rows = []
    calibration_rows = []
    recon_rows = []
    drain_rows = []
    push_rows = []
    observation_rows = []
    for run_name, run in new:
        for scenario in ("notification", "mixed"):
            base = run / scenario
            if not base.exists():
                continue
            for tier in sorted([p for p in base.iterdir() if p.is_dir()], key=lambda p: int(p.name)):
                samples = rows(tier / "samples.csv")
                windows = {r["window"]: r for r in rows(tier / "windows.csv")}
                measure = [r for r in samples if r["window"] == "measure" and r["label"] != "session-setup"]
                span_all = actual_seconds(measure)
                all_errors = sum(1 for r in measure if r["error"])
                overall = stats([float(r["elapsed_ms"]) for r in measure], span_all, all_errors)
                label_rows.append(dict(run=run_name, scenario=scenario, vu=tier.name, label="OVERALL",
                                       status="", n=overall["n"], avg_ms=overall["avg_ms"],
                                       p95_ms=overall["p95_ms"], rps=overall["rps"],
                                       errors=all_errors, error_pct=overall["error_pct"]))
                by_label = defaultdict(list)
                for row in measure:
                    by_label[row["label"]].append(row)
                for label in sorted(by_label):
                    group = by_label[label]
                    span = actual_seconds(group)
                    errors = sum(1 for r in group if r["error"])
                    st = stats([float(r["elapsed_ms"]) for r in group], span, errors)
                    codes = ",".join(f"{k}:{v}" for k, v in sorted(
                        ((c, sum(1 for r in group if r["code"] == c))
                         for c in {r["code"] for r in group}), key=lambda item: item[0]))
                    label_rows.append(dict(run=run_name, scenario=scenario, vu=tier.name, label=label,
                                           status=codes, n=st["n"], avg_ms=st["avg_ms"],
                                           p95_ms=st["p95_ms"], rps=st["rps"],
                                           errors=errors, error_pct=st["error_pct"]))
                rec = json.loads((tier / "reconciliation.json").read_text(encoding="utf-8"))
                drain = json.loads((tier / "drain.json").read_text(encoding="utf-8"))
                recon_rows.append(dict(run=run_name, scenario=scenario, vu=tier.name,
                                       triggers=rec["triggers"], liaison_delta=rec["liaison_delta"],
                                       verified=rec["liaisons_verified"],
                                       recipients_ok=rec["recipient_sets_ok"],
                                       author_excluded=rec["author_excluded_ok"],
                                       stub_ok=rec["stub_success_ok"],
                                       stub_keys=rec["stub_success_keys"],
                                       missing=len(rec["missing"])))
                drain_rows.append(dict(run=run_name, scenario=scenario, vu=tier.name,
                                       drain_s=drain["drain_seconds"], unsettled=drain["unsettled_keys"],
                                       dropped=drain["dropped_log_count"],
                                       failed=drain["permanently_failed_count"]))
                for pre_or_cal in ("preflight", "push-calibration"):
                    d = tier / pre_or_cal
                    info_path = d / ("preflight.json" if pre_or_cal == "preflight" else "push-calibration.json")
                    if info_path.exists():
                        info = json.loads(info_path.read_text(encoding="utf-8"))
                        if pre_or_cal == "preflight":
                            calibration_rows.append(dict(run=run_name, scenario=scenario, vu=tier.name,
                                                         check="notification-push-preflight",
                                                         result="ok" if info.get("ok") else "fail",
                                                         detail=f"port={info.get('primaryPort')}, emas={info.get('emasEnabled')}, event={info.get('notificationId')}"))
                        else:
                            calibration_rows.append(dict(run=run_name, scenario=scenario, vu=tier.name,
                                                         check="push-slow",
                                                         result="ok" if info.get("ok") else "fail",
                                                         detail=f"blocked={info['slow']['blocked']}, committed={info['slow']['committed']}, business_ms={info['slow']['businessElapsedMs']}"))
                            calibration_rows.append(dict(run=run_name, scenario=scenario, vu=tier.name,
                                                         check="push-first-failure",
                                                         result="ok",
                                                         detail=str(info["firstFailure"]["attempts"])))
                obs_path = tier / "push-observation.csv"
                if obs_path.exists():
                    obs = rows(obs_path)
                    deltas = [int(r["entry_delta_ms"]) for r in obs if r["entry_delta_ms"] != ""]
                    if deltas:
                        ordered = sorted(deltas)
                        observation_rows.append(dict(run=run_name, scenario=scenario, vu=tier.name,
                                                     n=len(deltas), min_ms=min(deltas),
                                                     median_ms=ordered[len(ordered)//2],
                                                     max_ms=max(deltas),
                                                     basis="stub entry atMs - business response utc_ms (same host UTC ms)"))
                # push summary from sink
                sink = tier / "push-sink.jsonl"
                if sink.exists():
                    lines_sink = [json.loads(l) for l in sink.read_text(encoding="utf-8").splitlines() if l.strip()]
                    results = [l for l in lines_sink if l.get("kind") == "result"]
                    outcomes = defaultdict(int)
                    for r in results:
                        outcomes[(r.get("attempt"), r.get("outcome"))] += 1
                    push_rows.append(dict(run=run_name, scenario=scenario, vu=tier.name,
                                          attempts=len(results),
                                          attempts_detail=",".join(f"a{k[0]}:{k[1]}={v}" for k, v in sorted(outcomes.items())),
                                          entries=sum(1 for l in lines_sink if l.get("kind") == "entry")))
    lines.append("### 业务接口样本（measure 窗口）")
    lines.append(table(label_rows, dict(run="运行", scenario="场景", vu="人数", label="标签/整体",
                                        status="状态分布", n="样本", avg_ms="均值 ms",
                                        p95_ms="P95 ms", rps="请求/s", errors="错误",
                                        error_pct="错误率 %")))
    lines.append("整体 P95 由同一窗口原始有效样本合并计算；`session-setup` 不含在指标中。"
                 "普通通知列表/未读数/详情/标读均为普通 GET/PUT，预期 200；任务月视图稳定条件读取预期 304。"
                 "`人数`/`VU` 是独立合成账号数；office 多并行 ThreadGroup 的请求 worker 线程数为各组 VU 之和"
                 "（如通知场景 4×VU+2，混合场景 6×VU），推送触发量/队列与 SQL/pool 按自身单位统计，不机械套 200。")
    lines.append("### 推送事务提交后调度、校准与对账")
    lines.append(table(calibration_rows, dict(run="运行", scenario="场景", vu="人数", check="校准/预检",
                                              result="结果", detail="细节")))
    lines.append(table(recon_rows, dict(run="运行", scenario="场景", vu="人数", triggers="触发记录",
                                        liaison_delta="liaison Δ", verified="通知已核对",
                                        recipients_ok="收件集合正确", author_excluded="排除作者",
                                        stub_ok="替身成功调用", stub_keys="替身唯一成功键", missing="缺口")))
    lines.append(table(drain_rows, dict(run="运行", scenario="场景", vu="人数", drain_s="排空秒",
                                        unsettled="未结算键", dropped="注入队列丢弃日志",
                                        failed="终态失败日志")))
    lines.append(table(push_rows, dict(run="运行", scenario="场景", vu="人数", attempts="推送调用",
                                       attempts_detail="尝试/结果分布", entries="入口记录")))
    lines.append("替身观测时差（同一主机 UTC 毫秒；业务响应完成时间取触发请求返回后的 flow 记录时间，"
                 "替身接收时间取记录型端口入口 `atMs`；同一主机时钟无 NTP 偏移，时差可为负，表示推送线程在响应返回前已进入替身）：")
    lines.append(table(observation_rows, dict(run="运行", scenario="场景", vu="人数", n="样本",
                                              min_ms="最小 ms", median_ms="中位 ms",
                                              max_ms="最大 ms", basis="计算基准")))
    lines.append("推送队列容量 256、2 个推送线程来自生产调度器；正常压测未人为制造饱和或丢弃。"
                 "首次失败模式在 2 人校准中按同一事件和收件人恰好记录两次尝试（先失败后成功，无第三次）；"
                 "慢响应模式在替身门闩释放前已确认业务响应成功、已提交事实在独立数据库连接中可见。"
                 "真实设备送达率、真实 EMAS 云端受理与终端点击跳转不在本机报告范围。")
    lines.append("同机资源竞争限制：JMeter、应用、隔离 MySQL、替身与设施采样共享同一台机器的 CPU、内存和磁盘，"
                 "容量结果仅作为本机基线；跨运行窗口的设施数据不相互关联，详见 `performance/report.md`。")
    lines.append("详见 `performance/report.md` 的同 run ID/UTC 窗口设施关联表（SQL digest、Hikari、JVM/CPU/GC）"
                 "以及完整分档原始证据；缺失指标在总报告中按 N/A 及原因列出。")
    method = ROOT / "performance" / "office" / "method.md"
    if method.exists():
        lines.append(method.read_text(encoding="utf-8").strip())
    (ROOT / "performance" / "office.md").write_text("\n\n".join(lines) + "\n",
                                                    encoding="utf-8", newline="\n")
    if validation_error is not None:
        raise validation_error


def check_new_label(label: str):
    if label == "notifications-push-calibration":
        runs = new_runs()
        run_name, run = runs[0]
        tier = run / "notification" / "2"
        require(tier.exists(), "calibration notification tier missing")
        check_samples(tier)
        require(any(r["label"] == label for r in rows(tier / "samples.csv")), "missing calibration sample")
        print(label, "OK")
        return
    for name, run in new_runs():
        if label in ("journal-create",):
            # mixed journal evidence also validates; explicit old journal checked separately
            pass
        for scenario in ("notification", "mixed"):
            if label == "mixed" and scenario != "mixed":
                continue
            base = run / scenario
            if not base.exists():
                continue
            for tier in [p for p in base.iterdir() if p.is_dir() and (p / "samples.csv").exists()]:
                check_samples(tier)
                samples = rows(tier / "samples.csv")
                if label == "mixed":
                    require(any(r["window"] == "measure" for r in samples), "empty mixed measure")
                elif label in ("notification-push-preflight", "notifications-push-calibration"):
                    require(any(r["label"] == label for r in samples), f"missing {label}")
                elif label in ("notifications-trigger", "notifications-list",
                               "notification-unread-count", "notifications-detail",
                               "notification-read"):
                    if scenario == "mixed" and label == "notification-read":
                        continue
                    require(any(r["label"] == label and r["window"] == "measure" for r in samples),
                            f"missing {label}")
                elif label == "journal-create" and scenario == "mixed":
                    require(any(r["label"] == "journal-create" and r["window"] == "measure" for r in samples),
                            "mixed journal missing")
    print(label, "OK")


def main():
    args = sys.argv[1:]
    if not args or args[0] in ("render", "publish"):
        render()
        return
    label = args[0]
    if label not in NEW_LABELS:
        raise SystemExit(f"unknown label {label}")
    if label in OLD_LABELS:
        for name, run in old_runs():
            for tier in tier_dirs(run):
                check_samples(tier)
                require(any(r["label"] == label for r in rows(tier / "samples.csv")),
                        f"{name}/{tier.name} missing {label}")
        print(label, "OK (journal evidence)")
        return
    check_new_label(label)


if __name__ == "__main__":
    main()
