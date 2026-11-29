package com.pandora.server.services;

import com.pandora.server.repositories.CustomerMembershipRepository.CustomerMembershipRepository;
import com.pandora.server.repositories.CustomerRepository.CustomerRepository;
import com.pandora.server.repositories.CustomerUserRepository.CustomerUserRepository;
import com.pandora.server.repositories.MembershipRepository.MembershipRepository;
import com.pandora.server.requests.CustomerDtos;
import com.pandora.server.requests.PageResult;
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

import java.time.LocalDate;
import java.time.format.DateTimeParseException;
import java.util.List;
import java.util.Map;
import java.util.function.Function;
import java.util.stream.Collectors;

/**
 * 客户签约记录与三种读取投影。
 *
 * <p>management 只允许 cust edit=mng；benefits/contracts 分别核对本人有效
 * customer_user 的两个 bool，二者互不推导。客户详情内嵌组由 CustomerService
 * 取同一仓储，但仍在已授权的客户上下文中调用。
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

    public CustomerMembershipService(CustomerRepository customers,
                                     CustomerMembershipRepository relations,
                                     CustomerUserRepository customerUsers,
                                     MembershipRepository memberships,
                                     CustomerOperations access,
                                     AdminAuditRecorder audit) {
        this.customers = customers;
        this.relations = relations;
        this.customerUsers = customerUsers;
        this.memberships = memberships;
        this.access = access;
        this.audit = audit;
    }

    @Transactional(readOnly = true)
    public PageResult<CustomerDtos.ManagementItem> management(PermissionEvaluator.UserFact actor,
                                                              long customerId, int page, int size) {
        access.requireManagement(actor);
        customers.findById(customerId).orElseThrow(BusinessException::notFound);
        return managementPage(customerId, page, size);
    }

    @Transactional(readOnly = true)
    public PageResult<CustomerDtos.BenefitsItem> benefits(PermissionEvaluator.UserFact actor,
                                                          long customerId, int page, int size) {
        access.requireView(actor);
        requireRelation(actor, customerId, true, false);
        return benefitsPage(customerId, page, size);
    }

    @Transactional(readOnly = true)
    public PageResult<CustomerDtos.ContractItem> contracts(PermissionEvaluator.UserFact actor,
                                                           long customerId, int page, int size) {
        access.requireView(actor);
        requireRelation(actor, customerId, false, true);
        return contractsPage(customerId, page, size);
    }

    public CustomerDtos.ManagementItem create(PermissionEvaluator.UserFact actor, long customerId,
                                              CustomerDtos.CustomerMembershipWrite request) {
        AuditEvent failure = AuditEvent.failure(actor.id(),
                com.pandora.server.schema.AuditAction.CUSTOMER_MEMBERSHIP_CREATE, null,
                AuditSnapshot.empty());
        try {
            Facts facts = facts(request);
            access.requireManagement(actor);
            customers.lockById(customerId).orElseThrow(BusinessException::notFound);
            Membership membership = memberships.findById(facts.membershipId())
                    .orElseThrow(BusinessException::notFound);
            CustomerMembership saved = relations.save(new CustomerMembership(customerId,
                    facts.membershipId(), facts.contractNo(), facts.signedOn(),
                    facts.startsOn(), facts.endsOn()));
            audit.record(actor.id(),
                    com.pandora.server.schema.AuditAction.CUSTOMER_MEMBERSHIP_CREATE,
                    saved.getId(), AuditSnapshot.empty(), AuditSnapshots.customerMembership(saved));
            return managementItem(saved, membership);
        } catch (RuntimeException ex) {
            audit.failure(failure, ex);
            throw ex;
        }
    }

    public CustomerDtos.ManagementItem update(PermissionEvaluator.UserFact actor, long customerId,
                                              long relationId,
                                              CustomerDtos.CustomerMembershipWrite request) {
        AuditEvent failure = AuditEvent.failure(actor.id(),
                com.pandora.server.schema.AuditAction.CUSTOMER_MEMBERSHIP_UPDATE, relationId,
                AuditSnapshot.empty());
        try {
            Facts facts = facts(request);
            access.requireManagement(actor);
            customers.lockById(customerId).orElseThrow(BusinessException::notFound);
            CustomerMembership relation = relations.findByIdAndCustomerId(relationId, customerId)
                    .orElseThrow(BusinessException::notFound);
            Membership membership = memberships.findById(facts.membershipId())
                    .orElseThrow(BusinessException::notFound);
            AuditSnapshot before = AuditSnapshots.customerMembership(relation);
            failure = failure.withBefore(before);
            relation.update(facts.membershipId(), facts.contractNo(), facts.signedOn(),
                    facts.startsOn(), facts.endsOn());
            audit.record(actor.id(),
                    com.pandora.server.schema.AuditAction.CUSTOMER_MEMBERSHIP_UPDATE,
                    relationId, before, AuditSnapshots.customerMembership(relation));
            return managementItem(relation, membership);
        } catch (RuntimeException ex) {
            audit.failure(failure, ex);
            throw ex;
        }
    }

    /** 仅由已授权的 CustomerService 详情调用；不再重复声明组权限。 */
    PageResult<CustomerDtos.BenefitsItem> benefitsPage(long customerId, int page, int size) {
        Paging.requireValid(page, size);
        long total = relations.countByCustomerId(customerId);
        List<CustomerMembership> rows = pageRows(customerId, page, size, total);
        Map<Long, Membership> definitions = definitions(rows);
        return PageResult.of(rows.stream().map(row -> new CustomerDtos.BenefitsItem(
                row.getId(), requireDefinition(definitions, row.getMembershipId()).getName(),
                requireDefinition(definitions, row.getMembershipId()).getBenefitsContent(),
                row.getStartsOn(), row.getEndsOn())).toList(), page, size, total);
    }

    PageResult<CustomerDtos.ContractItem> contractsPage(long customerId, int page, int size) {
        Paging.requireValid(page, size);
        long total = relations.countByCustomerId(customerId);
        List<CustomerMembership> rows = pageRows(customerId, page, size, total);
        return PageResult.of(rows.stream().map(row -> new CustomerDtos.ContractItem(
                row.getId(), row.getContractNo(), row.getSignedOn())).toList(), page, size, total);
    }

    PageResult<CustomerDtos.ManagementItem> managementPage(long customerId, int page, int size) {
        Paging.requireValid(page, size);
        long total = relations.countByCustomerId(customerId);
        List<CustomerMembership> rows = pageRows(customerId, page, size, total);
        Map<Long, Membership> definitions = definitions(rows);
        return PageResult.of(rows.stream().map(row -> managementItem(row,
                requireDefinition(definitions, row.getMembershipId()))).toList(), page, size, total);
    }

    private List<CustomerMembership> pageRows(long customerId, int page, int size, long total) {
        if ((long) page * size >= total) {
            return List.of();
        }
        return relations.findByCustomerIdOrderByStartsOnDescIdDesc(customerId,
                PageRequest.of(page, size));
    }

    private void requireRelation(PermissionEvaluator.UserFact actor, long customerId,
                                 boolean benefits, boolean contracts) {
        if (access.viewAll(actor)) {
            customers.findById(customerId).orElseThrow(BusinessException::notFound);
            return;
        }
        CustomerUser relation = customerUsers.findByCustomerIdAndUserId(customerId, actor.id())
                .filter(CustomerUser::isActive)
                .orElseThrow(BusinessException::forbidden);
        if ((benefits && !relation.isCanViewMembership())
                || (contracts && !relation.isCanViewContract())) {
            throw BusinessException.forbidden();
        }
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

    private static CustomerDtos.ManagementItem managementItem(CustomerMembership relation,
                                                              Membership membership) {
        return new CustomerDtos.ManagementItem(relation.getId(), relation.getMembershipId(),
                membership.getName(), membership.getBenefitsContent(), relation.getContractNo(),
                relation.getSignedOn(), relation.getStartsOn(), relation.getEndsOn());
    }

    private static Facts facts(CustomerDtos.CustomerMembershipWrite request) {
        if (request == null) {
            throw BusinessException.invalid("body", "请求体不能为空");
        }
        if (request.membershipId() == null || request.membershipId() <= 0) {
            throw BusinessException.invalid("membershipId", "请选择有效的会员定义");
        }
        String contractNo = requiredText(request.contractNo(), "contractNo", 64);
        LocalDate signedOn = date(request.signedOn(), "signedOn");
        LocalDate startsOn = date(request.startsOn(), "startsOn");
        LocalDate endsOn = date(request.endsOn(), "endsOn");
        if (startsOn.isAfter(endsOn)) {
            throw BusinessException.invalid("endsOn", "结束日期不能早于开始日期");
        }
        return new Facts(request.membershipId(), contractNo, signedOn, startsOn, endsOn);
    }

    private static LocalDate date(String value, String field) {
        if (value == null || value.isBlank()) {
            throw BusinessException.invalid(field, "日期不能为空");
        }
        try {
            return LocalDate.parse(value.strip());
        } catch (DateTimeParseException ex) {
            throw BusinessException.invalid(field, "日期格式须为 yyyy-MM-dd");
        }
    }

    private static String requiredText(String value, String field, int max) {
        if (value == null) {
            throw BusinessException.invalid(field, "不能为空");
        }
        String trimmed = value.strip();
        if (trimmed.isEmpty()) {
            throw BusinessException.invalid(field, "不能为空");
        }
        if (trimmed.codePointCount(0, trimmed.length()) > max) {
            throw BusinessException.invalid(field, "最多 " + max + " 个字符");
        }
        return trimmed;
    }

    private record Facts(long membershipId, String contractNo, LocalDate signedOn,
                         LocalDate startsOn, LocalDate endsOn) {
    }
}