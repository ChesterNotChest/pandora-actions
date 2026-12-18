package com.pandora.server.services.CustomerTaskModule;

import com.pandora.server.repositories.CustomerRepository.CustomerRepository;
import com.pandora.server.repositories.CustomerTaskRepository.CustomerTaskRepository;
import com.pandora.server.repositories.CustomerUserRepository.CustomerUserRepository;
import com.pandora.server.repositories.TaskRepository.TaskRepository;
import com.pandora.server.requests.CustomerDtos;
import com.pandora.server.requests.CustomerUserGrantSnapshot;
import com.pandora.server.requests.PageResult;
import com.pandora.server.requests.TaskAccessSnapshot;
import com.pandora.server.schema.AuditAction;
import com.pandora.server.schema.AuditRelatedType;
import com.pandora.server.schema.AuditTargetType;
import com.pandora.server.schema.Customer;
import com.pandora.server.schema.CustomerTask;
import com.pandora.server.services.AdminAuditLogModule.AdminAuditRecorder;
import com.pandora.server.services.AdminAuditLogModule.AuditEvent;
import com.pandora.server.services.AdminAuditLogModule.AuditSnapshot;
import com.pandora.server.services.CustomerModule.CustomerOperations;
import com.pandora.server.services.TaskModule.TaskPermission;
import com.pandora.server.services.TaskModule.TaskWriteDepartmentLock;
import com.pandora.server.services.UserModule.UserLifecycleLockPort;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.services.shared.Paging;
import org.springframework.data.domain.PageRequest;
import org.springframework.stereotype.Component;

import java.time.Clock;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.Collections;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.function.Function;
import java.util.stream.Collectors;

/**
 * 任务—客户连接的双侧资格与事务内关系事实。
 *
 * <p>读取路径先判任务资格，再以本人有效 {@code customer_user} 与有效
 * {@code customer_task} 的交集分页；任务审核、创始人客户 mng 都不扩大客户范围。
 *
 * <p>写入路径按「用户 → 部门 → 任务 → 客户」取得锁，锁后重新读取任务当前事实与
 * 本人有效授权，再以当前读定位唯一关系行。绑定/解绑不调用任务编辑、审核重开或
 * 版本记录，也不发通知。
 */
@Component
public class CustomerTaskOperations {

    private final TaskRepository tasks;
    private final TaskPermission taskPermission;
    private final TaskWriteDepartmentLock writeLock;
    private final UserLifecycleLockPort userLifecycleLock;
    private final CustomerRepository customers;
    private final CustomerUserRepository customerUsers;
    private final CustomerTaskRepository customerTasks;
    private final CustomerOperations projection;
    private final AdminAuditRecorder audit;
    private final Clock clock;

    public CustomerTaskOperations(TaskRepository tasks,
                                  TaskPermission taskPermission,
                                  TaskWriteDepartmentLock writeLock,
                                  UserLifecycleLockPort userLifecycleLock,
                                  CustomerRepository customers,
                                  CustomerUserRepository customerUsers,
                                  CustomerTaskRepository customerTasks,
                                  CustomerOperations projection,
                                  AdminAuditRecorder audit,
                                  Clock clock) {
        this.tasks = tasks;
        this.taskPermission = taskPermission;
        this.writeLock = writeLock;
        this.userLifecycleLock = userLifecycleLock;
        this.customers = customers;
        this.customerUsers = customerUsers;
        this.customerTasks = customerTasks;
        this.projection = projection;
        this.audit = audit;
        this.clock = clock;
    }

    /** 任务候选：当前 task edit 之后，只列本人有效 customer_user 关系内的客户。 */
    public PageResult<CustomerDtos.Summary> candidates(long actorId, long taskId,
                                                       String keyword, int page, int size) {
        requireTaskEdit(actorId, taskId);
        Paging.requireValid(page, size);
        String pattern = CustomerOperations.likePattern(keyword);
        // 集合读取入口取一次 now：count 与分页同源，授权中途到期不会半数失配。
        Instant now = now();
        long total = customers.countAuthorizedCandidates(pattern, actorId, now);
        long offset = (long) page * size;
        if (offset >= total || com.pandora.server.services.shared.Paging.beyondIntOffset(offset)) {
            return new PageResult<>(List.of(), page, size, total, true);
        }
        List<Customer> rows = customers.findAuthorizedCandidates(pattern, actorId, now, PageRequest.of(page, size));
        return PageResult.of(rows.stream()
                .map(customer -> new CustomerDtos.Summary(customer.getId(), customer.getName(),
                        customer.getCustomerType()))
                .toList(), page, size, total);
    }

