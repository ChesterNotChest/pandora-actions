package com.pandora.server.services;
import com.pandora.server.repositories.DepartmentRepository.DepartmentRepository;
import com.pandora.server.services.shared.Paging;
import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.services.AdminAuditLogModule.AdminAuditRecorder;
import com.pandora.server.services.AdminAuditLogModule.AuditEvent;
import com.pandora.server.services.AdminAuditLogModule.AuditSnapshot;
import com.pandora.server.services.AdminAuditLogModule.AuditSnapshots;
import com.pandora.server.services.RolePermissionModule.OrganizationCommandPermission;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.services.UserModule.CurrentOperatorProvider;
import com.pandora.server.services.UserModule.UserFacts;
import com.pandora.server.services.shared.BusinessException;



import com.pandora.server.requests.*;
import com.pandora.server.schema.*;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.*;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.data.domain.PageRequest;
import java.util.*;
import com.pandora.server.services.UserDepartmentModule.OrganizationPersonnelOperations;
import com.pandora.server.services.TaskModule.TaskOrganizationFacts;
import com.pandora.server.services.RolePermissionModule.OrganizationHierarchy;
import java.util.stream.Collectors;

@Service
public class DepartmentService {
    @org.springframework.beans.factory.annotation.Autowired
    private com.pandora.server.services.shared.ConditionalReadRevisions revisions;
    private void invalidateAuthorization() {
        if (revisions != null) revisions.mark(com.pandora.server.services.shared.ConditionalReadRevisions.Scope.AUTHORIZATION);
    }
    private final DepartmentRepository departments;
    private final UserFacts users;
    private final PermissionService permissions;
    private final CurrentOperatorProvider current;
    private final OrganizationPersonnelOperations personnel;
    private final OrganizationCommandPermission commandPermission;
    private final AdminAuditRecorder audit;
    private final TaskOrganizationFacts facts;

    @Autowired
    public DepartmentService(DepartmentRepository departments, UserFacts users, PermissionService permissions,
            CurrentOperatorProvider current, OrganizationPersonnelOperations personnel,
            OrganizationCommandPermission commandPermission, AdminAuditRecorder audit,
            TaskOrganizationFacts facts) {
        this.departments=departments; this.users=users; this.permissions=permissions;
        this.current=current; this.personnel=personnel; this.commandPermission=commandPermission;this.audit=audit;
        this.facts=facts;
    }

    /** 兼容只构造不读取集合的既有测试装配；集合读取缺少事实时明确失败。 */
    public DepartmentService(DepartmentRepository departments, UserFacts users, PermissionService permissions,
            CurrentOperatorProvider current, OrganizationPersonnelOperations personnel,
            OrganizationCommandPermission commandPermission, AdminAuditRecorder audit) {
        this(departments, users, permissions, current, personnel, commandPermission, audit, null);
    }
    @Transactional(readOnly=true)
    public PageResult<DepartmentListSummary> readDepartments(String name, Integer page, Integer size) {
        UserFact actor = current.currentOperator();
        permissions.require(actor, PermissionOperation.view, PermissionResource.dept, noFacts());
        int safePage = page(page);
        int safeSize = size(size);
        Paging.requireSafeOffset(safePage, safeSize);
        var request = PageRequest.of(safePage, safeSize);
        var result = departments.findSummaries(RecordStatus.ENABLED, name == null ? "" : name.trim(), request);
        var items = withRestrictedBusiness(result.getContent(), actor);
        return PageResult.of(items, request.getPageNumber(), request.getPageSize(), result.getTotalElements());
    }

    /**
     * 用一次有界快照批量计算本页部门的 restrictedBusiness；空页不取快照。
     *
     * <p>可见成员口径与 {@code /api/users?departmentId=} 的部门成员列表一致：
     * 在职、非管理员/创始人、departmentId 非空。
     */
    private List<DepartmentListSummary> withRestrictedBusiness(List<DepartmentSummary> page, UserFact actor) {
        if (page.isEmpty()) {
            return List.of();
        }
        if (facts == null) {
            throw new IllegalStateException("部门集合提示需要组织事实快照");
        }
        var snapshot = facts.snapshot();
        var tree = OrganizationHierarchy.fromSnapshot(snapshot);
        PermissionCriterion journal = permissions.criterion(actor.role(), PermissionOperation.view,
                PermissionResource.jrnl);
        Map<Integer, List<TaskOrganizationFacts.Person>> byDepartment = snapshot.people().stream()
                .filter(person -> person.active() && person.departmentId() != null
                        && person.role() != Role.ADMIN && person.role() != Role.FOUNDER)
                .collect(Collectors.groupingBy(TaskOrganizationFacts.Person::departmentId));
        return page.stream()
                .map(summary -> new DepartmentListSummary(summary.deptId(), summary.deptName(),
                        summary.leaderId(),
                        byDepartment.getOrDefault(summary.deptId(), List.of()).stream()
                                .anyMatch(person -> !canViewBusiness(actor, person, tree, journal))))
                .toList();
    }

