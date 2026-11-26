package com.pandora.server.services.shared;

import com.pandora.server.services.*;

import org.springframework.stereotype.Component;

import java.time.Clock;
import java.time.DateTimeException;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.OffsetDateTime;
import java.time.YearMonth;
import java.time.ZoneId;
import java.time.ZoneOffset;
import java.time.ZonedDateTime;
import java.time.format.DateTimeFormatter;
import java.time.format.DateTimeParseException;
import java.time.temporal.ChronoUnit;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * 业务日/自然月与 API 时刻的统一换算。
 *
 * <p>持久化只用 {@link Instant}（UTC），本类负责把业务时区的墙钟边界换算成
 * UTC 瞬时。业务时区来自 {@code BUSINESS_ZONE}，只接受固定偏移
 * {@code ±HH:MM}（范围 {@code -12:00..+14:00}），默认 {@code +08:00}。
 *
 * <p>API 时刻输入必须是带 {@code Z} 或 {@code ±HH:MM} 偏移的 ISO-8601；
 * 不接受无偏移的本地日期时间，也不接受超过 3 位的小数秒（含 {@code .123000}）。
 * 精度统一为毫秒，超精度明确拒绝，不做静默截断。输出固定为 3 位小数 + {@code Z}。
 */
@Component
public class BusinessTime {

    public static final int MILLIS_PER_SECOND = 1_000_000;

    private static final Pattern API_INSTANT = Pattern.compile(
            "^(\\d{4}-\\d{2}-\\d{2})T(\\d{2}:\\d{2}:\\d{2})(?:\\.(\\d+))?(Z|[+-]\\d{2}:\\d{2})$");

    static final DateTimeFormatter API_OUTPUT =
            DateTimeFormatter.ofPattern("uuuu-MM-dd'T'HH:mm:ss.SSS'Z'")
                    .withZone(ZoneOffset.UTC);

    private final Clock clock;
    private final ZoneId zone;

    public BusinessTime(Clock clock, ZoneId businessZone) {
        this.clock = clock;
        this.zone = businessZone;
    }

    /** 当前 UTC 瞬时；时钟本身已按毫秒节拍。 */
    public Instant now() {
        return Instant.now(clock);
    }

    public ZoneId zone() {
        return zone;
    }

    public LocalDate dateOf(Instant instant) {
        return instant.atZone(zone).toLocalDate();
    }

    /** 业务时区某一天 00:00 对应的 UTC 瞬时。 */
    public Instant startOfDay(LocalDate date) {
        return date.atStartOfDay(zone).toInstant();
    }

    /**
     * 保留 {@code timeSource} 在业务时区的时分秒毫秒，改用 {@code dateSource} 的业务日期。
     *
     * <p>全天任务详情只返回归整后的整日边界，编辑表单据此回传；若把回传值直接写库，
     * 库里原本的时分就会被清零。全天任务的时分不可编辑，写入时以库内原值为准。
     */
    public Instant withTimeOfDayFrom(Instant dateSource, Instant timeSource) {
        ZonedDateTime date = dateSource.atZone(zone);
        LocalTime timeOfDay = timeSource.atZone(zone).toLocalTime();
        return date.toLocalDate().atTime(timeOfDay).atZone(zone).toInstant();
    }

    /**
     * 任务对外呈现的截止时刻：全天任务取结束业务日的最后一毫秒，其余原样。
     *
     * <p>同一口径同时用于读取装配与排序键写入，避免「展示按整日、排序按原始时刻」。
     */
    public Instant effectiveEnd(Instant endTime, boolean allDay) {
        if (!allDay) {
            return endTime;
        }
        return startOfDay(dateOf(endTime).plusDays(1)).minusMillis(1);
    }

    /** 业务时区某月 1 日 00:00 对应的 UTC 瞬时。 */
    public Instant startOfMonth(YearMonth month) {
        return month.atDay(1).atStartOfDay(zone).toInstant();
    }

