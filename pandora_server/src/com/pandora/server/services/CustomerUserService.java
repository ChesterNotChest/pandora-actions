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
 * <p>创建与编辑与收回分离：创建只新建（有效同组合 409；同组合旧行已到期则在
 * 同一事务删除旧行再新建，不阻挡重新授权）；编辑只更新有效现存行（缺失或已
 * 到期统一 404，不插入、不恢复）；人工收回按组合窄删除现存关系（包含已到期
 * 待清理行），缺失幂等成功且不新增成功审计，审计失败与删除同事务回滚。
 * 收回时间三态：编辑缺键保持、显式 NULL 清空为长期有效、非空不得早于
 * {@code created_at}（可早于当前时刻，保存即已到期由查询即时失权）。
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
     * 授权名单：只返回当前有效关系，按 userId ASC、id ASC 稳定分页，
     * total 与集合使用相同 now；姓名一次批量 join 带出，不逐行回查。
     */
    @Transactional(readOnly = true)
    public PageResult<CustomerDtos.CustomerUserView> page(PermissionEvaluator.UserFact actor,
                                                          long customerId, int page, int size) {
        access.requireManagement(actor);
        Paging.requireValid(page, size);
        customers.findById(customerId).orElseThrow(BusinessException::notFound);
        Instant now = now();
        long total = customerUsers.countActiveAtByCustomerId(customerId, now);
        long offset = (long) page * size;
        if (offset >= total || com.pandora.server.services.shared.Paging.beyondIntOffset(offset)) {
            return new PageResult<>(List.of(), page, size, total, true);
        }
        List<Object[]> rows = customerUsers.findActiveRowsByCustomerId(customerId, now,
                PageRequest.of(page, size));
        return PageResult.of(rows.stream()
                .map(row -> view((CustomerUser) row[0], (String) row[1]))
                .toList(), page, size, total);
    }

    /**
     * 创建新关系：有效同组合重复创建 409；同组合旧行已到期尚未清理时，
     * 在同一锁定事务内删除旧行再新建（新 id、新创建时刻、本次操作者为 grantedBy），
     * 任一失败整单回滚。
     */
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

            // 客户行锁后的当前读：等待期间新建并已提交的关系必须可见。
            CustomerUser existing = customerUsers.findByCustomerIdAndUserIdForUpdate(customerId,
                    userId).orElse(null);
            if (existing != null) {
                if (existing.isActiveAt(now)) {
                    throw BusinessException.conflict();
                }
                // 已到期待清理的旧行：锁后同事务窄删除再新建，不等待清理任务。
                customerUsers.deleteExpiredById(existing.getId(), now);
            }
            Instant revokeAt = request.revokeAt() == null ? null
                    : request.revokeAt().truncatedTo(ChronoUnit.MILLIS);
            CustomerUser relation = CustomerUser.grant(customerId, userId, actor.id(),
                    Boolean.TRUE.equals(request.canViewContact()),
                    Boolean.TRUE.equals(request.canViewAddress()),
                    Boolean.TRUE.equals(request.canViewNotes()),
                    Boolean.TRUE.equals(request.canViewMembership()),
                    Boolean.TRUE.equals(request.canViewActivityParticipationCount()),
                    Boolean.TRUE.equals(request.canViewNoWinCount()));
            // 新行的创建时刻即本次写入时刻；非空收回时间不得早于它。
            validateRevokeAt(revokeAt, now);
            relation.updateRevokeAt(revokeAt);
            CustomerUser saved = customerUsers.save(relation);
            audit.record(actor.id(), com.pandora.server.schema.AuditAction.CUSTOMER_USER_SET,
                    saved.getId(), AuditRelatedType.USER, userId, AuditSnapshot.empty(),
                    AuditSnapshots.customerUser(saved));
            String name = userName(customerId, userId);
            return view(saved, name);
        } catch (RuntimeException ex) {
            audit.failure(failure, ex);
            throw ex;
        }
    }

    /**
     * 编辑有效现存关系：六项 bool 整单替换，收回时间按三态（缺键保持、显式 NULL
     * 清空、非空设置）。缺失或已到期统一 404，不插入、不恢复。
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

            // 客户行锁后的当前读：等待期间新建并已提交的关系必须可见。
            CustomerUser relation = customerUsers.findByCustomerIdAndUserIdForUpdate(customerId,
                    userId).orElseThrow(BusinessException::notFound);
            // 等待锁期间收回时间已到：按已到期统一 404，不得清空期限恢复授权。
            Instant now = now();
            if (!relation.isActiveAt(now)) {
                throw BusinessException.notFound();
            }
            AuditSnapshot before = AuditSnapshots.customerUser(relation);
            if (request.hasRevokeAt()) {
                Instant requested = request.getRevokeAt() == null ? null
                        : request.getRevokeAt().truncatedTo(ChronoUnit.MILLIS);
                validateRevokeAt(requested, relation.getCreatedAt());
                relation.updateRevokeAt(requested);
            }
            relation.applyGrants(request.isCanViewContact(), request.isCanViewAddress(),
                    request.isCanViewNotes(), request.isCanViewMembership(),
                    request.isCanViewActivityParticipationCount(),
                    request.isCanViewNoWinCount());
            CustomerUser saved = customerUsers.save(relation);
            audit.record(actor.id(), com.pandora.server.schema.AuditAction.CUSTOMER_USER_SET,
                    saved.getId(), AuditRelatedType.USER, userId, before,
                    AuditSnapshots.customerUser(saved));
            String name = userName(customerId, userId);
            return view(saved, name);
        } catch (RuntimeException ex) {
            audit.failure(failure, ex);
            throw ex;
        }
    }

    /**
     * 人工收回：按客户+人员组合物理删除现存关系，包含已到期待清理行。
     * 缺失幂等成功且不新增成功审计；删除成功提交前沿用人工收回审计，
     * 审计失败与删除同事务回滚。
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
            // 锁后当前读：收回先等待客户锁时，另一事务的新建若已提交，
            // 这里必须看到当前行并删除它，不得按旧快照直接幂等返回。
            CustomerUser relation = customerUsers.findByCustomerIdAndUserIdForUpdate(customerId,
                    userId).orElse(null);
            if (relation == null) {
                return;
            }
            AuditSnapshot before = AuditSnapshots.customerUser(relation);
            failure = AuditEvent.failure(actor.id(),
                    com.pandora.server.schema.AuditAction.CUSTOMER_USER_REMOVE,
                    AuditTargetType.CUSTOMER_USER, relation.getId(), AuditRelatedType.USER, userId,
                    before);
            customerUsers.deleteByCustomerIdAndUserId(customerId, userId);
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

    /** 关系行姓名回填：单条 join 查询，不做有效谓词过滤。 */
    private String userName(long customerId, long userId) {
        List<Object[]> nameRows = customerUsers.findRowByCustomerIdAndUserId(customerId, userId);
        return nameRows.isEmpty() ? null : (String) nameRows.get(0)[1];
    }

    private static CustomerDtos.CustomerUserView view(CustomerUser relation, String name) {
        return new CustomerDtos.CustomerUserView(relation.getId(), relation.getUserId(), name,
                relation.isCanViewContact(), relation.isCanViewAddress(),
                relation.isCanViewNotes(), relation.isCanViewMembership(),
                relation.isCanViewActivityParticipationCount(),
                relation.isCanViewNoWinCount(), relation.getGrantedBy(),
                relation.getCreatedAt(), relation.getUpdatedAt(), relation.getRevokeAt());
    }
}
