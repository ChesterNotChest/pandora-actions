package com.pandora.server.services.CustomerModule;

import com.pandora.server.repositories.CustomerMembershipRepository.CustomerMembershipRepository;
import com.pandora.server.repositories.CustomerRepository.CustomerRepository;
import com.pandora.server.repositories.CustomerUserRepository.CustomerUserRepository;
import com.pandora.server.repositories.MembershipRepository.MembershipRepository;
import com.pandora.server.requests.CustomerDtos;
import com.pandora.server.requests.CustomerUserGrantSnapshot;
import com.pandora.server.requests.PageResult;
import com.pandora.server.schema.Customer;
import com.pandora.server.schema.CustomerMembership;
import com.pandora.server.schema.CustomerType;
import com.pandora.server.schema.CustomerUser;
import com.pandora.server.schema.Membership;
import com.pandora.server.schema.PermissionCriterion;
import com.pandora.server.schema.PermissionOperation;
import com.pandora.server.schema.PermissionResource;
import com.pandora.server.services.AdminAuditLogModule.AdminAuditRecorder;
import com.pandora.server.services.AdminAuditLogModule.AuditEvent;
import com.pandora.server.services.AdminAuditLogModule.AuditSnapshot;
import com.pandora.server.services.AdminAuditLogModule.AuditSnapshots;
import com.pandora.server.services.PermissionService;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.services.shared.Paging;
import org.springframework.data.domain.PageRequest;
import org.springframework.stereotype.Component;

import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.function.Function;
import java.util.stream.Collectors;

/**
 * 客户域的范围、字段投影与基础资料实现都集中在这里。
 *
 * <p>{@link com.pandora.server.services.CustomerService} 只保留事务门面；
 * 控制器和其它服务不自行拼授权集合或裁剪字段。所有判断走 {@code cust} 矩阵：
 * 创始人 view/edit=mng，其余在职人员 view=slf、edit=stp。slf 只证明本人
 * 可作为查看锚点，具体客户仍必须存在本人有效 {@code customer_user} 行。
 */
@Component
public class CustomerOperations {

    private static final int EMBEDDED_MEMBERSHIP_LIMIT = 20;

    private final CustomerRepository customers;
    private final CustomerUserRepository customerUsers;
    private final CustomerMembershipRepository customerMemberships;
    private final MembershipRepository memberships;
    private final PermissionService permissions;
    private final AdminAuditRecorder audit;

    public CustomerOperations(CustomerRepository customers,
                              CustomerUserRepository customerUsers,
                              CustomerMembershipRepository customerMemberships,
                              MembershipRepository memberships,
                              PermissionService permissions,
                              AdminAuditRecorder audit) {
        this.customers = customers;
        this.customerUsers = customerUsers;
        this.customerMemberships = customerMemberships;
        this.memberships = memberships;
        this.permissions = permissions;
        this.audit = audit;
    }

    public void requireView(PermissionEvaluator.UserFact actor) {
        permissions.require(actor, PermissionOperation.view, PermissionResource.cust, self(actor));
    }

    public void requireEdit(PermissionEvaluator.UserFact actor) {
        permissions.require(actor, PermissionOperation.edit, PermissionResource.cust, self(actor));
    }

    /** 客户目录、合同维护与授权维护只允许 edit=mng；不按职位硬编码。 */
    public void requireManagement(PermissionEvaluator.UserFact actor) {
        requireEdit(actor);
        if (criterion(actor, PermissionOperation.edit) != PermissionCriterion.mng) {
            throw BusinessException.forbidden();
        }
    }

    /** view=mng 时可无 customer_user 关系读取全部客户与全部分组。 */
    public boolean viewAll(PermissionEvaluator.UserFact actor) {
        return criterion(actor, PermissionOperation.view) == PermissionCriterion.mng;
    }

    public boolean canEdit(PermissionEvaluator.UserFact actor) {
        return permissions.can(actor, PermissionOperation.edit, PermissionResource.cust, self(actor));
    }

    public PageResult<CustomerDtos.Summary> page(PermissionEvaluator.UserFact actor,
                                                 String keyword, int page, int size) {
        requireView(actor);
        Paging.requireValid(page, size);
        String pattern = likePattern(keyword);
        Long visibleUser = viewAll(actor) ? null : actor.id();
        long total = customers.countSearch(pattern, visibleUser);
        List<Customer> rows = (long) page * size >= total
                ? List.of()
                : customers.searchPage(pattern, visibleUser, PageRequest.of(page, size));
        return PageResult.of(rows.stream().map(CustomerOperations::summary).toList(),
                page, size, total);
    }

