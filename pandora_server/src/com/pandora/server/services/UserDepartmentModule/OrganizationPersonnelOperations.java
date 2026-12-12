package com.pandora.server.services.UserDepartmentModule;
import com.pandora.server.repositories.DepartmentRepository.DepartmentRepository;
import com.pandora.server.repositories.TeamRepository.TeamRepository;
import com.pandora.server.repositories.UserDepartmentRepository.OrganizationWriteGuardRepository;
import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.services.AdminAuditLogModule.AdminAuditRecorder;
import com.pandora.server.services.AdminAuditLogModule.AuditEvent;
import com.pandora.server.services.AdminAuditLogModule.AuditSnapshot;
import com.pandora.server.services.AdminAuditLogModule.AuditSnapshots;
import com.pandora.server.services.RolePermissionModule.OrganizationCommandPermission;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.services.UserModule.SessionRevocation;
import com.pandora.server.services.shared.ApiErrors;
import com.pandora.server.services.shared.BusinessException;

import com.pandora.server.services.NotificationModule.OrganizationResourceRepairPort;
import com.pandora.server.services.UserModule.UserLifecycleLockPort;


import com.pandora.server.schema.*;
import com.pandora.server.services.*;
import com.pandora.server.services.OrganizationPersonnelService;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import com.pandora.server.repositories.shared.PersistenceContextRepository;
import org.springframework.stereotype.Component;

import java.util.*;

/** 单值组织命令。用户归属与领导槽是不同事实，必须同事务写入。
 * 写门闩覆盖跨槽位、多用户替换与归档枚举的竞争，读取不取得门闩。
 */
@Component
@SuppressWarnings("unused")
public class OrganizationPersonnelOperations {
    @org.springframework.beans.factory.annotation.Autowired
    private com.pandora.server.services.shared.ConditionalReadRevisions revisions;
    private final UserRepository users;
    private final DepartmentRepository departments;
    private final TeamRepository teams;
    private final OrganizationWriteGuardRepository guard;
    private final UserLifecycleLockPort userLocks;
    private final PersistenceContextRepository persistence;
    private final OrganizationCommandPermission permission;
    private final OrganizationResourceRepairPort repair;
    private final SessionRevocation sessions;
    private final AdminAuditRecorder audit;
    private final TaskTopOrderService taskTopOrderCleaner;

    public OrganizationPersonnelOperations(UserRepository users, DepartmentRepository departments,
            TeamRepository teams, OrganizationWriteGuardRepository guard,
            UserLifecycleLockPort userLocks, PersistenceContextRepository persistence, OrganizationCommandPermission permission,
            OrganizationResourceRepairPort repair, SessionRevocation sessions, AdminAuditRecorder audit,
            TaskTopOrderService taskTopOrderCleaner) {
        this.users = users; this.departments = departments; this.teams = teams;
        this.guard = guard; this.userLocks = userLocks; this.persistence = persistence;
        this.permission = permission; this.repair = repair; this.sessions = sessions; this.audit = audit;
        this.taskTopOrderCleaner = taskTopOrderCleaner;
    }

    public OrganizationPersonnelService.Affiliation assignDepartment(UserFact actor, Long userId, Integer departmentId) {
        AuditEvent failure=actor==null?null:AuditEvent.failure(actor.id(),AuditAction.USER_UPDATE,userId,AuditSnapshot.empty());
        try {
            id(userId, "userId"); id(departmentId, "departmentId");
            permission.requireDepartmentBase(actor);
            begin();
            actor = current(actor);
            permission.requireDepartmentBase(actor);
            User user = reference(userId);
            Department target = department(departmentId, actor);
            authorizeDepartment(actor, user, target);
            lockPeopleAndOrganizations(Set.of(userId), Set.of(departmentId), Set.of());
            user = reference(userId); target = department(departmentId, actor);
            authorizeDepartment(actor, user, target);
            ordinary(user); validateAssignmentSource(user);
            requireHandoverBeforeMove(user, departmentId);
            if (Objects.equals(user.getDepartmentId(), departmentId) && user.getTeamId() == null
                    && user.getPosition() == Position.STAFF && noSlots(userId)) return affiliation(user);
            AuditSnapshot before = AuditSnapshots.user(user);
            Set<Integer> affected = departmentIds(user);
            release(user); user.setDepartmentId(departmentId); user.setTeamId(null);
            user.setPosition(Position.STAFF); users.save(user); affected.add(departmentId);
            changed(actor, Set.of(userId), affected, Set.of());
            audit.record(actor.id(), AuditAction.USER_UPDATE, userId, before, AuditSnapshots.user(user));
            return affiliation(user);
        } catch(RuntimeException ex) { audit.failure(failure,ex); throw ex; }
    }

