package com.pandora.server.services;

import com.pandora.server.repositories.MembershipRepository.MembershipRepository;
import com.pandora.server.requests.MembershipDtos;
import com.pandora.server.requests.PageResult;
import com.pandora.server.schema.Membership;
import com.pandora.server.schema.PermissionOperation;
import com.pandora.server.schema.PermissionResource;
import com.pandora.server.services.AdminAuditLogModule.AdminAuditRecorder;
import com.pandora.server.services.AdminAuditLogModule.AuditEvent;
import com.pandora.server.services.AdminAuditLogModule.AuditSnapshot;
import com.pandora.server.services.AdminAuditLogModule.AuditSnapshots;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.services.shared.Paging;
import org.springframework.data.domain.PageRequest;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;

/**
 * 会员定义目录。查看与增改都走 {@code memb} 矩阵；当前矩阵只给创始人 mng，
 * 普通关联用户不能拿客户权益 bool 绕过目录授权。
 */
@Service
@Transactional
public class MembershipService {

    private final MembershipRepository memberships;
    private final PermissionService permissions;
    private final AdminAuditRecorder audit;

    public MembershipService(MembershipRepository memberships, PermissionService permissions,
                             AdminAuditRecorder audit) {
        this.memberships = memberships;
        this.permissions = permissions;
        this.audit = audit;
    }

    @Transactional(readOnly = true)
    public PageResult<MembershipDtos.View> page(PermissionEvaluator.UserFact actor,
                                                int page, int size) {
        require(actor, PermissionOperation.view);
        Paging.requireValid(page, size);
        long total = memberships.count();
        List<Membership> rows = (long) page * size >= total
                ? List.of()
                : memberships.findAllByOrderByIdAsc(PageRequest.of(page, size));
        return PageResult.of(rows.stream().map(MembershipService::view).toList(), page, size, total);
    }

    public MembershipDtos.View create(PermissionEvaluator.UserFact actor,
                                      MembershipDtos.Write request) {
        AuditEvent failure = AuditEvent.failure(actor.id(),
                com.pandora.server.schema.AuditAction.MEMBERSHIP_CREATE, null, AuditSnapshot.empty());
        try {
            if (request == null) {
                throw BusinessException.invalid("body", "请求体不能为空");
            }
            // D4：会员写也是先字段校验，再矩阵授权。
            String name = name(request.name());
            String benefits = benefits(request.benefitsContent());
            require(actor, PermissionOperation.edit);
            Membership saved = memberships.save(new Membership(name, benefits));
            audit.record(actor.id(), com.pandora.server.schema.AuditAction.MEMBERSHIP_CREATE,
                    saved.getId(), AuditSnapshot.empty(), AuditSnapshots.membership(saved));
            return view(saved);
        } catch (RuntimeException ex) {
            audit.failure(failure, ex);
            throw ex;
        }
    }

    public MembershipDtos.View update(PermissionEvaluator.UserFact actor, long id,
                                      MembershipDtos.Write request) {
        AuditEvent failure = AuditEvent.failure(actor.id(),
                com.pandora.server.schema.AuditAction.MEMBERSHIP_UPDATE, id, AuditSnapshot.empty());
        try {
            if (request == null) {
                throw BusinessException.invalid("body", "请求体不能为空");
            }
            String name = name(request.name());
            String benefits = benefits(request.benefitsContent());
            require(actor, PermissionOperation.edit);
            Membership membership = memberships.lockById(id)
                    .orElseThrow(BusinessException::notFound);
            AuditSnapshot before = AuditSnapshots.membership(membership);
            failure = failure.withBefore(before);
            membership.update(name, benefits);
            audit.record(actor.id(), com.pandora.server.schema.AuditAction.MEMBERSHIP_UPDATE,
                    id, before, AuditSnapshots.membership(membership));
            return view(membership);
        } catch (RuntimeException ex) {
            audit.failure(failure, ex);
            throw ex;
        }
    }

    private void require(PermissionEvaluator.UserFact actor, PermissionOperation operation) {
        permissions.require(actor, operation, PermissionResource.memb,
                new PermissionEvaluator.ResourceFacts(actor, List.of(actor)));
    }

    private static String name(String value) {
        if (value == null) {
            throw BusinessException.invalid("name", "会员名称不能为空");
        }
        String trimmed = value.strip();
        if (trimmed.isEmpty()) {
            throw BusinessException.invalid("name", "会员名称不能为空");
        }
        if (codePoints(trimmed) > 64) {
            throw BusinessException.invalid("name", "会员名称最多 64 个字符");
        }
        return trimmed;
    }

    private static String benefits(String value) {
        if (value == null || value.isBlank()) {
            throw BusinessException.invalid("benefitsContent", "权益内容不能为空");
        }
        if (codePoints(value) > 4000) {
            throw BusinessException.invalid("benefitsContent", "权益内容最多 4000 个字符");
        }
        return value;
    }

    private static int codePoints(String value) {
        return value.codePointCount(0, value.length());
    }

    private static MembershipDtos.View view(Membership membership) {
        return new MembershipDtos.View(membership.getId(), membership.getName(),
                membership.getBenefitsContent(), membership.getCreatedAt(),
                membership.getUpdatedAt());
    }
}