    /** 业务时区某月下月 1 日 00:00 对应的 UTC 瞬时（半开区间右端）。 */
    public Instant startOfNextMonth(YearMonth month) {
        return startOfMonth(month.plusMonths(1));
    }

    /**
     * 校验并归一 API 时刻精度。
     *
     * @return 同一瞬时（毫秒精度）
     * @throws ApiException 纳秒部分不是毫秒整数倍时返回字段级校验失败
     */
    public static Instant requireMillisecondPrecision(Instant instant, String field) {
        if (instant == null) {
            throw ApiException.validation(field, "时间不能为空");
        }
        if (instant.getNano() % MILLIS_PER_SECOND != 0) {
            throw ApiException.validation(field, "时间精度最多为毫秒");
        }
        return instant.truncatedTo(ChronoUnit.MILLIS);
    }

    /** 将外部 Instant 截断到毫秒；用于内部产生、非用户输入的时刻。 */
    public static Instant truncateToMillis(Instant instant) {
        return instant == null ? null : instant.truncatedTo(ChronoUnit.MILLIS);
    }

    /**
     * 解析 API 时刻字符串。
     *
     * <p>文本级先校验小数位最多 3 位；{@code .123000} 虽有 6 位文本但数值上
     * 是毫秒整数倍，仅检查 {@code nano % 1_000_000} 无法发现，必须在文本层拒绝。
     */
    public static Instant parseApiInstant(String value, String field) {
        if (value == null || value.isBlank()) {
            throw ApiException.validation(field, "时间不能为空");
        }
        String text = value.trim();
        Matcher matcher = API_INSTANT.matcher(text);
        if (!matcher.matches()) {
            throw ApiException.validation(field,
                    "时间格式应为带 Z 或 ±HH:MM 偏移的 ISO 日期时间");
        }
        String fraction = matcher.group(3);
        if (fraction != null && fraction.length() > 3) {
            throw ApiException.validation(field, "时间小数位最多 3 位（毫秒）");
        }
        try {
            OffsetDateTime parsed = OffsetDateTime.parse(text, DateTimeFormatter.ISO_OFFSET_DATE_TIME);
            requireOffsetRange(parsed.getOffset(), field);
            return requireMillisecondPrecision(parsed.toInstant(), field);
        } catch (DateTimeParseException ex) {
            throw ApiException.validation(field,
                    "时间格式应为带 Z 或 ±HH:MM 偏移的 ISO 日期时间");
        }
    }

    /** 解析 API 时刻为带偏移对象；供 Jackson 反序列化复用。 */
    public static OffsetDateTime parseApiOffsetDateTime(String value) {
        String text = value == null ? "" : value.trim();
        Matcher matcher = API_INSTANT.matcher(text);
        if (!matcher.matches()) {
            throw new IllegalArgumentException("时间格式应为带 Z 或 ±HH:MM 偏移的 ISO 日期时间");
        }
        String fraction = matcher.group(3);
        if (fraction != null && fraction.length() > 3) {
            throw new IllegalArgumentException("时间小数位最多 3 位（毫秒）");
        }
        try {
            OffsetDateTime parsed = OffsetDateTime.parse(text, DateTimeFormatter.ISO_OFFSET_DATE_TIME);
            requireOffsetRange(parsed.getOffset(), "time");
            return parsed;
        } catch (DateTimeParseException ex) {
            throw new IllegalArgumentException("时间格式应为带 Z 或 ±HH:MM 偏移的 ISO 日期时间", ex);
        }
    }

    /** 固定 3 位小数 + Z 的 UTC 输出。 */
    public static String formatInstant(Instant instant) {
        return API_OUTPUT.format(instant);
    }

    private static void requireOffsetRange(ZoneOffset offset, String field) {
        int seconds = offset.getTotalSeconds();
        if (seconds < -12 * 3600 || seconds > 14 * 3600) {
            throw ApiException.validation(field, "时间偏移必须在 -12:00..+14:00");
        }
        if (seconds % 60 != 0) {
            throw ApiException.validation(field, "时间偏移必须精确到分钟");
        }
    }
}
