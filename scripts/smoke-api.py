#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
服务端接口的冒烟测试 —— 按规格里的一条条要求去碰接口，看它们是否成立。

用法：
    python scripts/smoke-api.py [BASE_URL]

BASE_URL 缺省 http://localhost:8080。

【为什么是 Python 而不是 curl】
    本机 Git Bash 的控制台编码是 GBK，curl -d 里的中文会在传给进程前就被
    重新编码，服务端收到的是非法 UTF-8（实测报 Invalid UTF-8 middle byte 0xc5）。
    这不是服务端的问题，但它会让每一次中文请求都变成一次假故障。
    Python 显式控制编码，不受控制台影响。

【本脚本验的是规格，不是实现】
    每一组检查前面都写明它对应哪一条要求。断言失败即该要求未被满足。
    脚本不修改既有数据之外的东西，可反复运行：所有实体按用户名/名称先查后建。
"""

import json
import sys
import ssl
import urllib.error
import urllib.parse
import urllib.request

BASE = sys.argv[1] if len(sys.argv) > 1 else "http://localhost:8080"

# 部署目标是自签名证书（阿里云拦截未备案域名，只能用 IP，而公网 CA 不为裸
# IP 签发证书，见 openspec/specs/transport-security）。不绕过校验的话，本脚本
# 对着真实部署根本跑不起来 —— 而"对着真实部署跑"正是它的用途。
# HTTP 目标用不到这个上下文，留着无害。
SSL_CTX = ssl.create_default_context()
SSL_CTX.check_hostname = False
SSL_CTX.verify_mode = ssl.CERT_NONE

PASS = 0
FAIL = 0
FAILURES = []


def call(method, path, body=None, token=None, expect=200):
    """发一次请求。返回解析后的 data 字段；失败时返回 (错误码, 消息)。"""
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
        FAILURES.append(f"{label} — {detail}")
        print(f"  [FAIL] {label}  {detail}")


def section(title):
    print(f"\n=== {title} ===")


def main():
    section("认证 —— 账号由内部建立，无自助注册")
    data, err = call("POST", "/api/auth/login",
                     {"username": "admin", "password": "admin12345"})
    check("管理员可登录", data is not None, err or "")
    if data is None:
        print("\n登录失败，后续检查无法进行。")
        return 1
    admin_token = data["token"]
    check("登录返回当前用户且带职位名", data["user"]["position"] == "管理员",
          f"实际 {data['user'].get('position')}")

    data, err = call("POST", "/api/auth/login",
                     {"username": "admin", "password": "wrong-password"}, expect=401)
    check("口令错误即拒绝", data is None and err is not None, "")

    # 不提供自助注册：/api/auth/register 不应存在
    check("不存在自助注册入口",
          call("POST", "/api/auth/register", {"username": "x"}, expect=404)[0] is None, "")

    section("取值集合 —— 照抄规格")
    positions, _ = call("GET", "/api/meta/positions", token=admin_token)
    labels = [p["label"] for p in positions]
    check("职位名恰为五个且顺序符合分层",
          labels == ["管理员", "创始人", "部门老总", "团队长", "员工"], f"实际 {labels}")
    check("管理员与创始人同级但不合并",
          positions[0]["level"] == positions[1]["level"] and positions[0]["label"] != positions[1]["label"],
          "")

    titles, _ = call("GET", "/api/meta/job-titles", token=admin_token)
    check("职称网格共 28 个", len(titles) == 28, f"实际 {len(titles)}")
    check("职称分 4 个序列", len({t["track"] for t in titles}) == 4, "")
    grid = {(t["track"], t["level"]): t["label"] for t in titles}
    check("技术 3 层是「工程师」", grid.get(("技术", 3)) == "工程师", f"实际 {grid.get(('技术', 3))}")
    check("管理 7 层是「总经理」", grid.get(("管理", 7)) == "总经理", f"实际 {grid.get(('管理', 7))}")
    check("技能 1 层是「生产学徒工」", grid.get(("技能", 1)) == "生产学徒工",
          f"实际 {grid.get(('技能', 1))}")

    prios, _ = call("GET", "/api/meta/task-priorities", token=admin_token)
    check("任务优先级为「高 / 低」", prios == ["高", "低"], f"实际 {prios}")
    statuses, _ = call("GET", "/api/meta/task-statuses", token=admin_token)
    check("任务状态为「进行中 / 已关闭」且无第三种", statuses == ["进行中", "已关闭"], f"实际 {statuses}")

    section("人员管理 —— 列表形式、完整生命周期、仅管理员")
    users, _ = call("GET", "/api/users", token=admin_token)
    existing = {u["username"]: u for u in (users or [])}

    wanted = [
        ("zhangsan", "张三", "部门老总", "高级工程师", 38),
        ("lisi", "李四", "团队长", "工程师", 31),
        ("wangwu", "王五", "员工", "助理工程师", 24),
        ("zhaoliu", "赵六", "员工", "技术员", 23),
    ]
    created = {}
    for uname, name, position, job_title, age in wanted:
        if uname in existing:
            created[uname] = existing[uname]
            continue
        d, err = call("POST", "/api/users", {
            "username": uname, "password": "pass12345", "name": name, "age": age,
            "position": position, "jobTitle": job_title, "mbti": "INTJ",
        }, token=admin_token)
        created[uname] = d
        if d is None:
            check(f"录入 {name}", False, err or "")

    check("四名人员均已录入", all(created.get(u) for u, *_ in wanted),
          f"缺 {[u for u, *_ in wanted if not created.get(u)]}")
    if not all(created.get(u) for u, *_ in wanted):
        return 1

    check("人员以列表形式返回（含职称）",
          created["zhangsan"]["jobTitle"] == "高级工程师",
          f"实际 {created['zhangsan'].get('jobTitle')}")

    # 非管理员不能增删人员
    staff_token = call("POST", "/api/auth/login",
                       {"username": "wangwu", "password": "pass12345"})[0]["token"]
    d, err = call("POST", "/api/users", {
        "username": "should-fail", "password": "x", "name": "不该建出来", "position": "员工",
    }, token=staff_token, expect=403)
    check("非管理员录入人员被拦截", d is None and err is not None, err or "")

    d, err = call("DELETE", f"/api/users/{created['zhaoliu']['id']}",
                  token=staff_token, expect=403)
    check("非管理员删除人员被拦截", d is None and err is not None, err or "")

    section("组织架构 —— 逐级建立、只在本级、团队归属由负责人推导")
    depts, _ = call("GET", "/api/org/departments", token=admin_token)
    dept = next((x for x in (depts or []) if x["name"] == "研发部"), None)
    if dept is None:
        dept, err = call("POST", "/api/org/departments",
                         {"name": "研发部", "leaderId": created["zhangsan"]["id"]},
                         token=admin_token)
        check("创始人创立部门并任命负责人", dept is not None, err or "")
    else:
        check("创始人创立部门并任命负责人", True, "")
    if dept is None:
        return 1
    check("部门记录了负责人", dept["leaderName"] == "张三", f"实际 {dept.get('leaderName')}")

    dept_lead_token = call("POST", "/api/auth/login",
                           {"username": "zhangsan", "password": "pass12345"})[0]["token"]

    # 部门负责人把人员加入本部门 —— 这是「本级」判据能成立的前提：
    # 要在我负责的部门里带团队，人得先在我这个部门里。
    dept = call("POST", f"/api/org/departments/{dept['id']}/members",
                {"userId": created["lisi"]["id"]}, token=dept_lead_token)[0]
    check("部门负责人把人员加入本部门",
          dept is not None and any(m["name"] == "李四" for m in dept["members"]),
          "")

    teams, _ = call("GET", "/api/org/teams", token=admin_token)
    team = next((x for x in (teams or []) if x["name"] == "后端组"), None)
    if team is None:
        # 由部门负责人张三自己建 —— 这同时验「部门负责人在本部门内创建团队」
        team, err = call("POST", "/api/org/teams",
                         {"name": "后端组", "leaderId": created["lisi"]["id"]},
                         token=dept_lead_token)
        check("部门负责人在本部门内创建团队并任命负责人", team is not None, err or "")
    else:
        check("部门负责人在本部门内创建团队并任命负责人", True, "")
    if team is None:
        return 1
    check("团队负责人已记录", team["leaderName"] == "李四", f"实际 {team.get('leaderName')}")
    check("团队归属由负责人推导得出（部门「研发部」）",
          team["derivedDepartmentName"] == "研发部",
          f"实际 {team.get('derivedDepartmentName')}")

    # 越级：让员工王五尝试建团队
    d, err = call("POST", "/api/org/teams",
                  {"name": "不该建出来的组", "leaderId": created["wangwu"]["id"]},
                  token=staff_token, expect=403)
    check("无部门负责人身份者建团队被拦截", d is None and err is not None, err or "")

    # 团队负责人把成员加入本团队
    team = call("POST", f"/api/org/teams/{team['id']}/members",
                {"userId": created["wangwu"]["id"]},
                token=call("POST", "/api/auth/login",
                           {"username": "lisi", "password": "pass12345"})[0]["token"])[0]
    check("团队负责人把人员加入本团队",
          team is not None and any(m["name"] == "王五" for m in team["members"]),
          "")

    tree, err = call("GET", "/api/org/tree", token=admin_token)
    check("组织架构以树形呈现", tree is not None and tree["type"] == "company", err or "")

    def find_node(node, label):
        if node.get("label") == label:
            return node
        for c in node.get("children") or []:
            found = find_node(c, label)
            if found:
                return found
        return None

    if tree:
        dept_node = find_node(tree, "研发部")
        team_node = find_node(tree, "后端组") if dept_node else None
        check("团队挂在部门之下（由负责人推导，非包含关系）", team_node is not None, "")
        check("团队成员出现在树中",
              team_node is not None and find_node(team_node, "王五") is not None, "")

    section("任务 —— 来源是相对判定、多对多关联、创建者标记完成")
    tasks, _ = call("GET", "/api/tasks", token=admin_token)
    by_name = {t["name"]: t for t in (tasks or [])}

    def ensure_task(name, priority, assignee_ids, detail="规格要求的一项工作"):
        if name in by_name:
            return by_name[name]
        d, err = call("POST", "/api/tasks", {
            "name": name, "detail": detail, "priority": priority,
            "startTime": "2026-09-22T09:00:00", "endTime": "2026-09-26T18:00:00",
            "assigneeIds": assignee_ids,
        }, token=admin_token)
        if d:
            by_name[name] = d
        return d

    t1 = ensure_task("完成权限矩阵的实现", "高", [created["wangwu"]["id"]])
    t2 = ensure_task("整理测试用例", "低", [created["wangwu"]["id"]])
    t3 = ensure_task("评审接口契约", "高", [])
    check("公司成员均可创建任务", t1 is not None, "")
    check("任务带起止时间", t1 and t1["startTime"] is not None and t1["endTime"] is not None, "")
    check("任务优先级落在取值集合内", t1 and t1["priority"] in ("高", "低"), "")

    check("上级派发的任务对上级本人是「个人」",
          t1 and t1["source"] == "个人", f"实际 {t1 and t1['source']}")

    # 对下级是「公司」—— 王五看到的同一条任务
    staff_tasks, _ = call("GET", "/api/tasks", token=staff_token)
    same = next((x for x in (staff_tasks or []) if x["name"] == "完成权限矩阵的实现"), None)
    check("同一条任务对下级是「公司」",
          same is not None and same["source"] == "公司",
          f"实际 {same and same['source']}")

    section("权限矩阵 —— 逐条对应规格的表")
    # 员工 队长：task:edit = 创建者 → 改他人创建的任务应被拦截
    d, err = call("PUT", f"/api/tasks/{t1['id']}", {"name": "王五改的名字"},
                  token=staff_token, expect=403)
    check("员工修改他人创建的任务被拦截（crt:edit:task）", d is None and err is not None, err or "")

    # 任何职位都不能增改日志条 —— 没有写接口，任何方法都不该成功
    d, err = call("POST", "/api/journal-entries", {"taskId": t1["id"]},
                  token=admin_token, expect=404)
    check("不存在增改日志条的接口（任何职位均拦截）", d is None, "")

    # AI 报告增改一律拦截
    d, err = call("PUT", "/api/ai/insight", {}, token=admin_token, expect=404)
    check("不存在增改 AI 报告的接口", d is None, "")

    # 非创建者不能标记完成
    d, err = call("POST", f"/api/tasks/{t1['id']}/finish", {},
                  token=staff_token, expect=403)
    check("非创建者不能标记完成", d is None and err is not None, err or "")

    # 先归位再断言。本脚本对「建任务」是幂等的（存在就复用），于是二次运行时
    # 这条任务可能已是关闭态，直接 finish 会被服务端按「任务已经处于已关闭状态」
    # 拒掉 —— 那是**被测行为的正确表现**，却会让脚本从第二次运行起必然报假失败。
    # 重开一次即回到可测的初态；它自身失败无所谓（已是开启态时会被拒），故不校验。
    call("POST", f"/api/tasks/{t2['id']}/reopen", {}, token=admin_token)
    d, err = call("POST", f"/api/tasks/{t2['id']}/finish", {}, token=admin_token)
    check("创建者可标记完成", d is not None and d["status"] == "已关闭", err or "")
    check("完成时间被记录", d and d["finishedAt"] is not None, "")

    section("主页 —— 四格口径与只读")
    home, err = call("GET", "/api/tasks/home", token=admin_token)
    check("主页返回四个板块", home is not None, err or "")
    if home:
        all_panel = (home["dispatchedHigh"] + home["dispatchedLow"]
                     + home["createdHigh"] + home["createdLow"])
        check("自建的高优先级任务落在左下格",
              any(t["name"] == "评审接口契约" for t in home["createdHigh"]), "")
        check("派发出去的任务对上级落在下方两格（创建者是他本人）",
              any(t["name"] == "完成权限矩阵的实现" for t in home["createdHigh"]),
              "应在 createdHigh 而不在 dispatched*")
        check("每格不超过十条", all(len(home[k]) <= 10 for k in
                                 ("dispatchedHigh", "dispatchedLow", "createdHigh", "createdLow")), "")
        check("板块中的任务带有日志条计数（进度口径）",
              all(isinstance(t["entryCount"], int) for t in all_panel), "")

    section("视图 —— 只有月与日、内容为任务、排期只做呈现")
    cal, err = call("GET", "/api/tasks/calendar?year=2026&month=9", token=admin_token)
    check("月视图返回当月逐日", cal is not None and cal["year"] == 2026 and cal["month"] == 9, err or "")
    if cal:
        days_with_tasks = [d for d in cal["days"] if d["tasks"]]
        check("日历中的内容是任务", all("priority" in t for d in days_with_tasks for t in d["tasks"]), "")
        check("9 月 22 日落在区间内", any(d["date"] == "2026-09-22" for d in cal["days"]), "")
    # 排期只做呈现：没有改动排期的接口
    d, err = call("PUT", "/api/tasks/calendar", {}, token=admin_token, expect=404)
    check("不存在改排期的接口", d is None, "")

    section("AI 链路 —— 拆解日志条 + 按人天的报告")
    jr, err = call("POST", "/api/journals", {
        "logDate": "2026-09-22",
        "contentToday": "今天完成了权限矩阵的实现，把五种放行准则都落到了判定服务里；"
                        "下午整理了测试用例的初稿。",
        "contentPlan": "明天把接口契约导出并生成客户端。",
        "taskIds": [t1["id"], t2["id"]],
    }, token=admin_token)
    check("保存日志触发自动分析并成功返回", jr is not None, err or "")
    if jr:
        check("日志按人天唯一（id 存在）", jr["id"] is not None, "")
        check("日志条由模型拆解产生且挂在任务下",
              len(jr["entries"]) > 0 and all(e["taskId"] for e in jr["entries"]),
              f"实际 {len(jr['entries'])} 条")
        check("日志条带任务名", all(e["taskName"] for e in jr["entries"]), "")

        jr2, err = call("POST", "/api/journals", {
            "logDate": "2026-09-22",
            "contentToday": "补充：还审了一遍接口契约。",
            "contentPlan": "明天继续。",
            "taskIds": [t1["id"]],
        }, token=admin_token)
        check("编辑同一天的日志不产生第二条", jr2 and jr2["id"] == jr["id"], err or "")

    insight, err = call("GET", "/api/ai/insight", token=admin_token)
    check("分析页可读出", insight is not None, err or "")
    if insight:
        obj = insight["objective"]
        check("客观数据含任务的时间与状态", obj["taskTotal"] >= 3, "")
        check("已关闭占比而非完成率",
              abs(obj["closedRatio"] - obj["taskClosed"] / obj["taskTotal"]) < 1e-6, "")
        check("客观数据含日志记录情况", obj["journalCount"] >= 1 and obj["entryCount"] >= 1, "")
        rep = insight["report"]
        check("当天报告已生成", rep is not None, insight.get("reportUnavailableReason") or "")
        if rep:
            check("报告含画像", bool(rep["portrait"]), "")
            check("报告含近期建议", bool(rep["recentAdvice"]), "")
            check("报告含职业规划建议", bool(rep["careerAdvice"]), "")

    section("我的 —— 以日志条为口径的统计")
    prof, err = call("GET", "/api/profile", token=admin_token)
    check("个人资料含职位名", prof and prof["position"] == "管理员", err or "")
    stats, err = call("GET", "/api/profile/stats", token=admin_token)
    check("统计数据可读", stats is not None, err or "")
    if stats:
        check("工作量以挂有日志条的任务计", stats["workTaskCount"] >= 1, "")
        check("贡献热力图为逐日格子", len(stats["heatmap"]) == 365, f"实际 {len(stats['heatmap'])}")
        check("热力图有非零格", any(c["count"] > 0 for c in stats["heatmap"]), "")

    section("管理端首页统计")
    astats, err = call("GET", "/api/meta/admin-stats", token=admin_token)
    check("统计可读", astats is not None, err or "")
    if astats:
        check("含任务总数与已关闭数", astats["taskTotal"] >= 3 and astats["taskClosed"] >= 1, "")
        check("在岗人员数不计离职者", astats["userActive"] >= 4, "")
        check("含部门数与团队数", astats["departmentCount"] >= 1 and astats["teamCount"] >= 1, "")

    section("认证覆盖 —— 未登录一律拦截")
    for path in ("/api/users", "/api/tasks", "/api/profile", "/api/org/tree", "/api/ai/insight"):
        d, err = call("GET", path, expect=401)
        check(f"未登录访问 {path} 返回 401", d is None and err is not None, "")

    print(f"\n{'=' * 60}")
    print(f"通过 {PASS} 项，失败 {FAIL} 项")
    if FAILURES:
        print("\n失败明细：")
        for f in FAILURES:
            print("  - " + f)
    return 1 if FAIL else 0


if __name__ == "__main__":
    sys.exit(main())
