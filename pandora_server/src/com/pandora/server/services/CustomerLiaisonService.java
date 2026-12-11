package com.pandora.server.services;

import com.pandora.server.repositories.CustomerLiaisonRepository.CustomerLiaisonRepository;
import com.pandora.server.requests.CustomerDtos;
import com.pandora.server.requests.PageResult;
import com.pandora.server.schema.AuditAction;
import com.pandora.server.schema.Liaison;
import com.pandora.server.services.AdminAuditLogModule.AdminAuditRecorder;
import com.pandora.server.services.AdminAuditLogModule.AuditEvent;
import com.pandora.server.services.AdminAuditLogModule.AuditSnapshot;
import com.pandora.server.services.AdminAuditLogModule.AuditSnapshots;
import com.pandora.server.services.CustomerModule.CustomerOperations;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.services.shared.Paging;
import org.springframework.data.domain.PageRequest;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.List;

/**
 * 客户对接记录的只读分页查询与追加创建。
 *
 * <p>授权入口与客户详情共用 {@link CustomerOperations#requireVisibleCustomer}：
 * 创始人可写任意存在客户，其他在职人员必须先有本人当前有效 {@code customer_user}。
 * 作者身份来自认证操作者，不参与客户可见性判断，也不接受客户端指定。本服务不写入
 * 客户或授权。
 */
@Service
@Transactional(readOnly = true)
public class CustomerLiaisonService {

    private final CustomerOperations access;
    private final CustomerLiaisonRepository liaisons;
    private final AdminAuditRecorder audit;

    public CustomerLiaisonService(CustomerOperations access, CustomerLiaisonRepository liaisons,
                                  AdminAuditRecorder audit) {
        this.access = access;
        this.liaisons = liaisons;
        this.audit = audit;
    }

    public PageResult<CustomerDtos.LiaisonItem> page(PermissionEvaluator.UserFact actor,
                                                     long customerId, int page, int size) {
        access.requireVisibleCustomer(actor, customerId);
        Paging.requireValid(page, size);
        long total = liaisons.countByCustomerId(customerId);
        List<Object[]> rows = (long) page * size >= total
                ? List.of()
                : liaisons.findPageWithAuthorName(customerId, PageRequest.of(page, size));
        return PageResult.of(rows.stream().map(CustomerLiaisonService::item).toList(),
                page, size, total);
    }

    /**
     * 为可见客户追加一条对接记录；作者固定为认证操作者，忽略客户端任何作者/标识字段。
     *
     * <p>字段校验完成后才进入客户可见性判断，与客户写接口同序。写与审计同事务，
     * 任一失败整单回滚。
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
            Liaison saved = liaisons.save(Liaison.create(customerId, actor.id(),
                    liaisonAt.truncatedTo(ChronoUnit.MILLIS), content));
            audit.record(actor.id(), AuditAction.CUSTOMER_LIAISON_CREATE, customerId,
                    AuditSnapshot.empty(), AuditSnapshots.liaison(saved));
            return item(saved);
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
                liaison.getContent());
    }
}
