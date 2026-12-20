package com.pandora.server.services.EmployeeContractModule;

import com.pandora.server.repositories.EmployeeContractRepository.EmployeeContractRepository;
import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.schema.AccountStatus;
import com.pandora.server.schema.EmployeeContract;
import com.pandora.server.schema.Position;
import com.pandora.server.schema.User;
import com.pandora.server.services.EmployeeContractModule.EmployeeContractExpiryReminderSender.Reminder;
import com.pandora.server.services.shared.BusinessDate;
import com.pandora.server.services.shared.messaging.MessageDelivery;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Component;
import org.springframework.util.StringUtils;

import java.time.LocalDate;
import java.util.Comparator;
import java.util.List;
import java.util.Map;
import java.util.function.Supplier;
import java.util.stream.Collectors;

@Component
public class EmployeeContractExpiryReminderOperations {
    private static final Logger log = LoggerFactory.getLogger(EmployeeContractExpiryReminderOperations.class);

    private final EmployeeContractRepository contracts;
    private final UserRepository users;
    private final BusinessDate dates;
    private final EmployeeContractExpiryReminderSender sender;

    public EmployeeContractExpiryReminderOperations(EmployeeContractRepository contracts, UserRepository users,
                                                     BusinessDate dates, EmployeeContractExpiryReminderSender sender) {
        this.contracts = contracts;
        this.users = users;
        this.dates = dates;
        this.sender = sender;
    }

    public void runDaily() {
        run(dates.today(), "daily", users.findByPosition(Position.ADMIN));
    }

    public void runForAdmin(long adminId) {
        run(dates.today(), "login", users.findById(adminId).stream().toList());
    }

    private void run(LocalDate today, String source, List<User> recipients) {
        List<User> admins = recipients.stream()
                .filter(user -> user.getPosition() == Position.ADMIN && user.getStatus() == AccountStatus.ENABLED)
                .toList();
        if (admins.isEmpty()) return;

        List<Reminder> reminders = reminders(today);
        if (reminders.isEmpty()) return;

        for (User admin : admins) {
            if (StringUtils.hasText(admin.getPhone())) {
                send(admin.getId(), source, today, "sms", () -> sender.sendSms(today, reminders, admin.getPhone()));
            }
            if (StringUtils.hasText(admin.getEmail())) {
                send(admin.getId(), source, today, "email", () -> sender.sendEmail(today, reminders, admin.getEmail()));
            }
        }
    }

    private List<Reminder> reminders(LocalDate today) {
        // 后台提醒按结束日精确命中，与 Web 徽标的连续 30 天窗口独立。
        Map<LocalDate, Integer> targets = Map.of(today, 0, today.plusDays(30), 30, today.plusDays(60), 60);
        List<EmployeeContract> candidates = contracts.findByEndsOnIn(targets.keySet()).stream()
                .filter(c -> c.getDisabledAt() == null && "FIXED".equals(c.getTermType()))
                .filter(c -> c.getEndsOn() != null && targets.containsKey(c.getEndsOn()))
                .toList();
        if (candidates.isEmpty()) return List.of();

        List<Long> ids = candidates.stream().map(EmployeeContract::getUserId).distinct().toList();
        Map<Long, String> names = users.findByIdInAndStatus(ids, AccountStatus.ENABLED).stream()
                .collect(Collectors.toMap(User::getId, User::getRealName));
        return candidates.stream()
                .filter(c -> names.containsKey(c.getUserId()))
                .map(c -> new Reminder(c.getId(), c.getUserId(), names.get(c.getUserId()),
                        c.getContractNo(), c.getEndsOn(), targets.get(c.getEndsOn())))
                .sorted(Comparator.comparing(Reminder::endsOn).thenComparing(Reminder::contractId))
                .toList();
    }

    private static void send(long adminId, String source, LocalDate date, String channel,
                             Supplier<MessageDelivery.SendResult> action) {
        // 上游 detail 或异常消息可能包含联系方式，只记录状态和异常类型。
        try {
            var status = action.get().status();
            log.info("Contract expiry adminId={} source={} date={} channel={} result={}",
                    adminId, source, date, channel, status);
        } catch (RuntimeException failure) {
            log.warn("Contract expiry adminId={} source={} date={} channel={} result=FAILED error={}",
                    adminId, source, date, channel, failure.getClass().getSimpleName());
        }
    }
}
