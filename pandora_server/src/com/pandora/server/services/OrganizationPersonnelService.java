package com.pandora.server.services;
import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.services.AdminAuditLogModule.AdminAuditRecorder;
import com.pandora.server.services.AdminAuditLogModule.AuditEvent;
import com.pandora.server.services.AdminAuditLogModule.AuditSnapshot;
import com.pandora.server.services.AdminAuditLogModule.AuditSnapshots;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.services.UserModule.SessionRevocation;
import com.pandora.server.services.shared.ApiErrors;
import com.pandora.server.services.shared.BusinessException;


import com.pandora.server.services.NotificationModule.OrganizationResourceRepairPort;
import com.pandora.server.services.UserModule.UserLifecycleLockPort;
import com.pandora.server.schema.*;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import jakarta.persistence.EntityManager;
import com.pandora.server.services.UserDepartmentModule.OrganizationPersonnelOperations;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Isolation;
import org.springframework.transaction.annotation.Transactional;

import java.util.Set;

/** 单值组织命令的公开门面：保留原业务方法与事务边界，实现委托领域 Operations。 */
@Service
public class OrganizationPersonnelService {
    private final OrganizationPersonnelOperations operations;

    public OrganizationPersonnelService(
            OrganizationPersonnelOperations operations) {
        this.operations = operations;
    }

    public record Affiliation(long userId, Integer departmentId, Integer teamId, String position) {}

    @Transactional(isolation = Isolation.READ_COMMITTED)
    public Affiliation assignDepartment(UserFact actor, Long userId, Integer departmentId) { return operations.assignDepartment(actor, userId, departmentId); }

    @Transactional(isolation = Isolation.READ_COMMITTED)
    public Affiliation clearDepartment(UserFact actor, Long userId) { return operations.clearDepartment(actor, userId); }

    @Transactional(isolation = Isolation.READ_COMMITTED)
    public Affiliation assignTeam(UserFact actor, Long userId, Integer teamId) { return operations.assignTeam(actor, userId, teamId); }

    @Transactional(isolation = Isolation.READ_COMMITTED)
    public Affiliation clearTeam(UserFact actor, Long userId) { return operations.clearTeam(actor, userId); }

    @Transactional(isolation = Isolation.READ_COMMITTED)
    public void appointDepartmentLeader(UserFact actor, Integer departmentId, Long userId) { operations.appointDepartmentLeader(actor, departmentId, userId); }

    @Transactional(isolation = Isolation.READ_COMMITTED)
    public void clearDepartmentLeader(UserFact actor, Integer departmentId) { operations.clearDepartmentLeader(actor, departmentId); }

    @Transactional(isolation = Isolation.READ_COMMITTED)
    public void appointTeamLeader(UserFact actor, Integer teamId, Long userId) { operations.appointTeamLeader(actor, teamId, userId); }

    @Transactional(isolation = Isolation.READ_COMMITTED)
    public void clearTeamLeader(UserFact actor, Integer teamId) { operations.clearTeamLeader(actor, teamId); }

    @Transactional(isolation = Isolation.READ_COMMITTED)
    public void disable(UserFact actor, Long userId) { operations.disable(actor, userId); }

    @Transactional(isolation = Isolation.READ_COMMITTED)
    public void restore(UserFact actor, Long userId) { operations.restore(actor, userId); }

    @Transactional(isolation = Isolation.READ_COMMITTED)
    public void archiveDepartment(UserFact actor, Integer departmentId) { operations.archiveDepartment(actor, departmentId); }

    @Transactional(isolation = Isolation.READ_COMMITTED)
    public void disableTeam(UserFact actor, Integer teamId) { operations.disableTeam(actor, teamId); }

}