    /**
     * 创建任务前候选：不要求 taskId，只以操作者本人有效 {@code customer_user} 为入口。
     *
     * <p>创始人/管理员也传本人标识，绝不把 {@code visibleUserId} 设为 null 走全量目录；
     * 无创建资格时在分页与客户查询之前拒绝，避免泄露候选名称或总数。
     */
    public PageResult<CustomerDtos.Summary> creationCandidates(long actorId, String keyword,
                                                                int page, int size) {
        if (!taskPermission.canCreate(actorId)) {
            throw BusinessException.forbidden();
        }
        Paging.requireValid(page, size);
        String pattern = CustomerOperations.likePattern(keyword);
        // 集合读取入口取一次 now：count 与分页同源，授权中途到期不会半数失配。
        Instant now = now();
        long total = customers.countAuthorizedCandidates(pattern, actorId, now);
        long offset = (long) page * size;
        if (offset >= total || com.pandora.server.services.shared.Paging.beyondIntOffset(offset)) {
            return new PageResult<>(List.of(), page, size, total, true);
        }
        List<Customer> rows = customers.findAuthorizedCandidates(pattern, actorId, now, PageRequest.of(page, size));
        return PageResult.of(rows.stream()
                .map(customer -> new CustomerDtos.Summary(customer.getId(), customer.getName(),
                        customer.getCustomerType()))
                .toList(), page, size, total);
    }

    /**
     * 创建事务的锁前批量预检：正常化/去重后一次读取本人有效授权。
     *
     * <p>只证明“此刻”全部有效；创建写入前仍按任务锁和客户锁后的当前事实复核。
     * 任一客户缺失或无权都统一为 {@code VALIDATION_FAILED(customerIds)}。
     */
    public List<Long> requireCreationCandidates(long actorId, List<Long> customerIds) {
        List<Long> normalized = normalizeCustomerIds(customerIds);
        if (normalized.isEmpty()) {
            return normalized;
        }
        Set<Long> granted = customerUsers.findActiveGrantSnapshots(actorId, normalized, now())
                .stream()
                .map(CustomerUserGrantSnapshot::customerId)
                .collect(Collectors.toSet());
        if (!granted.containsAll(normalized)) {
            throw BusinessException.invalid("customerIds", "所选客户不存在或已失去授权");
        }
        return normalized;
    }

    /**
     * 创建任务内的客户关系写入：任务保存后按「任务 → 客户」锁序复核并写唯一关系。
     *
     * <p>调用方已在同一创建事务中取得用户与部门锁。客户行按 id 升序加锁，关系按
     * 首次出现顺序写入；任务 edit 复核失败保持既有 403/409，只有客户缺失或授权
     * 失效才映射到 {@code customerIds} 字段错误。
     */
    public void bindForNewTask(long actorId, long taskId, List<Long> customerIds) {
        List<Long> normalized = normalizeCustomerIds(customerIds);
        if (normalized.isEmpty()) {
            return;
        }
        TaskAccessSnapshot snapshot = tasks.findAccessSnapshotById(taskId)
                .orElseThrow(BusinessException::notFound);
        requireTaskEdit(actorId, snapshot);

        writeLock.lockTaskForWrite(taskId);
        TaskAccessSnapshot locked = tasks.findAccessSnapshotByIdForUpdate(taskId)
                .orElseThrow(BusinessException::notFound);
        requireTaskEdit(actorId, locked);

        List<Long> lockOrder = new ArrayList<>(normalized);
        Collections.sort(lockOrder);
        for (long customerId : lockOrder) {
            customers.lockById(customerId).orElseThrow(() -> BusinessException.invalid(
                    "customerIds", "所选客户不存在或已失效"));
        }

        Instant now = clock.instant().truncatedTo(ChronoUnit.MILLIS);
        for (long customerId : normalized) {
            customerUsers.findActiveGrantSnapshotForUpdate(customerId, actorId, now)
                    .orElseThrow(() -> BusinessException.invalid(
                            "customerIds", "所选客户已失去授权"));
            CustomerTask relation = customerTasks.findByCustomerIdAndTaskIdForUpdate(
                    customerId, taskId).orElse(null);
            AuditSnapshot before = snapshot(relation);
            relation = upsertRelation(actorId, taskId, customerId, true, now, relation);
            audit.record(actorId, AuditAction.CUSTOMER_TASK_BIND, AuditTargetType.CUSTOMER,
                    customerId, AuditRelatedType.TASK, taskId, before, snapshot(relation));
        }
    }