    public OrganizationPersonnelService.Affiliation clearDepartment(UserFact actor, Long userId) {
        AuditEvent failure=actor==null?null:AuditEvent.failure(actor.id(),AuditAction.USER_UPDATE,userId,AuditSnapshot.empty());
        try {
            id(userId, "userId"); permission.requireDepartmentBase(actor); begin();
            actor = current(actor); permission.requireDepartmentBase(actor);
            User user = reference(userId); authorizeDepartment(actor, user, null);
            lockPeopleAndOrganizations(Set.of(userId), Set.of(), Set.of());
            user = reference(userId); authorizeDepartment(actor, user, null); ordinary(user); consistent(user);
            requireHandoverBeforeMove(user, null);
            if (user.getDepartmentId() == null && user.getTeamId() == null && noSlots(userId)
                    && user.getPosition() == Position.STAFF) return affiliation(user);
            AuditSnapshot before = AuditSnapshots.user(user);
            Set<Integer> affected = departmentIds(user);
            release(user); user.setDepartmentId(null); user.setTeamId(null); user.setPosition(Position.STAFF);
            users.save(user); changed(actor, Set.of(userId), affected, Set.of());
            audit.record(actor.id(), AuditAction.USER_UPDATE, userId, before, AuditSnapshots.user(user)); return affiliation(user);
        } catch(RuntimeException ex) { audit.failure(failure,ex); throw ex; }
    }

    public OrganizationPersonnelService.Affiliation assignTeam(UserFact actor, Long userId, Integer teamId) {
        AuditEvent failure=actor==null?null:AuditEvent.failure(actor.id(),AuditAction.USER_UPDATE,userId,AuditSnapshot.empty());
        try {
            id(userId, "userId"); id(teamId, "teamId"); permission.requireTeamBase(actor); begin();
            actor = current(actor); permission.requireTeamBase(actor);
            User user = reference(userId); Team target = team(teamId, actor);
            department(target.getDeptId(), actor);
            authorizeTeam(actor, user, target);
            lockPeopleAndOrganizations(Set.of(userId), Set.of(target.getDeptId()), Set.of(teamId));
            user = reference(userId); target = team(teamId, actor);
            department(target.getDeptId(), actor); authorizeTeam(actor, user, target);
            ordinary(user); validateAssignmentSource(user);
            requireHandoverBeforeMove(user, target.getDeptId());
            if (Objects.equals(user.getTeamId(), teamId)
                    && Objects.equals(user.getDepartmentId(), target.getDeptId())
                    && user.getPosition() == Position.STAFF && noSlots(userId)) return affiliation(user);
            AuditSnapshot before = AuditSnapshots.user(user);
            Set<Integer> affected = departmentIds(user);
            release(user); user.setDepartmentId(target.getDeptId()); user.setTeamId(teamId);
            user.setPosition(Position.STAFF); users.save(user); affected.add(target.getDeptId());
            changed(actor, Set.of(userId), affected, Set.of());
            audit.record(actor.id(), AuditAction.USER_UPDATE, userId, before, AuditSnapshots.user(user)); return affiliation(user);
        } catch(RuntimeException ex) { audit.failure(failure,ex); throw ex; }
    }

