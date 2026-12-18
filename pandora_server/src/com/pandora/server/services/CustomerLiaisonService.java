package com.pandora.server.services;

import com.pandora.server.repositories.CustomerLiaisonRepository.CustomerLiaisonRepository;
import com.pandora.server.requests.CustomerDtos;
import com.pandora.server.requests.PageResult;
import com.pandora.server.requests.TaskReviewRequest.ReviewDecision;
import com.pandora.server.schema.AuditAction;
import com.pandora.server.schema.Liaison;
import com.pandora.server.schema.LiaisonStatus;
import com.pandora.server.services.AdminAuditLogModule.AdminAuditRecorder;
import com.pandora.server.services.AdminAuditLogModule.AuditEvent;
import com.pandora.server.services.AdminAuditLogModule.AuditSnapshot;
import com.pandora.server.services.AdminAuditLogModule.AuditSnapshots;
import com.pandora.server.services.CustomerModule.CustomerOperations;
import com.pandora.server.services.NotificationModule.NotificationOperations;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.services.shared.ApiException;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.services.shared.Paging;
import org.springframework.data.domain.PageRequest;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.List;

/**
 * 客户对接记录：创始人免审查/员工待审创建、状态可见分页、单条定位与显式审核。
 *
 * <p>审核与通知、审计同事务；跨客户记录标识先按 (liaisonId, customerId) 等值绑定，
 * 不匹配按不存在处理且不写审核审计。系统推送由 {@link NotificationOperations}
 * 统一登记 after-commit，本服务不另建推送基础设施。
 */
@Service
@Transactional(readOnly = true)
public class CustomerLiaisonService {

    private final CustomerOperations access;
    private final CustomerLiaisonRepository liaisons;
    private final AdminAuditRecorder audit;
    private final NotificationOperations notifications;

    public CustomerLiaisonService(CustomerOperations access, CustomerLiaisonRepository liaisons,
                                  AdminAuditRecorder audit, NotificationOperations notifications) {
        this.access = access;
        this.liaisons = liaisons;
        this.audit = audit;
        this.notifications = notifications;
    }

    public PageResult<CustomerDtos.LiaisonItem> page(PermissionEvaluator.UserFact actor,
                                                     long customerId, int page, int size) {
        access.requireVisibleCustomer(actor, customerId);
        Paging.requireValid(page, size);
        boolean viewAll = access.viewAll(actor);
        long total = liaisons.countVisible(customerId, actor.id(), viewAll);
        long offset = (long) page * size;
        if (offset >= total || com.pandora.server.services.shared.Paging.beyondIntOffset(offset)) {
            return new PageResult<>(List.of(), page, size, total, true);
        }
        List<Object[]> rows = liaisons.findPageVisibleWithAuthorName(customerId, actor.id(), viewAll,
                PageRequest.of(page, size));
        return PageResult.of(rows.stream().map(CustomerLiaisonService::item).toList(),
                page, size, total);
    }

    /** 单条读取：先客户授权，再 (liaisonId, customerId) 等值绑定与状态可见性。 */
    public CustomerDtos.LiaisonItem get(PermissionEvaluator.UserFact actor, long customerId,
                                        long liaisonId) {
        return get(actor, customerId, liaisonId, null);
    }

    /**
     * 单条读取并按需附带当前用户可见顺序中的位置。
     *
     * <p>目标可见性判断与可见分页使用同一谓词；位置统计与目标读取处于同一只读事务，
     * 隐藏记录不参与排名。positionSize 为空时保持旧响应形状。
     */
    public CustomerDtos.LiaisonItem get(PermissionEvaluator.UserFact actor, long customerId,
                                        long liaisonId, Integer positionSize) {
        if (positionSize != null && (positionSize < 1 || positionSize > 100)) {
            throw BusinessException.invalid("positionSize", "positionSize 必须为 1 到 100 的整数");
        }
        access.requireVisibleCustomer(actor, customerId);
        Liaison liaison = liaisons.findByIdAndCustomerId(liaisonId, customerId)
                .orElseThrow(BusinessException::notFound);
        if (!access.viewAll(actor)
                && liaison.getStatus() != LiaisonStatus.APPROVED
                && liaison.getAuthorUserId() != actor.id()) {
            throw BusinessException.notFound();
        }
        if (positionSize == null) {
            return item(liaison);
        }
        long ahead = liaisons.countVisibleAhead(customerId, actor.id(), access.viewAll(actor),
                liaison.getLiaisonAt(), liaison.getId());
        int page = (int) (ahead / positionSize);
        int index = (int) (ahead % positionSize);
        return withPosition(item(liaison), page, index);
    }

