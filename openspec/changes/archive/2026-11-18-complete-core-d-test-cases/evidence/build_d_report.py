"""Render the reviewed D scope from explicit source-reviewed case definitions."""
from pathlib import Path
import hashlib,json,re
from collections import Counter

# 原始执行/生成工具保留供追溯；补足后的主报告与case-design.json不由此历史脚本覆盖。
if (Path(__file__).resolve().parent/'supplement-results.json').exists():
    raise SystemExit('Archived original generator; use check_d_report.py to validate the current report.')
ROOT=next(p for p in Path(__file__).resolve().parents if (p/'pandora_server/pom.xml').is_file())
REPORT=ROOT/'openspec/后端核心业务测试用例报告.md'
HERE=Path(__file__).resolve().parent
TESTS=ROOT/'pandora_server/src/com/pandora/server/tests'
groups=[]
def group(core,domain,title,params,file):
    groups.append(dict(core=core,domain=domain,title=title,params=params,file=file,rows=[]))
def row(kind,inputs,expected,method,file=None):
    groups[-1]['rows'].append(dict(kind=kind,inputs=inputs,expected=expected,method=method,file=file or groups[-1]['file']))
def vec(inputs,expected,method,file=None):row('VEC',inputs,expected,method,file)
def iec(inputs,expected,method,file=None):row('IEC',inputs,expected,method,file)
def tuples(pattern,values):return '<br>'.join(pattern.format(v) for v in values)

group(95,'DEPT','DepartmentService.readDepartments','name, page, size','DepartmentServiceTest')
vec('(null, null, null)','返回部门摘要[(3,研发部,9)]，page=0、size=20、total=40，不是末页。','readDepartmentsReturnsPagedSummaries')
vec('(" 研发 ", null, null)','按“研发”查询，page=0、size=20、total=1，为末页。','readDepartmentsTrimsNameAndUsesDefaultPaging')
vec('("研发", 2, 1)','返回page=2且为末页；仓储页大小为1，不在服务层附加排序。','readDepartmentsReportsLastPage')
vec(tuples('(" 研发 ", 0, {})',[1,2,50,99,100]),'五种size均原样传给仓储并返回；total始终为100，摘要为[(3,研发部,9)]，仅size=100时为末页。','readDepartmentsAcceptsFivePointPageSizes')
iec('(null, -1, 20)<br>(null, 0, 0)<br>(null, 0, 101)','均抛BusinessException，错误字段分别为page、size、size；部门仓储无交互。','readDepartmentsRejectsInvalidPagingBeforeQuery')
iec('(null, 0, 20)（EMPLOYEE，stp:view:dept）','返回FORBIDDEN，部门仓储无交互。','readDepartmentsRejectsWithoutViewBeforeQuery')
group(96,'DEPT','DepartmentService.countDepartments','','DepartmentServiceTest')
vec('()（有效部门计数7）','返回count=7。','countDepartmentsReturnsPositiveCount')
vec('()（有效部门计数0）','返回count=0，不制造占位。','countDepartmentsReturnsRealCount')
iec('()（EMPLOYEE，stp:view:dept）','返回FORBIDDEN，不查询部门仓储。','countDepartmentsRequiresView')
group(97,'DEPT','DepartmentService.readDepartment','deptId','DepartmentServiceTest')
vec('(3)（部门名称研发部，负责人55、姓名张三）','返回deptId=3、deptName=研发部、leaderId=55、leaderName=张三。','readDepartmentReturnsLeaderName')
vec('(3)（leaderId=null）','leaderId、leaderName均为空，不编造姓名。','detailWithoutLeaderHasNoFabricatedName')
iec('(404)（不存在）','返回NOT_FOUND，不返回空详情对象。','readMissingDepartmentIsNotFound')
iec('(3)（EMPLOYEE，stp:view:dept）','返回FORBIDDEN，部门仓储无交互。','readDepartmentRejectsWithoutViewBeforeLookup')
group(98,'DEPT','DepartmentService.createDepartment','request','DepartmentServiceTest')
vec('({"deptName":"研发部","leaderId":55})（ADMIN；55为部门老总）','返回deptId=8、名称研发部、负责人姓名张三、状态ENABLED。','adminCreatesDepartment')
vec('({"deptName":"研发部","leaderId":null})（ADMIN）','创建成功，leaderId、leaderName均为空，并保存部门。','createDepartmentWithoutLeaderIsAllowed')
vec('({"deptName":"研发部","leaderId":55})（ADMIN）','先锁用户55，再读取负责人职位事实。','createDepartmentLocksLeaderBeforeReadingFacts')
iec('({"deptName":"研发部","leaderId":null})（DEPARTMENT_HEAD）','返回FORBIDDEN，部门仓储无交互。','departmentHeadCannotCreateDepartment')
iec('({"deptName":"研发部","leaderId":55})（55不存在）','返回NOT_FOUND，不保存部门。','createDepartmentWithUnknownLeaderIsRejected')
iec('({"deptName":"研发部","leaderId":55})<br>({"deptName":"研发部","leaderId":56})<br>({"deptName":"研发部","leaderId":57})<br>({"deptName":"研发部","leaderId":58})（负责人依次为ADMIN、FOUNDER、TEAM_LEAD、EMPLOYEE）','四次均返回VALIDATION_FAILED并定位leaderId，不保存部门。','createDepartmentRejectsNonDepartmentHeadLeaders')
group(99,'DEPT','DepartmentService.updateDepartment','deptId, request','DepartmentServiceTest')
vec('(3, {"deptName":"研发一部","leaderId":100})（操作者100为该部门负责人）','返回及实体名称均更新为研发一部。','departmentHeadUpdatesOwnDepartment')
vec('(3, {"deptName":"研发部","leaderId":null})（ADMIN，原负责人100）','清空实体及详情leaderId，leaderName为空，保存该部门。','adminClearsDepartmentLeaderWithNull')
vec('(3, {"deptName":"研发一部","leaderId":55})（ADMIN）','先锁用户55，再锁部门3。','updateDepartmentLocksLeaderBeforeDepartment')
iec('(3, {"deptName":"研发一部","leaderId":null})（DEPARTMENT_HEAD，目标负责人200）','返回FORBIDDEN，部门名称仍为研发部。','departmentHeadCannotUpdateOthersDepartment')
iec('(3, {"deptName":"研发一部","leaderId":null})（EMPLOYEE）','返回FORBIDDEN，部门仓储无交互。','staffCannotUpdateDepartment')
iec('(3, {"deptName":"研发一部","leaderId":null})（DEPARTMENT_HEAD，目标不存在）','返回FORBIDDEN，不以404泄漏目标存在性。','departmentHeadUpdateMissingDepartmentIsForbidden')
iec('(3, {"deptName":"研发一部","leaderId":null})（ADMIN，目标不存在）','返回NOT_FOUND。','adminUpdateMissingDepartmentIsNotFound')
iec('(3, {"deptName":"研发一部","leaderId":55})（ADMIN；55为员工）','返回VALIDATION_FAILED并定位leaderId；名称仍为研发部，不保存。','updateDepartmentRejectsNonDepartmentHeadLeader')
group(100,'DEPT','DepartmentService.deleteDepartment','deptId','DepartmentServiceTest')
vec('(3)（ADMIN，下属团队11、12）','部门及两个团队均置DISABLED，保存两次团队，并调用部门成员关系失效。','deleteDepartmentCascadesToSubordinateTeams')
vec('(3)（ADMIN，无下属团队）','部门置DISABLED并保存，不保存团队，仍调用部门关系失效。','deleteDepartmentWithoutTeamsStillDisablesAndCascades')
iec('(3)（EMPLOYEE）','抛BusinessException；部门和团队仓储无交互。','deleteDepartmentWithoutPermissionChangesNothing')
iec('(3)（DEPARTMENT_HEAD，目标不存在）','返回FORBIDDEN，团队仓储无交互。','departmentHeadDeleteMissingDepartmentIsForbidden')

