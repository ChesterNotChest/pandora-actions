#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
「引用任务」端到端验证 —— 日志引用过的任务，保存后重取还在不在。

用法：
    python scripts/verify-journal-task-refs.py [BASE_URL] [--date YYYY-MM-DD]

BASE_URL 缺省 http://localhost:8080。部署目标请显式给出
（https://8.153.105.132:8080，自签名证书，本脚本不校验）。

本脚本验的是规格里的一条要求：

    openspec/specs/journal ——「可以关联任务」
      日志 SHALL 支持通过引用任务的方式把任务快速加入当天日志。
      Scenario「引用任务」：用户在日志中引用一个已有任务 →
      该任务被加入当天日志，且【仍与原任务保持关联】。

以及它牵出的半条：

    openspec/specs/ai-insight ——「拆解时自动提供上下文」
      上下文 SHALL 包含该日志中【引用（@）出的任务】。

【为什么单独一个脚本，而不并进 smoke-api.py】
    这条要求的症状只在「引用了模型不会提到的任务」时才显形。引用一项正文里
    写到的任务，模型照例会为它产出日志条，于是「关联从日志条反推」这条错路
    一直看不出破绽 —— 冒烟脚本恰好一直在这么引用（它引用的两项任务正文里
    都写到了）。故本脚本刻意引用一项【正文一个字不提】的任务，并且把它先
    标记完成：模型既没有理由提到它，它也不在「进行中」的候选里。有没有为它
    产出日志条，就是本脚本要看的第一件事；重取之后它还在不在「引用任务」里，
    是第二件，也是缺陷的直接症状。

【来回的走法】
    登录 → 引用两个任务写一条日志（其中一个正文不提）→ 重取这条日志
    → 断言两个任务都在 → 再编辑一次，勾掉一个 → 重取 → 断言只剩一个。

