"""Offline V48 organization preflight. Run with the application stopped.
Requires PyMySQL and DB_HOST/DB_PORT/DB_USER/DB_PASSWORD/DB_NAME environment variables.
No credentials or personal identity fields are exported to stdout.
"""
from __future__ import annotations
import argparse
import hashlib
import json
import os
from datetime import date, datetime, timezone

TOP = {"管理员", "创始人"}


def plan(users, departments, teams, department_rows, team_rows, tasks, decisions):
    """Pure analysis. Ambiguous facts require an explicit per-user/task decision."""
    for key, decision in decisions.items():
        if not isinstance(decision, dict): raise ValueError(f"Invalid decision: {key}")
        for field in ('decided_by', 'decided_at', 'note'):
            if not isinstance(decision.get(field), str) or not decision[field].strip():
                raise ValueError(f"Decision requires {field}: {key}")
        if decision.get('action') in ('USE_DEPARTMENT','USE_TEAM'):
            ident = decision.get('id')
            if isinstance(ident,bool) or not isinstance(ident,int) or ident <= 0:
                raise ValueError(f"Decision requires positive integer id: {key}")
        if 'leader' in decision and not isinstance(decision['leader'],bool):
            raise ValueError(f"Decision leader must be boolean: {key}")
        try:
            stamp = datetime.fromisoformat(decision['decided_at'].replace('Z', '+00:00'))
            if stamp.tzinfo is None: raise ValueError('offset required')
        except ValueError as e: raise ValueError(f"Decision requires offset timestamp: {key}") from e
    ds = {d["dept_id"]: d for d in departments}
    ts = {t["team_id"]: t for t in teams}
    us = {u["user_id"]: u for u in users}
    result, issues, task_choices = [], [], []
    for uid, u in us.items():
        dd = {r["dept_id"] for r in department_rows if r["user_id"] == uid and r["status"] == "ENABLED"}
        tt = {r["team_id"] for r in team_rows if r["user_id"] == uid and not r["disabled"]}
        slots = [("DEPARTMENT", d["dept_id"]) for d in departments if d["leader_id"] == uid]
        slots += [("TEAM", t["team_id"]) for t in teams if t["leader_id"] == uid]
        reasons = []
        if any(d['leader_id']==uid and d['status']!='ENABLED' for d in departments) or any(t['leader_id']==uid and t['status']!='ENABLED' for t in teams):
            reasons.append('INACTIVE_ORGANIZATION_SLOT')
        if not dd and u["position_name"] not in TOP: reasons.append("NO_DEPARTMENT")
        if len(dd) > 1: reasons.append("MULTIPLE_DEPARTMENTS")
        if len(tt) > 1: reasons.append("MULTIPLE_TEAMS")
        if len(slots) > 1: reasons.append("MULTIPLE_SLOTS")
        d = next(iter(dd)) if len(dd) == 1 else None
        t = next(iter(tt)) if len(tt) == 1 else None
        if d is not None and (d not in ds or ds[d]["status"] != "ENABLED"): reasons.append("INVALID_DEPARTMENT")
        if t is not None and (t not in ts or ts[t]["status"] != "ENABLED" or ts[t]["dept_id"] != d): reasons.append("TEAM_DEPARTMENT_MISMATCH")
        if u["position_name"] in TOP and (dd or tt or slots): reasons.append("TOP_AFFILIATION")
        expected = "员工"
        if slots:
            typ, ident = slots[0]
            expected = "部门老总" if typ == "DEPARTMENT" else "团队长"
            if u["status"] != "ENABLED" or (typ == "DEPARTMENT" and (d != ident or t is not None)) or (typ == "TEAM" and t != ident): reasons.append("SLOT_AFFILIATION_MISMATCH")
        if u["position_name"] not in TOP and u["position_name"] != expected: reasons.append("ROLE_SLOT_MISMATCH")
        decision = decisions.get(f"USER:{uid}")
        slot_type, slot_id = slots[0] if len(slots) == 1 else (None, None)
        if reasons or decision:
            issues.append({"key": f"USER:{uid}", "reasons": sorted(set(reasons)), "decision": decision})
            if not decision or decision.get("action") == "BLOCK": continue
            action = decision.get("action")
            if action == "CLEAR": d, t, slot_type, slot_id = None, None, None, None
            elif action == "USE_DEPARTMENT":
                d, t = decision.get("id"), None
                slot_type, slot_id = ("DEPARTMENT", d) if decision.get("leader") else (None, None)
            elif action == "USE_TEAM":
                t = decision.get("id"); d = ts.get(t, {}).get("dept_id")
                slot_type, slot_id = ("TEAM", t) if decision.get("leader") else (None, None)
            else: raise ValueError(f"Invalid decision action: USER:{uid}")
        if d is not None and (d not in ds or ds[d]["status"] != "ENABLED"): raise ValueError(f"Invalid department choice: USER:{uid}")
        if t is not None and (t not in ts or ts[t]["status"] != "ENABLED" or ts[t]["dept_id"] != d): raise ValueError(f"Invalid team choice: USER:{uid}")
        if u["position_name"] in TOP and (d or t or slot_id): raise ValueError(f"Top user cannot belong: USER:{uid}")
        if u["status"] != "ENABLED": slot_type, slot_id = None, None
        role = u["position_name"] if u["position_name"] in TOP else ("部门老总" if slot_type == "DEPARTMENT" else "团队长" if slot_type == "TEAM" else "员工")
        result.append(dict(user_id=uid, department_id=d, team_id=t, position_name=role, slot_type=slot_type, slot_id=slot_id))
    # Missing user rows must not disappear during export or normalization.
    for r in department_rows + team_rows:
        if r["user_id"] not in us:
            key=f"ORPHAN:{r['user_id']}"
            choice=decisions.get(key)
            if choice and choice.get("action") not in ("CLEAR","BLOCK"): raise ValueError(f"Orphan requires explicit CLEAR or BLOCK: {key}")
            if not any(i["key"]==key for i in issues): issues.append({"key":key,"reasons":["MISSING_USER"],"decision":choice})
    for leader in {r['leader_id'] for r in departments+teams if r['leader_id'] is not None and r['leader_id'] not in us}:
        key = f'ORPHAN:{leader}'; choice = decisions.get(key)
        if choice and choice.get('action') not in ('CLEAR','BLOCK'): raise ValueError(f'Orphan requires CLEAR or BLOCK: {key}')
        if not any(i['key']==key for i in issues): issues.append({'key':key,'reasons':['MISSING_LEADER_USER'],'decision':choice})
    occupied = set()
    for u in result:
        if u["slot_id"] is not None:
            key = (u["slot_type"], u["slot_id"])
            if key in occupied: raise ValueError("Two decisions claim the same leader slot")
            occupied.add(key)
    for task in tasks:
        key = f"TASK:{task['task_id']}"
        legacy_depts = {r["dept_id"] for r in department_rows if r["user_id"]==task["creator_id"] and r["status"]=="ENABLED"}
        d = next(iter(legacy_depts)) if len(legacy_depts)==1 else None
        if d is not None and (d not in ds or ds[d]["status"]!="ENABLED"):d=None
        choice = decisions.get(key)
        if d is None or choice is not None:
            issues.append({"key": key, "reasons": ["TASK_NO_UNIQUE_DEPARTMENT"], "decision": choice})
            if not choice or choice.get("action") == "BLOCK": continue
            if choice.get("action") != "USE_DEPARTMENT": raise ValueError(f"Task requires USE_DEPARTMENT: {key}")
            d = choice.get("id")
            if d not in ds or ds[d]["status"] != "ENABLED": raise ValueError(f"Invalid task department: {key}")
        task_choices.append((task["task_id"], d))
    allowed = {f"USER:{u}" for u in us} | {f"TASK:{t['task_id']}" for t in tasks} | {f"ORPHAN:{r['user_id']}" for r in department_rows+team_rows if r['user_id'] not in us}
    allowed |= {f"ORPHAN:{r['leader_id']}" for r in departments+teams if r['leader_id'] is not None and r['leader_id'] not in us}
    if set(decisions)-allowed: raise ValueError('Decision references unknown source facts')
    ready = len(result) == len(users) and len(task_choices) == len(tasks) and all(i["decision"] and i["decision"].get("action") != "BLOCK" for i in issues)
    return result, issues, task_choices, ready