group(101,'TEAM','TeamService.readTeams','name, page, size','TeamServiceTest')
vec('(" 研发 ", null, null)','名称归一化为研发；page=0、size=20、total=1，为末页，仓储参数一致。','readTeamsTrimsNameAndUsesDefaultPaging')
vec('(null, 0, 100)（无结果）','total=0、page=0、size=100，为末页。','readTeamsAcceptsMaximumPageSizeAndEmptyResult')
vec(tuples('(" 研发 ", 0, {})',[1,2,50,99,100]),'五种size原样传入并返回；total均为100，摘要为[(21,研发一队,3,77)]，仅size=100为末页。','readTeamsAcceptsFivePointPageSizes')
iec('(null, -1, 20)<br>(null, 0, 0)<br>(null, 0, 101)','错误字段依次为page、size、size，团队仓储无交互。','readTeamsRejectsInvalidPagingBeforeQuery')
iec('(null, 0, 20)（EMPLOYEE，stp:view:team）','返回FORBIDDEN，团队仓储无交互。','readTeamsRejectsWithoutViewBeforeQuery')
group(102,'TEAM','TeamService.countTeams','','TeamServiceTest')
vec('()（有效团队计数7）','返回count=7。','countTeamsReturnsRealCount')
vec('()（有效团队计数0）','返回count=0。','countTeamsReturnsZeroForEmptyTable')
iec('()（EMPLOYEE，stp:view:team）','返回FORBIDDEN，团队仓储无交互。','countTeamsRequiresView')
group(103,'TEAM','TeamService.readTeam','teamId','TeamServiceTest')
vec('(21)（研发一队，部门3研发部，负责人77张三）','返回teamId=21、teamName=研发一队、deptName=研发部、leaderName=张三。','readTeamReturnsDetail')
iec('(404)（目标不存在）','返回NOT_FOUND。','readTeamRejectsMissingOrNullId')
iec('(null)','返回NOT_FOUND，不查询null团队标识。','readTeamRejectsMissingOrNullId')
iec('(21)（EMPLOYEE，stp:view:team）','返回FORBIDDEN，团队仓储无交互。','readTeamRejectsWithoutViewBeforeLookup')
group(104,'TEAM','TeamService.createTeam','request','TeamServiceTest')
vec('({"teamName":"研发一队","deptId":3,"leaderId":77})（DEPARTMENT_HEAD100负责部门3；77为部门内团队长）','创建成功，teamId=21、deptId=3、deptName=研发部、leaderName=王五。','departmentHeadCreatesTeam')
vec('({"teamName":"研发一队","deptId":3,"leaderId":null})（ADMIN）','创建成功且保存团队；leaderId、leaderName均为空。','createTeamWithoutLeaderIsAllowed')
vec('({"teamName":"研发一队","deptId":3,"leaderId":77})（ADMIN）','先锁用户77，再锁部门3。','createTeamLocksLeaderBeforeDepartment')
iec('({"teamName":"研发一队","deptId":null,"leaderId":null})（EMPLOYEE）','返回VALIDATION_FAILED并定位deptId，团队仓储无交互；字段校验先于权限拒绝。','employeeMissingDepartmentGetsValidationBeforeForbidden')
iec('({"teamName":"研发一队","deptId":3,"leaderId":null})（EMPLOYEE）','返回FORBIDDEN，部门及团队仓储无交互。','employeeCreateDeniedBeforeDepartmentRead')
iec('({"teamName":"研发一队","deptId":3,"leaderId":null})（TEAM_LEAD）','返回FORBIDDEN，部门及团队仓储无交互。','teamLeadCreateDeniedBeforeDepartmentRead')
iec('({"teamName":"研发一队","deptId":3,"leaderId":null})（DEPARTMENT_HEAD100，部门负责人200）','返回FORBIDDEN。','departmentHeadCannotCreateTeamInForeignDepartment')
iec('({"teamName":"研发一队","deptId":3,"leaderId":77})（77不存在）','返回NOT_FOUND。','createTeamRejectsUnknownLeader')
iec('({"teamName":"研发一队","deptId":3,"leaderId":77})（77为团队长但不属部门3）','返回VALIDATION_FAILED并定位leaderId，不保存团队。','createTeamRejectsLeaderOutsideDepartment')
iec('({"teamName":"研发一队","deptId":3,"leaderId":81})<br>({"teamName":"研发一队","deptId":3,"leaderId":82})<br>({"teamName":"研发一队","deptId":3,"leaderId":83})<br>({"teamName":"研发一队","deptId":3,"leaderId":84})（职位依次为ADMIN、FOUNDER、DEPARTMENT_HEAD、EMPLOYEE）','均返回VALIDATION_FAILED并定位leaderId，不保存团队。','createTeamRejectsNonTeamLeadLeaders')
iec('({"teamName":"研发一队","deptId":3,"leaderId":null})（DEPARTMENT_HEAD，部门不存在）','返回FORBIDDEN。','departmentHeadCreateMissingDepartmentIsForbidden')
iec('({"teamName":"研发一队","deptId":3,"leaderId":null})（ADMIN，部门不存在）','返回NOT_FOUND，不保存团队。','createTeamInMissingDepartmentIsRejected')
group(105,'TEAM','TeamService.updateTeam','teamId, request','TeamServiceTest')
vec('(21, {"teamName":"研发二队","leaderId":100})（TEAM_LEAD100，原负责人100）','名称更新为研发二队，负责人仍为100，所属部门仍为3，并保存团队。','teamLeaderRenamesOwnTeam')
vec('(21, {"teamName":"研发二队","leaderId":77})（DEPARTMENT_HEAD100负责部门3）','更新名称和负责人为77，所属部门仍为3。','departmentHeadUpdatesOwnDepartmentTeam')
vec('(21, {"teamName":"研发二队","leaderId":77})（ADMIN）','更新名称和负责人为77，所属部门仍为3。','adminUpdatesTeam')
vec('(21, {"teamName":"研发一队","leaderId":77})（ADMIN，原负责人null）','允许从未任命状态任命负责人77，实体及返回leaderId均为77。','updateTeamCanAssignLeaderAfterCreationWithoutOne')
iec('(21, {"teamName":"研发一队","leaderId":null,"deptId":9})（ADMIN）','拒绝改属，返回FORBIDDEN，不保存团队。','updateTeamRejectsDepartmentChange')
iec('(21, {"teamName":"研发二队","leaderId":88})（TEAM_LEAD100）','返回FORBIDDEN，名称仍为研发一队，不保存，也不读取88的用户事实。','teamLeaderCannotChangeLeader')
iec('(21, {"teamName":"研发二队","leaderId":null})（TEAM_LEAD100，原负责人100）','返回FORBIDDEN，原负责人仍为100，不保存。','teamLeaderCannotClearLeader')
iec('(21, {"teamName":"研发二队","leaderId":88})（TEAM_LEAD100，原负责人88）','返回FORBIDDEN，原名称不变，不保存团队。','teamLeaderCannotUpdateOtherTeam')
iec('(21, {"teamName":"研发二队","leaderId":100})（EMPLOYEE）','返回FORBIDDEN，团队仓储无交互。','employeeCannotUpdateTeam')
iec('(21, {"teamName":"研发二队","leaderId":55})（ADMIN，55为员工）','返回VALIDATION_FAILED并定位leaderId；名称不变，不保存团队。','updateTeamRejectsNonTeamLeadLeader')
iec('(21, {"teamName":"研发二队","leaderId":100})（TEAM_LEAD，目标不存在）','返回FORBIDDEN，不加载团队实体。','teamLeadUpdateMissingTeamIsForbidden')
iec('(21, {"teamName":"研发二队","leaderId":null})（ADMIN，目标不存在）','返回NOT_FOUND。','adminUpdateMissingTeamIsNotFound')
group(106,'TEAM','TeamService.deleteTeam','teamId','TeamServiceTest')
vec('(21)（ADMIN，团队有效）','团队置DISABLED并保存，调用团队成员关系失效，不物理删除团队。','deleteTeamDisablesIt')
iec('(404)（不存在）','返回NOT_FOUND，不进入部门模块和关系失效。','deleteTeamMissingIsNotFound')
iec('(null)<br>(41)（41已停用）','均返回NOT_FOUND，不进入部门锁或关系失效。','deleteTeamNullAndAlreadyDisabledAreNotFound')
iec('(21)（EMPLOYEE，团队有效）','返回FORBIDDEN，团队状态仍为ENABLED，不保存、不级联。','deleteTeamWithoutMaintainerIsForbidden')