    /**
     * 为可见客户追加一条对接记录；创始人本人免审查直接 APPROVED，其他人员 PENDING。
     *
     * <p>作者固定为认证操作者；字段校验后才进入客户可见性判断。
     */
    @Transactional
    public CustomerDtos.LiaisonItem create(PermissionEvaluator.UserFact actor, long customerId,
                                           CustomerDtos.CustomerLiaisonCreateRequest request) {
        AuditEvent failure = AuditEvent.failure(actor.id(), AuditAction.CUSTOMER_LIAISON_CREATE,
                customerId, AuditSnapshot.empty());
        try {
            if (request == null) {
                throw BusinessException.invalid("body", "请求体不能为空");
            }
            Instant liaisonAt = request.liaisonAt();
            if (liaisonAt == null) {
                throw BusinessException.invalid("liaisonAt", "不能为空");
            }
            String content = CustomerOperations.requiredText(request.content(), "content", 4000);
            access.requireVisibleCustomer(actor, customerId);
            Instant at = liaisonAt.truncatedTo(ChronoUnit.MILLIS);
            boolean founder = access.canManage(actor);
            Liaison saved = founder
                    ? liaisons.save(Liaison.approvedByFounder(customerId, actor.id(), at,
                            content, notifications.now()))
                    : liaisons.save(Liaison.pending(customerId, actor.id(), at, content));
            audit.record(actor.id(), AuditAction.CUSTOMER_LIAISON_CREATE, customerId,
                    AuditSnapshot.empty(), AuditSnapshots.liaison(saved));
            if (!founder) {
                notifications.customerLiaisonRequested(saved, actor.id());
            }
            return item(saved);
        } catch (RuntimeException ex) {
            audit.failure(failure, ex);
            throw ex;
        }
    }

    /**
     * 创始人显式审核员工待审记录。非创始人先被拒绝并写失败审计；跨客户标识在
     * 授权后、状态复核前按不存在处理，不写审核审计。
     */
    @Transactional
    public CustomerDtos.LiaisonItem review(PermissionEvaluator.UserFact actor, long customerId,
                                           long liaisonId,
                                           CustomerDtos.CustomerLiaisonReviewRequest request) {
        AuditEvent failure = AuditEvent.failure(actor.id(), AuditAction.CUSTOMER_LIAISON_REVIEW,
                customerId, AuditSnapshot.empty());
        try {
            access.requireManagement(actor);
        } catch (RuntimeException ex) {
            audit.failure(failure, ex);
            throw ex;
        }

        Liaison liaison = liaisons.findByIdAndCustomerIdForUpdate(liaisonId, customerId)
                .orElseThrow(BusinessException::notFound);
        try {
            if (request == null || request.decision() == null) {
                throw BusinessException.invalid("decision", "不能为空");
            }
            if (liaison.getStatus() != LiaisonStatus.PENDING) {
                throw ApiException.stateConflict("该对接记录已处理");
            }
            String comment = CustomerOperations.optionalText(request.reviewComment(),
                    "reviewComment", 2000);
            boolean accepted = request.decision() == ReviewDecision.ACCEPT;
            Instant reviewedAt = notifications.now();
            liaison.review(actor.id(), reviewedAt, accepted, comment);
            liaisons.save(liaison);
            notifications.customerLiaisonReviewed(liaison, actor.id(), accepted, comment);
            audit.record(actor.id(), AuditAction.CUSTOMER_LIAISON_REVIEW, customerId,
                    AuditSnapshot.empty(),
                    AuditSnapshots.liaisonReview(liaison.getId(),
                            request.decision().name(), actor.id()));
            return item(liaison);
        } catch (RuntimeException ex) {
            audit.failure(failure, ex);
            throw ex;
        }
    }

    private static CustomerDtos.LiaisonItem item(Object[] row) {
        Liaison liaison = (Liaison) row[0];
        String projectedName = (String) row[1];
        return item(liaison, projectedName);
    }

    private CustomerDtos.LiaisonItem item(Liaison liaison) {
        return item(liaison, liaisons.findAuthorName(liaison.getAuthorUserId()));
    }

    private static CustomerDtos.LiaisonItem item(Liaison liaison, String projectedName) {
        String authorName = projectedName == null || projectedName.isBlank()
                ? String.valueOf(liaison.getAuthorUserId())
                : projectedName;
        return new CustomerDtos.LiaisonItem(liaison.getId(), liaison.getCustomerId(),
                liaison.getAuthorUserId(), authorName, liaison.getLiaisonAt(),
                liaison.getContent(), liaison.getStatus(), liaison.getReviewerUserId(),
                liaison.getReviewedAt(), liaison.getReviewComment());
    }

    private static CustomerDtos.LiaisonItem withPosition(CustomerDtos.LiaisonItem item,
                                                          int page, int index) {
        return new CustomerDtos.LiaisonItem(item.id(), item.customerId(), item.authorUserId(),
                item.authorName(), item.liaisonAt(), item.content(), item.status(),
                item.reviewerUserId(), item.reviewedAt(), item.reviewComment(), page, index);
    }
}