    /**
     * 任务内客户集合：当前 task view，再取有效任务关系与本人有效客户授权的交集。
     * 先过滤再分页/count，按客户名称 ASC、客户 id ASC。
     */
    public PageResult<Map<String, Object>> customers(long actorId, long taskId,
                                                     int page, int size) {
        requireTaskView(actorId, taskId);
        Paging.requireValid(page, size);
        // count、分页与批量授权投影共用同一 now：授权中途到期也不会出现
        // 集合/total/投影三方不一致或 requireGrant 失配。
        Instant now = now();
        long total = customers.countTaskCustomers(taskId, actorId, now);
        long offset = (long) page * size;
        if (offset >= total || com.pandora.server.services.shared.Paging.beyondIntOffset(offset)) {
            return new PageResult<>(List.of(), page, size, total, true);
        }
        List<Customer> rows = customers.findTaskCustomers(taskId, actorId, now, PageRequest.of(page, size));
        if (rows.isEmpty()) {
            return PageResult.of(List.of(), page, size, total);
        }
        List<Long> customerIds = rows.stream().map(Customer::getId).toList();
        Map<Long, CustomerUserGrantSnapshot> grants = customerUsers
                .findActiveGrantSnapshots(actorId, customerIds, now).stream()
                .collect(Collectors.toMap(CustomerUserGrantSnapshot::customerId,
                        Function.identity()));
        List<Map<String, Object>> items = rows.stream()
                .map(customer -> projection.project(customer,
                        requireGrant(grants, customer.getId())))
                .toList();
        return PageResult.of(items, page, size, total);
    }

    public void bind(long actorId, long taskId, long customerId) {
        writeRelationship(actorId, taskId, customerId, true);
    }

    public void unbind(long actorId, long taskId, long customerId) {
        writeRelationship(actorId, taskId, customerId, false);
    }

    private void writeRelationship(long actorId, long taskId, long customerId, boolean bind) {
        AuditAction action = bind ? AuditAction.CUSTOMER_TASK_BIND
                : AuditAction.CUSTOMER_TASK_UNBIND;
        // 目标/关联类型与标识必须成对：标识不可用时不能保留类型或伪造 0/负数。
        AuditRelatedType relatedType = taskId > 0 ? AuditRelatedType.TASK : null;
        AuditEvent failure = AuditEvent.failure(actorId, action, AuditTargetType.CUSTOMER,
                customerId > 0 ? customerId : null, relatedType,
                relatedType == null ? null : taskId, AuditSnapshot.empty());
        try {
            if (taskId <= 0) {
                throw BusinessException.invalid("taskId", "任务标识无效");
            }
            if (customerId <= 0) {
                throw BusinessException.invalid("customerId", "客户标识无效");
            }

            // 锁前只做资格预检：任务用标量快照，授权用标量当前投影，都不进实体缓存。
            TaskAccessSnapshot snapshot = tasks.findAccessSnapshotById(taskId)
                    .orElseThrow(BusinessException::notFound);
            requireTaskEdit(actorId, snapshot);
            customerUsers.findActiveGrantSnapshot(customerId, actorId, now())
                    .orElseThrow(BusinessException::forbidden);

            // 固定锁序：相关用户 → 部门 → 任务 → 客户。
            var prepared = writeLock.prepareTaskWrite(taskId, List.of(actorId));
            writeLock.lockTaskForWrite(taskId);
            TaskAccessSnapshot locked = tasks.findAccessSnapshotByIdForUpdate(taskId)
                    .orElseThrow(BusinessException::notFound);
            writeLock.requireCurrentLocked(prepared, locked);
            requireTaskEdit(actorId, locked);
            customers.lockById(customerId).orElseThrow(BusinessException::notFound);

            // 锁后当前读：撤销先提交时这里读不到有效授权，不能再凭锁前快照写入。
            customerUsers.findActiveGrantSnapshotForUpdate(customerId, actorId, now())
                    .orElseThrow(BusinessException::forbidden);
            CustomerTask relation = customerTasks.findByCustomerIdAndTaskIdForUpdate(customerId,
                    taskId).orElse(null);
            AuditSnapshot before = snapshot(relation);
            failure = failure.withBefore(before);

            Instant now = clock.instant().truncatedTo(ChronoUnit.MILLIS);
            relation = upsertRelation(actorId, taskId, customerId, bind, now, relation);

            audit.record(actorId, action, AuditTargetType.CUSTOMER, customerId,
                    AuditRelatedType.TASK, taskId, before, snapshot(relation));
        } catch (RuntimeException ex) {
            audit.failure(failure, ex);
            throw ex;
        }
    }