    public OrganizationPersonnelService.Affiliation clearTeam(UserFact actor, Long userId) {
        AuditEvent failure=actor==null?null:AuditEvent.failure(actor.id(),AuditAction.USER_UPDATE,userId,AuditSnapshot.empty());
        try {
            id(userId, "userId"); permission.requireTeamBase(actor); begin(); actor = current(actor);
            permission.requireTeamBase(actor);
            User user = reference(userId); ordinary(user);
            lockPeopleAndOrganizations(Set.of(userId), Set.of(), Set.of());
            user = reference(userId); ordinary(user); consistent(user);
            if (user.getTeamId() == null) {
                // A department head without a team is not implicitly demoted by DELETE team.
                authorizeDepartmentOrOwnTeamAbsence(actor, user);
                return affiliation(user);
            }
            Team source = permission.isGlobal(actor)
                    ? teams.findByTeamId(user.getTeamId()).orElseThrow(BusinessException::conflict)
                    : team(user.getTeamId(), actor);
            authorizeTeam(actor, user, source);
            AuditSnapshot before = AuditSnapshots.user(user);
            Set<Integer> affected = departmentIds(user);
            release(user); user.setTeamId(null); user.setPosition(Position.STAFF); users.save(user);
            changed(actor, Set.of(userId), affected, Set.of());
            audit.record(actor.id(), AuditAction.USER_UPDATE, userId, before, AuditSnapshots.user(user)); return affiliation(user);
        } catch(RuntimeException ex) { audit.failure(failure,ex); throw ex; }
    }

    public void appointDepartmentLeader(UserFact actor, Integer departmentId, Long userId) {
        AuditEvent failure=actor==null?null:AuditEvent.failure(actor.id(),AuditAction.DEPARTMENT_UPDATE,departmentId==null?null:departmentId.longValue(),AuditSnapshot.empty());
        try {
            id(departmentId, "deptId"); id(userId, "userId");
            permission.requireDepartmentBase(actor); begin(); actor = current(actor);
            Department target = department(departmentId, actor);
            requireManageDepartment(actor, target);
            User candidate = reference(userId); authorizeDepartment(actor, candidate, target);
            Set<Long> people = new TreeSet<>(Set.of(userId));
            if (target.getLeaderId() != null) people.add(target.getLeaderId());
            lockPeopleAndOrganizations(people, Set.of(departmentId), Set.of());
            target = department(departmentId, actor); candidate = reference(userId);
            requireManageDepartment(actor, target); authorizeDepartment(actor, candidate, target);
            ordinary(candidate); consistent(candidate);
            requireHandoverBeforeMove(candidate, departmentId);
            if (Objects.equals(target.getLeaderId(), userId) && candidate.getPosition() == Position.DEPT_HEAD
                    && Objects.equals(candidate.getDepartmentId(), departmentId) && candidate.getTeamId() == null) return;
            AuditSnapshot before = AuditSnapshots.department(target);
            Set<Integer> affected = departmentIds(candidate); affected.add(departmentId);
            demoteDepartmentLeader(target, people); release(candidate);
            candidate.setDepartmentId(departmentId); candidate.setTeamId(null);
            candidate.setPosition(Position.DEPT_HEAD); users.save(candidate);
            target.setLeaderId(userId); departments.save(target); changed(actor, people, affected, Set.of());
            audit.record(actor.id(), AuditAction.DEPARTMENT_UPDATE, departmentId.longValue(), before, AuditSnapshots.department(target));
        } catch(RuntimeException ex) { audit.failure(failure,ex); throw ex; }
    }

    public void clearDepartmentLeader(UserFact actor, Integer departmentId) {
        AuditEvent failure=actor==null?null:AuditEvent.failure(actor.id(),AuditAction.DEPARTMENT_UPDATE,departmentId==null?null:departmentId.longValue(),AuditSnapshot.empty());
        try {
            id(departmentId, "deptId"); permission.requireDepartmentBase(actor); begin(); actor = current(actor);
            Department target = department(departmentId, actor); requireManageDepartment(actor, target);
            if (target.getLeaderId() == null) return;
            Set<Long> people = Set.of(target.getLeaderId());
            lockPeopleAndOrganizations(people, Set.of(departmentId), Set.of());
            target = department(departmentId, actor); requireManageDepartment(actor, target);
            AuditSnapshot before = AuditSnapshots.department(target);
            demoteDepartmentLeader(target, new TreeSet<>(people));
            changed(actor, people, Set.of(departmentId), Set.of());
            audit.record(actor.id(), AuditAction.DEPARTMENT_UPDATE, departmentId.longValue(), before, AuditSnapshots.department(target));
        } catch(RuntimeException ex) { audit.failure(failure,ex); throw ex; }
    }