脚本对建任务与建人员是幂等的（存在就复用），可反复运行。
"""

import json
import ssl
import sys
import urllib.error
import urllib.parse
import urllib.request
from datetime import date as _date

ARGS = [a for a in sys.argv[1:] if not a.startswith("--")]
BASE = ARGS[0] if ARGS else "http://localhost:8080"
DATED = [a.split("=", 1)[1] for a in sys.argv[1:] if a.startswith("--date=")]
LOG_DATE = DATED[0] if DATED else _date.today().isoformat()

# 部署目标是自签名证书（阿里云拦截未备案域名，只能用 IP，而公网 CA 不为裸 IP
# 签发证书，见 openspec/specs/transport-security）。不绕过校验的话，本脚本对着
# 真实部署根本跑不起来 —— 而「对着真实部署跑」正是它的用途。
SSL_CTX = ssl.create_default_context()
SSL_CTX.check_hostname = False
SSL_CTX.verify_mode = ssl.CERT_NONE

PASS = 0
FAIL = 0


def call(method, path, body=None, token=None, expect=200):
    """发一次请求。返回解析后的 data 字段；失败时返回 (None, 消息)。"""
    url = BASE + path
    data = None
    headers = {"Accept": "application/json"}
    if body is not None:
        data = json.dumps(body, ensure_ascii=False).encode("utf-8")
        headers["Content-Type"] = "application/json; charset=utf-8"
    if token:
        headers["Authorization"] = "Bearer " + token
    req = urllib.request.Request(url, data=data, headers=headers, method=method)
    try:
        with urllib.request.urlopen(req, timeout=300, context=SSL_CTX) as resp:
            payload = json.loads(resp.read().decode("utf-8"))
            status = resp.status
    except urllib.error.HTTPError as e:
        raw = e.read().decode("utf-8", errors="replace")
        try:
            payload = json.loads(raw)
        except json.JSONDecodeError:
            payload = {"success": False, "error": {"code": "NON_JSON", "message": raw[:200]}}
        status = e.code
    if status != expect:
        return None, f"HTTP {status}（期望 {expect}）: {payload.get('error')}"
    if not payload.get("success"):
        return None, f"{payload.get('error')}"
    return payload.get("data"), None


def check(label, ok, detail=""):
    global PASS, FAIL
    if ok:
        PASS += 1
        print(f"  [OK]   {label}")
    else:
        FAIL += 1
        print(f"  [FAIL] {label}  {detail}")


def note(line):
    print(f"         {line}")


def show(label, value):
    print(f"  {label}: {json.dumps(value, ensure_ascii=False)}")


def login(username, password):
    d, err = call("POST", "/api/auth/login", {"username": username, "password": password})
    if d is None:
        raise SystemExit(f"登录 {username} 失败：{err}")
    return d["token"], d["user"]


def refs_of(view):
    """referencedTasks 的 id 集合与 id→名 的对照 —— 断言与打印都用它。"""
    refs = (view or {}).get("referencedTasks") or []
    return [r["id"] for r in refs], {r["id"]: r["name"] for r in refs}


def entry_task_ids(view):
    return [e["taskId"] for e in ((view or {}).get("entries") or [])]


def main():
    print(f"目标：{BASE}")
    print(f"日志日期：{LOG_DATE}")
    print(f"引用规则的验证 —— openspec/specs/journal「可以关联任务」\n")

    admin_token, _ = login("admin", "admin12345")

    # ── 备料：两项任务，一项进行中、一项已关闭 ────────────────────
    print("=== 备料：两项任务（都挂给王五，都在他的任务清单里） ===")
    users, err = call("GET", "/api/users", token=admin_token)
    wangwu = next((u for u in (users or []) if u["username"] == "wangwu"), None)
    if wangwu is None:
        raise SystemExit(f"找不到用户 wangwu，请先跑 smoke-api.py：{err}")

    tasks, _ = call("GET", "/api/tasks", token=admin_token)
    by_name = {t["name"]: t for t in (tasks or [])}

    def ensure_task(name, priority, assignees, closed=False):
        t = by_name.get(name)
        if t is None:
            t, e = call("POST", "/api/tasks", {
                "name": name, "detail": "验证引用任务关联用",
                "priority": priority,
                "startTime": "2026-09-23T09:00:00", "endTime": "2026-09-26T18:00:00",
                "assigneeIds": assignees,
            }, token=admin_token)
            if t is None:
                raise SystemExit(f"建任务「{name}」失败：{e}")
            by_name[name] = t
        if closed and t["status"] != "已关闭":
            t, e = call("POST", f"/api/tasks/{t['id']}/finish", {}, token=admin_token)
            if t is None:
                raise SystemExit(f"关闭任务「{name}」失败：{e}")
        return t

    # 甲：正文会写到它，模型应当为它产出日志条
    task_a = ensure_task("核对接口清单", "高", [wangwu["id"]])
    # 乙：正文一个字不提，且已关闭 —— 模型既不会提它，它也不在「进行中」的候选里。
    #     它是本脚本的主角：引用它、保存、重取，看它还在不在。
    task_b = ensure_task("归档季度复盘材料", "低", [wangwu["id"]], closed=True)
    note(f"甲 id={task_a['id']} 「{task_a['name']}」{task_a['status']} —— 正文会写到它")
    note(f"乙 id={task_b['id']} 「{task_b['name']}」{task_b['status']} —— 正文不提它，这次引用它")

    token, me = login("wangwu", "pass12345")
    note(f"以 {me['name']}（{me['position']}）身份写日志")

    mine, err = call("GET", "/api/journals/tasks", token=token)
    names = {t["name"] for t in (mine or [])}
    check("两项任务都在王五的任务清单里（引用的是他看得见的任务）",
          task_a["name"] in names and task_b["name"] in names,
          f"缺失 {[n for n in (task_a['name'], task_b['name']) if n not in names]}")

    # ── 第一趟：引用两项，正文只写甲 ────────────────────────────
    print("\n=== 第一趟：引用甲与乙，正文只写甲 ===")
    body = {
        "logDate": LOG_DATE,
        "contentToday": "今天把「核对接口清单」的条目逐条走了一遍，还剩两条对方没回。",
        "contentPlan": "明天继续追剩下的两条。",
        "taskIds": [task_a["id"], task_b["id"]],
    }
    show("POST /api/journals 的 taskIds", body["taskIds"])
    saved, err = call("POST", "/api/journals", body, token=token)
    check("保存成功（服务端走完拆解与分析）", saved is not None, err or "")
    if saved is None:
        return 1

    ids, names_by_id = refs_of(saved)
    entries = entry_task_ids(saved)
    show("保存返回的 referencedTasks", [{"id": i, "name": names_by_id[i]} for i in ids])
    show("保存返回的 entries 的 taskId", entries)
    check("甲（正文提到的）在引用任务里", task_a["id"] in ids, f"实际 {ids}")
    check("模型为甲产出了日志条（说明这项确实是模型看得见、会提的）",
          task_a["id"] in entries, f"实际 {entries}")
    if task_b["id"] in entries:
        note("注意：模型这次仍为乙产出了日志条 —— 本条断言的说服力因此打折，"
             "但「重取仍在」那一条不受影响")
    else:
        note("模型没有为乙产出日志条 —— 正是要的情形：引用它，模型却不会提它")

    # ── 重取：不经保存返回，重新读这条日志 ──────────────────────
    print("\n=== 重取这条日志（GET，不经保存返回） ===")
    again, err = call("GET", f"/api/journals?date={LOG_DATE}", token=token)
    check("重取成功", again is not None, err or "")
    if again is None:
        return 1
    ids2, names2 = refs_of(again)
    entries2 = entry_task_ids(again)
    show("重取得到的 referencedTasks", [{"id": i, "name": names2[i]} for i in ids2])
    show("重取得到的 entries 的 taskId", entries2)
    check("重取后甲仍在引用任务里", task_a["id"] in ids2, f"实际 {ids2}")
    check("【关键】重取后乙也在引用任务里 —— 引用而模型没提到的任务不会消失",
          task_b["id"] in ids2, f"实际 {ids2}（乙 id={task_b['id']} 不在其中）")
    check("同一条日志（每人每天一条）", again["id"] == saved["id"],
          f"{again['id']} != {saved['id']}")

    # ── 第二趟：编辑，勾掉乙 ────────────────────────────────────
    print("\n=== 第二趟：编辑这条日志，勾掉乙 ===")
    body2 = {
        "logDate": LOG_DATE,
        "contentToday": "今天把「核对接口清单」的条目逐条走了一遍，还剩两条对方没回。",
        "contentPlan": "明天继续追剩下的两条。",
        "taskIds": [task_a["id"]],
    }
    show("POST /api/journals 的 taskIds", body2["taskIds"])
    edited, err = call("POST", "/api/journals", body2, token=token)
    check("编辑成功", edited is not None, err or "")
    if edited is None:
        return 1
    ids3, names3 = refs_of(edited)
    show("编辑返回的 referencedTasks", [{"id": i, "name": names3[i]} for i in ids3])
    check("编辑返回里只剩甲", ids3 == [task_a["id"]], f"实际 {ids3}")

    print("\n=== 再重取一次 ===")
    again2, err = call("GET", f"/api/journals?date={LOG_DATE}", token=token)
    check("重取成功", again2 is not None, err or "")
    if again2 is None:
        return 1
    ids4, names4 = refs_of(again2)
    show("重取得到的 referencedTasks", [{"id": i, "name": names4[i]} for i in ids4])
    check("【关键】勾掉乙之后，重取只剩甲", ids4 == [task_a["id"]], f"实际 {ids4}")
    check("仍是一条日志，没有多出第二条", again2["id"] == saved["id"], "")

    # ── 收尾 ────────────────────────────────────────────────────
    print(f"\n通过 {PASS} 条，失败 {FAIL} 条")
    return 0 if FAIL == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
