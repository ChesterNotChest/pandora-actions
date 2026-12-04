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
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.List;

/**
 * 客户授权事实的维护：只有 cust edit=mng 可调用，且每次写先锁客户行再锁关系行。
 *
 * <p>创建与更新分离：创建只新建（重复 409），更新只编辑现存行（缺失 404，
 * 不清 {@code disabled_at}），显式重授是独立动作（到期未给未来时间/NULL 409）。
 * 人工撤销只写首次 {@code disabled_at} 并保留行。收回时间三态：更新缺键保持、
 * 显式 NULL 清空为长期有效、非空不得早于 {@code created_at}（可早于当前时刻，
 * 保存即已到期由查询即时失权）。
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

    /** 服务层统一取一次毫秒时刻，供共用有效谓词与边界校验使用。 */
    private Instant now() {
        return clock.instant().truncatedTo(ChronoUnit.MILLIS);
    }

    /**
     * 授权名单：默认只返回当前有效关系；创始人维护可加 includeInactive=true
     * 返回有效、人工撤销与已到期待清理三类，仍按 userId ASC、id ASC 稳定分页。
     */
    @Transactional(readOnly = true)
    public PageResult<CustomerDtos.CustomerUserView> page(PermissionEvaluator.UserFact actor,
                                                          long customerId, int page, int size,
                                                          boolean includeInactive) {
        access.requireManagement(actor);
        Paging.requireValid(page, size);
        customers.findById(customerId).orElseThrow(BusinessException::notFound);
        Instant now = now();
        if (includeInactive) {
            long total = customerUsers.countByCustomerId(customerId);
            List<CustomerUser> rows = (long) page * size >= total
                    ? List.of()
                    : customerUsers.findByCustomerIdOrderByUserIdAscIdAsc(customerId,
                            PageRequest.of(page, size));
            return PageResult.of(rows.stream().map(relation -> view(relation, name(relation), now))
                    .toList(), page, size, total);
        }
        long total = customerUsers.countActiveAtByCustomerId(customerId, now);
        List<Object[]> rows = (long) page * size >= total
                ? List.of()
                : customerUsers.findActiveRowsByCustomerId(customerId, now,
                        PageRequest.of(page, size));
        return PageResult.of(rows.stream()
                .map(row -> view((CustomerUser) row[0], (String) row[1], now))
                .toList(), page, size, total);
    }

    /** 创建新关系；同一 customer+user 已有任意状态行时 409，不插入第二行。 */
    public CustomerDtos.CustomerUserView create(PermissionEvaluator.UserFact actor,
                                                long customerId,
                                                CustomerDtos.CustomerUserCreateRequest request) {
        AuditRelatedType relatedType = request != null && request.userId() != null
                && request.userId() > 0 ? AuditRelatedType.USER : null;
        AuditEvent failure = AuditEvent.failure(actor.id(),
                com.pandora.server.schema.AuditAction.CUSTOMER_USER_SET,
                AuditTargetType.CUSTOMER_USER, null, relatedType,
                relatedType == null ? null : request == null ? null : request.userId(),
                AuditSnapshot.empty());
        try {
            if (request == null) {
                throw BusinessException.invalid("body", "请求体不能为空");
            }
            if (request.userId() == null || request.userId() <= 0) {
                throw BusinessException.invalid("userId", "用户标识无效");
            }
            long userId = request.userId();
            access.requireManagement(actor);
            customers.lockById(customerId).orElseThrow(BusinessException::notFound);
            users.find(userId).orElseThrow(BusinessException::notFound);
            Instant now = now();

            // 客户行锁后的当前读：等待期间新建/重授并已提交的关系必须可见。
            CustomerUser existing = customerUsers.findByCustomerIdAndUserIdForUpdate(customerId,
                    userId).orElse(null);
            if (existing != null) {
                throw BusinessException.conflict();
            }
            Instant revokeAt = request.revokeAt() == null ? null
                    : request.revokeAt().truncatedTo(ChronoUnit.MILLIS);
            CustomerUser relation = CustomerUser.grant(customerId, userId, actor.id(),
                    Boolean.TRUE.equals(request.canViewContact()),
                    Boolean.TRUE.equals(request.canViewAddress()),
                    Boolean.TRUE.equals(request.canViewNotes()),
                    Boolean.TRUE.equals(request.canViewMembership()));
            // 新行的创建时刻即本次写入时刻；非空收回时间不得早于它。
            validateRevokeAt(revokeAt, now);
            relation.updateRevokeAt(revokeAt);
            CustomerUser saved = customerUsers.save(relation);
            audit.record(actor.id(), com.pandora.server.schema.AuditAction.CUSTOMER_USER_SET,
                    saved.getId(), AuditRelatedType.USER, userId, AuditSnapshot.empty(),
                    AuditSnapshots.customerUser(saved));
            List<Object[]> nameRows =
                    customerUsers.findActiveRowByCustomerIdAndUserId(customerId, userId, now());
            String name = nameRows.isEmpty() ? null : (String) nameRows.get(0)[1];
            return view(saved, name, now);
        } catch (RuntimeException ex) {
            audit.failure(failure, ex);
            throw ex;
        }
    }

    /**
     * 编辑已存在关系：四项 bool 整单替换，收回时间按三态（缺键保持、显式 NULL
     * 清空、非空设置）。不清 {@code disabled_at}，恢复授权必须走独立重授动作。
     */
    public CustomerDtos.CustomerUserView update(PermissionEvaluator.UserFact actor,
                                                long customerId, long userId,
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
            access.requireManagement(actor);
            customers.lockById(customerId).orElseThrow(BusinessException::notFound);

            // 客户行锁后的当前读：等待期间新建/重授并已提交的关系必须可见。
            CustomerUser relation = customerUsers.findByCustomerIdAndUserIdForUpdate(customerId,
                    userId).orElseThrow(BusinessException::notFound);
            Instant now = now();
            AuditSnapshot before = AuditSnapshots.customerUser(relation);
            if (request.hasRevokeAt()) {
                Instant requested = request.getRevokeAt() == null ? null
                        : request.getRevokeAt().truncatedTo(ChronoUnit.MILLIS);
                validateRevokeAt(requested, relation.getCreatedAt());
                relation.updateRevokeAt(requested);
            }
            relation.applyGrants(request.isCanViewContact(), request.isCanViewAddress(),
                    request.isCanViewNotes(), request.isCanViewMembership());
            CustomerUser saved = customerUsers.save(relation);
            audit.record(actor.id(), com.pandora.server.schema.AuditAction.CUSTOMER_USER_SET,
                    saved.getId(), AuditRelatedType.USER, userId, before,
                    AuditSnapshots.customerUser(saved));
            List<Object[]> nameRows =
                    customerUsers.findActiveRowByCustomerIdAndUserId(customerId, userId, now());
            String name = nameRows.isEmpty() ? null : (String) nameRows.get(0)[1];
            return view(saved, name, now);
        } catch (RuntimeException ex) {
            audit.failure(failure, ex);
            throw ex;
        }
    }

    /**
     * 显式重授仍存在的行：清除人工撤销并按本次四项 bool 与收回时间生效。
     * 收回时间三态同更新；现有收回时刻已过且本次未给未来值或 NULL 时 409，
     * 不能清掉撤销后立刻又到期。
     */
    public CustomerDtos.CustomerUserView regrant(PermissionEvaluator.UserFact actor,
                                                 long customerId, long userId,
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
            access.requireManagement(actor);
            customers.lockById(customerId).orElseThrow(BusinessException::notFound);
            Instant now = now();
            CustomerUser relation = customerUsers.findByCustomerIdAndUserIdForUpdate(customerId,
                    userId).orElseThrow(BusinessException::notFound);
            AuditSnapshot before = AuditSnapshots.customerUser(relation);
            // 缺键=保持原值；显式 NULL=清空；非空=设置。
            Instant requested = request.hasRevokeAt()
                    ? (request.getRevokeAt() == null ? null
                            : request.getRevokeAt().truncatedTo(ChronoUnit.MILLIS))
                    : relation.getRevokeAt();
            if (relation.getRevokeAt() != null && !relation.getRevokeAt().isAfter(now)
                    && requested != null && !requested.isAfter(now)) {
                // 现有收回时刻已过：必须显式给未来时间或 NULL（长期有效）；
                // 缺键保持原过期值或再给过去值都会立刻到期，拒绝。
                throw BusinessException.conflict();
            }
            validateRevokeAt(requested, relation.getCreatedAt());
            relation.regrant(actor.id(), request.isCanViewContact(), request.isCanViewAddress(),
                    request.isCanViewNotes(), request.isCanViewMembership());
            relation.updateRevokeAt(requested);
            CustomerUser saved = customerUsers.save(relation);
            audit.record(actor.id(), com.pandora.server.schema.AuditAction.CUSTOMER_USER_SET,
                    saved.getId(), AuditRelatedType.USER, userId, before,
                    AuditSnapshots.customerUser(saved));
            List<Object[]> nameRows =
                    customerUsers.findActiveRowByCustomerIdAndUserId(customerId, userId, now());
            String name = nameRows.isEmpty() ? null : (String) nameRows.get(0)[1];
            return view(saved, name, now);
        } catch (RuntimeException ex) {
            audit.failure(failure, ex);
            throw ex;
        }
    }

    /**
     * 人工撤销：只写首次 {@code disabled_at} 并保留行；已撤销、已到期或缺失幂等
     * 无操作，不调用任何物理删除。
     */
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

    /** 收回时间不得早于创建时刻；允许早于当前编辑时刻（保存即已到期）。
     *  created_at 落库精度为毫秒，比较前按毫秒截断，避免内存纳秒值造成误拒。 */
    private static void validateRevokeAt(Instant revokeAt, Instant createdAt) {
        if (revokeAt != null && createdAt != null
                && revokeAt.isBefore(createdAt.truncatedTo(ChronoUnit.MILLIS))) {
            throw BusinessException.invalid("revokeAt", "收回时间不得早于创建时间");
        }
    }

    private String name(CustomerUser relation) {
        List<Object[]> nameRows = customerUsers.findRowByCustomerIdAndUserId(
                relation.getCustomerId(), relation.getUserId());
        return nameRows.isEmpty() ? null : (String) nameRows.get(0)[1];
    }

    /** active 按请求时刻计算：到期即时失权；disabledAt 只用于维护名单区分人工撤销。 */
    private static CustomerDtos.CustomerUserView view(CustomerUser relation, String name,
                                                      Instant now) {
        return new CustomerDtos.CustomerUserView(relation.getId(), relation.getUserId(), name,
                relation.isCanViewContact(), relation.isCanViewAddress(),
                relation.isCanViewNotes(), relation.isCanViewMembership(),
                relation.getGrantedBy(), relation.isActiveAt(now),
                relation.getCreatedAt(), relation.getUpdatedAt(), relation.getRevokeAt(),
                relation.getDisabledAt());
    }
}
