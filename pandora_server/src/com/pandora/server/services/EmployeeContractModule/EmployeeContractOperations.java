package com.pandora.server.services.EmployeeContractModule;

import com.pandora.server.repositories.EmployeeContractRepository.EmployeeContractRepository;
import com.pandora.server.services.shared.Paging;
import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.requests.EmployeeContractDtos;
import com.pandora.server.schema.AuditAction;
import com.pandora.server.schema.AccountStatus;
import com.pandora.server.schema.EmployeeContract;
import com.pandora.server.schema.User;
import com.pandora.server.services.AdminAuditLogModule.AdminAuditRecorder;
import com.pandora.server.services.AdminAuditLogModule.AuditSnapshot;
import com.pandora.server.services.AdminAuditLogModule.AuditSnapshots;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import com.pandora.server.services.UserModule.UserLifecycleLockPort;
import com.pandora.server.services.shared.BusinessDate;
import com.pandora.server.services.shared.BusinessException;
import org.springframework.data.domain.PageRequest;
import org.springframework.stereotype.Component;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;

/**
 * 劳动合同的记录、区间互斥、默认合同与到期提醒。
 *
 * <p>不开启事务：事务与管理员资格在根 Service。创建/停用先持目标用户行锁，
 * 锁后复核用户与未停用合同，再写事实；状态始终由
 * {@link EmployeeContractStatus} 按业务自然日派生。
 */
@Component
public class EmployeeContractOperations {

    private final EmployeeContractRepository contracts;
    private final UserRepository users;
    private final UserLifecycleLockPort userLocks;
    private final BusinessDate businessDate;
    private final EmployeeContractAttachments attachments;
    private final AdminAuditRecorder audit;
    private final Clock clock;

    public EmployeeContractOperations(EmployeeContractRepository contracts,
                                      UserRepository users,
                                      UserLifecycleLockPort userLocks,
                                      BusinessDate businessDate,
                                      EmployeeContractAttachments attachments,
                                      AdminAuditRecorder audit,
                                      Clock clock) {
        this.contracts = contracts;
        this.users = users;
        this.userLocks = userLocks;
        this.businessDate = businessDate;
        this.attachments = attachments;
        this.audit = audit;
        this.clock = clock;
    }

    public EmployeeContractDtos.Page page(long userId, int page, int size) {
        requireUser(userId);
        int safePage = Math.max(page, 0);
        int safeSize = Math.min(Math.max(size, 1), 100);
        Paging.requireSafeOffset(safePage, safeSize);
        LocalDate today = businessDate.today();
        long total = contracts.countByUserId(userId);
        List<EmployeeContract> pageItems = contracts.findByUserIdOrderByStartsOnDescIdDesc(
                userId, PageRequest.of(safePage, safeSize));
        List<EmployeeContractDtos.Item> items = pageItems.stream()
                .map(contract -> item(contract, today))
                .toList();
        return new EmployeeContractDtos.Page(items, safePage, safeSize, total,
                defaultContractId(userId, today), today);
    }

    public EmployeeContractDtos.Item detail(long userId, long contractId) {
        requireUser(userId);
        EmployeeContract contract = contracts.findByIdAndUserId(contractId, userId)
                .orElseThrow(() -> BusinessException.notFound());
        return item(contract, businessDate.today());
    }