def table_exists(cur, table):
    cur.execute("SELECT COUNT(*) AS n FROM information_schema.tables WHERE table_schema=DATABASE() AND table_name=%s", (table,))
    return cur.fetchone()["n"] == 1


def snapshot(cur):
    data = {}
    for name in ("app_user", "department", "team", "user_department", "user_team", "task"):
        if not table_exists(cur, name):
            if name in ("user_department", "user_team"): data[name] = None; continue
            raise ValueError("Baseline V48 must exist before preflight")
        columns = {"app_user":"user_id,position_name,status", "department":"dept_id,leader_id,status", "team":"team_id,dept_id,leader_id,status", "task":"id AS task_id,creator_id"}.get(name,"*")
        cur.execute(f"SELECT {columns} FROM `{name}` ORDER BY 1")
        data[name] = list(cur.fetchall())
    data['inventory'] = {name:len(rows) for name,rows in data.items() if rows is not None}
    for name in ('task_user','notification','notification_user','task_version'):
        if table_exists(cur,name):
            cur.execute(f"SELECT COUNT(*) AS n FROM `{name}`")
            data['inventory'][name] = cur.fetchone()['n']
    data['inventory']['department_enabled_rows'] = sum(r['status']=='ENABLED' for r in data.get('user_department') or [])
    data['inventory']['team_enabled_rows'] = sum(not r['disabled'] for r in data.get('user_team') or [])
    return data