    public void appointTeamLeader(UserFact actor, Integer teamId, Long userId) {
        AuditEvent failure=actor==null?null:AuditEvent.failure(actor.id(),AuditAction.TEAM_UPDATE,teamId==null?null:teamId.longValue(),AuditSnapshot.empty());
        try {
            id(teamId, "teamId"); id(userId, "userId"); permission.requireDepartmentBase(actor); begin();
            actor = current(actor); permission.requireDepartmentBase(actor);
            Team target = team(teamId, actor); Department parent = department(target.getDeptId(), actor);
            requireManageDepartment(actor, parent);
            User candidate = reference(userId); authorizeDepartment(actor, candidate, parent);
            Set<Long> people = new TreeSet<>(Set.of(userId));
            if (target.getLeaderId() != null) people.add(target.getLeaderId());
            lockPeopleAndOrganizations(people, Set.of(parent.getDeptId()), Set.of(teamId));
            target = team(teamId, actor); parent = department(target.getDeptId(), actor);
            candidate = reference(userId); requireManageDepartment(actor, parent);
            authorizeDepartment(actor, candidate, parent); ordinary(candidate); consistent(candidate);
            requireHandoverBeforeMove(candidate, parent.getDeptId());
            if (Objects.equals(target.getLeaderId(), userId) && Objects.equals(candidate.getTeamId(), teamId)
                    && Objects.equals(candidate.getDepartmentId(), parent.getDeptId())
                    && candidate.getPosition() == Position.TEAM_LEAD) return;
            AuditSnapshot before = AuditSnapshots.team(target);
            Set<Integer> affected = departmentIds(candidate); affected.add(parent.getDeptId());
            demoteTeamLeader(target, people); release(candidate);
            candidate.setDepartmentId(parent.getDeptId()); candidate.setTeamId(teamId);
            candidate.setPosition(Position.TEAM_LEAD); users.save(candidate);
            target.setLeaderId(userId); teams.save(target); changed(actor, people, affected, Set.of());
            audit.record(actor.id(), AuditAction.TEAM_UPDATE, teamId.longValue(), before, AuditSnapshots.team(target));
        } catch(RuntimeException ex) { audit.failure(failure,ex); throw ex; }
    }

    public void clearTeamLeader(UserFact actor, Integer teamId) {
        AuditEvent failure=actor==null?null:AuditEvent.failure(actor.id(),AuditAction.TEAM_UPDATE,teamId==null?null:teamId.longValue(),AuditSnapshot.empty());
        try {
            id(teamId, "teamId"); permission.requireDepartmentBase(actor); begin(); actor = current(actor);
            permission.requireDepartmentBase(actor);
            Team target = team(teamId, actor); Department parent = department(target.getDeptId(), actor);
            requireManageDepartment(actor, parent); if (target.getLeaderId() == null) return;
            Set<Long> people = Set.of(target.getLeaderId());
            lockPeopleAndOrganizations(people, Set.of(parent.getDeptId()), Set.of(teamId));
            target = team(teamId, actor); requireManageDepartment(actor, parent);
            AuditSnapshot before = AuditSnapshots.team(target);
            demoteTeamLeader(target, new TreeSet<>(people)); changed(actor, people, Set.of(parent.getDeptId()), Set.of());
            audit.record(actor.id(), AuditAction.TEAM_UPDATE, teamId.longValue(), before, AuditSnapshots.team(target));
        } catch(RuntimeException ex) { audit.failure(failure,ex); throw ex; }
    }

    public void disable(UserFact actor, Long userId) {
        AuditEvent failure=actor==null?null:AuditEvent.failure(actor.id(),AuditAction.USER_DISABLE,userId,AuditSnapshot.empty());
        try {
            id(userId, "userId"); administrator(actor); begin(); actor = current(actor); administrator(actor);
            lockPeopleAndOrganizations(Set.of(userId), Set.of(), Set.of());
            User user = existing(userId); ordinary(user);
            if (user.isActive()) requireNoOpenResponsibilities(user);
            Set<Integer> affected = departmentIds(user);
            boolean change = user.isActive() || !noSlots(userId) || user.getPosition() != Position.STAFF;
            if (!change) return;
            AuditSnapshot before = AuditSnapshots.user(user);
            release(user); user.setStatus(AccountStatus.DISABLED); user.setPosition(Position.STAFF);
            users.save(user); sessions.revokeAllOf(userId); changed(actor, Set.of(userId), affected, Set.of());
            audit.record(actor.id(), AuditAction.USER_DISABLE, userId, before, AuditSnapshots.user(user));
        } catch(RuntimeException ex) { audit.failure(failure,ex); throw ex; }
    }