group(107,'UD','UserDepartmentService.readRelations','userId, deptId','UserDepartmentServiceTest')
vec('(77, null)','返回且仅返回关系(77,3)。','readByUser')
vec('(null, 3)','返回且仅返回关系(77,3)。','readByDepartment')
vec('(77, null)（ADMIN、FOUNDER、DEPARTMENT_HEAD、TEAM_LEAD、EMPLOYEE分别读取）','五种职位在mng:view:dept下均返回关系(77,3)。','readWorksForAllFiveRoles')
iec('(null, null)','返回VALIDATION_FAILED，错误字段含userId和deptId，不读取全量关系。','readRequiresOneEnd')
iec('(77, 3)','返回VALIDATION_FAILED，错误字段含userId和deptId。','readRejectsBothEnds')
iec('(77, null)（EMPLOYEE，stp:view:dept）','返回FORBIDDEN，不读取关系。','readRejectsWhenMatrixSaysStop')
iec('(77, null)（未认证身份）','返回UNAUTHENTICATED，不读取关系。','readRejectsUnauthenticatedActor')
group(108,'UD','UserDepartmentService.add','request','UserDepartmentServiceTest')
vec('({"userId":77,"deptId":3})（DEPARTMENT_HEAD100负责部门3）','返回关系(77,3)，执行该关系upsert。','departmentHeadMaintainsOrdinaryMemberInOwnDepartment')
vec('({"userId":77,"deptId":3})（ADMIN，连续两次）','两次返回相同关系，执行两次同参数原子upsert，不调用save另建行。','addIsIdempotent')
vec('({"userId":77,"deptId":3})（ADMIN）','先锁用户77，再锁部门3，然后读取用户事实。','addLocksTargetUserBeforeDepartment')
vec('({"userId":13,"deptId":3})<br>({"userId":14,"deptId":3})<br>({"userId":15,"deptId":3})（职位依次为DEPARTMENT_HEAD、TEAM_LEAD、EMPLOYEE）','三个目标均允许新增，合计upsert三次。','departmentMemberPositionCeiling')
iec('({"userId":11,"deptId":3})<br>({"userId":12,"deptId":3})（职位分别为ADMIN、FOUNDER）','均返回VALIDATION_FAILED，定位userId，两次拒绝均未upsert。','departmentMemberPositionCeiling')
iec('({"userId":null,"deptId":3})','抛BusinessException并定位userId，不upsert。','addRequiresBothEnds')
iec('({"userId":77,"deptId":3})（EMPLOYEE）','返回FORBIDDEN，部门模块及关系仓储无交互。','staffAddDeniedBeforeDepartmentRead')
iec('({"userId":77,"deptId":4})（DEPARTMENT_HEAD100，部门4负责人200）','返回FORBIDDEN，不upsert。','departmentHeadCannotMaintainOtherDepartment')
iec('({"userId":77,"deptId":3})（ADMIN，用户77不存在）','返回NOT_FOUND，不upsert。','addRejectsUnknownUser')
iec('({"userId":77,"deptId":3})（DEPARTMENT_HEAD，部门不存在）','返回FORBIDDEN，不upsert。','departmentHeadAddMissingDepartmentIsForbidden')
iec('({"userId":77,"deptId":3})（ADMIN，部门不存在）','返回NOT_FOUND，不upsert。','adminAddMissingDepartmentIsNotFound')
group(109,'UD','UserDepartmentService.remove','userId, deptId','UserDepartmentServiceTest')
vec('(77, 3)（ADMIN，有效关系）','原关系状态置DISABLED并保存，保留关系行。','removeDisablesRelation')
vec('(77, 3)（关系不存在）','保持成功，不保存关系。','removeMissingRelationSucceeds')
vec('(77, 3)（关系已停用）','重复移除保持成功，不重复保存。','removeAlreadyDisabledSucceeds')
vec('(77, 3)（既有有效关系；未提供目标职位事实）','既有关系状态变为DISABLED并保存；该fixture不证明特定高职位身份。','removeHighLevelHistoricalRelationIsNotBlocked')
iec('(77, 3)（EMPLOYEE）','返回FORBIDDEN，部门模块和关系仓储无交互。','staffRemoveDeniedBeforeDepartmentRead')
iec('(77, 4)（DEPARTMENT_HEAD100，部门4负责人200）','返回FORBIDDEN，不读关系、用户或团队成员事实，不保存。','departmentHeadCannotRemoveRelationInOtherDepartment')
iec('(77, 3)（ADMIN，部门不存在）','返回NOT_FOUND，fields为空，不读取关系或后续一致性事实。','removeRejectsMissingDepartment')
iec('(77, 3)（DEPARTMENT_HEAD，部门不存在）','返回FORBIDDEN，不保存关系。','departmentHeadRemoveMissingDepartmentIsForbidden')
iec('(77, 3)（用户仍参与部门团队）','返回VALIDATION_FAILED并定位deptId，不保存关系。','removeBlockedWhenTeamConsistencyBreaks')

