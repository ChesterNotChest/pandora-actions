"""Evidence checks. A missing mandatory channel cannot become a zero reading."""
from collections import Counter
from metrics import rows, os_metrics, gc_events


def require(ok, reason):
    if not ok:
        raise ValueError(reason)


def preflight(folder):
    route = (folder/"network.txt").read_text().splitlines()
    require(len(route) == 1 and route[0].split()[0] == "lo" and "127.0.0.1" in route[0],
            "route must be loopback only")
    env = (folder/"preflight.txt").read_text()
    for token in ("MemTotal:", "VM", "1:", "GC", "127.0.0.1", ":8080", "LISTEN", "Xlog:gc*",
                  "server.tomcat.mbeanregistry.enabled=true", "server.address=127.0.0.1", "/server.jar"):
        require(token in env, f"preflight N/A: missing {token}")
    beans = (folder/"beans.txt").read_text()
    for token in ("type=ThreadPool", "type=GlobalRequestProcessor", "type=GarbageCollector", "cores=", "memoryBytes="):
        require(token in beans, f"JMX N/A: missing {token}")
    first = rows(folder/"jmx.csv")[0]
    require(first["kind"] == "check" and int(first["max"]) == 200 and int(first["threads"]) > 0
            and int(first["limit_B"]) == 512*1024**2 and int(first["recv_q"]) >= 0, "invalid JMX/ss preflight")
    for series in os_metrics(folder):
        require(len(series) > 1, "pidstat/vmstat N/A: no interval samples")
    baseline = (folder/"baseline.txt").read_text().splitlines()
    facts = {}
    for line in baseline:
        fields = line.split()
        if len(fields) == 2 and fields[1].lstrip("-").isdigit():
            facts[fields[0]] = int(fields[1])
    users = facts.get("app_user", 0)
    require(users in (50, 200), f"baseline users {users}")
    departments = (users + 9) // 10
    history_total = sum((20, 100, 500)[i % 3] for i in range(users))
    comment_total = sum((20 // 2, 100 // 2, 500 // 2)[i % 3] for i in range(users))
    expected_baseline = dict(app_user=users, department=departments, team=departments * 2,
                             journal=users, task=users * 60, task_user=users * 60,
                             auth_session=0, notification=history_total,
                             notification_user=history_total, comment=comment_total)
    for key, want in expected_baseline.items():
        require(facts.get(key) == want, f"baseline mismatch: {key} {facts.get(key)} != {want}")
    windows = rows(folder/"windows.csv")
    require(0 <= int(windows[0]["start"])-float(baseline[-1].split()[-1])*1000 < 5000, "MySQL clock mismatch")
    pauses, limits = gc_events(folder)
    require(pauses or int(first["gc_count"]) == 0, "GC pause channel N/A: no events after startup GC")
    require(limits[0] <= int(windows[0]["start"]) < int(windows[-1]["end"]) <= limits[1],
            "GC log does not cover the run")


def check_windows(folder, kind):
    vu = int(folder.name)
    windows = rows(folder/"windows.csv")
    samples = rows(folder/"samples.csv")
    points = rows(folder/"jmx.csv")
    process, host = os_metrics(folder)
    expected = [s+str(i) for i in range(1, 2 if vu < 10 else 6) for s in ("login-", "probe-")]
    expected += ["cold", "stable", "warm", "mixed"]
    if vu in (50, 200):
        expected += ["recovery"]
    expected += ["readback", "mutation", "invalidated"]
    require([w["window"] for w in windows] == expected, "incomplete or reordered windows")
    require(all(r["window"] in expected for r in samples), "orphan samples")
    for w in windows:
        name = w["window"]
        start, end = int(w["start"]), int(w["end"])
        n = int(w["vu"])
        group = [r for r in samples if r["window"] == name]
        data = [p for p in points if p["window"] == name]
        require(n == (10 if name == "recovery" else 1 if name == "mutation" else vu), name+" VU mismatch")
        require(len({r["user"] for r in group}) == n and
                all(start <= int(r["utc_ms"]) <= end for r in group), name+" timestamp or user mismatch")
        require(data and data[0]["kind"] == "start" and data[-1]["kind"] == "end"
                and int(data[0]["utc_ms"]) <= start < end <= int(data[-1]["utc_ms"]), name+" bad JMX boundary")
        require(all(p["kind"] != "failed" for p in data), name+" N/A: failed JMX sample")
        seconds = {"warm": 60, "mixed": 600 if vu >= 10 else 60, "recovery": 180}.get(name)
        if seconds:
            # The scheduler uses monotonic time. UTC millisecond stamps also see host clock slewing.
            require(abs(end-start-seconds*1000) < 1000, name+" wrong duration")
            require(abs(len(data)-2-seconds//5) <= 1 and all(
                0 <= int(b["utc_ms"])-int(a["utc_ms"]) < 6500 for a,b in zip(data,data[1:])),
                name+" missing samples")
            for channel, values in (("pidstat", process), ("vmstat",host)):
                count = sum(start <= r[0] <= end for r in values)
                require(abs(count-seconds//5) <= 1, f"{name} N/A: {channel} has {count} readings")
        if kind == "jvm":
            for key in ("cpu_ns", "gc_ms", "gc_count"):
                values = [int(r[key]) for r in data]
                require(values == sorted(values) and min(values) >= 0, name+" invalid "+key)
            require(all(0 < int(r["heap_B"]) <= int(r["limit_B"]) for r in data), name+" heap")
            if name.startswith("login-"):
                require(int(data[-1]["cpu_ns"]) > int(data[0]["cpu_ns"]), name+" no CPU delta")
        if kind == "http":
            require(all(0 <= int(r["busy"]) <= int(r["threads"]) <= int(r["max"])
                        and int(r["recv_q"]) >= 0 for r in data), name+" thread or queue channel")
            require(int(data[-1]["requests"])-int(data[0]["requests"]) == len(group), name+" request mismatch")
            require(all(not r["error"] for r in group), name+" HTTP/business/timeout/assertion errors")
            require(all(r["status"] == ("304" if r["mode"] in ("stable","recomputed") else "200")
                        for r in group if r["mode"] != "changed"), name+" status mismatch")
            require(all(r["role"] == ("head" if int(r["user"])%10 == 0 else "employee")
                        and int(r["bucket"]) == (20,100,500)[int(r["user"])%3] for r in group),
                    name+" role or history mismatch")
            labels = Counter(r["label"] for r in group)
            if name.startswith("login-"):
                require(labels == {"login": n}, name+" incomplete batch")
            if name.startswith("probe-"):
                require(labels == {"auth-me-probe": n}, name+" missing identity probes")
            if name == "readback":
                require(labels == {"journal-probe": n}, name+" missing journal probes")
            if name == "cold":
                require(all(labels[k] == n for k in ("unread","task-default","task-filter","task-deep")),
                        "missing cold queries")
            if name in ("warm","stable","mixed","recovery"):
                require(int(w["tasks"]) == int(w["authorization"]) == 0 and
                        int(w["notifications"]) == (n if name == "mixed" else 0), name+" unexpected revisions")
            if name in ("cold", "stable", "invalidated"):
                mode = {"cold":"full", "stable":"stable", "invalidated":"changed"}[name]
                for prefix in ("notifications-", "task-calendar-"):
                    require(labels[prefix+mode] == n, name+" coverage")
                for metric in ("task_fetch","notification_fetch"):
                    require((int(w[metric]) == 0) if name == "stable" else (int(w[metric]) > 0), name+" "+metric)
                actual = Counter(r["status"] for r in group)
                expected_codes = {"cold":{"200":6*n}, "stable":{"304":2*n},
                                  "invalidated":{"200":2, "304":2*n-2}}
                require(actual == expected_codes[name], name+" conditional responses")
            if name == "mutation":
                require(int(w["notifications"]) > 0 and int(w["tasks"]) > 0, "no mutation revision")
            if seconds:
                require(labels["task-calendar-stable"] == n*seconds//15 and
                        labels["notifications-stable"] + labels["notifications-recomputed"] == n*seconds//60
                        and labels["journal-create"] == (n if name == "mixed" else 0)
                        and len(group) == n*(seconds//10 + (name == "mixed")), name+" cadence")
