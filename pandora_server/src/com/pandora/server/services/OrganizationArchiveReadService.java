package com.pandora.server.services;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.services.shared.Paging;
import com.pandora.server.services.shared.ApiException;


import com.pandora.server.repositories.DepartmentRepository.DepartmentRepository;
import com.pandora.server.repositories.TeamRepository.TeamRepository;
import com.pandora.server.requests.*;
import com.pandora.server.schema.RecordStatus;
import com.pandora.server.schema.Role;
import org.springframework.data.domain.PageRequest;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class OrganizationArchiveReadService {
    private final DepartmentRepository departments;
    private final TeamRepository teams;
    public OrganizationArchiveReadService(DepartmentRepository departments, TeamRepository teams) {
        this.departments = departments; this.teams = teams;
    }
    private void requireAdmin(PermissionEvaluator.UserFact actor) {
        if (actor.role() != Role.ADMIN) throw ApiException.forbidden();
    }
    @Transactional(readOnly = true)
    public PageResult<DepartmentSummary> departments(PermissionEvaluator.UserFact actor, int page, int size) {
        requireAdmin(actor);
        int safePage = Math.max(0, page);
        int safeSize = Math.min(100, Math.max(1, size));
        Paging.requireSafeOffset(safePage, safeSize);
        var request = PageRequest.of(safePage, safeSize);
        var result = departments.findSummaries(RecordStatus.DISABLED, "", request);
        return PageResult.of(result.getContent(), request.getPageNumber(), request.getPageSize(), result.getTotalElements());
    }
    @Transactional(readOnly = true)
    public PageResult<TeamSummary> teams(PermissionEvaluator.UserFact actor, int page, int size) {
        requireAdmin(actor);
        int safePage = Math.max(0, page);
        int safeSize = Math.min(100, Math.max(1, size));
        Paging.requireSafeOffset(safePage, safeSize);
        var request = PageRequest.of(safePage, safeSize);
        var result = teams.findSummaries(RecordStatus.DISABLED, "", request);
        return PageResult.of(result.getContent(), request.getPageNumber(), request.getPageSize(), result.getTotalElements());
    }
}
