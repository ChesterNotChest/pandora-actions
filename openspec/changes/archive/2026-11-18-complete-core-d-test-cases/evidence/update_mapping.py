"""Incremental mapping maintenance against already-synced main specs."""
from pathlib import Path
import json
ROOT=next(p for p in Path(__file__).resolve().parents if (p/'pandora_server/pom.xml').is_file())
changes=[]
def add(cap,scenario,tests,scope):
    folder=ROOT/'openspec/specs'/cap
    assert f'#### Scenario: {scenario}\n' in (folder/'spec.md').read_text(encoding='utf-8')
    p=folder/'test-plan.md';text=p.read_text(encoding='utf-8')
    start=text.index(f'#### Scenario: {scenario}\n')
    stop=text.find('\n#### Scenario:',start+1)
    requirement=text.find('\n### Requirement:',start+1)
    stop=min(x for x in (stop,requirement,len(text)) if x>=0)
    block=text[start:stop]
    for cls,method in tests:
        locator=f'pandora_server/src/com/pandora/server/tests/{cls}.java::{method}'
        assert f'void {method}(' in (ROOT/locator.split('::')[0]).read_text(encoding='utf-8')
        if locator not in block:
            block=block.replace('- Assertion scope:',f'  - [X] {locator}\n- Assertion scope:',1)
    if scope not in block:
        lines=block.splitlines()
        lines=[line+' '+scope if line.startswith('- Assertion scope:') else line for line in lines]
        block='\n'.join(lines)+'\n\n'
    text=text[:start]+block+text[stop:]
    p.write_text(text,encoding='utf-8')
    changes.append(dict(capability=cap,scenario=scenario,tests=tests,added_scope=scope))
add('backend--department','客户端可判断末页',[('DepartmentServiceTest','readDepartmentsAcceptsFivePointPageSizes')],
    '补充服务层size=1、2、50、99、100，总数100时保留size/total，last仅在size=100为true；仓储为替身。')
add('backend--team','客户端可判断末页',[('TeamServiceTest','readTeamsAcceptsFivePointPageSizes')],
    '补充服务层size=1、2、50、99、100，总数100时保留size/total，last仅在size=100为true；仓储为替身。')
add('backend--user-department','移除破坏团队一致性',[('UserDepartmentServiceTest','removeBlockedWhenTeamConsistencyBreaks')],
    '服务层以团队成员事实替身返回true，直接断言BusinessException/VALIDATION_FAILED及deptId字段，关系仓储不保存；不据此声明真实跨模块并发已验证。')
add('backend--user-team','双向查询一致',[('UserTeamServiceTest','bothReadDirectionsAcceptFivePointPageSizes'),('UserTeamServiceTest','bothReadDirectionsRejectInvalidPaging')],
    '补充两方向size五点1、2、50、99、100，校验items/total/last和size回显；page=-1、size=0/101均拒绝且既有关系不变，使用内存仓储。')
add('backend--user-team','团队删除联动失效',[('RelationLifecycleSqliteTest','teamDeletionDisablesMembership'),('RelationLifecycleSqliteTest','invalidTeamIdDoesNotDisableUnrelatedMembership')],
    '真实SQLite写事务验证联动后行保留且disabled=true；负teamId返回0且无关有效关系保持不变。该直接调用不验证Spring代理强制事务或生产MySQL并发。')
add('backend--department','删除含团队的部门',[('RelationLifecycleSqliteTest','departmentDeletionDisablesMembershipsOfItsTeams'),('RelationLifecycleSqliteTest','invalidDepartmentIdDoesNotDisableUnrelatedMembership')],
    '补充真实SQLite中部门目标级联停用团队成员；负deptId返回0且无关成员关系仍有效，未模拟生产MySQL并发。')
add('backend--comment','非法输入',[('AnnotationMysqlTest','commentContentAcceptsFivePointLengths'),('AnnotationMysqlTest','commentPageAcceptsFivePointSizes')],
    '隔离MySQL直接服务调用补充strip后UTF-16单元长度1、2、500000、999999、1000000精确写入读回及日志原文不变；size五点验证稳定首项、total和last，既有拒绝用例增加size=0。')
add('backend--admin-audit-log','管理员按条件查询',[('AuditLogPagingBoundaryTest','pageAcceptsFivePointSizes'),('AuditLogPagingBoundaryTest','dateRangeAcceptsFivePointDayCounts')],
    '补充服务层size五点与1、2、16、30、31业务日，核对+08:00左右查询边界和同一success筛选；仓储为Mock，不代表真实SQL日期聚合。')
add('backend--admin-audit-log','非法日期范围',[('AuditLogPagingBoundaryTest','dateRangeRejectsReverseAndThirtyTwoDays'),('AuditLogPagingBoundaryTest','pageRejectsInvalidPagingBeforeRepository')],
    '直接服务调用核对逆序/32日及page=-1、size=0/101，返回VALIDATION_FAILED及相应字段，仓储无交互。')
add('backend--admin-audit-log','最近52周窗口含本周',[('AuthenticationPermissionAuditBoundaryTest','auditStatsFillsWindowAndSumsDays')],
    'Mock额外输入未来一天成功99/失败99，断言future=true且该日success/failed/total均为0，当天2/1计入总数3；不代表真实数据库时区聚合。')
(Path(__file__).parent/'mapping-changes.json').write_text(json.dumps(changes,ensure_ascii=False,indent=2),encoding='utf-8')
print(f'Updated {len(changes)} existing scenario mappings in {len(set(x["capability"] for x in changes))} sidecars; no spec.md changes.')