    public void restore(UserFact actor, Long userId) {
        AuditEvent failure=actor==null?null:AuditEvent.failure(actor.id(),AuditAction.USER_RESTORE,userId,AuditSnapshot.empty());
        try {
            id(userId, "userId"); administrator(actor); begin(); actor = current(actor); administrator(actor);
            lockPeopleAndOrganizations(Set.of(userId), Set.of(), Set.of());
            User user = existing(userId); ordinary(user);
            if (user.isActive()) return; // Repeated restore must not undo a later appointment.
            AuditSnapshot before = AuditSnapshots.user(user);
            Set<Integer> affected = departmentIds(user); release(user);
            user.setDepartmentId(null); user.setTeamId(null); user.setPosition(Position.STAFF);
            user.setStatus(AccountStatus.ENABLED); users.save(user); sessions.revokeAllOf(userId);
            changed(actor, Set.of(userId), affected, Set.of());
            audit.record(actor.id(), AuditAction.USER_RESTORE, userId, before, AuditSnapshots.user(user));
        } catch(RuntimeException ex) { audit.failure(failure,ex); throw ex; }
    }

    public void archiveDepartment(UserFact actor, Integer departmentId) {
        AuditEvent failure=actor==null?null:AuditEvent.failure(actor.id(),AuditAction.DEPARTMENT_DISABLE,departmentId==null?null:departmentId.longValue(),AuditSnapshot.empty());
        try {
            id(departmentId, "deptId"); permission.requireDepartmentBase(actor); begin(); actor = current(actor);
            Department d = departments.findByDeptId(departmentId).orElse(null);
            if (d == null) throw missing(actor);
            requireManageDepartment(actor, d); if (d.getStatus() == RecordStatus.DISABLED) return;
            List<User> members = users.findByDepartmentIdOrderByIdAsc(departmentId);
            List<Team> children = teams.findByDeptIdOrderByTeamIdAsc(departmentId);
            Set<Long> people = new TreeSet<>(); members.forEach(u -> people.add(u.getId()));
            if (d.getLeaderId() != null) people.add(d.getLeaderId());
            children.stream().map(Team::getLeaderId).filter(Objects::nonNull).forEach(people::add);
            Set<Integer> teamIds = new TreeSet<>(); children.forEach(t -> teamIds.add(t.getTeamId()));
            lockPeopleAndOrganizations(people, Set.of(departmentId), teamIds);
            Set<Long> memberIds = new HashSet<>(); members.forEach(u -> memberIds.add(u.getId()));
            if (!memberIds.containsAll(people)) throw BusinessException.conflict();
            AuditSnapshot before = AuditSnapshots.department(d);
            for (User u : members) {
                ordinary(u); consistent(u); release(u); u.setDepartmentId(null); u.setTeamId(null);
                u.setPosition(Position.STAFF); users.save(u);
            }
            for (Team child : children) {
                child.setLeaderId(null); child.setStatus(RecordStatus.DISABLED); teams.save(child);
            }
            d.setLeaderId(null); d.setStatus(RecordStatus.DISABLED); departments.save(d);
            // 个人十大顺序清理必须在同一部门归档事务、组织锁内完成；失败整体回滚。
            taskTopOrderCleaner.clearArchivedDepartment(departmentId);
            changed(actor, people, Set.of(departmentId), Set.of(departmentId));
            audit.record(actor.id(), AuditAction.DEPARTMENT_DISABLE, departmentId.longValue(), before, AuditSnapshots.department(d));
        } catch(RuntimeException ex) { audit.failure(failure,ex); throw ex; }
    }

