package com.pandora.server.services.HolidayCalendarModule;


import tools.jackson.databind.JsonNode;

import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.TreeMap;
import java.util.TreeSet;

/**
 * 后端自动获取 holiday-calendar CN 日历年 JSON 的备选来源适配器。
 *
 * <p>默认跟随 npm 包 {@code @latest}，避免锁死某个版本后未来年度不再更新；
 * 对每个年度 JSON 仍执行严格字段、年度、region、日期和类型校验。该来源的年度
 * 文件会包含上一年 12 月的跨年日期；同一日期在多个年度文件中出现时，以较新的
 * 年度文件为准。覆盖终点由下一年度文件是否存在决定：存在则证明到次年 1 月 1 日，
 * 404 则安全截止到当前年 12 月 1 日。每次 {@link #load()} 按年度窗口逐文件
 * 请求并额外探测一次次年文件，查询路径不触发网络。
 */
public final class HolidayCalendarRemoteSource implements HolidayCalendarSource {

    public static final String SOURCE_TAG = "latest";
    public static final String DEFAULT_URL_TEMPLATE =
            "https://unpkg.com/holiday-calendar@latest/data/CN/%d.json";
    /** holiday-calendar CN 数据最早年度；配置可覆盖。 */
    public static final int EARLIEST_YEAR = 2000;

    private static final Set<String> ROOT_FIELDS = Set.of("year", "region", "dates");
    private static final Set<String> DATE_FIELDS =
            Set.of("date", "name", "name_cn", "name_en", "type");

    private final String sourceId;
    private final String urlTemplate;
    private final List<Integer> years;
    private final HolidayHttpTransport http;
    private final Clock clock;

    public HolidayCalendarRemoteSource(String sourceId,
                                       String urlTemplate,
                                       List<Integer> years,
                                       HolidayHttpTransport http,
                                       Clock clock) {
        if (sourceId == null || sourceId.isBlank()) {
            throw new IllegalArgumentException("节假日来源标识不能为空");
        }
        if (urlTemplate == null || urlTemplate.isBlank() || !urlTemplate.contains("%d")) {
            throw new IllegalArgumentException("holiday-calendar URL 模板必须包含 %d 年度占位符");
        }
        Objects.requireNonNull(years, "years");
        TreeSet<Integer> normalized = new TreeSet<>();
        for (Integer year : years) {
            if (year == null) {
                throw new IllegalArgumentException("节假日来源年度不能为 null");
            }
            if (year <= 0) {
                throw new IllegalArgumentException("节假日来源年度必须为正: " + year);
            }
            normalized.add(year);
        }
        if (normalized.isEmpty()) {
            throw new IllegalArgumentException("节假日来源至少需要一个年度");
        }
        this.sourceId = sourceId.strip();
        this.urlTemplate = urlTemplate.strip();
        this.years = List.copyOf(normalized);
        this.http = Objects.requireNonNull(http, "http");
        this.clock = Objects.requireNonNull(clock, "clock");
    }

    @Override
    public String sourceId() {
        return sourceId;
    }

    @Override
    public HolidayCalendarSourceData load() {
        TreeMap<Integer, YearData> payloads = new TreeMap<>();
        for (int year : years) {
            payloads.put(year, fetch(year));
        }

        int firstYear = years.get(0);
        int lastYear = years.get(years.size() - 1);
        int probeYear = lastYear < Integer.MAX_VALUE ? lastYear + 1 : -1;
        YearData probe = probeYear < 0 ? null : fetchProbe(probeYear);

        LocalDate start = LocalDate.of(firstYear, 1, 1);
        for (SourceDay day : payloads.get(firstYear).days()) {
            if (day.date().isBefore(start)) {
                start = day.date();
            }
        }
        LocalDate end = probe != null
                ? LocalDate.of(probeYear, 1, 1)
                : LocalDate.of(lastYear, 12, 1);
        HolidayCalendarCoverage coverage = new HolidayCalendarCoverage(start, end);

        TreeMap<LocalDate, HolidayCalendarEntry> entries = new TreeMap<>();
        for (YearData payload : payloads.values()) {
            merge(payload, coverage, entries);
        }
        if (probe != null) {
            merge(probe, coverage, entries); // 次年文件中的上一年 12 月记录更新旧值。
        }
        if (entries.values().stream().noneMatch(
                entry -> entry.type() == HolidayCalendarDayType.HOLIDAY_REST)) {
            throw new HolidayCalendarDataException(
                    "holiday-calendar 转换结果没有任何公告休息日，拒绝发布空快照");
        }

        StringBuilder seed = new StringBuilder("holiday-calendar-remote/")
                .append(SOURCE_TAG).append('\n')
                .append("years=").append(years).append('\n');
        payloads.forEach((year, payload) -> seed.append(year).append(':')
                .append(HolidaySourceSupport.sha256(payload.raw())).append('\n'));
        seed.append("probe=").append(probeYear).append(':')
                .append(probe != null ? HolidaySourceSupport.sha256(probe.raw()) : "absent")
                .append('\n');
        String digest = HolidaySourceSupport.sha256(seed.toString());
        String version = "holiday-calendar-" + SOURCE_TAG + "-" + firstYear + "-"
                + lastYear + "-" + digest.substring(0, 16);
        Instant observedAt = clock.instant();
        return new HolidayCalendarSourceData(
                version, coverage, List.copyOf(entries.values()), observedAt);
    }

