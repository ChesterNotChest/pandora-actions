package com.pandora.server.services.CustomerModule;

import com.pandora.server.repositories.CustomerRepository.CustomerRepository;
import com.pandora.server.repositories.CustomerUserRepository.CustomerUserRepository;
import com.pandora.server.requests.CustomerDtos;
import com.pandora.server.requests.CustomerUserGrantSnapshot;
import com.pandora.server.requests.PageResult;
import com.pandora.server.schema.Customer;
import com.pandora.server.schema.CustomerType;
import com.pandora.server.schema.CustomerUser;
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

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.Collection;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.regex.Pattern;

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

    private static final Pattern AMOUNT_PATTERN =
            Pattern.compile("^(0|[1-9][0-9]{0,15})(\\.[0-9]{1,2})?$");

    private final CustomerRepository customers;
    private final CustomerUserRepository customerUsers;
    private final PermissionService permissions;
    private final AdminAuditRecorder audit;
    private final java.time.Clock clock;

    public CustomerOperations(CustomerRepository customers,
                              CustomerUserRepository customerUsers,
                              PermissionService permissions,
                              AdminAuditRecorder audit,
                              java.time.Clock clock) {
        this.customers = customers;
        this.customerUsers = customerUsers;
        this.permissions = permissions;
        this.audit = audit;
        this.clock = clock;
    }

    public void requireView(PermissionEvaluator.UserFact actor) {
        permissions.require(actor, PermissionOperation.view, PermissionResource.cust, self(actor));
    }

    public void requireEdit(PermissionEvaluator.UserFact actor) {
        permissions.require(actor, PermissionOperation.edit, PermissionResource.cust, self(actor));
    }

    /** 客户资料与授权维护只允许 edit=mng；不按职位硬编码。 */
    public void requireManagement(PermissionEvaluator.UserFact actor) {
        requireEdit(actor);
        if (criterion(actor, PermissionOperation.edit) != PermissionCriterion.mng) {
            throw BusinessException.forbidden();
        }
    }

    /** view=mng 时可无 customer_user 关系读取全部客户与全部分组。 */
    public boolean viewAll(PermissionEvaluator.UserFact actor) {
        return viewAll(actor, viewCriterion(actor));
    }

    /** 读取一次 cust:view 准则，供请求级批次共享。 */
    public PermissionCriterion viewCriterion(PermissionEvaluator.UserFact actor) {
        return actor == null ? PermissionCriterion.stp : criterion(actor, PermissionOperation.view);
    }

    public boolean viewAll(PermissionEvaluator.UserFact actor, PermissionCriterion criterion) {
        return criterion == PermissionCriterion.mng;
    }

    /** 客户编辑管理资格：与 {@link #requireManagement} 使用同一 mng 判定。 */
    public boolean canManage(PermissionEvaluator.UserFact actor) {
        return canManage(actor, managementCriterion(actor));
    }

    /** 读取一次 cust:edit 准则，供请求级批次共享。 */
    public PermissionCriterion managementCriterion(PermissionEvaluator.UserFact actor) {
        return actor == null ? PermissionCriterion.stp : criterion(actor, PermissionOperation.edit);
    }

    /** 以已解析的 cust:edit 准则完成管理判定，不再重复读取权限矩阵。 */
    public boolean canManage(PermissionEvaluator.UserFact actor, PermissionCriterion criterion) {
        return actor != null
                && permissions.can(actor, criterion, self(actor))
                && criterion == PermissionCriterion.mng;
    }

    public boolean canEdit(PermissionEvaluator.UserFact actor) {
        return permissions.can(actor, PermissionOperation.edit, PermissionResource.cust, self(actor));
    }

    /**
     * 纯客户查看权（boolean）：创始人 view=mng 只需客户存在；其他在职人员必须有
     * 当前有效 customer_user。供通知投递/详情使用，不写库、不抛业务异常。
     */
    public boolean canView(PermissionEvaluator.UserFact actor, long customerId) {
        if (actor == null || customerId <= 0) return false;
        if (customers.findById(customerId).isEmpty()) return false;
        if (viewAll(actor)) return true;
        java.time.Instant now = clock.instant().truncatedTo(java.time.temporal.ChronoUnit.MILLIS);
        return customerUsers.findByCustomerIdAndUserId(customerId, actor.id())
                .filter(relation -> relation.isActiveAt(now))
                .isPresent();
    }

    private static final int IN_CHUNK_SIZE = 500;

    /** 批量客户查看权：客户存在 + view=mng 或本人当前有效 customer_user；准则只读一次。 */
    public Map<Long, Boolean> canViewBatch(PermissionEvaluator.UserFact actor,
                                           Collection<Long> customerIds) {
        if (customerIds == null || customerIds.isEmpty()) {
            return Map.of();
        }
        return canViewBatch(actor, customerIds, viewCriterion(actor));
    }

    public Map<Long, Boolean> canViewBatch(PermissionEvaluator.UserFact actor,
                                           Collection<Long> customerIds,
                                           PermissionCriterion viewCriterion) {
        if (customerIds == null || customerIds.isEmpty()) {
            return Map.of();
        }
        Map<Long, Boolean> result = new LinkedHashMap<>();
        if (actor == null) {
            for (Long id : customerIds) if (id != null) result.put(id, false);
            return result;
        }
        List<Long> ordered = new ArrayList<>(new LinkedHashSet<>(customerIds));
        ordered.removeIf(id -> id == null || id <= 0);
        Map<Long, Boolean> exists = new LinkedHashMap<>();
        for (Long id : ordered) exists.put(id, false);
        for (int start = 0; start < ordered.size(); start += IN_CHUNK_SIZE) {
            List<Long> chunk = ordered.subList(start, Math.min(start + IN_CHUNK_SIZE, ordered.size()));
            for (Customer customer : customers.findByIdIn(chunk)) {
                exists.put(customer.getId(), true);
            }
        }
        boolean full = viewCriterion == PermissionCriterion.mng;
        java.time.Instant now = clock.instant().truncatedTo(java.time.temporal.ChronoUnit.MILLIS);
        java.util.Set<Long> granted = new java.util.HashSet<>();
        if (!full) {
            for (int start = 0; start < ordered.size(); start += IN_CHUNK_SIZE) {
                List<Long> chunk = ordered.subList(start, Math.min(start + IN_CHUNK_SIZE, ordered.size()));
                for (CustomerUserGrantSnapshot grant : customerUsers.findActiveGrantSnapshots(
                        actor.id(), chunk, now)) {
                    granted.add(grant.customerId());
                }
            }
        }
        for (Long id : ordered) {
            result.put(id, Boolean.TRUE.equals(exists.get(id)) && (full || granted.contains(id)));
        }
        for (Long id : customerIds) {
            if (id != null && !result.containsKey(id)) result.put(id, false);
        }
        return result;
    }

    public PageResult<Map<String, Object>> page(PermissionEvaluator.UserFact actor,
                                                String keyword, int page, int size) {
        requireView(actor);
        Paging.requireValid(page, size);
        String pattern = likePattern(keyword);
        boolean full = viewAll(actor);
        Long visibleUser = full ? null : actor.id();
        java.time.Instant now = clock.instant().truncatedTo(java.time.temporal.ChronoUnit.MILLIS);
        long total = customers.countSearch(pattern, visibleUser, now, null);
        long offset = (long) page * size;
        if (offset >= total || com.pandora.server.services.shared.Paging.beyondIntOffset(offset)) {
            return new PageResult<>(List.of(), page, size, total, true);
        }
        List<Customer> rows = customers.searchPage(pattern, visibleUser, now, PageRequest.of(page, size));
        if (rows.isEmpty()) {
            return PageResult.of(List.of(), page, size, total);
        }
        return PageResult.of(projectRows(rows, actor, full, now), page, size, total);
    }

    /**
     * APP 客户目录：分组位置与分页明细取自同一可见/关键词快照与同一排序，
     * 字段投影复用 {@link #page} 的授权裁剪。分组位置是过滤集合内的全局下标，
     * 客户端据此直接跳到尚未加载的组。
     */
    public CustomerDtos.DirectoryView directory(PermissionEvaluator.UserFact actor,
                                                 String keyword, int page, int size) {
        return directory(actor, keyword, null, page, size);
    }

    public CustomerDtos.DirectoryView directory(PermissionEvaluator.UserFact actor,
                                                 String keyword, String customerType, int page, int size) {
        requireView(actor);
        Paging.requireValid(page, size);
        String pattern = likePattern(keyword);
        boolean full = viewAll(actor);
        Long visibleUser = full ? null : actor.id();
        java.time.Instant now = clock.instant().truncatedTo(java.time.temporal.ChronoUnit.MILLIS);

        CustomerType type = optionalCustomerType(customerType);
        long total = customers.countSearch(pattern, visibleUser, now, type);
        List<CustomerDtos.DirectorySection> sections = sections(pattern, visibleUser, now, type);
        long offset = (long) page * size;
        if (offset >= total || com.pandora.server.services.shared.Paging.beyondIntOffset(offset)) {
            return new CustomerDtos.DirectoryView(sections,
                    new PageResult<>(List.of(), page, size, total, true));
        }
        List<Customer> rows = customers.searchDirectoryPage(pattern, visibleUser, now, type, PageRequest.of(page, size));
        List<Map<String, Object>> items = projectRows(rows, actor, full, now);
        PageResult<Map<String, Object>> result = PageResult.of(items, page, size, total);

        List<CustomerDtos.Detail> details = result.items().stream()
                .map(CustomerDtos.Detail::of).toList();
        return new CustomerDtos.DirectoryView(
                sections, PageResult.of(details, result.page(), result.size(), result.total()));
    }

    /** 计算非空分组：key 为 A–Z 或 #，count 与 firstOffset 来自同一快照的计数前缀和。 */
    private List<CustomerDtos.DirectorySection> sections(String pattern, Long visibleUser,
                                                          java.time.Instant now, CustomerType customerType) {
        List<CustomerDtos.DirectorySection> result = new java.util.ArrayList<>();
        String typeName = customerType == null ? null : customerType.name();
        for (Object[] row : customers.aggregateDirectorySections(pattern, visibleUser, now, typeName)) {
            int group = ((Number) row[0]).intValue();
            long count = ((Number) row[1]).longValue();
            long offset = ((Number) row[2]).longValue();
            if (count <= 0 || group < 0 || group > CustomerDirectoryKeys.HASH_GROUP) {
                throw new IllegalStateException("目录分组聚合结果非法");
            }
            String key = group == CustomerDirectoryKeys.HASH_GROUP
                    ? "#" : String.valueOf((char) ('A' + group));
            result.add(new CustomerDtos.DirectorySection(key, count, offset));
        }
        return result;
    }

    /** 与列表页共用的行投影：创始人全量，其余按当前有效授权逐行裁剪字段。 */
    private List<Map<String, Object>> projectRows(List<Customer> rows,
                                                   PermissionEvaluator.UserFact actor,
                                                   boolean full, java.time.Instant now) {
        if (rows.isEmpty()) {
            return List.of();
        }
        if (full) {
            return rows.stream().map(customer -> detail(customer, null, true)).toList();
        }
        List<Long> ids = rows.stream().map(Customer::getId).toList();
        Map<Long, CustomerUserGrantSnapshot> grants = customerUsers
                .findActiveGrantSnapshots(actor.id(), ids, now).stream()
                .collect(java.util.stream.Collectors.toMap(
                        CustomerUserGrantSnapshot::customerId, grant -> grant));
        return rows.stream().map(customer -> {
            CustomerUserGrantSnapshot grant = grants.get(customer.getId());
            if (grant == null) {
                throw new IllegalStateException("客户目录与本人授权集合不一致");
            }
            return project(customer, grant);
        }).toList();
    }

    public Map<String, Object> get(PermissionEvaluator.UserFact actor, long id) {
        VisibleCustomer visible = requireVisibleCustomer(actor, id);
        return detail(visible.customer(), visible.relation(), visible.full());
    }

    /**
     * 客户详情的唯一可见性入口：创始人只需客户存在；其他在职人员先证明本人
     * 当前有效 {@code customer_user} 关系，再查客户，避免用 404/403 差异泄露存在性。
     *
     * <p>只读，不补建授权、不改客户事实；授权撤销/失效后下一次调用即拒绝。
     * 返回的 {@code full} 表示是否走创始人全量投影，供客户详情复用同一组字段裁剪。
     */
    public VisibleCustomer requireVisibleCustomer(PermissionEvaluator.UserFact actor, long id) {
        requireView(actor);
        if (viewAll(actor)) {
            Customer customer = customers.findById(id).orElseThrow(BusinessException::notFound);
            return new VisibleCustomer(customer, null, true);
        }
        // 非 mng 先证明本人关系；无关系时无论客户是否存在都只返回 403。
        java.time.Instant now = clock.instant().truncatedTo(java.time.temporal.ChronoUnit.MILLIS);
        CustomerUser relation = customerUsers.findByCustomerIdAndUserId(id, actor.id())
                .filter(user -> user.isActiveAt(now))
                .orElseThrow(BusinessException::forbidden);
        Customer customer = customers.findById(id).orElseThrow(BusinessException::notFound);
        return new VisibleCustomer(customer, relation, false);
    }

    /** 已通过客户可见性检查的客户与本人关系快照；mng 无关系且 full=true。 */
    public record VisibleCustomer(Customer customer, CustomerUser relation, boolean full) {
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
            String contactPhone = optionalPhone(request.contactPhone());
            String address = optionalText(request.address(), "address", 512);
            String notes = optionalText(request.notes(), "notes", 2000);
            LocalDate membershipExpiresOn = request.membershipExpiresOn();
            BigDecimal benefitsReturnedAmount =
                    amount(request.benefitsReturnedAmount(), "benefitsReturnedAmount");
            int activityParticipationCount =
                    count(request.activityParticipationCount(), "activityParticipationCount", 0);
            int noWinCount = count(request.noWinCount(), "noWinCount", 0);
            requireEdit(actor);
            Customer saved = customers.save(new Customer(name, type, contactName,
                    contactPhone, address, notes, membershipExpiresOn, benefitsReturnedAmount,
                    activityParticipationCount, noWinCount));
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
                    ? optionalPhone(request.getContactPhone()) : null;
            String address = request.hasAddress()
                    ? optionalText(request.getAddress(), "address", 512) : null;
            String notes = request.hasNotes()
                    ? optionalText(request.getNotes(), "notes", 2000) : null;
            LocalDate membershipExpiresOn = request.hasMembershipExpiresOn()
                    ? request.getMembershipExpiresOn() : null;
            BigDecimal benefitsReturnedAmount = request.hasBenefitsReturnedAmount()
                    ? amount(request.getBenefitsReturnedAmount(), "benefitsReturnedAmount") : null;
            Integer activityParticipationCount = request.hasActivityParticipationCount()
                    ? count(request.getActivityParticipationCount(),
                            "activityParticipationCount") : null;
            Integer noWinCount = request.hasNoWinCount()
                    ? count(request.getNoWinCount(), "noWinCount") : null;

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
                    request.hasNotes() ? notes : customer.getNotes(),
                    request.hasMembershipExpiresOn()
                            ? membershipExpiresOn : customer.getMembershipExpiresOn(),
                    request.hasBenefitsReturnedAmount()
                            ? benefitsReturnedAmount : customer.getBenefitsReturnedAmount(),
                    activityParticipationCount != null
                            ? activityParticipationCount : customer.getActivityParticipationCount(),
                    noWinCount != null ? noWinCount : customer.getNoWinCount());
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
                grant.canViewNotes(), grant.canViewMembership(),
                grant.canViewActivityParticipationCount(), grant.canViewNoWinCount(), false);
    }

    private Map<String, Object> detail(Customer customer, CustomerUser relation, boolean full) {
        return detail(customer, full || relation.isCanViewContact(),
                full || relation.isCanViewAddress(),
                full || relation.isCanViewNotes(),
                full || relation.isCanViewMembership(),
                full || relation.isCanViewActivityParticipationCount(),
                full || relation.isCanViewNoWinCount(), full);
    }

    private Map<String, Object> detail(Customer customer, boolean contactVisible,
                                       boolean addressVisible, boolean notesVisible,
                                       boolean membershipVisible,
                                       boolean activityCountVisible,
                                       boolean noWinCountVisible,
                                       boolean importMetadataVisible) {
        Map<String, Object> view = new LinkedHashMap<>();
        view.put("id", customer.getId());
        view.put("name", customer.getName());
        view.put("customerType", customer.getCustomerType());
        if (importMetadataVisible) {
            view.put("sourceOrderAt", customer.getSourceOrderAt() == null
                    ? null : customer.getSourceOrderAt().toEpochMilli());
        }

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
        if (membershipVisible) {
            view.put("membershipExpiresOn", customer.getMembershipExpiresOn());
            view.put("benefitsReturnedAmount", amountText(customer.getBenefitsReturnedAmount()));
        }
        if (activityCountVisible) {
            view.put("activityParticipationCount", customer.getActivityParticipationCount());
        }
        if (noWinCountVisible) {
            view.put("noWinCount", customer.getNoWinCount());
        }
        return view;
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

    public static String requiredText(String value, String field, int max) {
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

    /**
     * 客户电话与人员手机号同规则：trim 后为空即清空，非空必须是 11 位中国大陆手机号。
     * 数据库列仍保留 VARCHAR(32) 存储余量，不靠列宽表达校验。
     */
    private static String optionalPhone(String value) {
        if (value == null) {
            return null;
        }
        String trimmed = value.strip();
        if (trimmed.isEmpty()) {
            return null;
        }
        if (trimmed.length() != 11 || !trimmed.matches("^1[3-9][0-9]{9}$")) {
            throw BusinessException.invalid("contactPhone", "请输入 11 位手机号");
        }
        return trimmed;
    }

    public static String optionalText(String value, String field, int max) {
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

    /** 金额只接受非负、最多 16 位整数和 2 位小数的十进制字符串。 */
    public static BigDecimal amount(String value, String field) {
        if (value == null) {
            return null;
        }
        String trimmed = value.strip();
        if (trimmed.isEmpty()) {
            return null;
        }
        if (!AMOUNT_PATTERN.matcher(trimmed).matches()) {
            throw BusinessException.invalid(field, "金额必须非负，最多 16 位整数和 2 位小数");
        }
        return new BigDecimal(trimmed).setScale(2, RoundingMode.UNNECESSARY);
    }

    private static int count(Integer value, String field, int defaultValue) {
        return value == null ? defaultValue : count(value, field);
    }

    public static int count(Integer value, String field) {
        if (value == null) {
            throw BusinessException.invalid(field, "次数不能为空");
        }
        if (value < 0) {
            throw BusinessException.invalid(field, "次数必须为非负整数");
        }
        return value;
    }

    private static String amountText(BigDecimal value) {
        return value == null ? null : value.setScale(2, RoundingMode.UNNECESSARY).toPlainString();
    }

    private static CustomerType optionalCustomerType(String value) {
        if (value == null || value.isBlank()) {
            return null;
        }
        try {
            return CustomerType.valueOf(value.strip());
        } catch (IllegalArgumentException ex) {
            throw BusinessException.invalid("customerType", "客户类型必须为 ENTERPRISE 或 PERSONAL");
        }
    }

    private static CustomerType customerType(String value) {
        if (value == null || value.isBlank()) {
            throw BusinessException.invalid("customerType", "客户类型不能为空");
        }
        try {
            return CustomerType.valueOf(value.strip());
        } catch (IllegalArgumentException ex) {
            throw BusinessException.invalid("customerType", "客户类型必须为 ENTERPRISE 或 PERSONAL");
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
