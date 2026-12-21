package com.pandora.server.services;

import com.pandora.server.repositories.CustomerRepository.CustomerRepository;
import com.pandora.server.requests.CustomerImportDtos.*;
import com.pandora.server.schema.AuditAction;
import com.pandora.server.schema.Customer;
import com.pandora.server.schema.CustomerType;
import com.pandora.server.services.AdminAuditLogModule.AdminAuditRecorder;
import com.pandora.server.services.AdminAuditLogModule.AuditEvent;
import com.pandora.server.services.AdminAuditLogModule.AuditSnapshot;
import com.pandora.server.services.CustomerModule.CustomerOperations;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import com.pandora.server.services.shared.BusinessException;
import jakarta.persistence.EntityManager;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.EnumMap;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Objects;

@Service
public class CustomerImportService {
    private static final Comparator<LocalDate> DATES = Comparator.nullsFirst(Comparator.naturalOrder());
    private static final Comparator<Instant> INSTANTS = Comparator.nullsFirst(Comparator.naturalOrder());
    private static final Instant FIRST_TIMESTAMP = Instant.parse("1000-01-01T00:00:00Z");
    private static final Instant LAST_TIMESTAMP = Instant.parse("9999-12-31T23:59:59.999Z");
    private final CustomerRepository customers;
    private final AdminAuditRecorder audit;
    private final EntityManager entityManager;

    public CustomerImportService(CustomerRepository customers,
                                 AdminAuditRecorder audit, EntityManager entityManager) {
        this.customers = customers;
        this.audit = audit;
        this.entityManager = entityManager;
    }

    @Transactional(readOnly = true)
    public CustomerImportPreview preview(UserFact actor, CustomerImportRequest request) {
        if (!PermissionEvaluator.canEnterAdmin(actor.role())) throw BusinessException.forbidden();
        var results = new ArrayList<CustomerImportPreviewRow>();
        var counts = new EnumMap<ImportStatus, Integer>(ImportStatus.class);
        var names = new HashSet<String>();
        for (CustomerImportRow row : rows(request)) {
            CustomerImportPreviewRow result;
            try {
                Input input = input(row);
                if (!names.add(input.name())) throw BusinessException.invalid("name", "同名行需先在草稿中归并");
                result = assess(row.row(), input, customers.findImportMatches(input.name()));
            } catch (BusinessException failure) {
                result = new CustomerImportPreviewRow(row.row(), ImportStatus.CONFLICT, null, null, failure.fields());
            }
            results.add(result);
            counts.merge(result.status(), 1, Integer::sum);
        }
        return new CustomerImportPreview(results, new CustomerImportPreviewSummary(
                counts.getOrDefault(ImportStatus.CREATE, 0), counts.getOrDefault(ImportStatus.UPDATE, 0),
                counts.getOrDefault(ImportStatus.SKIP, 0), counts.getOrDefault(ImportStatus.CONFLICT, 0)));
    }

    @Transactional
    public CustomerImportResult commit(UserFact actor, CustomerImportRequest request) {
        var failure = AuditEvent.failure(actor.id(), AuditAction.CUSTOMER_IMPORT, null, AuditSnapshot.empty());
        try {
            if (!PermissionEvaluator.canEnterAdmin(actor.role())) throw BusinessException.forbidden();
            var inputs = new ArrayList<Work>();
            var names = new HashSet<String>();
            for (CustomerImportRow row : rows(request)) {
                try {
                    Input input = input(row);
                    if (!names.add(input.name())) throw BusinessException.invalid("name", "同名行需先在草稿中归并");
                    inputs.add(new Work(row, input));
                } catch (BusinessException invalid) {
                    throw rowFailure(row.row(), "VALIDATION_FAILED", 400, invalid.fields());
                }
            }
            inputs.sort(Comparator.comparing(work -> work.input().name()));
            var skipped = new ArrayList<CustomerImportSkippedRow>();
            int created = 0;
            int updated = 0;
            for (Work work : inputs) {
                CustomerImportRow row = work.row();
                Input input = work.input();
                List<Customer> matches = customers.lockImportMatches(input.name());
                Customer existing = matches.size() == 1 ? matches.get(0) : null;
                if (!Objects.equals(row.expectedCustomerId(), existing == null ? null : existing.getId())
                        || !Objects.equals(row.expectedCustomerUpdatedAt(), existing == null
                        ? null : millis(existing.getUpdatedAt()))) {
                    throw rowFailure(row.row(), "IMPORT_PREVIEW_STALE", 409,
                            Map.of("name", "预览目标已变化，请重新预览"));
                }
                var result = assess(row.row(), input, matches);
                if (result.status() == ImportStatus.CONFLICT) {
                    throw rowFailure(row.row(), "VALIDATION_FAILED", 400, result.errors());
                }
                switch (result.status()) {
                    case SKIP -> skipped.add(new CustomerImportSkippedRow(row.row(), input.name(),
                            compare(input, existing) < 0 ? "OLDER" : "UNCHANGED"));
                    case CREATE -> {
                        Customer createdCustomer = new Customer(input.name(), CustomerType.PERSONAL);
                        write(createdCustomer, input);
                        created++;
                    }
                    case UPDATE -> {
                        write(existing, input);
                        updated++;
                    }
                    case CONFLICT -> throw new IllegalStateException("Conflict escaped validation");
                }
            }
            entityManager.flush();
            audit.record(actor.id(), AuditAction.CUSTOMER_IMPORT, null, AuditSnapshot.empty(),
                    AuditSnapshot.of("created", created).put("updated", updated).put("skipped", skipped.size()));
            entityManager.flush();
            skipped.sort(Comparator.comparingInt(CustomerImportSkippedRow::row));
            return new CustomerImportResult(created, updated, skipped.size(), skipped, List.of());
        } catch (RuntimeException error) {
            audit.failure(failure, error);
            throw error;
        }
    }