    /**
     * 锁后的唯一关系写入；详情绑定与创建绑定共用，不复制关系/审计语义。
     *
     * <p>调用方已按固定锁序取得任务与客户行锁，并完成当前授权复核。
     */
    private CustomerTask upsertRelation(long actorId, long taskId, long customerId, boolean bind,
                                        Instant now, CustomerTask relation) {
        if (bind) {
            if (relation == null) {
                relation = customerTasks.save(new CustomerTask(customerId, taskId, actorId, now));
            } else if (!relation.isActive()) {
                relation.rebind(actorId, now);
                relation = customerTasks.save(relation);
            }
            // 有效行 PUT 幂等：不改 bound_by/bound_at，也不制造第二条关系。
        } else if (relation != null && relation.isActive()) {
            relation.disable(now);
            relation = customerTasks.save(relation);
        }
        return relation;
    }

    private static List<Long> normalizeCustomerIds(List<Long> customerIds) {
        if (customerIds == null || customerIds.isEmpty()) {
            return List.of();
        }
        LinkedHashSet<Long> unique = new LinkedHashSet<>();
        for (Long customerId : customerIds) {
            if (customerId == null || customerId <= 0) {
                throw BusinessException.invalid("customerIds", "客户标识必须为正整数");
            }
            unique.add(customerId);
        }
        return List.copyOf(unique);
    }

    private void requireTaskEdit(long actorId, long taskId) {
        requireTaskEdit(actorId, tasks.findAccessSnapshotById(taskId)
                .orElseThrow(BusinessException::notFound));
    }

    private void requireTaskEdit(long actorId, TaskAccessSnapshot snapshot) {
        if (!taskPermission.isCurrentResponsible(actorId, snapshot.departmentId(),
                snapshot.responsibleUserId())) {
            throw BusinessException.forbidden();
        }
        if (!taskPermission.canEdit(actorId, snapshot.departmentId(),
                snapshot.responsibleUserId(), snapshot.status())) {
            throw BusinessException.conflict();
        }
    }

    private void requireTaskView(long actorId, long taskId) {
        TaskAccessSnapshot snapshot = tasks.findAccessSnapshotById(taskId)
                .orElseThrow(BusinessException::notFound);
        if (!taskPermission.canView(actorId, taskId, snapshot.departmentId(),
                snapshot.responsibleUserId())) {
            throw BusinessException.forbidden();
        }
    }

    private static CustomerUserGrantSnapshot requireGrant(
            Map<Long, CustomerUserGrantSnapshot> grants, long customerId) {
        CustomerUserGrantSnapshot grant = grants.get(customerId);
        if (grant == null) {
            throw new IllegalStateException("任务客户集合与本人授权集合不一致");
        }
        return grant;
    }

    /** 审计只写关系标识与有效状态，不写客户名称、资料或任务正文。 */
    private static AuditSnapshot snapshot(CustomerTask relation) {
        if (relation == null) {
            return AuditSnapshot.empty();
        }
        return AuditSnapshot.empty()
                .put("relationId", relation.getId())
                .put("customerId", relation.getCustomerId())
                .put("taskId", relation.getTaskId())
                .put("boundBy", relation.getBoundBy())
                .put("active", relation.isActive());
    }

    /** 服务层统一取一次毫秒时刻，供共用有效谓词使用。 */
    private Instant now() {
        return clock.instant().truncatedTo(ChronoUnit.MILLIS);
    }
}