def fingerprint(data):
    # All source facts; a stale approval is invalid even if row counts happen to match.
    return hashlib.sha256(json.dumps(data, sort_keys=True, default=str, ensure_ascii=False).encode()).hexdigest()


def preflight(connection, decisions):
    with connection.cursor() as c:
        c.execute("SELECT GET_LOCK('pandora-organization-migration',30) AS acquired")
        if c.fetchone()["acquired"] != 1: raise ValueError("Migration lock unavailable")
        try:
            if table_exists(c,"organization_write_guard"):
                c.execute("SELECT COUNT(*) AS n FROM organization_write_guard WHERE id=1 AND retired=TRUE")
                if c.fetchone()["n"] == 1:
                    if table_exists(c,"user_department") or table_exists(c,"user_team"): raise ValueError("Retirement marker conflicts with legacy tables")
                    c.execute("SELECT COUNT(*) AS n FROM information_schema.columns WHERE table_schema=DATABASE() AND ((table_name='app_user' AND column_name IN ('department_id','team_id')) OR (table_name='task' AND column_name IN ('department_id','responsible_user_id') AND is_nullable='NO'))")
                    if c.fetchone()['n'] != 4: raise ValueError('Retired schema columns incomplete')
                    c.execute("SELECT COUNT(*) AS n FROM information_schema.columns WHERE table_schema=DATABASE() AND table_name='task' AND column_name='disabled'")
                    if c.fetchone()['n'] != 0: raise ValueError('Retired schema still has task.disabled')
                    return [],True
            c.execute("CREATE TABLE IF NOT EXISTS organization_migration_state (id INT PRIMARY KEY, ready BOOLEAN NOT NULL DEFAULT FALSE, source_hash CHAR(64), source_json LONGTEXT NOT NULL)")
            c.execute("CREATE TABLE IF NOT EXISTS legacy_affiliation_decision (user_id BIGINT PRIMARY KEY, source_department_id INT UNSIGNED NULL, source_team_id INT UNSIGNED NULL, decision VARCHAR(32) NULL, decided_by VARCHAR(128) NULL, decided_at VARCHAR(64) NULL, note TEXT NULL, department_id INT UNSIGNED NULL, team_id INT UNSIGNED NULL, position_name VARCHAR(16) NULL, slot_type VARCHAR(16) NULL, slot_id INT UNSIGNED NULL)")
            c.execute("CREATE TABLE IF NOT EXISTS legacy_task_department_decision (task_id BIGINT PRIMARY KEY, candidate_department_id INT UNSIGNED NULL, decision VARCHAR(32) NULL, decided_by VARCHAR(128) NULL, decided_at VARCHAR(64) NULL, note TEXT NULL)")
            c.execute("CREATE TABLE IF NOT EXISTS organization_migration_issue (issue_key VARCHAR(80) PRIMARY KEY, reasons TEXT NOT NULL, decision_json TEXT NULL)")
            c.execute("CREATE TABLE IF NOT EXISTS organization_migration_export (source_table VARCHAR(32) NOT NULL, source_id BIGINT NOT NULL, source_hash CHAR(64) NOT NULL, audit_id BIGINT NOT NULL, PRIMARY KEY(source_table,source_id))")
            connection.commit()
            data = snapshot(c)
            c.execute("SELECT * FROM organization_migration_state WHERE id=1")
            previous = c.fetchone()
            # During DDL recovery use the immutable pre-V49 source, never reconstruct a dropped table.
            c.execute("SELECT COUNT(*) AS n FROM information_schema.columns WHERE table_schema=DATABASE() AND table_name='app_user' AND column_name='department_id'")
            additive_started = c.fetchone()['n'] == 1
            if additive_started:
                if not previous or not previous['source_json']: raise ValueError('V49 started without persisted preflight source')
                data = json.loads(previous['source_json'])
            if data["user_department"] is None or data["user_team"] is None:
                if not previous or not previous["source_json"]: raise ValueError("Missing legacy table without persisted preflight source")
                data = json.loads(previous["source_json"])
            if additive_started and previous["source_hash"] != fingerprint(data): raise ValueError("Persisted preflight source changed")
            digest = fingerprint(data)
            print(json.dumps({"inventory":data.get("inventory",{})},ensure_ascii=False))
            c.execute("INSERT INTO organization_migration_state(id,ready,source_hash,source_json) VALUES(1,FALSE,%s,%s) ON DUPLICATE KEY UPDATE ready=FALSE", (digest,json.dumps(data,default=str,ensure_ascii=False)))
            connection.commit()  # Always invalidate the release gate before doing any work.
            for table, typ, field in (("user_department","DEPARTMENT","dept_id"),("user_team","TEAM","team_id")):
                for row in data[table]:
                    safe = dict(row, legacyTable=table, legacyRowId=row["id"])
                    payload = json.dumps(safe,sort_keys=True,ensure_ascii=False,default=str)
                    row_hash = hashlib.sha256(payload.encode()).hexdigest()
                    c.execute("SELECT source_hash,audit_id FROM organization_migration_export WHERE source_table=%s AND source_id=%s",(table,row["id"]))
                    old = c.fetchone()
                    if old:
                        if old["source_hash"] != row_hash: raise ValueError("Source changed after export; preserve audit and resolve before migration")
                        c.execute("SELECT COUNT(*) AS n FROM business_audit_log WHERE id=%s AND action_code='LEGACY_AFFILIATION_EXPORT' AND before_json=%s",(old["audit_id"],payload))
                        if c.fetchone()["n"] != 1: raise ValueError("Export audit missing or changed")
                        continue
                    c.execute("INSERT INTO business_audit_log(occurred_at,actor_user_id,actor_name,actor_position,action_code,target_type,target_id,related_type,related_id,success,before_json,after_json,before_truncated,after_truncated) VALUES(UTC_TIMESTAMP(3),0,'数据迁移','SYSTEM','LEGACY_AFFILIATION_EXPORT',%s,%s,'USER',%s,TRUE,%s,NULL,FALSE,FALSE)",(typ,row[field],row["user_id"],payload))
                    c.execute("INSERT INTO organization_migration_export VALUES(%s,%s,%s,%s)",(table,row["id"],row_hash,c.lastrowid))
            connection.commit()  # Audit exports survive later unresolved decisions, exactly once.
            rows,issues,tasks,ready=plan(data['app_user'],data['department'],data['team'],data['user_department'],data['user_team'],data['task'],decisions)
            for table in ('legacy_affiliation_decision','legacy_task_department_decision','organization_migration_issue'): c.execute(f"DELETE FROM {table}")
            normalized = {r['user_id']: r for r in rows}
            stamp = datetime.now(timezone.utc).isoformat()
            for user in data['app_user']:
                uid = user['user_id']; row = normalized.get(uid)
                choice = decisions.get(f'USER:{uid}')
                # Preserve unresolved source candidates in source_json and issue rows; no arbitrary choice.
                ds = {r['dept_id'] for r in data['user_department'] if r['user_id']==uid and r['status']=='ENABLED'}
                ts = {r['team_id'] for r in data['user_team'] if r['user_id']==uid and not r['disabled']}
                decision = choice['action'] if choice else ('AUTO' if row else None)
                metadata = (choice['decided_by'],choice['decided_at'],choice['note']) if choice else (('SYSTEM',stamp,'Unambiguous source facts') if row else (None,None,None))
                targets = tuple(row[k] for k in ('department_id','team_id','position_name','slot_type','slot_id')) if row else (None,)*5
                c.execute("INSERT INTO legacy_affiliation_decision VALUES(%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s)",(uid,next(iter(ds)) if len(ds)==1 else None,next(iter(ts)) if len(ts)==1 else None,decision,*metadata,*targets))
            task_targets = dict(tasks)
            for task in data['task']:
                tid = task['task_id']; choice = decisions.get(f'TASK:{tid}')
                target = task_targets.get(tid)
                decision = choice['action'] if choice else ('AUTO' if target is not None else None)
                metadata = (choice['decided_by'],choice['decided_at'],choice['note']) if choice else (('SYSTEM',stamp,'Unique legacy task department') if target is not None else (None,None,None))
                c.execute("INSERT INTO legacy_task_department_decision VALUES(%s,%s,%s,%s,%s,%s)",(tid,target,decision,*metadata))
            for issue in issues:c.execute("INSERT INTO organization_migration_issue VALUES(%s,%s,%s)",(issue['key'],json.dumps(issue['reasons']),json.dumps(issue['decision']) if issue['decision'] else None))
            c.execute("UPDATE organization_migration_state SET ready=%s,source_hash=%s,source_json=%s WHERE id=1",(ready,digest,json.dumps(data,default=str,ensure_ascii=False)))
            connection.commit()
            return issues,ready
        finally:
            connection.rollback()
            c.execute("SELECT RELEASE_LOCK('pandora-organization-migration')")


def main():
    parser=argparse.ArgumentParser();parser.add_argument('--decisions',required=True);args=parser.parse_args()
    import pymysql
    with open(args.decisions,encoding='utf-8') as f: decisions=json.load(f)
    conn=pymysql.connect(host=os.environ['DB_HOST'],port=int(os.environ.get('DB_PORT','3306')),user=os.environ['DB_USER'],password=os.environ['DB_PASSWORD'],database=os.environ['DB_NAME'],charset='utf8mb4',cursorclass=pymysql.cursors.DictCursor)
    try:
        issues,ready=preflight(conn,decisions)
        print(json.dumps({'ready':ready,'issues':issues},ensure_ascii=False))
        return 0 if ready else 2
    finally:conn.close()

if __name__=='__main__':
    try:raise SystemExit(main())
    except (ValueError,KeyError) as e:
        print(str(e));raise SystemExit(2)