    private CustomerImportPreviewRow assess(int row, Input input, List<Customer> matches) {
        if (matches.isEmpty()) return new CustomerImportPreviewRow(row, ImportStatus.CREATE, null, null, Map.of());
        if (matches.size() != 1) return new CustomerImportPreviewRow(
                row, ImportStatus.CONFLICT, null, null, Map.of("name", "存在多个同名客户"));
        Customer customer = matches.get(0);
        var existing = new CustomerImportExisting(customer.getCustomerType(), customer.getNotes(),
                customer.getMembershipExpiresOn(), customer.getSourceOrderAt() == null
                ? null : customer.getSourceOrderAt().toEpochMilli(), millis(customer.getUpdatedAt()));
        int comparison = compare(input, customer);
        if (comparison == 0 && !sameContent(input, customer)) {
            return new CustomerImportPreviewRow(row, ImportStatus.CONFLICT, customer.getId(), existing,
                    Map.of("name", "同一到期日和下单时间的客户资料不同"));
        }
        return new CustomerImportPreviewRow(row, comparison > 0 ? ImportStatus.UPDATE : ImportStatus.SKIP,
                customer.getId(), existing, Map.of());
    }

    private static int compare(Input input, Customer customer) {
        int dates = DATES.compare(input.expiry(), customer.getMembershipExpiresOn());
        return dates != 0 ? dates : INSTANTS.compare(input.orderAt(), customer.getSourceOrderAt());
    }

    private static boolean sameContent(Input input, Customer customer) {
        BigDecimal stored = customer.getBenefitsReturnedAmount();
        return stored != null && stored.compareTo(input.amount()) == 0
                && input.activity() == customer.getActivityParticipationCount()
                && input.noWin() == customer.getNoWinCount()
                && (input.type() == null || input.type() == customer.getCustomerType())
                && (!input.hasNotes() || Objects.equals(input.notes(), customer.getNotes()));
    }

    private void write(Customer customer, Input input) {
        customer.applyImport(input.type() == null ? customer.getCustomerType() : input.type(),
                input.hasNotes() ? input.notes() : customer.getNotes(), input.expiry(),
                input.amount(), input.activity(), input.noWin(), input.orderAt());
        customers.save(customer);
    }

    private static List<CustomerImportRow> rows(CustomerImportRequest request) {
        if (request == null || request.rows() == null || request.rows().isEmpty()) {
            throw BusinessException.invalid("rows", "至少需要一条导入记录");
        }
        var rowNumbers = new HashSet<Integer>();
        for (CustomerImportRow row : request.rows()) {
            if (row == null || row.row() == null || row.row() < 2 || !rowNumbers.add(row.row())) {
                throw BusinessException.invalid("rows", "行号必须有效且不重复");
            }
        }
        return request.rows();
    }

    private static Input input(CustomerImportRow row) {
        var fields = row.customer();
        if (fields == null) throw BusinessException.invalid("customer", "客户资料不能为空");
        var orderAt = row.sourceOrderAt() == null ? null : Instant.ofEpochMilli(row.sourceOrderAt());
        if (orderAt == null || orderAt.isBefore(FIRST_TIMESTAMP) || orderAt.isAfter(LAST_TIMESTAMP)) {
            throw BusinessException.invalid("sourceOrderAt", "下单时间无效");
        }
        var amount = CustomerOperations.amount(fields.benefitsReturnedAmount, "benefitsReturnedAmount");
        if (amount == null) throw BusinessException.invalid("benefitsReturnedAmount", "金额不能为空");
        var expiry = fields.membershipExpiresOn;
        if (expiry != null && (expiry.getYear() < 1000 || expiry.getYear() > 9999)) {
            throw BusinessException.invalid("membershipExpiresOn", "到期日无效");
        }
        return new Input(CustomerOperations.requiredText(fields.name, "name", 128), fields.customerType,
                fields.hasNotes(), CustomerOperations.optionalText(fields.getNotes(), "notes", 2000),
                expiry, amount, CustomerOperations.count(fields.activityParticipationCount, "activityParticipationCount"),
                CustomerOperations.count(fields.noWinCount, "noWinCount"), orderAt);
    }

    private static Instant millis(Instant value) {
        return value == null ? null : value.truncatedTo(ChronoUnit.MILLIS);
    }

    private static BusinessException rowFailure(int row, String code, int status, Map<String, String> fields) {
        var errors = new java.util.LinkedHashMap<String, String>();
        fields.forEach((field, value) -> errors.put("rows." + row + "." + field, value));
        return new BusinessException(code, status,
                "第 " + row + " 行无法导入", errors);
    }

    private record Work(CustomerImportRow row, Input input) {}
    private record Input(String name, CustomerType type, boolean hasNotes, String notes,
                         LocalDate expiry, BigDecimal amount, int activity, int noWin, Instant orderAt) {}
}
