package com.pandora.server.services.UserModule;

import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.time.temporal.ChronoUnit;

/** 完整年、完整月、剩余自然日；年/月的周年日夹到目标月末。 */
public final class EmploymentDuration {
    private EmploymentDuration() { }

    public static String label(Instant createdAt, LocalDate today, ZoneId zone) {
        if (createdAt == null) return "0年0月0天";
        LocalDate start = createdAt.atZone(zone).toLocalDate();
        if (!start.isBefore(today)) return "0年0月0天";
        long months = ChronoUnit.MONTHS.between(start.withDayOfMonth(1), today.withDayOfMonth(1));
        if (start.plusMonths(months).isAfter(today)) months--;
        long days = ChronoUnit.DAYS.between(start.plusMonths(months), today);
        return (months / 12) + "年" + (months % 12) + "月" + days + "天";
    }
}