    private YearData fetch(int year) {
        HolidayHttpTransport.Response response = http.get(url(year));
        if (response.status() == 404) {
            throw new HolidayCalendarSourceException(
                    "holiday-calendar 年度 " + year + " 尚未公布（HTTP 404），不能当作无假日");
        }
        if (response.status() != 200) {
            throw new HolidayCalendarSourceException(
                    "holiday-calendar 年度 " + year + " 获取失败，HTTP " + response.status());
        }
        return parseYear(year, response.body());
    }

    private YearData fetchProbe(int year) {
        HolidayHttpTransport.Response response = http.get(url(year));
        if (response.status() == 404) {
            return null;
        }
        if (response.status() != 200) {
            throw new HolidayCalendarSourceException(
                    "holiday-calendar 年度 " + year + " 完整度探测失败，HTTP " + response.status());
        }
        return parseYear(year, response.body());
    }

    private static void merge(YearData payload,
                              HolidayCalendarCoverage coverage,
                              Map<LocalDate, HolidayCalendarEntry> entries) {
        for (SourceDay day : payload.days()) {
            if (!coverage.covers(day.date())) {
                continue;
            }
            entries.put(day.date(), new HolidayCalendarEntry(
                    day.date(), day.type(), day.name()));
        }
    }

    private YearData parseYear(int expectedYear, byte[] body) {
        JsonNode root = HolidaySourceSupport.parseObject(
                body, "holiday-calendar " + expectedYear);
        HolidaySourceSupport.rejectUnknownFields(root, ROOT_FIELDS, "holiday-calendar");
        long yearValue = HolidaySourceSupport.requiredLong(root, "year", "holiday-calendar");
        if (yearValue != expectedYear) {
            throw new HolidayCalendarDataException(
                    "holiday-calendar JSON year=" + yearValue + " 与请求年度 "
                            + expectedYear + " 不一致");
        }
        JsonNode region = root.get("region");
        if (region == null || !region.isString() || !"CN".equals(region.asText())) {
            throw new HolidayCalendarDataException(
                    "holiday-calendar " + expectedYear + " region 必须是 CN");
        }
        JsonNode dates = root.get("dates");
        if (dates == null || !dates.isArray()) {
            throw new HolidayCalendarDataException(
                    "holiday-calendar " + expectedYear + " dates 必须是数组");
        }
        if (dates.isEmpty() || dates.size() > 400) {
            throw new HolidayCalendarDataException(
                    "holiday-calendar " + expectedYear + " dates 必须包含 1..400 项");
        }
        LocalDate windowStart = LocalDate.of(expectedYear - 1, 12, 1);
        LocalDate windowEnd = LocalDate.of(expectedYear, 12, 31);
        Map<LocalDate, SourceDay> byDate = new HashMap<>();
        for (JsonNode item : dates) {
            if (!item.isObject()) {
                throw new HolidayCalendarDataException(
                        "holiday-calendar dates 项不是对象");
            }
            HolidaySourceSupport.rejectUnknownFields(
                    item, DATE_FIELDS, "holiday-calendar.dates[]");
            LocalDate date = HolidaySourceSupport.requiredDate(
                    item, "date", "holiday-calendar.dates[]");
            if (date.isBefore(windowStart) || date.isAfter(windowEnd)) {
                throw new HolidayCalendarDataException(
                        "holiday-calendar 日期 " + date + " 超出年度 " + expectedYear
                                + " 可解释范围 [" + windowStart + ", " + windowEnd + "]");
            }
            String name = HolidaySourceSupport.requiredText(
                    item, "name", "holiday-calendar.dates[]");
            String nameCn = HolidaySourceSupport.requiredText(
                    item, "name_cn", "holiday-calendar.dates[]");
            String nameEn = HolidaySourceSupport.requiredText(
                    item, "name_en", "holiday-calendar.dates[]");
            if (name.length() > 80 || nameCn.length() > 80 || nameEn.length() > 160) {
                throw new HolidayCalendarDataException(
                        "holiday-calendar 日期 " + date + " 名称字段过长");
            }
            String rawType = HolidaySourceSupport.requiredText(
                    item, "type", "holiday-calendar.dates[]");
            HolidayCalendarDayType type = switch (rawType) {
                case "public_holiday" -> HolidayCalendarDayType.HOLIDAY_REST;
                case "transfer_workday" -> HolidayCalendarDayType.MAKEUP_WORK;
                default -> throw new HolidayCalendarDataException(
                        "holiday-calendar 未知日期类型: " + rawType);
            };
            SourceDay day = new SourceDay(nameCn, date, type);
            if (byDate.putIfAbsent(date, day) != null) {
                throw new HolidayCalendarDataException(
                        "holiday-calendar 同一公告年 " + expectedYear
                                + " 重复日期: " + date);
            }
        }
        if (byDate.values().stream().noneMatch(
                day -> day.type() == HolidayCalendarDayType.HOLIDAY_REST)) {
            throw new HolidayCalendarDataException(
                    "holiday-calendar 年度 " + expectedYear
                            + " 没有任何 public_holiday，疑似不完整");
        }
        List<SourceDay> sorted = new ArrayList<>(byDate.values());
        sorted.sort(Comparator.comparing(SourceDay::date));
        return new YearData(expectedYear, List.copyOf(sorted), body);
    }

    private String url(int year) {
        try {
            return urlTemplate.formatted(year);
        } catch (RuntimeException ex) {
            throw new HolidayCalendarSourceException(
                    "holiday-calendar URL 模板无法展开年度 " + year, ex);
        }
    }

    private record SourceDay(String name, LocalDate date, HolidayCalendarDayType type) {
    }

    private record YearData(int year, List<SourceDay> days, byte[] raw) {
    }
}