group(110,'UT','UserTeamPermission.canMaintainMembers','actorId, teamId','UserTeamPermissionTest')
vec('(1, 10)<br>(1, 30)<br>(2, 10)<br>(2, 30)','管理员和创始人在矩阵允许时均返回true。','adminsMaintainAnyTeamThroughMatrix')
vec('(3, 10)<br>(3, 20)','部门老总维护本人负责部门的两个团队均返回true。','departmentHeadIsScopedToOwnDepartment')
iec('(3, 30)','部门老总维护其他部门团队返回false。','departmentHeadIsScopedToOwnDepartment')
vec('(4, 10)','团队长维护本人负责团队返回true。','teamLeadIsScopedToOwnedTeam')
iec('(4, 20)<br>(4, 30)','团队长对同部门其他团队及跨部门团队均返回false。','teamLeadIsScopedToOwnedTeam')
iec('(5, 40)<br>(5, 10)','员工即使被列为负责人也返回false，不获得团队长权限。','employeeOwnerDoesNotGainTeamLeadPermission')
iec('(99, 10)','未登记用户按员工处理，返回false。','unknownUserFallsBackToEmployee')
iec('(1, 10)<br>(2, 10)<br>(3, 10)（对应edit:team改为stp）','三次均返回false，不因职位绕过矩阵。','matrixPrecedesOrganizationScope')
group(111,'UT','UserTeamPermission.baseAccess','actorId','OrganizationJournalTagBoundaryTest')
vec('(1)<br>(2)','管理员和创始人均返回UNCONDITIONAL。','userTeamBaseAccessSeparatesRoles')
vec('(3)<br>(4)','部门老总和团队长均返回TARGET_DEPENDENT。','userTeamBaseAccessSeparatesRoles')
iec('(5)<br>(99)','员工及未登记用户均返回DENIED。','userTeamBaseAccessSeparatesRoles')
iec('(1)<br>(2)（对应edit:team为stp）','管理员与创始人均返回DENIED。','userTeamBaseAccessHonorsMatrixForAdmins')
group(112,'UT','RelationLifecycleService.disableTeamRelationsForTeam','teamId','RelationLifecycleSqliteTest')
vec('(teamId)（有1条有效成员关系，真实SQLite事务）','关系disabled=true，行仍保留，成员关系总数为1。','teamDeletionDisablesMembership')
vec('(999)（无关系）','返回影响行数0，关系集合仍为空。','batchInvalidationIsEmptySafe')
vec('(teamToDelete)<br>(teamToDelete)（重复失效）','先返回1再返回0，关系保持停用且不复活。','batchInvalidationRepeatsAreIdempotent')
iec('(-1)（另有1条有效团队成员关系）','返回0，原关系仍有效且行数仍为1，不误停用其他团队成员。','invalidTeamIdDoesNotDisableUnrelatedMembership')
group(113,'UT','RelationLifecycleService.disableTeamRelationsForDepartment','deptId','RelationLifecycleSqliteTest')
vec('(deptId)（部门下团队有有效成员关系）','该部门团队成员关系停用，关系行保留，总数为1。','departmentDeletionDisablesMembershipsOfItsTeams')
vec('(999)（无关系）','返回影响行数0，关系集合仍为空。','batchInvalidationIsEmptySafe')
vec('(deptId)<br>(deptId)（重复失效）','先返回1再返回0，部门下关系不复活，原关系行仍保留。','batchInvalidationRepeatsAreIdempotent')
iec('(-1)（另有1条有效部门团队成员关系）','返回0，原关系仍有效且行数仍为1，不误停用其他部门成员。','invalidDepartmentIdDoesNotDisableUnrelatedMembership')
group(114,'UT','UserTeamService.addMember','actorId, teamId, userId','UserTeamServiceTest')
vec('(4, 10, 5)','返回userId=5、teamId=10，有效成员关系存在。','teamLeadMaintainsOwnTeam')
vec('(4, 10, 5)<br>(4, 10, 5)','重复新增保持成功，仅保留1条关系。','duplicateAddIsIdempotent')
vec('(4, 10, 5)','先锁用户5，再锁部门100。','addMemberLocksTargetUserBeforeDepartment')
vec('(4, 10, 8)（8同时属于100和200）','任一所属部门与团队部门100匹配即可加入，关系有效。','memberWithAnyMatchingDepartmentIsAccepted')
iec('(5, 10, 6)','员工维护被拒绝，返回FORBIDDEN。','employeeCannotMaintainMembers')
iec('(4, 20, 5)','返回FORBIDDEN，关系集合为空。','teamLeadCannotMaintainAnotherTeam')
iec('(4, 99, 5)','返回FORBIDDEN，不泄漏不存在团队。','unknownTeamIsForbiddenForTargetDependent')
iec('(1, 99, 5)','管理员访问不存在团队返回NOT_FOUND。','unknownTeamIsNotFoundForAdmin')
iec('(4, 10, 99)','用户不存在返回NOT_FOUND，关系集合为空。','unknownUserIsNotFound')
iec('(1, 10, 11)<br>(1, 10, 12)<br>(1, 10, 13)（成员职位分别为ADMIN、FOUNDER、DEPARTMENT_HEAD）','均返回VALIDATION_FAILED并定位userId，未写入任何关系。','teamMemberPositionCeiling')
iec('(4, 10, 8)（8不属于部门100）','返回VALIDATION_FAILED并定位userId，不自动补建归属，关系集合为空。','memberOutsideTeamDepartmentIsRejected')
group(115,'UT','UserTeamService.removeMember','actorId, teamId, userId','UserTeamServiceTest')
vec('(4, 10, 5)（用户5同时属于团队10、20）','仅物理删除(5,10)，剩余1条(5,20)仍有效；用户5及团队10、20仍存在。','removalPhysicallyDeletesOnlyTargetRelation')
vec('(4, 10, 11)（直接预置既有关系；未提供用户11职位事实）','物理删除该关系，仓储集合为空；该fixture不证明特定高职位身份。','removalOfHighLevelHistoricalMemberIsNotBlocked')
iec('(4, 10, 5)（已经移除一次）','再次移除返回NOT_FOUND，关系仍不存在。','duplicateRemoveReturnsNotFound')
iec('(4, 10, 6)（关系不存在）','返回NOT_FOUND，关系集合为空。','removingAbsentRelationIsNotFound')
iec('(4, 99, 5)<br>(5, 99, 6)<br>(1, 99, 5)','团队长和员工返回FORBIDDEN，管理员返回NOT_FOUND。','removeUnknownTeamMapsByBaseAccess')
group(116,'UT','UserTeamService.membersOfTeam','actor, teamId, page, size','UserTeamServiceTest')
vec('(admin, 10, 0, 20)<br>(founder, 10, 0, 20)<br>(departmentHead, 10, 0, 20)<br>(teamLead, 10, 0, 20)<br>(employee, 10, 0, 20)','五种角色均可读取有效团队成员，结果均非空。','allFiveRolesCanReadBothDirections')
vec('(admin, 10, 0, 10)<br>(admin, 10, 1, 10)（12条关系）','首页10条、total=12、last=false；第二页2条、last=true。','membersPagingHasExplicitEnd')
vec(tuples('(admin, 10, 0, {})',[1,2,50,99,100]),'五种size原样返回；total=1，结果均为[(5,10)]且为末页。','bothReadDirectionsAcceptFivePointPageSizes')
iec('(admin, 10, -1, 20)<br>(admin, 10, 0, 0)<br>(admin, 10, 0, 101)','均返回VALIDATION_FAILED，错误字段分别为page、size、size；原1条成员关系仍有效。','bothReadDirectionsRejectInvalidPaging')
iec('(admin, 10, 0, 20)（stp:view:team）','返回FORBIDDEN。','readStillRejectsWhenMatrixSaysStop')
group(117,'UT','UserTeamService.teamsOfUser','actor, userId, page, size','UserTeamServiceTest')
vec('(admin, 5, 0, 20)<br>(founder, 5, 0, 20)<br>(departmentHead, 5, 0, 20)<br>(teamLead, 5, 0, 20)<br>(employee, 5, 0, 20)','五种角色均可读取有效所属团队，结果均非空。','allFiveRolesCanReadBothDirections')
vec(tuples('(admin, 5, 0, {})',[1,2,50,99,100]),'total始终为2，首条为(5,10)；size=1返回1条且非末页，其他四种返回2条且为末页。','bothReadDirectionsAcceptFivePointPageSizes')
vec('(admin, 5, 0, 20)（关系已移除）','两个方向都返回空集合，不再列出已删除关系。','removedMemberDisappearsFromBothDirections')
vec('(admin, 5, 0, 20)（同时属于团队10、20）','按团队与按用户查询均包含(5,10)，按用户查询还包含(5,20)。','queriesFromBothEndsAgree')
iec('(admin, 99, 0, 20)','用户不存在返回NOT_FOUND。','teamsOfUnknownUserIsNotFound')
iec('(admin, 5, -1, 20)<br>(admin, 5, 0, 0)<br>(admin, 5, 0, 101)','均返回VALIDATION_FAILED并定位page或size，原成员关系不变。','bothReadDirectionsRejectInvalidPaging')

