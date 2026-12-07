package com.pandora.server.services.EmployeeContractModule;

import com.pandora.server.schema.EmployeeContract;
import java.time.LocalDate;
import java.util.Comparator;
import java.util.List;

/** Pure classification for the complete contract history of one active user. */
public final class EmployeeContractReminderClassifier {
    public record Result(EmployeeContractReminderKind kind, Long contractId, Integer daysRemaining) {}
    private EmployeeContractReminderClassifier() {}

    public static Result classify(List<EmployeeContract> contracts, LocalDate today) {
        if (contracts.isEmpty()) return new Result(EmployeeContractReminderKind.NO_CONTRACT, null, null);
        List<EmployeeContract> enabled = contracts.stream().filter(c -> c.getDisabledAt() == null).toList();
        if (enabled.isEmpty()) return new Result(EmployeeContractReminderKind.NO_VALID_CONTRACT, null, null);
        var active = enabled.stream().filter(c -> status(c, today) == EmployeeContractStatus.Status.ACTIVE)
                .min(Comparator.comparing(EmployeeContract::getStartsOn).thenComparing(EmployeeContract::getId));
        if (active.isPresent()) {
            EmployeeContract contract = active.get();
            Integer days = EmployeeContractStatus.daysUntilExpiry(null, contract.getStartsOn(), contract.getEndsOn(), today);
            return days == null ? null : new Result(EmployeeContractReminderKind.EXPIRING, contract.getId(), days);
        }
        if (enabled.stream().anyMatch(c -> status(c, today) == EmployeeContractStatus.Status.PENDING)) return null;
        EmployeeContract expired = enabled.stream().filter(c -> status(c, today) == EmployeeContractStatus.Status.EXPIRED)
                .max(Comparator.comparing(EmployeeContract::getEndsOn).thenComparing(EmployeeContract::getId)).orElseThrow();
        return new Result(EmployeeContractReminderKind.EXPIRED, expired.getId(), null);
    }

    private static EmployeeContractStatus.Status status(EmployeeContract c, LocalDate today) {
        return EmployeeContractStatus.of(c.getDisabledAt(), c.getStartsOn(), c.getEndsOn(), today);
    }
}