    public EmployeeContract create(UserFact actor, long userId,
                                   EmployeeContractDtos.CreateRequest request) {
        BigDecimal salary = validateCreateRequest(request, "");
        EmployeeContractAttachments.Uploaded uploaded = attachments.verify(
                request.uploadReceipt(), actor.id(), userId);

        userLocks.lock(userId);
        users.findById(userId).orElseThrow(() -> BusinessException.notFound());
        attachments.requireObjectMatches(uploaded);

        // 同对象重试优先于期间互斥：已提交事实原样返回，改字段冲突。
        List<EmployeeContract> sameObject = contracts.findByAttachmentObjectKey(uploaded.objectKey());
        if (!sameObject.isEmpty()) {
            EmployeeContract first = sameObject.get(0);
            if (sameFacts(first, request, salary)) {
                return first;
            }
            throw BusinessException.conflict();
        }

        LocalDate startsOn = request.startsOn();
        LocalDate endsOn = request.endsOn();
        for (EmployeeContract existing : contracts.findByUserIdAndDisabledAtIsNull(userId)) {
            if (overlaps(existing.getStartsOn(), existing.getEndsOn(), startsOn, endsOn)) {
                throw BusinessException.conflict();
            }
        }
        EmployeeContract contract = contracts.save(new EmployeeContract(userId, uploaded.objectKey(),
                request.contractNo().trim(), request.termType(), request.signedOn(), startsOn, endsOn,
                salary));
        audit.record(actor.id(), AuditAction.EMPLOYEE_CONTRACT_CREATE,
                com.pandora.server.schema.AuditTargetType.EMPLOYEE_CONTRACT, contract.getId(),
                null, null, AuditSnapshot.empty(), AuditSnapshots.employeeContract(contract));
        return contract;
    }

    /**
     * 管理员新增员工时在同一事务内写入首份合同；对象已在锁内由调用方复核，
     * 不再读取 OSS，不重复锁定既有目标用户。
     */
    public EmployeeContract createForNewUser(UserFact actor, long userId,
                                             EmployeeContractDtos.CreateRequest request,
                                             EmployeeContractAttachments.Uploaded uploaded) {
        BigDecimal salary = validateCreateRequest(request, "");
        requireUser(userId);
        if (!contracts.findByAttachmentObjectKey(uploaded.objectKey()).isEmpty()) {
            throw BusinessException.conflict();
        }
        LocalDate startsOn = request.startsOn();
        LocalDate endsOn = request.endsOn();
        for (EmployeeContract existing : contracts.findByUserIdAndDisabledAtIsNull(userId)) {
            if (overlaps(existing.getStartsOn(), existing.getEndsOn(), startsOn, endsOn)) {
                throw BusinessException.conflict();
            }
        }
        EmployeeContract contract = contracts.save(new EmployeeContract(userId, uploaded.objectKey(),
                request.contractNo().trim(), request.termType(), request.signedOn(), startsOn, endsOn,
                salary));
        audit.record(actor.id(), AuditAction.EMPLOYEE_CONTRACT_CREATE,
                com.pandora.server.schema.AuditTargetType.EMPLOYEE_CONTRACT, contract.getId(),
                null, null, AuditSnapshot.empty(), AuditSnapshots.employeeContract(contract));
        return contract;
    }

    public EmployeeContract disable(UserFact actor, long userId, long contractId) {
        requireUser(userId);
        userLocks.lock(userId);
        EmployeeContract contract = contracts.findByIdAndUserId(contractId, userId)
                .orElseThrow(() -> BusinessException.notFound());
        if (contract.getDisabledAt() == null) {
            contract.disable(clock.instant());
            contract = contracts.save(contract);
            audit.record(actor.id(), AuditAction.EMPLOYEE_CONTRACT_DISABLE,
                    com.pandora.server.schema.AuditTargetType.EMPLOYEE_CONTRACT, contract.getId(),
                    null, null, AuditSnapshot.empty(), AuditSnapshots.employeeContract(contract));
        }
        return contract;
    }

    public EmployeeContractDtos.ReminderResponse reminders(List<Long> userIds) {
        List<Long> unique = dedupe(userIds);
        LocalDate today = businessDate.today();
        if (unique.isEmpty()) {
            return new EmployeeContractDtos.ReminderResponse(today, List.of());
        }
        Set<Long> activeIds = users.findByIdInAndStatus(unique, AccountStatus.ENABLED).stream()
                .map(User::getId).collect(java.util.stream.Collectors.toSet());
        List<Long> eligible = unique.stream().filter(activeIds::contains).toList();
        if (eligible.isEmpty()) {
            return new EmployeeContractDtos.ReminderResponse(today, List.of());
        }
        List<EmployeeContract> rows = contracts.findByUserIdIn(eligible);
        Map<Long, List<EmployeeContract>> byUser = new LinkedHashMap<>();
        for (EmployeeContract row : rows) {
            byUser.computeIfAbsent(row.getUserId(), key -> new ArrayList<>()).add(row);
        }
        List<EmployeeContractDtos.ReminderItem> items = new ArrayList<>();
        for (Long userId : eligible) {
            var result = EmployeeContractReminderClassifier.classify(byUser.getOrDefault(userId, List.of()), today);
            if (result != null) {
                items.add(new EmployeeContractDtos.ReminderItem(userId, result.kind(), result.contractId(), result.daysRemaining()));
            }
        }
        return new EmployeeContractDtos.ReminderResponse(today, items);
    }