group(118,'COMMENT','CommentService.page','actor, targetType, targetId, page, size','AnnotationMysqlTest')
vec('(owner, JOURNAL, id, 0, 1)<br>(owner, JOURNAL, id, 1, 1)（两条评论创建时间相同）','按comment_id稳定升序；第一页为首评论，第二页为次评论、total=2、last=true；日志原文不变。','commentInputAndPermissionAndStablePagination')
vec(tuples('(owner, JOURNAL, id, 0, {})',[1,2,50,99,100]),'total始终为2，首条顺序稳定；size=1返回1条且非末页，其余返回2条且为末页，size原样返回。','commentPageAcceptsFivePointSizes')
iec('(peer, JOURNAL, id, 0, 20)','无目标查看资格，返回HTTP403。','commentInputAndPermissionAndStablePagination')
iec('(owner, JOURNAL, id, -1, 20)<br>(owner, JOURNAL, id, 0, 0)<br>(owner, JOURNAL, id, 0, 101)','三种非法分页均返回HTTP400。','commentInputAndPermissionAndStablePagination')
group(119,'COMMENT','CommentService.create','actor, request','AnnotationMysqlTest')
vec('(owner, {"targetType":JOURNAL,"targetId":id,"comment":"  文本 <script>纯文本</script>  "})','返回真实owner为创建者；正文去首尾空格，保留纯文本标签字符串。','commentsRemainReadableAndHaveNoDeletionEndpointForAnyRole')
for length in [1,2,500000,999999,1000000]:
    vec(f'(owner, {{"targetType":JOURNAL,"targetId":id,"comment":body}})（body为{length}个a，单位为UTF-16码元）',f'写入并读回精确正文，长度为{length}；评论total=1，返回内容与保存结果一致；日志正文仍为原文不变。','commentContentAcceptsFivePointLengths')