    public Map<String, Object> get(PermissionEvaluator.UserFact actor, long id) {
        requireView(actor);
        if (viewAll(actor)) {
            Customer customer = customers.findById(id).orElseThrow(BusinessException::notFound);
            return detail(customer, null, true);
        }
        // 非 mng 先证明本人关系；无关系时无论客户是否存在都只返回 403。
        CustomerUser relation = customerUsers.findByCustomerIdAndUserId(id, actor.id())
                .filter(CustomerUser::isActive)
                .orElseThrow(BusinessException::forbidden);
        Customer customer = customers.findById(id).orElseThrow(BusinessException::notFound);
        return detail(customer, relation, false);
    }

    public Map<String, Object> create(PermissionEvaluator.UserFact actor,
                                      CustomerDtos.CreateRequest request) {
        AuditEvent failure = AuditEvent.failure(actor.id(),
                com.pandora.server.schema.AuditAction.CUSTOMER_CREATE, null, AuditSnapshot.empty());
        try {
            if (request == null) {
                throw BusinessException.invalid("body", "请求体不能为空");
            }
            // D4：字段值全部校验完成后才进入矩阵授权。
            String name = requiredText(request.name(), "name", 128);
            CustomerType type = customerType(request.customerType());
            String contactName = optionalText(request.contactName(), "contactName", 64);
            String contactPhone = optionalText(request.contactPhone(), "contactPhone", 32);
            String address = optionalText(request.address(), "address", 512);
            String notes = optionalText(request.notes(), "notes", 2000);
            requireEdit(actor);
            Customer saved = customers.save(new Customer(name, type, contactName,
                    contactPhone, address, notes));
            audit.record(actor.id(), com.pandora.server.schema.AuditAction.CUSTOMER_CREATE,
                    saved.getId(), AuditSnapshot.empty(), AuditSnapshots.customer(saved));
            return detail(saved, null, true);
        } catch (RuntimeException ex) {
            audit.failure(failure, ex);
            throw ex;
        }
    }

    public Map<String, Object> patch(PermissionEvaluator.UserFact actor, long id,
                                     CustomerDtos.UpdateRequest request) {
        AuditEvent failure = AuditEvent.failure(actor.id(),
                com.pandora.server.schema.AuditAction.CUSTOMER_UPDATE, id, AuditSnapshot.empty());
        try {
            if (request == null) {
                throw BusinessException.invalid("body", "请求体不能为空");
            }
            // 先按出现事实校验，再授权；缺失字段才从锁后的当前客户取值。
            String name = request.hasName() ? requiredText(request.getName(), "name", 128) : null;
            CustomerType type = request.hasCustomerType()
                    ? customerType(request.getCustomerType()) : null;
            String contactName = request.hasContactName()
                    ? optionalText(request.getContactName(), "contactName", 64) : null;
            String contactPhone = request.hasContactPhone()
                    ? optionalText(request.getContactPhone(), "contactPhone", 32) : null;
            String address = request.hasAddress()
                    ? optionalText(request.getAddress(), "address", 512) : null;
            String notes = request.hasNotes()
                    ? optionalText(request.getNotes(), "notes", 2000) : null;

            requireManagement(actor);
            Customer customer = customers.lockById(id).orElseThrow(BusinessException::notFound);
            AuditSnapshot before = AuditSnapshots.customer(customer);
            failure = failure.withBefore(before);

            customer.update(
                    request.hasName() ? name : customer.getName(),
                    request.hasCustomerType() ? type : customer.getCustomerType(),
                    request.hasContactName() ? contactName : customer.getContactName(),
                    request.hasContactPhone() ? contactPhone : customer.getContactPhone(),
                    request.hasAddress() ? address : customer.getAddress(),
                    request.hasNotes() ? notes : customer.getNotes());
            audit.record(actor.id(), com.pandora.server.schema.AuditAction.CUSTOMER_UPDATE,
                    id, before, AuditSnapshots.customer(customer));
            return detail(customer, null, true);
        } catch (RuntimeException ex) {
            audit.failure(failure, ex);
            throw ex;
        }
    }

    /**
     * 以任务内的本人授权事实投影客户详情；与客户详情使用同一组键和字段裁剪。
     *
     * <p>任务内客户集合不把 {@link CustomerUser} 实体交给调用方，只传当前标量
     * 快照，避免分页读取时把实体一级缓存当作授权事实。
     */
    public Map<String, Object> project(Customer customer, CustomerUserGrantSnapshot grant) {
        return detail(customer, grant.canViewContact(), grant.canViewAddress(),
                grant.canViewNotes(), grant.canViewMembership(), grant.canViewContract());
    }

    private Map<String, Object> detail(Customer customer, CustomerUser relation, boolean full) {
        return detail(customer, full || relation.isCanViewContact(),
                full || relation.isCanViewAddress(),
                full || relation.isCanViewNotes(),
                full || relation.isCanViewMembership(),
                full || relation.isCanViewContract());
    }