    public void disableTeam(UserFact actor, Integer teamId) {
        AuditEvent failure=actor==null?null:AuditEvent.failure(actor.id(),AuditAction.TEAM_DISABLE,teamId==null?null:teamId.longValue(),AuditSnapshot.empty());
        try {
            id(teamId, "teamId"); permission.requireDepartmentBase(actor); begin(); actor = current(actor);
            Team target = teams.findByTeamId(teamId).orElse(null);
            if (target == null) throw missing(actor);
            Department d = departments.findByDeptId(target.getDeptId()).orElse(null);
            if (d == null) throw missing(actor);
            requireManageDepartment(actor, d); if (target.getStatus() == RecordStatus.DISABLED) return;
            if (d.getStatus() != RecordStatus.ENABLED) throw BusinessException.conflict();
            List<User> members = users.findByTeamIdOrderByIdAsc(teamId);
            Set<Long> people = new TreeSet<>(); members.forEach(u -> people.add(u.getId()));
            if (target.getLeaderId() != null) people.add(target.getLeaderId());
            lockPeopleAndOrganizations(people, Set.of(d.getDeptId()), Set.of(teamId));
            Set<Long> memberIds = new HashSet<>(); members.forEach(u -> memberIds.add(u.getId()));
            if (!memberIds.containsAll(people)) throw BusinessException.conflict();
            AuditSnapshot before = AuditSnapshots.team(target);
            for (User u : members) {
                ordinary(u); consistent(u);
                if (!Objects.equals(u.getDepartmentId(), d.getDeptId())) throw BusinessException.conflict();
                release(u); u.setTeamId(null); u.setPosition(Position.STAFF); users.save(u);
            }
            target.setLeaderId(null); target.setStatus(RecordStatus.DISABLED); teams.save(target);
            changed(actor, people, Set.of(d.getDeptId()), Set.of());
            audit.record(actor.id(), AuditAction.TEAM_DISABLE, teamId.longValue(), before, AuditSnapshots.team(target));
        } catch(RuntimeException ex) { audit.failure(failure,ex); throw ex; }
    }

    /** Used by organization create/rename paths so they share the same mutation boundary. */
    public void begin() {
        if (guard.lock() != 1) throw new IllegalStateException("组织写门闩缺失，禁止开放半迁移模型");
    }

    public UserFact begin(UserFact actor) { begin(); return current(actor); }
    public <T> T refreshLocked(T entity) { refresh(entity); return entity; }

    public void organizationChanged(UserFact actor, Set<Long> people, Set<Integer> departmentIds) {
        changed(actor, people, departmentIds, Set.of());
    }

    private void lockPeopleAndOrganizations(Set<Long> ids, Set<Integer> deptIds, Set<Integer> teamIds) {
        Set<Integer> allDepartments = new TreeSet<>(deptIds), allTeams = new TreeSet<>(teamIds);
        // 组织门闩已持有。预收集失效责任的可能接任人，与变动人员一起排序锁定，
        // 不在任务行锁之后追加用户锁；部门和创始人事实会在锁后由修正服务复核。
        Set<Long> lockedPeople = new TreeSet<>(ids);
        for (Integer departmentId : persistence.openResponsibilityDepartments(ids)) {
            departments.findByDeptId(departmentId).map(Department::getLeaderId).ifPresent(lockedPeople::add);
        }
        users.findByPosition(Position.FOUNDER).stream().map(User::getId).forEach(lockedPeople::add);
        for (Long id : lockedPeople) {
            userLocks.lock(id); User user = existing(id);
            allDepartments.addAll(departmentIds(user));
            allTeams.addAll(teams.findTeamIdsByLeaderId(id));
            if (user.getTeamId() != null) allTeams.add(user.getTeamId());
        }
        for (Integer id : allDepartments) departments.lockByDeptId(id);
        for (Integer id : allTeams) teams.lockByTeamId(id);
        // Explicit refresh defeats a persistence-context snapshot acquired during pre-lock authorization.
        for (Long id : ids) refresh(existing(id));
        for (Integer id : allDepartments) departments.findByDeptId(id).ifPresent(this::refresh);
        for (Integer id : allTeams) teams.findByTeamId(id).ifPresent(this::refresh);
    }