    /** 详情/下载的归属核验：合同必须属于该员工。 */
    public EmployeeContract requireOwned(long contractId, long userId) {
        return contracts.findByIdAndUserId(contractId, userId)
                .orElseThrow(() -> BusinessException.notFound());
    }

    /** 上传入口的资格与目标复核，供 Service 在事务外调用。 */
    public void requireTargetUser(long userId) {
        requireUser(userId);
    }

    private void requireUser(long userId) {
        users.findById(userId).orElseThrow(() -> BusinessException.notFound());
    }

    /** 校验合同创建字段并返回规范化两位小数月薪；fieldPrefix 用于首份合同的 contract. 定位。 */
    public static BigDecimal validateCreateRequest(EmployeeContractDtos.CreateRequest request,
                                                   String fieldPrefix) {
        String prefix = fieldPrefix == null ? "" : fieldPrefix;
        String bodyField = prefix.isEmpty() ? "body" : "contract";
        if (request == null) {
            throw BusinessException.invalid(bodyField, prefix.isEmpty() ? "请求体不能为空" : "首份劳动合同不能为空");
        }
        String no = request.contractNo() == null ? "" : request.contractNo().trim();
        if (no.isEmpty()) {
            throw BusinessException.invalid(prefix + "contractNo", "合同编号不能为空");
        }
        if (no.codePointCount(0, no.length()) > 64) {
            throw BusinessException.invalid(prefix + "contractNo", "合同编号最多 64 个字符");
        }
        if (request.signedOn() == null || request.startsOn() == null) {
            throw BusinessException.invalid(prefix + "signedOn", "签订与开始日期不能为空");
        }
        String term = request.termType();
        if (!"FIXED".equals(term) && !"INDEFINITE".equals(term)) {
            throw BusinessException.invalid(prefix + "termType", "期限只能是 FIXED 或 INDEFINITE");
        }
        if ("FIXED".equals(term)) {
            if (request.endsOn() == null) {
                throw BusinessException.invalid(prefix + "endsOn", "固定期限必须填写结束日期");
            }
            if (request.endsOn().isBefore(request.startsOn())) {
                throw BusinessException.invalid(prefix + "endsOn", "结束日期不能早于开始日期");
            }
        } else if (request.endsOn() != null) {
            throw BusinessException.invalid(prefix + "endsOn", "无固定期限不能填写结束日期");
        }
        return normalizeSalary(request.salary(), prefix + "salary");
    }

    public static BigDecimal normalizeSalary(String raw, String field) {
        if (raw == null || raw.isBlank()
                || !raw.matches("^(0|[1-9][0-9]{0,15})(\\.[0-9]{1,2})?$")) {
            throw BusinessException.invalid(field, "月薪必须大于 0，最多 16 位整数和 2 位小数");
        }
        try {
            BigDecimal value = new BigDecimal(raw).setScale(2, RoundingMode.UNNECESSARY);
            if (value.signum() <= 0) {
                throw BusinessException.invalid(field, "月薪必须大于 0，最多 16 位整数和 2 位小数");
            }
            return value;
        } catch (ArithmeticException | NumberFormatException ex) {
            throw BusinessException.invalid(field, "月薪必须大于 0，最多 16 位整数和 2 位小数");
        }
    }

    private static boolean overlaps(LocalDate oldStart, LocalDate oldEnd,
                                    LocalDate newStart, LocalDate newEnd) {
        boolean newEndAfterOldStart = newEnd == null || !oldStart.isAfter(newEnd);
        boolean oldEndAfterNewStart = oldEnd == null || !newStart.isAfter(oldEnd);
        return newEndAfterOldStart && oldEndAfterNewStart;
    }

