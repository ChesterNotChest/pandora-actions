package com.pandora.server.services;

import com.pandora.server.repositories.CustomerMembershipRepository.CustomerMembershipRepository;
import com.pandora.server.repositories.CustomerRepository.CustomerRepository;
import com.pandora.server.repositories.CustomerUserRepository.CustomerUserRepository;
import com.pandora.server.repositories.MembershipRepository.MembershipRepository;
import com.pandora.server.requests.CustomerDtos;
import com.pandora.server.requests.PageResult;
import com.pandora.server.schema.AuditAction;
import com.pandora.server.schema.AuditTargetType;
import com.pandora.server.schema.CustomerMembership;
import com.pandora.server.schema.CustomerUser;
import com.pandora.server.schema.Membership;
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

import java.time.Clock;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.List;
import java.util.Map;
import java.util.function.Function;
import java.util.stream.Collectors;

/**
 * 客户当前会员关系：读取稳定分页，创始人直接增删。
 *
 * <p>写入先锁客户行，使同一客户的关系写请求串行；新增重复组合幂等返回原关系，
 * 移除直接物理删除关系行。没有合同、日期、资格、停用或历史路径。
 */
@Service
@Transactional
public class CustomerMembershipService {

    private final CustomerRepository customers;
    private final CustomerMembershipRepository relations;
    private final CustomerUserRepository customerUsers;
    private final MembershipRepository memberships;
    private final CustomerOperations access;
    private final AdminAuditRecorder audit;
    private final Clock clock;

    public CustomerMembershipService(CustomerRepository customers,
                                     CustomerMembershipRepository relations,
                                     CustomerUserRepository customerUsers,
                                     MembershipRepository memberships,
                                     CustomerOperations access,
                                     AdminAuditRecorder audit,
                                     Clock clock) {
        this.customers = customers;
        this.relations = relations;
        this.customerUsers = customerUsers;
        this.memberships = memberships;
        this.access = access;
        this.audit = audit;
        this.clock = clock;
    }

    @Transactional(readOnly = true)
    public PageResult<CustomerDtos.BenefitsItem> list(PermissionEvaluator.UserFact actor,
                                                      long customerId, int page, int size) {
        requireReadable(actor, customerId);
        Paging.requireValid(page, size);
        long total = relations.countByCustomerId(customerId);
        List<CustomerMembership> rows = (long) page * size >= total
                ? List.of()
                : relations.findByCustomerIdOrderByUpdatedAtDescIdDesc(customerId,
                        PageRequest.of(page, size));
        Map<Long, Membership> definitions = definitions(rows);
        return PageResult.of(rows.stream()
                .map(row -> item(row, requireDefinition(definitions, row.getMembershipId())))
                .toList(), page, size, total);
    }

    public CustomerDtos.BenefitsItem add(PermissionEvaluator.UserFact actor, long customerId,
                                         long membershipId) {
        AuditAction action = AuditAction.CUSTOMER_MEMBERSHIP_ADD;
        AuditEvent failure = failure(actor, action, customerId);
        try {
            access.requireManagement(actor);
            customers.lockById(customerId).orElseThrow(BusinessException::notFound);
            Membership membership = memberships.findById(membershipId)
                    .orElseThrow(BusinessException::notFound);

            AuditSnapshot after;
            CustomerMembership relation = relations
                    .findByCustomerIdAndMembershipId(customerId, membershipId).orElse(null);
            if (relation == null) {
                Instant now = clock.instant().truncatedTo(ChronoUnit.MILLIS);
                relation = relations.save(new CustomerMembership(customerId, membershipId, now));
                after = AuditSnapshots.customerMembership(relation, membership.getName());
                audit.record(actor.id(), action, customerId, AuditSnapshot.empty(), after);
            } else {
                // 重复组合不写第二行、不改 updated_at，只记录本次幂等成功。
                after = AuditSnapshots.customerMembership(relation, membership.getName());
                audit.record(actor.id(), action, customerId, AuditSnapshot.empty(), after);
            }
            return item(relation, membership);
        } catch (RuntimeException ex) {
            audit.failure(failure, ex);
            throw ex;
        }
    }

    public void remove(PermissionEvaluator.UserFact actor, long customerId, long membershipId) {
        AuditAction action = AuditAction.CUSTOMER_MEMBERSHIP_REMOVE;
        AuditEvent failure = failure(actor, action, customerId);
        try {
            access.requireManagement(actor);
            customers.lockById(customerId).orElseThrow(BusinessException::notFound);
            Membership membership = memberships.findById(membershipId)
                    .orElseThrow(BusinessException::notFound);

            CustomerMembership relation = relations
                    .findByCustomerIdAndMembershipId(customerId, membershipId).orElse(null);
            if (relation == null) {
                // 删除不存在的现有组合幂等成功；不伪造 relationId 或已删除事实。
                audit.record(actor.id(), action, customerId, AuditSnapshot.empty(),
                        AuditSnapshot.empty());
                return;
            }
            AuditSnapshot before = AuditSnapshots.customerMembership(relation, membership.getName());
            relations.deleteByCustomerIdAndMembershipId(customerId, membershipId);
            audit.record(actor.id(), action, customerId, before, AuditSnapshot.empty());
        } catch (RuntimeException ex) {
            audit.failure(failure, ex);
            throw ex;
        }
    }

    private void requireReadable(PermissionEvaluator.UserFact actor, long customerId) {
        access.requireView(actor);
        if (access.viewAll(actor)) {
            customers.findById(customerId).orElseThrow(BusinessException::notFound);
            return;
        }
        CustomerUser relation = customerUsers.findByCustomerIdAndUserId(customerId, actor.id())
                .filter(user -> user.isActiveAt(clock.instant()
                        .truncatedTo(java.time.temporal.ChronoUnit.MILLIS)))
                .orElseThrow(BusinessException::forbidden);
        if (!relation.isCanViewMembership()) {
            throw BusinessException.forbidden();
        }
    }

    private static AuditEvent failure(PermissionEvaluator.UserFact actor, AuditAction action,
                                      long customerId) {
        return AuditEvent.failure(actor.id(), action, AuditTargetType.CUSTOMER,
                customerId > 0 ? customerId : null, null, null, AuditSnapshot.empty());
    }

    private Map<Long, Membership> definitions(List<CustomerMembership> rows) {
        if (rows.isEmpty()) {
            return Map.of();
        }
        return memberships.findAllById(rows.stream().map(CustomerMembership::getMembershipId)
                        .distinct().toList())
                .stream().collect(Collectors.toMap(Membership::getId, Function.identity()));
    }

    private static Membership requireDefinition(Map<Long, Membership> definitions, long id) {
        Membership membership = definitions.get(id);
        if (membership == null) {
            throw new IllegalStateException("客户会员引用的定义不存在");
        }
        return membership;
    }

    private static CustomerDtos.BenefitsItem item(CustomerMembership relation,
                                                  Membership membership) {
        return new CustomerDtos.BenefitsItem(relation.getId(), relation.getMembershipId(),
                membership.getName(), membership.getBenefitsContent(), relation.getUpdatedAt());
    }
}