    private void refresh(Object value) { persistence.refreshIfManaged(value); }
    private void requireHandoverBeforeMove(User user, Integer departmentId) {
        if (!Objects.equals(user.getDepartmentId(), departmentId)) requireNoOpenResponsibilities(user);
    }
    private void requireNoOpenResponsibilities(User user) {
        if (persistence.hasOpenResponsibilities(user.getId()))
            throw new BusinessException("STATE_CONFLICT", 409, "请先完成未结束任务的交接");
    }
    private UserFact current(UserFact actor) {
        if (actor == null) throw ApiErrors.unauthenticated();
        User u = reference(actor.id()); refresh(u); if(!u.isActive())throw ApiErrors.unauthenticated(); consistent(u); return new UserFact(u.getId(), u.getPosition().role());
    }
    private User existing(long id) { return users.findById(id).orElseThrow(BusinessException::notFound); }
    private User reference(long id) {
        User u = existing(id); if (!u.isActive()) throw BusinessException.notFound(); return u;
    }
    private Department department(Integer id, UserFact actor) {
        return departments.findByDeptIdAndStatus(id, RecordStatus.ENABLED).orElseThrow(() -> missing(actor));
    }
    private Team team(Integer id, UserFact actor) {
        return teams.findByTeamIdAndStatus(id, RecordStatus.ENABLED).orElseThrow(() -> missing(actor));
    }
    private BusinessException missing(UserFact actor) {
        return permission.isGlobal(actor) ? BusinessException.notFound() : BusinessException.forbidden();
    }
    private void requireManageDepartment(UserFact actor, Department d) {
        permission.requireDepartmentBase(actor);
        if (!permission.isGlobal(actor) && !Objects.equals(d.getLeaderId(), actor.id())) {
            throw BusinessException.forbidden();
        }
    }
    private void authorizeDepartment(UserFact actor, User u, Department target) {
        if (permission.isGlobal(actor)) return;
        permission.requireDepartmentBase(actor);
        Department source = effectiveDepartment(u);
        if (source != null) requireManageDepartment(actor, source);
        if (target != null) requireManageDepartment(actor, target);
    }
    private void authorizeTeam(UserFact actor, User u, Team target) {
        if (permission.isGlobal(actor)) return;
        Department td = department(target.getDeptId(), actor);
        Department sd = effectiveDepartment(u);
        Team st = effectiveTeam(u, sd);
        if (!permission.canAssignTeam(actor, sd == null ? null : sd.getLeaderId(),
                st == null ? null : st.getLeaderId(), td.getLeaderId(), target.getLeaderId(),
                sd == null)) throw BusinessException.forbidden();
    }
    private void authorizeDepartmentOrOwnTeamAbsence(UserFact actor, User u) {
        if (actor.role() == Role.TEAM_LEAD && !permission.isGlobal(actor)) throw BusinessException.forbidden();
        authorizeDepartment(actor, u, null);
    }
    private static void ordinary(User u) {
        if (u.getPosition() == Position.ADMIN || u.getPosition() == Position.FOUNDER) {
            throw BusinessException.invalid("userId", "创始人和管理员不参与组织任命、分配或离职");
        }
    }
    /** 失效来源按候选池事实授权；原始字段仅由有权的显式分配覆盖。 */
    private Department effectiveDepartment(User u) {
        return u.getDepartmentId() == null ? null
                : departments.findByDeptIdAndStatus(u.getDepartmentId(), RecordStatus.ENABLED).orElse(null);
    }
    private Team effectiveTeam(User u, Department department) {
        if (department == null || u.getTeamId() == null) return null;
        return teams.findByTeamIdAndStatus(u.getTeamId(), RecordStatus.ENABLED)
                .filter(t -> Objects.equals(t.getDeptId(), department.getDeptId())).orElse(null);
    }
    private void validateAssignmentSource(User u) {
        Department source = effectiveDepartment(u);
        if (source == null || (u.getTeamId() != null && effectiveTeam(u, source) == null)) return;
        // 来源本身有效时仍拒绝角色/负责人槽的矛盾；任命与读取不放宽。
        consistent(u);
    }
    private void consistent(User u) {
        List<Integer> ds = departments.findDeptIdsByLeaderId(u.getId());
        List<Integer> ts = teams.findTeamIdsByLeaderId(u.getId());
        if ((u.getPosition() == Position.DEPT_HEAD && ds.isEmpty())
                || (u.getPosition() == Position.TEAM_LEAD && ts.isEmpty())) throw BusinessException.conflict();
        if (ds.size() + ts.size() > 1) throw BusinessException.conflict();
        if (!ds.isEmpty() && (!Objects.equals(ds.get(0), u.getDepartmentId()) || u.getTeamId() != null
                || u.getPosition() != Position.DEPT_HEAD)) throw BusinessException.conflict();
        if (!ts.isEmpty() && (!Objects.equals(ts.get(0), u.getTeamId())
                || u.getPosition() != Position.TEAM_LEAD)) throw BusinessException.conflict();
        Department department = u.getDepartmentId() == null ? null
                : departments.findByDeptId(u.getDepartmentId()).orElseThrow(BusinessException::conflict);
        if (!ds.isEmpty() && (department == null || department.getStatus() != RecordStatus.ENABLED)) {
            throw BusinessException.conflict();
        }
        if (u.getTeamId() != null) {
            Team t = teams.findByTeamId(u.getTeamId()).orElseThrow(BusinessException::conflict);
            if (t.getStatus() == RecordStatus.ENABLED) {
                if (department == null || department.getStatus() != RecordStatus.ENABLED
                        || !Objects.equals(t.getDeptId(), u.getDepartmentId())) throw BusinessException.conflict();
            } else if (u.getPosition() != Position.STAFF || !ds.isEmpty() || !ts.isEmpty()) {
                throw BusinessException.conflict();
            }
        } else if (department != null && department.getStatus() != RecordStatus.ENABLED
                && (u.getPosition() != Position.STAFF || !ds.isEmpty() || !ts.isEmpty())) {
            throw BusinessException.conflict();
        }
    }
    private boolean noSlots(long id) {
        return departments.findDeptIdsByLeaderId(id).isEmpty() && teams.findTeamIdsByLeaderId(id).isEmpty();
    }
    private Set<Integer> departmentIds(User u) {
        Set<Integer> ids = new TreeSet<>(departments.findDeptIdsByLeaderId(u.getId()));
        if (u.getDepartmentId() != null) ids.add(u.getDepartmentId());
        List<Integer> led = teams.findTeamIdsByLeaderId(u.getId());
        if (!led.isEmpty()) ids.addAll(teams.findDeptIdsByTeamIdIn(led));
        return ids;
    }
    private void release(User u) {
        departments.clearLeaderByLeaderId(u.getId()); teams.clearLeaderByLeaderId(u.getId());
    }
    private void demoteDepartmentLeader(Department d, Set<Long> affected) {
        if (d.getLeaderId() == null) return;
        User old = existing(d.getLeaderId()); ordinary(old); consistent(old);
        old.setPosition(Position.STAFF); users.save(old); affected.add(old.getId());
        d.setLeaderId(null); departments.save(d);
    }
    private void demoteTeamLeader(Team t, Set<Long> affected) {
        if (t.getLeaderId() == null) return;
        User old = existing(t.getLeaderId()); ordinary(old); consistent(old);
        old.setPosition(Position.STAFF); users.save(old); affected.add(old.getId());
        t.setLeaderId(null); teams.save(t);
    }
    private void changed(UserFact actor, Set<Long> people, Set<Integer> departments, Set<Integer> archived) {
        if (revisions != null) revisions.mark(com.pandora.server.services.shared.ConditionalReadRevisions.Scope.AUTHORIZATION);
        persistence.flush(); persistence.clear();
        repair.repair(new OrganizationResourceRepairPort.Change(actor.id(), people, departments, archived));
    }
    private static OrganizationPersonnelService.Affiliation affiliation(User u) {
        return new OrganizationPersonnelService.Affiliation(u.getId(), u.getDepartmentId(), u.getTeamId(), u.getPosition().label());
    }
    private static void administrator(UserFact actor) {
        if (actor == null || actor.role() != Role.ADMIN) throw BusinessException.forbidden();
    }
    private static void id(Number value, String field) {
        if (value == null || value.longValue() <= 0) throw BusinessException.invalid(field, "必须是正数标识");
    }
}