    private static boolean sameFacts(EmployeeContract existing,
                                     EmployeeContractDtos.CreateRequest request,
                                     BigDecimal salary) {
        return existing.getContractNo().equals(request.contractNo().trim())
                && existing.getTermType().equals(request.termType())
                && existing.getSignedOn().equals(request.signedOn())
                && existing.getStartsOn().equals(request.startsOn())
                && java.util.Objects.equals(existing.getEndsOn(), request.endsOn())
                && existing.getSalary().compareTo(salary) == 0;
    }

    private EmployeeContractDtos.Item item(EmployeeContract contract, LocalDate today) {
        EmployeeContractStatus.Status status = EmployeeContractStatus.of(contract.getDisabledAt(),
                contract.getStartsOn(), contract.getEndsOn(), today);
        return new EmployeeContractDtos.Item(
                contract.getId(), contract.getUserId(), contract.getContractNo(),
                contract.getTermType(), contract.getSignedOn(), contract.getStartsOn(),
                contract.getEndsOn(),
                contract.getSalary().setScale(2, RoundingMode.UNNECESSARY).toPlainString(),
                status.name(),
                EmployeeContractStatus.daysUntilExpiry(contract.getDisabledAt(),
                        contract.getStartsOn(), contract.getEndsOn(), today),
                EmployeeContractStatus.safePdfFileName(contract.getContractNo()),
                "/api/users/" + contract.getUserId() + "/employee-contracts/"
                        + contract.getId() + "/attachment",
                contract.getDisabledAt());
    }

    /**
     * 全局默认合同：生效中优先；否则最早未停用的未生效；否则最近历史；空表为 null。
     */
    private Long defaultContractId(long userId, LocalDate today) {
        List<EmployeeContract> all = contracts.findByUserIdOrderByStartsOnDescIdDesc(userId);
        EmployeeContract active = null;
        EmployeeContract pending = null;
        for (EmployeeContract contract : all) {
            if (contract.getDisabledAt() != null) {
                continue;
            }
            EmployeeContractStatus.Status status = EmployeeContractStatus.of(contract.getDisabledAt(),
                    contract.getStartsOn(), contract.getEndsOn(), today);
            if (status == EmployeeContractStatus.Status.ACTIVE) {
                if (active == null
                        || contract.getStartsOn().isBefore(active.getStartsOn())
                        || (contract.getStartsOn().equals(active.getStartsOn())
                        && contract.getId() < active.getId())) {
                    active = contract;
                }
            } else if (status == EmployeeContractStatus.Status.PENDING) {
                if (pending == null
                        || contract.getStartsOn().isBefore(pending.getStartsOn())
                        || (contract.getStartsOn().equals(pending.getStartsOn())
                        && contract.getId() < pending.getId())) {
                    pending = contract;
                }
            }
        }
        if (active != null) {
            return active.getId();
        }
        if (pending != null) {
            return pending.getId();
        }
        return all.isEmpty() ? null : all.get(0).getId();
    }

    /** 提醒用的当前合同：未停用、生效中优先，取开始最早、id 最小。 */
    private static EmployeeContract currentContract(List<EmployeeContract> rows, LocalDate today) {
        return rows.stream()
                .filter(row -> EmployeeContractStatus.of(row.getDisabledAt(), row.getStartsOn(),
                        row.getEndsOn(), today) == EmployeeContractStatus.Status.ACTIVE)
                .min(Comparator.comparing(EmployeeContract::getStartsOn)
                        .thenComparing(EmployeeContract::getId))
                .orElse(null);
    }

    private static List<Long> dedupe(List<Long> userIds) {
        if (userIds == null) {
            return List.of();
        }
        Set<Long> unique = new LinkedHashSet<>();
        for (Long id : userIds) {
            if (id != null && id > 0) {
                unique.add(id);
            }
            if (unique.size() >= 100) {
                break;
            }
        }
        return List.copyOf(unique);
    }
}
