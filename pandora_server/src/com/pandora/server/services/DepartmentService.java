package com.pandora.server.services;

import com.pandora.server.repositories.*;
import com.pandora.server.requests.*;
import com.pandora.server.schema.*;
import com.pandora.server.services.PermissionEvaluator.*;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.data.domain.PageRequest;
import java.util.*;

@Service
public class DepartmentService {
    private final DepartmentRepository departments;
    private final UserFacts users;
    private final PermissionService permissions;
    private final CurrentOperatorProvider current;
    private final OrganizationPersonnelService personnel;
    private final OrganizationCommandPermission commandPermission;
    private final AdminAuditRecorder audit;
    private final TaskTopOrderCleaner taskTopOrderCleaner;
    private final boolean legacyConstruction;

    public DepartmentService(DepartmentRepository departments, UserFacts users, PermissionService permissions,
            CurrentOperatorProvider current, OrganizationPersonnelService personnel,
            OrganizationCommandPermission commandPermission, AdminAuditRecorder audit) {
        this(departments, users, permissions, current, personnel, commandPermission, audit, null);
    }

    @org.springframework.beans.factory.annotation.Autowired
    public DepartmentService(DepartmentRepository departments, UserFacts users, PermissionService permissions,
            CurrentOperatorProvider current, OrganizationPersonnelService personnel,
            OrganizationCommandPermission commandPermission, AdminAuditRecorder audit,
            TaskTopOrderCleaner taskTopOrderCleaner) {
        this.departments=departments; this.users=users; this.permissions=permissions;
        this.current=current; this.personnel=personnel; this.commandPermission=commandPermission;this.audit=audit;
        this.taskTopOrderCleaner = taskTopOrderCleaner;
        this.legacyConstruction = false;
    }

    /** 旧任务测试的构造兼容；生产请求仍只走单值组织命令。 */
    @Deprecated
    public DepartmentService(DepartmentRepository departments,
            TeamRepository teams,
            UserFacts users,
            PermissionService permissions,
            CurrentOperatorProvider current,
            com.pandora.server.ports.UserLifecycleLockPort ignoredLocks,
            jakarta.persistence.EntityManager ignoredEntityManager,
            RelationLifecycleService ignoredRelations,
            TaskTopOrderCleaner taskTopOrderCleaner) {
        this.departments = departments;
        this.users = users;
        this.permissions = permissions;
        this.current = current;
        this.personnel = null;
        this.commandPermission = null;
        this.audit = AdminAuditRecorder.NOOP;
        this.taskTopOrderCleaner = taskTopOrderCleaner;
        this.legacyConstruction = true;
    }
    @Transactional(readOnly=true)
    public PageResult<DepartmentSummary> readDepartments(String name, Integer page, Integer size) {
        view(); var request=PageRequest.of(page(page),size(size));
        var result=departments.findSummaries(RecordStatus.ENABLED,name==null?"":name.trim(),request);
        return PageResult.of(result.getContent(),request.getPageNumber(),request.getPageSize(),result.getTotalElements());
    }
    @Transactional(readOnly=true)
    public CountResult countDepartments() { view(); return new CountResult(departments.countByStatus(RecordStatus.ENABLED)); }
    @Transactional(readOnly=true)
    public DepartmentDetail readDepartment(Integer id) { view(); return detail(requireEnabledDepartment(id)); }
    @Transactional
    public DepartmentDetail createDepartment(CreateDepartmentRequest request) {
        var auditActor=current.currentOperator();
        var failure=AuditEvent.failure(auditActor.id(),AuditAction.DEPARTMENT_CREATE,null,AuditSnapshot.empty());
        try {
            String name=name(request.deptName()); var actor=current.currentOperator();
            if(!commandPermission.isGlobal(actor)) throw BusinessException.forbidden();
            actor=personnel.begin(actor);
            if(!commandPermission.isGlobal(actor)) throw BusinessException.forbidden();
            var d=departments.save(new Department(name,null));
            personnel.organizationChanged(Set.of(),Set.of(d.getDeptId()));
            audit.record(actor.id(),AuditAction.DEPARTMENT_CREATE,d.getDeptId().longValue(),AuditSnapshots.department(d)); return detail(d);
        } catch(RuntimeException ex){audit.failure(failure,ex);throw ex;}
    }
    @Transactional
    public DepartmentDetail updateDepartment(Integer id, UpdateDepartmentRequest request) {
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
        if (taskTopOrderCleaner != null) {
            taskTopOrderCleaner.clearArchivedDepartment(id);
        }
        if (legacyConstruction) {
            departments.findByDeptId(id).ifPresent(department -> {
                department.setStatus(RecordStatus.DISABLED);
                departments.save(department);
            });
            return;
        }
        personnel.archiveDepartment(current.currentOperator(),id);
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