iec('(owner, {"targetType":JOURNAL,"targetId":id,"comment":" \\n"})','正文strip后为空，返回HTTP400。','commentInputAndPermissionAndStablePagination')
iec('(owner, {"targetType":JOURNAL,"targetId":id,"comment":body})（body为1000001个a）','超出长度上界1个UTF-16码元，返回HTTP400。','commentInputAndPermissionAndStablePagination')
iec('(peer, {"targetType":JOURNAL,"targetId":id,"comment":"不允许"})','无目标查看资格，返回HTTP403。','commentInputAndPermissionAndStablePagination')

group(120,'AUDIT','AuditLogService.page','actor, startText, endText, actorKeyword, actionText, targetTypeText, success, page, size','AuthenticationPermissionAuditBoundaryTest')
vec('(admin, null, null, null, null, null, true, 0, 20)<br>(admin, null, null, null, null, null, false, 0, 20)','分别返回成功与失败记录；count/page始终使用各自相同的success筛选。','auditPageSeparatesSucceededAndFailedRows')
vec('(admin, "2026-11-10", "2026-11-17", " alice ", "TAG_CREATE", "TAG", true, 1, 2)','返回total=5、本页1条且id=11、非末页；关键词归一化为alice，count/page共用UTC区间，offset=2、limit=2。','auditPageUsesSameFilterSetForCountAndPage')
vec('(admin, null, null, null, null, null, false, 2, 2)（筛选total=1）','返回空items，total仍为1、last=true，只count一次，不调用page。','pageBeyondLastKeepsFilteredTotalAndEndsPagination','AuditLogPagingBoundaryTest')
vec(tuples('(admin, null, null, null, null, null, false, 0, {})',[1,2,50,99,100]),'size原样返回、total=100，本测试仓储页为空；仅size=100为末页，查询保留success=false。','pageAcceptsFivePointSizes','AuditLogPagingBoundaryTest')
vec('<br>'.join(f'(admin, "{start}", "2026-11-17", null, null, null, false, 0, 20)' for start in ['2026-11-17','2026-11-16','2026-11-02','2026-10-19','2026-10-18']),'分别为1、2、16、30、31个业务日；按+08:00转换为包含结束日的左闭右开UTC区间，total=0、items空且为末页。','dateRangeAcceptsFivePointDayCounts','AuditLogPagingBoundaryTest')
iec('(admin, "2026-11-18", "2026-11-17", null, null, null, false, 0, 20)<br>(admin, "2026-10-17", "2026-11-17", null, null, null, false, 0, 20)','逆序与32个业务日均返回VALIDATION_FAILED、HTTP400，字段含start/end，仓储无交互。','dateRangeRejectsReverseAndThirtyTwoDays','AuditLogPagingBoundaryTest')
iec('(admin, null, null, null, null, null, false, -1, 20)<br>(admin, null, null, null, null, null, false, 0, 0)<br>(admin, null, null, null, null, null, false, 0, 101)','均返回VALIDATION_FAILED、HTTP400，定位page或size，仓储无交互。','pageRejectsInvalidPagingBeforeRepository','AuditLogPagingBoundaryTest')
iec('(employee, "2026-11-10", "2026-11-17", "alice", "TAG_CREATE", "TAG", true, 0, 20)','返回FORBIDDEN，仓储无交互，不返回total。','auditPageRejectsNonAdminBeforeReadingRows')
group(121,'AUDIT','AuditLogService.stats','actor','AuthenticationPermissionAuditBoundaryTest')
vec('(admin)（先以alice、TAG_CREATE、TAG、success=true、page=0、size=1读取列表）','统计仍只查询固定窗口一次，total=3，不继承任何列表条件或分页。','auditStatsIgnoreListFilters')
vec('(admin)（业务日2026-11-17；当天成功2、失败1；2026-11-18成功99、失败99）','窗口为2025-11-24～2026-11-22，共364日；总量3、成功2、失败1；未来一天future=true，成功、失败、总量均为0。','auditStatsFillsWindowAndSumsDays')
iec('(admin)（聚合仓储抛IllegalStateException，消息audit stats unavailable）','原样向上传播该异常及消息，不返回伪造的全零统计。','auditStatsPropagatesQueryFailure')

