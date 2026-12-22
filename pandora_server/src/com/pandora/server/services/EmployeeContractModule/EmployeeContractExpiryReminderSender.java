package com.pandora.server.services.EmployeeContractModule;

import com.pandora.server.services.shared.messaging.MessageDelivery;
import org.springframework.stereotype.Component;

import java.time.LocalDate;
import java.util.List;

@Component
public class EmployeeContractExpiryReminderSender {
    private static final String SUBJECT = "Pandora 劳动合同到期提醒";
    private final MessageDelivery delivery;

    public EmployeeContractExpiryReminderSender(MessageDelivery delivery) {
        this.delivery = delivery;
    }

    public record Reminder(Long contractId, Long userId, String employeeName,
                           String contractNo, LocalDate endsOn, int daysRemaining) {}

    public MessageDelivery.SendResult sendSms(LocalDate businessDate, List<Reminder> reminders, String phone) {
        return delivery.sendSms(phone, digest(businessDate, reminders));
    }

    public MessageDelivery.SendResult sendEmail(LocalDate businessDate, List<Reminder> reminders, String email) {
        return delivery.sendEmail(email, SUBJECT, digest(businessDate, reminders));
    }

    private static String digest(LocalDate businessDate, List<Reminder> reminders) {
        StringBuilder text = new StringBuilder(SUBJECT).append("（").append(businessDate)
                .append("），共 ").append(reminders.size()).append(" 份");
        for (Reminder item : reminders) {
            text.append('\n').append(item.employeeName()).append("，合同 ").append(item.contractNo())
                    .append("，").append(item.endsOn()).append(" 到期，剩余 ").append(item.daysRemaining()).append(" 天");
        }
        return text.toString();
    }
}