    /** 与人员级任务/日志查看同一语义的纯内存判定，不发数据库查询。 */
    private static boolean canViewBusiness(UserFact actor, TaskOrganizationFacts.Person member,
                                           OrganizationHierarchy tree, PermissionCriterion journal) {
        boolean taskVisible = member.id() == actor.id()
                ? member.active()
                : tree.personAnchorHit(member.id(), actor.id());
        boolean journalVisible = PermissionEvaluator.allows(actor, journal,
                PermissionEvaluator.ResourceFacts.ownedBy(
                        new UserFact(member.id(), member.role())),
                // allows 的顺序是 (viewerId, anchorId)，personAnchorHit 是 (anchorId, viewerId)。
                (viewerId, anchorId) -> tree.personAnchorHit(anchorId, viewerId));
        return taskVisible && journalVisible;
    }
    @Transactional(readOnly=true)
    public CountResult countDepartments() { view(); return new CountResult(departments.countByStatus(RecordStatus.ENABLED)); }
    @Transactional(readOnly=true)
    public DepartmentDetail readDepartment(Integer id) { view(); return detail(requireEnabledDepartment(id)); }
    @Transactional
    public DepartmentDetail createDepartment(CreateDepartmentRequest request) {
        invalidateAuthorization();
        var auditActor=current.currentOperator();
        var failure=AuditEvent.failure(auditActor.id(),AuditAction.DEPARTMENT_CREATE,null,AuditSnapshot.empty());
        try {
            String name=name(request.deptName()); var actor=current.currentOperator();
            if(!commandPermission.isGlobal(actor)) throw BusinessException.forbidden();
            actor=personnel.begin(actor);
            if(!commandPermission.isGlobal(actor)) throw BusinessException.forbidden();
            var d=departments.save(new Department(name,null));
            personnel.organizationChanged(actor,Set.of(),Set.of(d.getDeptId()));
            audit.record(actor.id(),AuditAction.DEPARTMENT_CREATE,d.getDeptId().longValue(),AuditSnapshots.department(d)); return detail(d);
        } catch(RuntimeException ex){audit.failure(failure,ex);throw ex;}
    }
    @Transactional
    public DepartmentDetail updateDepartment(Integer id, UpdateDepartmentRequest request) {
        invalidateAuthorization();
        var auditActor=current.currentOperator();
        var failure=AuditEvent.failure(auditActor.id(),AuditAction.DEPARTMENT_UPDATE,id==null?null:id.longValue(),AuditSnapshot.empty());
        try {
            String name=name(request.deptName()); var actor=current.currentOperator();
            commandPermission.requireDepartmentBase(actor); actor=personnel.begin(actor); commandPermission.requireDepartmentBase(actor);
            departments.lockByDeptId(id); var d=personnel.refreshLocked(writeTarget(id,actor));
            if(!commandPermission.isGlobal(actor) && !Objects.equals(actor.id(),d.getLeaderId())) throw BusinessException.forbidden();
            if(!Objects.equals(name,d.getDeptName())) {var before=AuditSnapshots.department(d);d.setDeptName(name);departments.save(d);audit.record(actor.id(),AuditAction.DEPARTMENT_UPDATE,d.getDeptId().longValue(),before,AuditSnapshots.department(d));}
            return detail(d); // A name-only change does not change organization/permission facts.
        } catch(RuntimeException ex){audit.failure(failure,ex);throw ex;}
    }
    @Transactional
    public void deleteDepartment(Integer id) {
        personnel.archiveDepartment(current.currentOperator(), id);
    }
    @Transactional
    public void appointLeader(Integer id, Long userId) {personnel.appointDepartmentLeader(current.currentOperator(),id,userId);}
    @Transactional
    public void clearLeader(Integer id) {personnel.clearDepartmentLeader(current.currentOperator(),id);}
    @Transactional(readOnly=true)
    public Department requireEnabledDepartment(Integer id) {
        return findEnabledDepartment(id).orElseThrow(BusinessException::notFound);
    }
    @Transactional
    public Department lockEnabledDepartment(Integer id) {
        if(id==null || departments.lockByDeptIdAndStatus(id,RecordStatus.ENABLED)==0) throw BusinessException.notFound();
        return requireEnabledDepartment(id);
    }
    @Transactional
    public int lockDepartmentOfTeam(Integer id) {
        return id==null?0:departments.lockByTeamId(id,RecordStatus.ENABLED,RecordStatus.ENABLED);
    }
    @Transactional(readOnly=true)
    public Optional<Department> findEnabledDepartment(Integer id) {
        return id==null||id<=0?Optional.empty():departments.findByDeptIdAndStatus(id,RecordStatus.ENABLED);
    }
    private Department writeTarget(Integer id,UserFact actor) {
        return findEnabledDepartment(id).orElseThrow(()->commandPermission.isGlobal(actor)?BusinessException.notFound():BusinessException.forbidden());
    }
    private DepartmentDetail detail(Department d) {
        return new DepartmentDetail(d.getDeptId(),d.getDeptName(),d.getLeaderId(),
            d.getLeaderId()==null?null:users.realNameOf(d.getLeaderId()).orElse(null),d.getStatus().name(),d.getCreatedAt());
    }
    private void view(){permissions.require(current.currentOperator(),PermissionOperation.view,PermissionResource.dept,noFacts());}
    static ResourceFacts noFacts(){return new ResourceFacts(null,List.of());}
    ResourceFacts ownedBy(Long id){return new ResourceFacts(id==null?null:users.findUserFact(id).orElse(null),List.of());}
    static String name(String value){if(value==null||value.isBlank()||value.trim().length()>64)throw BusinessException.invalid("deptName","名称须为1至64个字符");return value.trim();}
    static int page(Integer p){if(p!=null&&p<0)throw BusinessException.invalid("page","页码不能为负");return p==null?0:p;}
    static int size(Integer s){if(s!=null&&(s<1||s>100))throw BusinessException.invalid("size","每页1至100条");return s==null?20:s;}
}