assert len(groups)==27
text=REPORT.read_text(encoding='utf-8')
old_d=text[text.index('## D ·'):text.index('## E ·')]
rows=[]
counts=Counter()
intro='''## D · 组织、成员关系、评论与操作审计

---

分页size的合法范围为[1,100]，五点取1、2、50、99、100，step为1条，越界取0、101；page仅有非负下界，取0和-1，不虚构上界。评论正文在strip后按UTF-16码元计长，[1,1000000]取1、2、500000、999999、1000000，step为1码元，越界取空白及1000001；审计日期跨度[1,31]取1、2、16、30、31，step为1业务日，越界取逆序及32日。角色、负责人、组织归属、幂等和状态等离散分区不适用五点法；计数与标识没有合同规定的有限双侧区间，不强凑五点。

tuple只列实际方法参数；操作者、权限规则、仓储状态和生成标识由“输入数据”链接定位fixture。admin/founder/departmentHead/teamLead/employee、owner/peer均为对应测试中的身份事实，不表示真实外部身份联调。VEC／IEC不代表本轮执行结果，执行情况见[本轮D范围测试记录](changes/archive/2026-11-18-complete-core-d-test-cases/evidence/执行记录.md)。

团队名称筛选另有[真实SQLite仓储补充证据](../pandora_server/src/com/pandora/server/tests/OrganizationReadVisibilitySqliteTest.java#L148)：直接调用仓储findSummaries，输入为(ENABLED, "研发", page=0,size=20)及(ENABLED, "不存在", page=0,size=20)，分别断言两个有效匹配团队、total=2及空集合、total=0。这不是TeamService.readTeams的直接调用，故不计为该方法的用例行。

'''
parts=[intro]
for g in groups:
    parts+= [f"#### CORE-{g['core']:03d} · {g['title']}({g['params']})",'',
             f"| 编号字段 | 类型 | 输入 ({g['params']}) | 预期结果 | 测试链接 |",'|---|---|---|---|---|']
    for r in g['rows']:
        counts[g['domain']]+=1
        caseid=f"TC-{g['domain']}-{counts[g['domain']]:03d}"
        source=TESTS/(r['file']+'.java')
        lines=source.read_text(encoding='utf-8').splitlines()
        match=next((i for i,line in enumerate(lines,1) if re.search(r'\bvoid\s+'+re.escape(r['method'])+r'\s*\(',line)),None)
        assert match,(g['core'],r['file'],r['method'])
        relative=source.relative_to(ROOT).as_posix()
        link='../'+relative+f'#L{match}'
        parts.append(f"| {caseid} | {r['kind']} | {r['inputs']} [输入数据]({link}) | {r['expected']} | [查看测试]({link}) |")
        rows.append(dict(core=g['core'],case_id=caseid,kind=r['kind'],input=r['inputs'],expected=r['expected'],source=relative,test=r['method'],line=match))
    parts.append('')
