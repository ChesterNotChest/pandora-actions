"""Mechanical checks over one capture tier. A missing channel cannot become a zero.

`preflight` proves the collection channel exists at all: the server runs Performance
Schema with the named consumers and TIMED instruments, the collector account can read
the tables but holds no DML, both history buffers hold more than a doubled sampling
interval of peak events, and the declared and observed pool limits agree.
`check_windows` proves the per-window evidence is complete enough to be reported.

Every failure raises `ValueError` naming the channel that is N/A, and the wrapper in
report.py exits non-zero instead of continuing with a partial result.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from database import (NA, SUSTAINED, anchor, marker_pairs, rows, whole,  # noqa: E402
                      windows)

REQUIRED = ("preflight.txt", "profile.txt", "cmdline.txt", "network.txt",
            "affiliation.txt", "windows.csv", "samples.csv", "markers.csv",
            "mysql.csv", "statements.csv", "transactions.csv", "sample.csv",
            "locks.csv", "pool.csv", "iostat.txt", "baseline.txt", "explain.txt")

CONSUMERS = ("events_statements_current", "statements_digest",
             "events_statements_history_long", "events_transactions_current",
             "events_transactions_history_long")

POOL_METRICS = ("active", "idle", "pending", "max", "acquire", "timeout")
TICK_SECONDS = 5

# Two markers are executed per window edge. Their disagreement is the drift of the
# Performance Schema timer against UTC; anything above a small fraction of the
# sampling interval would make per-window attribution meaningless.
MARKER_DRIFT_LIMIT_MS = 50


def require(ok, reason):
    if not ok:
        raise ValueError(reason)


def facts(folder):
    """`section key=value ...` lines of preflight.txt, keyed by section."""
    found = {}
    for line in (folder / "preflight.txt").read_text(encoding="utf-8").splitlines():
        if line.strip():
            section, _, rest = line.partition(" ")
            found.setdefault(section, []).append(rest.strip())
    return found


def value_of(text, key):
    for token in text.split():
        if token.startswith(key + "="):
            return token.partition("=")[2]
    return None


def tier_anchor(folder):
    """First usable window-start marker: it anchors every statement of the tier."""
    marks = marker_pairs(folder)
    for window in windows(folder):
        mapper, _ = anchor(marks, window["window"], "start")
        if mapper is not None:
            return mapper
    raise ValueError("锚定 N/A：没有任何可用窗口标记")


def statement_moments(folder, mapper):
    """(thread, event) -> UTC milliseconds, from the anchored Performance Schema timer."""
    moments = {}
    for row in rows(folder / "statements.csv"):
        if row["timer_start"] in ("", NA):
            continue
        moments[(row["thread_id"], row["event_id"])] = mapper.to_ms(int(row["timer_start"]))
    return moments


def peak_per_second(moments):
    buckets = {}
    for moment in moments.values():
        bucket = int(moment // 1000)
        buckets[bucket] = buckets.get(bucket, 0) + 1
    return max(buckets.values()) if buckets else 0


def peak_transactions(folder, moments):
    """A transaction starts once: its first nested statement fixes the second."""
    seen, per_second = set(), {}
    for row in rows(folder / "statements.csv"):
        if row["nesting_event_type"] != "TRANSACTION" or not row["nesting_event_id"]:
            continue
        key = (row["thread_id"], row["nesting_event_id"])
        if key in seen:
            continue
        seen.add(key)
        moment = moments.get((row["thread_id"], row["event_id"]))
        if moment is None:
            continue
        bucket = int(moment // 1000)
        per_second[bucket] = per_second.get(bucket, 0) + 1
    return max(per_second.values()) if per_second else 0


def port_listeners(text):
    """(port, hex local address) of every listening socket in /proc/net/tcp output."""
    found = []
    for line in text.splitlines():
        fields = line.split()
        if len(fields) == 2 and fields[1] == "0A":       # 0A = LISTEN
            address, _, port = fields[0].partition(":")
            found.append((int(port, 16), address))
    return found


# IPv4 loopback, IPv6 ::1, and the IPv4-mapped ::ffff:127.0.0.1 form that
# /proc/net/tcp6 uses for a dual-stack listener on 127.0.0.1.
LOOPBACK = ("0100007F", "00000000000000000000000001000000",
            "0000000000000000FFFF00000100007F")


def preflight(folder):
    for name in REQUIRED:
        require((folder / name).exists(), f"{name} 缺失：MySQL 与池采集证据不完整")

    route = (folder / "network.txt").read_text(encoding="utf-8").splitlines()
    ports = {}
    for line in route:
        if line.startswith("port "):
            key, _, value = line.partition(" ")[2].partition(" ")
            ports[key] = int(value)
    require(set(ports) == {"management", "server"}, "network.txt 缺少端口记录")
    listeners = port_listeners("\n".join(line for line in route
                                         if not line.startswith("port ")))
    for label, port in ports.items():
        mine = [address for found_port, address in listeners if found_port == port]
        require(mine, f"network.txt 中没有 {label} 端口 {port} 的监听记录")
        require(all(address in LOOPBACK for address in mine),
                f"{label} 端口 {port} 不是仅回环："
                f"{sorted({a for a in mine if a not in LOOPBACK})}")

    affiliation = (folder / "affiliation.txt").read_text(encoding="utf-8")
    require('"ready": true' in affiliation or '"ready":true' in affiliation,
            "组织归属预检未通过：affiliation.txt 里没有 ready=true")

    sections = facts(folder)
    server = (sections.get("mysql") or [None])[0]
    require(server, "preflight N/A：缺少 MySQL 服务器变量")
    require(value_of(server, "performance_schema") == "1",
            "preflight N/A：performance_schema 未开启")
    max_connections = whole(value_of(server, "max_connections")) or 0
    require(max_connections > 0, "preflight N/A：max_connections 不可读")
    statements_size = whole(value_of(server, "statements_history_long_size")) or 0
    transactions_size = whole(value_of(server, "transactions_history_long_size")) or 0
    require(statements_size > 0 and transactions_size > 0,
            "preflight N/A：history_long 容量不可读")

    consumers = {line.split()[0]: line.split()[1]
                 for line in sections.get("consumer", []) if len(line.split()) > 1}
    for name in CONSUMERS:
        require(consumers.get(name) == "YES", f"preflight N/A：消费者 {name} 未启用")
    require("timed=YES" in " ".join(sections.get("instrument", [])),
            "preflight N/A：语句或事务计时未开启")

    grants = " ".join(sections.get("grant", []))
    require("performance_schema" in grants, "preflight N/A：采集账号缺少 P_S SELECT")
    require("PROCESS" in grants, "preflight N/A：采集账号缺少 PROCESS")
    for forbidden in ("INSERT", "UPDATE", "DELETE", "CREATE", "DROP", "ALL PRIVILEGES"):
        require(forbidden not in grants.upper(),
                f"采集账号权限过大：出现 {forbidden}，只读采集不允许写权限")

    pools = {line.split()[0]: line for line in sections.get("pool", [])}
    for name in POOL_METRICS:
        require(name in pools and "pool=" in pools[name],
                f"preflight N/A：hikaricp.connections.{name} 不可读或缺少 pool 标签")
    pool_names = {line.partition("pool=")[2].split()[0] for line in pools.values()}
    require(len(pool_names) == 1, f"preflight N/A：pool 标签不唯一 {sorted(pool_names)}")
    observed = whole(value_of(pools["max"], "VALUE")) or 0
    require(observed > 0, "preflight N/A：hikaricp.connections.max 非正数")

    profile = (folder / "profile.txt").read_text(encoding="utf-8")
    declared = whole(value_of(profile, "maximum-pool-size")) or 0
    timeout = whole(value_of(profile, "connection-timeout")) or 0
    require(declared == observed,
            f"池上限不一致：prod 声明 {declared}，运行期观测 {observed}")
    require(timeout > 0, "preflight N/A：connectionTimeout 不可读")

    cmdline = (folder / "cmdline.txt").read_text(encoding="utf-8")
    for token in ("spring.profiles.active=prod", "server.address=127.0.0.1",
                  "management.server.address=127.0.0.1",
                  "management.endpoints.web.exposure.include=health,info,metrics"):
        require(token in cmdline, f"preflight N/A：启动参数缺少 {token}")

    mapper = tier_anchor(folder)
    boundaries = windows(folder)
    # The seed/migration and the login/probe setup run before or around the first
    # marker; they are not workload peaks. Only the formal business windows count,
    # including the cold burst that drove the 30 VU capacity requirement.
    selected = [(int(window["start"]), int(window["end"]))
                for window in boundaries
                if not window["window"].startswith(("login-", "probe-"))]
    moments = {key: moment for key, moment in statement_moments(folder, mapper).items()
               if any(start <= moment < end for start, end in selected)}
    peak = peak_per_second(moments)
    require(peak * TICK_SECONDS * 2 <= statements_size,
            f"统计 history_long 容量不足：峰值 {peak} 条/秒，按 5 秒采样留一倍余量需 "
            f"{peak * TICK_SECONDS * 2}，实际 {statements_size}")
    peak_tx = peak_transactions(folder, moments)
    require(peak_tx * TICK_SECONDS * 2 <= transactions_size,
            f"事务 history_long 容量不足：峰值 {peak_tx} 个/秒需 "
            f"{peak_tx * TICK_SECONDS * 2}，实际 {transactions_size}")

    marks = marker_pairs(folder)
    for window in windows(folder):
        for edge in ("start", "end"):
            found = marks.get((window["window"], edge)) or []
            require(len(found) == 2,
                    f"标记不足：{window['window']}/{edge} 只有 {len(found)} 次，"
                    "无法验证锚定漂移")
            require(all(row["timer_start"] not in ("", NA) for row in found),
                    f"标记未计时：{window['window']}/{edge}")

    return dict(peak_statements_per_second=peak,
                peak_transactions_per_second=peak_tx,
                max_connections=max_connections,
                declared_pool=declared,
                connection_timeout_ms=timeout)


def check_windows(folder, kind):
    """Completeness of the per-window evidence behind the `mysql` or `pool` table."""
    boundaries = windows(folder)
    require(boundaries, "windows.csv 为空")

    if kind == "mysql":
        require(rows(folder / "statements.csv"),
                "语句历史为空：history_long 未覆盖任何窗口")
        for row in rows(folder / "mysql.csv"):
            require(int(row["count_star"]) >= 0 and int(row["sum_timer_wait"]) >= 0,
                    f"累计计数为负：digest {row['digest']} tick {row['tick']}")
        marks = marker_pairs(folder)
        moments = statement_moments(folder, tier_anchor(folder))
        for window in boundaries:
            mapper, reason = anchor(marks, window["window"], "start")
            require(mapper is not None, f"窗口锚定 N/A：{window['window']} {reason}")
            require(mapper.drift_ms <= MARKER_DRIFT_LIMIT_MS,
                    f"{window['window']} 标记漂移 {mapper.drift_ms} ms 超过 "
                    f"{MARKER_DRIFT_LIMIT_MS} ms")
        for window in boundaries:
            if window["window"] not in SUSTAINED:
                continue
            start, end = int(window["start"]), int(window["end"])
            inside = sum(1 for moment in moments.values() if start <= moment < end)
            require(inside > 0,
                    f"{window['window']} 没有可归属的语句样本：history_long 可能被覆盖")
        return

    if kind == "pool":
        ticks = rows(folder / "pool.csv")
        require(ticks, "pool.csv 为空：Actuator 指标未采到")
        previous = {}
        for row in ticks:
            active, maximum, pending = (whole(row["active"]), whole(row["max"]),
                                        whole(row["pending"]))
            require(0 <= active <= maximum and pending >= 0,
                    f"pool 指标越界：tick {row['tick']} active={active} "
                    f"max={maximum} pending={pending}")
            for key in ("acquire_count", "timeout_count"):
                value = whole(row[key])
                require(value >= previous.get(key, 0),
                        f"pool 计数回退：{key} tick {row['tick']}")
                previous[key] = value
        for window in boundaries:
            if window["window"] not in SUSTAINED:
                continue
            start, end = int(window["start"]), int(window["end"])
            inside = [r for r in ticks if start <= int(r["utc_ms"]) <= end]
            expected = (end - start) / 1000 / TICK_SECONDS
            require(abs(len(inside) - expected) <= 1,
                    f"{window['window']} 采样缺失：预期 {expected:.0f} 点，实际 {len(inside)}")
        return

    raise ValueError(f"未知检查类别 {kind}")
