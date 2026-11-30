package com.pandora.server.services.EmployeeContractModule;

import java.time.Instant;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;

/**
 * 劳动合同状态的唯一派生入口。
 *
 * <p>只使用合同事实与业务自然日，不读取数据库时钟或浏览器时区，也不写状态列。
 * 判定顺序固定：停用 → 未生效 → 生效中 → 已到期。合同结束是闭区间，结束当天
 * 仍为生效中；签订日期不参与生效判定。
 */
public final class EmployeeContractStatus {

    public enum Status {
        DISABLED,
        PENDING,
        ACTIVE,
        EXPIRED
    }

    /** 到期提醒窗口：今天到结束日的自然日差在 0–30 之间。 */
    public static final int REMINDER_WINDOW_DAYS = 30;

    private EmployeeContractStatus() {
    }

    public static Status of(Instant disabledAt, LocalDate startsOn, LocalDate endsOn,
                            LocalDate today) {
        if (disabledAt != null) {
            return Status.DISABLED;
        }
        if (today.isBefore(startsOn)) {
            return Status.PENDING;
        }
        if (endsOn == null || !today.isAfter(endsOn)) {
            return Status.ACTIVE;
        }
        return Status.EXPIRED;
    }

    /**
     * 剩余自然日；仅对未停用、生效中、有结束日期且在 0–30 天内返回整数，
     * 其余（含未生效、已到期、无固定期限、已停用）返回 {@code null}。
     */
    public static Integer daysUntilExpiry(Instant disabledAt, LocalDate startsOn, LocalDate endsOn,
                                          LocalDate today) {
        if (of(disabledAt, startsOn, endsOn, today) != Status.ACTIVE || endsOn == null) {
            return null;
        }
        long days = ChronoUnit.DAYS.between(today, endsOn);
        if (days < 0 || days > REMINDER_WINDOW_DAYS) {
            return null;
        }
        return (int) days;
    }

    /**
     * 附件与下载共用的安全文件名：合同编号剔除控制字符、路径分隔符替换为下划线，
     * 再追加 {@code .pdf}；编号为空时退回 {@code contract}。
     */
    public static String safePdfFileName(String contractNo) {
        String base = contractNo == null ? "" : contractNo;
        StringBuilder out = new StringBuilder(base.length());
        for (int i = 0; i < base.length(); i++) {
            char c = base.charAt(i);
            if (Character.isISOControl(c)) {
                continue;
            }
            out.append(c == '/' || c == '\\' || c == ':' || c == '*' || c == '?'
                    || c == '"' || c == '<' || c == '>' || c == '|' ? '_' : c);
        }
        String cleaned = out.toString().trim();
        if (cleaned.isEmpty()) {
            cleaned = "contract";
        }
        return cleaned + ".pdf";
    }
}