new_d='\n'.join(parts)+'\n'
text=text[:text.index('## D ·')]+new_d+text[text.index('## E ·'):]
total=len(re.findall(r'^\| TC-',text,re.M))
text=re.sub(r'C 部分现整理为 27 个方法、174 条用例行，(?:D 部分现整理为 27 个方法、\d+ 条用例行，)?全表共 \d+ 条用例行；',
    f'C 部分现整理为 27 个方法、174 条用例行，D 部分现整理为 27 个方法、{len(rows)} 条用例行，全表共 {total} 条用例行；',text,count=1)
REPORT.write_text(text,encoding='utf-8')
(HERE/'case-design.json').write_text(json.dumps(rows,ensure_ascii=False,indent=2),encoding='utf-8')
# Preserve prior row identifiers by CORE grouping without claiming one-to-one
# equivalence for formerly combined role/state cases.
old_groups=re.split(r'^#### CORE-',old_d,flags=re.M)[1:]
trace=[]
for block in old_groups:
    core=int(block[:3]);oldids=re.findall(r'^\| (TC-[^ |]+)',block,re.M)
    trace.append(dict(core=core,prior_case_ids=oldids,current_case_ids=[r['case_id'] for r in rows if r['core']==core],
                      note='旧组合行按具体输入拆分；同CORE保留业务追溯，不把不同数据集称作一对一等价。'))
trace_path=HERE/'case-traceability.json'
if trace_path.exists():
    trace=json.loads(trace_path.read_text(encoding='utf-8'))
    for item in trace:item['current_case_ids']=[r['case_id'] for r in rows if r['core']==item['core']]
trace_path.write_text(json.dumps(trace,ensure_ascii=False,indent=2),encoding='utf-8')
print(json.dumps(dict(methods=len(groups),case_rows=len(rows),total_report_rows=total,by_domain=dict(counts)),ensure_ascii=False))