    private Map<String, Object> detail(Customer customer, boolean contactVisible,
                                       boolean addressVisible, boolean notesVisible,
                                       boolean benefitsVisible, boolean contractsVisible) {
        Map<String, Object> view = new LinkedHashMap<>();
        view.put("id", customer.getId());
        view.put("name", customer.getName());
        view.put("customerType", customer.getCustomerType());

        if (contactVisible) {
            view.put("contact", new CustomerDtos.Contact(
                    customer.getContactName(), customer.getContactPhone()));
        }
        if (addressVisible) {
            view.put("address", customer.getAddress());
        }
        if (notesVisible) {
            view.put("notes", customer.getNotes());
        }
        if (benefitsVisible) {
            view.put("membershipBenefits", benefits(customer.getId()));
        }
        if (contractsVisible) {
            view.put("membershipContracts", contracts(customer.getId()));
        }
        return view;
    }

    private CustomerDtos.BenefitsGroup benefits(long customerId) {
        long total = customerMemberships.countByCustomerId(customerId);
        List<CustomerMembership> rows = total == 0
                ? List.of()
                : customerMemberships.findByCustomerIdOrderByStartsOnDescIdDesc(
                        customerId, PageRequest.of(0, EMBEDDED_MEMBERSHIP_LIMIT));
        Map<Long, Membership> definitions = definitions(rows);
        List<CustomerDtos.BenefitsItem> items = new ArrayList<>(rows.size());
        for (CustomerMembership row : rows) {
            Membership membership = requireDefinition(definitions, row.getMembershipId());
            items.add(new CustomerDtos.BenefitsItem(row.getId(), membership.getName(),
                    membership.getBenefitsContent(), row.getStartsOn(), row.getEndsOn()));
        }
        return new CustomerDtos.BenefitsGroup(items, 0, EMBEDDED_MEMBERSHIP_LIMIT, total);
    }

    private CustomerDtos.ContractsGroup contracts(long customerId) {
        long total = customerMemberships.countByCustomerId(customerId);
        List<CustomerMembership> rows = total == 0
                ? List.of()
                : customerMemberships.findByCustomerIdOrderByStartsOnDescIdDesc(
                        customerId, PageRequest.of(0, EMBEDDED_MEMBERSHIP_LIMIT));
        List<CustomerDtos.ContractItem> items = rows.stream()
                .map(row -> new CustomerDtos.ContractItem(row.getId(), row.getContractNo(),
                        row.getSignedOn()))
                .toList();
        return new CustomerDtos.ContractsGroup(items, 0, EMBEDDED_MEMBERSHIP_LIMIT, total);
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

    private static CustomerDtos.Summary summary(Customer customer) {
        return new CustomerDtos.Summary(customer.getId(), customer.getName(),
                customer.getCustomerType());
    }

    /** 客户目录与任务候选共用的关键词口径：trim、空白不限制、128 码点上限。 */
    public static String likePattern(String keyword) {
        if (keyword == null) {
            return null;
        }
        String trimmed = keyword.strip();
        if (trimmed.isEmpty()) {
            return null;
        }
        if (codePoints(trimmed) > 128) {
            throw BusinessException.invalid("keyword", "关键词最多 128 个字符");
        }
        return "%" + trimmed.replace("!", "!!").replace("%", "!%").replace("_", "!_") + "%";
    }

    private static String requiredText(String value, String field, int max) {
        if (value == null) {
            throw BusinessException.invalid(field, "不能为空");
        }
        String trimmed = value.strip();
        if (trimmed.isEmpty()) {
            throw BusinessException.invalid(field, "不能为空");
        }
        if (codePoints(trimmed) > max) {
            throw BusinessException.invalid(field, "最多 " + max + " 个字符");
        }
        return trimmed;
    }

    private static String optionalText(String value, String field, int max) {
        if (value == null) {
            return null;
        }
        String trimmed = value.strip();
        if (trimmed.isEmpty()) {
            return null;
        }
        if (codePoints(trimmed) > max) {
            throw BusinessException.invalid(field, "最多 " + max + " 个字符");
        }
        return trimmed;
    }

    private static CustomerType customerType(String value) {
        if (value == null || value.isBlank()) {
            throw BusinessException.invalid("customerType", "客户类型不能为空");
        }
        try {
            return CustomerType.valueOf(value.strip());
        } catch (IllegalArgumentException ex) {
            throw BusinessException.invalid("customerType", "客户类型必须为 ENTERPRISE 或 ORDINARY");
        }
    }

    private static int codePoints(String value) {
        return value.codePointCount(0, value.length());
    }

    private PermissionCriterion criterion(PermissionEvaluator.UserFact actor,
                                          PermissionOperation operation) {
        return permissions.criterion(actor.role(), operation, PermissionResource.cust);
    }

    private static PermissionEvaluator.ResourceFacts self(PermissionEvaluator.UserFact actor) {
        return new PermissionEvaluator.ResourceFacts(actor, List.of(actor));
    }
}