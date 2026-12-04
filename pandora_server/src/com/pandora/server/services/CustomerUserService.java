package com.pandora.server.services;

import com.pandora.server.repositories.CustomerRepository.CustomerRepository;
import com.pandora.server.repositories.CustomerUserRepository.CustomerUserRepository;
import com.pandora.server.requests.CustomerDtos;
import com.pandora.server.requests.PageResult;
import com.pandora.server.schema.AuditRelatedType;
import com.pandora.server.schema.AuditTargetType;
import com.pandora.server.schema.CustomerUser;
import com.pandora.server.services.AdminAuditLogModule.AdminAuditRecorder;
import com.pandora.server.services.AdminAuditLogModule.AuditEvent;
import com.pandora.server.services.AdminAuditLogModule.AuditSnapshot;
import com.pandora.server.services.AdminAuditLogModule.AuditSnapshots;
import com.pandora.server.services.CustomerModule.CustomerOperations;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.services.UserModule.UserFactsPort;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.services.shared.Paging;
import org.springframework.data.domain.PageRequest;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Clock;
import java.time.temporal.ChronoUnit;
import java.util.List;

/**
 * 客户授权事实的维护：只有 cust edit=mng 可调用，且每次写先锁客户行。
 *
 * <p>撤销只写首次 disabled_at；明确重授复用同一行并刷新 grantedBy 与四项 bool。
 * 目标用户必须是当前真实在职用户，组织调动不会自动补建或恢复关系。
 */
@Service
@Transactional
public class CustomerUserService {

    private final CustomerRepository customers;
    private final CustomerUserRepository customerUsers;
    private final UserFactsPort users;
    private final CustomerOperations access;
    private final AdminAuditRecorder audit;
    private final Clock clock;

    public CustomerUserService(CustomerRepository customers,
                               CustomerUserRepository customerUsers,
                               UserFactsPort users,
                               CustomerOperations access,
                               AdminAuditRecorder audit,
                               Clock clock) {
        this.customers = customers;
        this.customerUsers = customerUsers;
        this.users = users;
        this.access = access;
        this.audit = audit;
        this.clock = clock;
    }

    @Transactional(readOnly = true)
    public PageResult<CustomerDtos.CustomerUserView> page(PermissionEvaluator.UserFact actor,
                                                          long customerId, int page, int size) {
        access.requireManagement(actor);
        Paging.requireValid(page, size);
        customers.findById(customerId).orElseThrow(BusinessException::notFound);
        long total = customerUsers.countByCustomerIdAndDisabledAtIsNull(customerId);
        List<Object[]> rows = (long) page * size >= total
                ? List.of()
                : customerUsers.findActiveRowsByCustomerId(customerId, PageRequest.of(page, size));
        return PageResult.of(rows.stream()
                .map(row -> view((CustomerUser) row[0], (String) row[1]))
                .toList(), page, size, total);
    }

    public CustomerDtos.CustomerUserView set(PermissionEvaluator.UserFact actor, long customerId,
                                             long userId,
                                             CustomerDtos.CustomerUserWrite request) {
        AuditRelatedType relatedType = userId > 0 ? AuditRelatedType.USER : null;
        AuditEvent failure = AuditEvent.failure(actor.id(),
                com.pandora.server.schema.AuditAction.CUSTOMER_USER_SET,
                AuditTargetType.CUSTOMER_USER, null, relatedType,
                relatedType == null ? null : userId, AuditSnapshot.empty());
        try {
            if (request == null) {
                throw BusinessException.invalid("body", "请求体不能为空");
            }
            if (userId <= 0) {
                throw BusinessException.invalid("userId", "用户标识无效");
            }
            boolean contact = flag(request, CustomerDtos.CustomerUserWrite::canViewContact);
            boolean address = flag(request, CustomerDtos.CustomerUserWrite::canViewAddress);
            boolean notes = flag(request, CustomerDtos.CustomerUserWrite::canViewNotes);
            boolean membership = flag(request, CustomerDtos.CustomerUserWrite::canViewMembership);

            access.requireManagement(actor);
            customers.lockById(customerId).orElseThrow(BusinessException::notFound);
            users.find(userId).orElseThrow(BusinessException::notFound);

            // 客户行锁后的当前读：等待期间新建/重授并已提交的关系必须可见。
            CustomerUser relation = customerUsers.findByCustomerIdAndUserIdForUpdate(customerId,
                    userId).orElse(null);
            AuditSnapshot before = AuditSnapshots.customerUser(relation);
            if (relation == null) {
                relation = CustomerUser.grant(customerId, userId, actor.id(), contact, address,
                        notes, membership);
            } else {
                relation.regrant(actor.id(), contact, address, notes, membership);
            }
            CustomerUser saved = customerUsers.save(relation);
            audit.record(actor.id(), com.pandora.server.schema.AuditAction.CUSTOMER_USER_SET,
                    saved.getId(), AuditRelatedType.USER, userId, before,
                    AuditSnapshots.customerUser(saved));
            List<Object[]> nameRows =
                    customerUsers.findActiveRowByCustomerIdAndUserId(customerId, userId);
            String name = nameRows.isEmpty() ? null : (String) nameRows.get(0)[1];
            return view(saved, name);
        } catch (RuntimeException ex) {
            audit.failure(failure, ex);
            throw ex;
        }
    }

    public void remove(PermissionEvaluator.UserFact actor, long customerId, long userId) {
        AuditRelatedType relatedType = userId > 0 ? AuditRelatedType.USER : null;
        AuditEvent failure = AuditEvent.failure(actor.id(),
                com.pandora.server.schema.AuditAction.CUSTOMER_USER_REMOVE,
                AuditTargetType.CUSTOMER_USER, null, relatedType,
                relatedType == null ? null : userId, AuditSnapshot.empty());
        try {
            if (userId <= 0) {
                throw BusinessException.invalid("userId", "用户标识无效");
            }
            access.requireManagement(actor);
            customers.lockById(customerId).orElseThrow(BusinessException::notFound);
            // 锁后当前读：撤销先等待客户锁时，另一事务的新建/重授若已提交，
            // 这里必须看到当前有效行并撤销它，不得按旧快照直接幂等返回。
            CustomerUser relation = customerUsers.findByCustomerIdAndUserIdForUpdate(customerId,
                    userId).orElse(null);
            if (relation == null || !relation.isActive()) {
                return;
            }
            AuditSnapshot before = AuditSnapshots.customerUser(relation);
            failure = AuditEvent.failure(actor.id(),
                    com.pandora.server.schema.AuditAction.CUSTOMER_USER_REMOVE,
                    AuditTargetType.CUSTOMER_USER, relation.getId(), AuditRelatedType.USER, userId,
                    before);
            relation.disable(clock.instant().truncatedTo(ChronoUnit.MILLIS));
            audit.record(actor.id(), com.pandora.server.schema.AuditAction.CUSTOMER_USER_REMOVE,
                    relation.getId(), AuditRelatedType.USER, userId, before,
                    AuditSnapshots.customerUser(relation));
        } catch (RuntimeException ex) {
            audit.failure(failure, ex);
            throw ex;
        }
    }

    private static boolean flag(CustomerDtos.CustomerUserWrite request,
                                java.util.function.Function<CustomerDtos.CustomerUserWrite, Boolean> getter) {
        return Boolean.TRUE.equals(getter.apply(request));
    }

    private static CustomerDtos.CustomerUserView view(CustomerUser relation, String name) {
        return new CustomerDtos.CustomerUserView(relation.getId(), relation.getUserId(), name,
                relation.isCanViewContact(), relation.isCanViewAddress(),
                relation.isCanViewNotes(), relation.isCanViewMembership(),
                relation.getGrantedBy(), relation.isActive(),
                relation.getCreatedAt(), relation.getUpdatedAt());
    }
}