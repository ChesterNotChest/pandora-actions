package com.pandora.server.services.HolidayCalendarModule;


import tools.jackson.databind.JsonNode;

import java.net.URI;
import java.net.URISyntaxException;
import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.TreeMap;
import java.util.TreeSet;

/**
 * 后端自动获取 NateScarlet/holiday-cn 年度公告 JSON 的来源适配器。
 *
 * <p>每次 {@link #load()} 只按配置的年度窗口逐文件请求，不在查询路径中发起请求。
 * 公告年 Y 的数据可能包含 Y-1 年 12 月日期；同日记录在多个年度文件中出现时，
 * 以较新的公告年文件为准。覆盖终点需要 Y+1 文件才能证明到
 * 次年 1 月；若 Y+1 返回 404，则安全地截止到 Y-12-01（不含）。
 */
public final class HolidayCnRemoteSource implements HolidayCalendarSource {

    public static final String DEFAULT_URL_TEMPLATE =
            "https://raw.githubusercontent.com/NateScarlet/holiday-cn/master/%d.json";
    /** holiday-cn 最早公告年度；配置可覆盖。 */
    public static final int EARLIEST_YEAR = 2007;

    private static final Set<String> ROOT_FIELDS =
            Set.of("$schema", "$id", "year", "papers", "days");
    private static final Set<String> DAY_FIELDS =
            Set.of("name", "date", "isOffDay");

    private final String sourceId;
    private final String urlTemplate;
    private final List<Integer> years;
    private final HolidayHttpTransport http;
    private final Clock clock;

    public HolidayCnRemoteSource(String sourceId,
                                 String urlTemplate,
                                 List<Integer> years,
                                 HolidayHttpTransport http,
                                 Clock clock) {
        if (sourceId == null || sourceId.isBlank()) {
            throw new IllegalArgumentException("节假日来源标识不能为空");
        }
        if (urlTemplate == null || urlTemplate.isBlank() || !urlTemplate.contains("%d")) {
            throw new IllegalArgumentException("holiday-cn URL 模板必须包含 %d 年度占位符");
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
            payloads.put(year, fetchRequired(year));
        }

        int firstYear = years.get(0);
        int lastYear = years.get(years.size() - 1);
        int probeYear = lastYear < Integer.MAX_VALUE ? lastYear + 1 : -1;
        Probe probe = probeYear < 0
                ? new Probe(-1, null)
                : fetchProbe(probeYear);

        LocalDate start = LocalDate.of(firstYear, 1, 1);
        for (Day day : payloads.get(firstYear).days()) {
            if (day.date().isBefore(start)) {
                start = day.date();
            }
        }
        LocalDate end = probe.data() != null
                ? LocalDate.of(probeYear, 1, 1)
                : LocalDate.of(lastYear, 12, 1);
        HolidayCalendarCoverage coverage = new HolidayCalendarCoverage(start, end);

        TreeMap<LocalDate, HolidayCalendarEntry> entries = new TreeMap<>();
        for (YearData payload : payloads.values()) {
            merge(payload, coverage, entries);
        }
        if (probe.data() != null) {
            merge(probe.data(), coverage, entries);
        }
        if (entries.values().stream().noneMatch(
                entry -> entry.type() == HolidayCalendarDayType.HOLIDAY_REST)) {
            throw new HolidayCalendarDataException(
                    "holiday-cn 转换结果没有任何公告休息日，拒绝发布空快照");
        }

        StringBuilder seed = new StringBuilder("holiday-cn-remote/v1\n")
                .append("years=").append(years).append('\n');
        payloads.forEach((year, payload) -> seed.append(year).append(':')
                .append(HolidaySourceSupport.sha256(payload.raw())).append('\n'));
        seed.append("probe=").append(probeYear).append(':')
                .append(probe.data() != null
                        ? HolidaySourceSupport.sha256(probe.data().raw())
                        : "absent")
                .append('\n');
        String digest = HolidaySourceSupport.sha256(seed.toString());
        String version = "holiday-cn-remote-" + firstYear + "-" + lastYear + "-"
                + digest.substring(0, 16);
        Instant observedAt = clock.instant();
        return new HolidayCalendarSourceData(
                version, coverage, List.copyOf(entries.values()), observedAt);
    }

    private YearData fetchRequired(int year) {
        HolidayHttpTransport.Response response = http.get(url(year));
        if (response.status() == 404) {
            throw new HolidayCalendarSourceException(
                    "holiday-cn 年度 " + year + " 尚未公布（HTTP 404），不能当作无假日");
        }
        if (response.status() != 200) {
            throw new HolidayCalendarSourceException(
                    "holiday-cn 年度 " + year + " 获取失败，HTTP " + response.status());
        }
        return parseYear(year, response.body());
    }

    private Probe fetchProbe(int year) {
        HolidayHttpTransport.Response response = http.get(url(year));
        if (response.status() == 404) {
            return new Probe(year, null);
        }
        if (response.status() != 200) {
            throw new HolidayCalendarSourceException(
                    "holiday-cn 年度 " + year + " 完整度探测失败，HTTP " + response.status());
        }
        return new Probe(year, parseYear(year, response.body()));
    }

    private YearData parseYear(int expectedYear, byte[] body) {
        JsonNode root = HolidaySourceSupport.parseObject(body, "holiday-cn " + expectedYear);
        HolidaySourceSupport.rejectUnknownFields(root, ROOT_FIELDS, "holiday-cn");
        long yearValue = HolidaySourceSupport.requiredLong(root, "year", "holiday-cn");
        if (yearValue != expectedYear) {
            throw new HolidayCalendarDataException(
                    "holiday-cn JSON year=" + yearValue + " 与请求年度 "
                            + expectedYear + " 不一致");
        }
        validatePapers(root.get("papers"), expectedYear);
        List<Day> days = parseDays(root.get("days"), expectedYear);
        return new YearData(expectedYear, days, body);
    }

    private static void validatePapers(JsonNode papers, int year) {
        if (papers == null || !papers.isArray()) {
            throw new HolidayCalendarDataException("holiday-cn " + year + " papers 必须是数组");
        }
        if (papers.isEmpty() || papers.size() > 20) {
            throw new HolidayCalendarDataException(
                    "holiday-cn " + year + " papers 必须包含 1..20 个公告链接");
        }
        Set<String> seen = new HashSet<>();
        for (JsonNode paper : papers) {
            if (!paper.isString() || paper.asText().isBlank()) {
                throw new HolidayCalendarDataException(
                        "holiday-cn " + year + " papers 含非字符串或空链接");
            }
            String url = paper.asText().strip();
            try {
                URI uri = new URI(url);
                String host = uri.getHost() == null
                        ? null
                        : uri.getHost().toLowerCase(Locale.ROOT);
                if (uri.getScheme() == null || host == null
                        || (!uri.getScheme().equalsIgnoreCase("http")
                        && !uri.getScheme().equalsIgnoreCase("https"))
                        || (!host.equals("gov.cn") && !host.endsWith(".gov.cn"))
                        || uri.getUserInfo() != null) {
                    throw new HolidayCalendarDataException(
                            "holiday-cn " + year + " papers 必须指向 gov.cn 公告: " + url);
                }
            } catch (URISyntaxException ex) {
                throw new HolidayCalendarDataException(
                        "holiday-cn " + year + " papers 含非法 URL: " + url, ex);
            }
            if (!seen.add(url)) {
                throw new HolidayCalendarDataException(
                        "holiday-cn " + year + " papers 含重复 URL: " + url);
            }
        }
    }

    private static List<Day> parseDays(JsonNode days, int year) {
        if (days == null || !days.isArray()) {
            throw new HolidayCalendarDataException("holiday-cn " + year + " days 必须是数组");
        }
        if (days.isEmpty() || days.size() > 400) {
            throw new HolidayCalendarDataException(
                    "holiday-cn " + year + " days 必须包含 1..400 项");
        }
        LocalDate windowStart = LocalDate.of(year - 1, 12, 1);
        LocalDate windowEnd = LocalDate.of(year, 12, 31);
        Map<LocalDate, Day> byDate = new HashMap<>();
        for (JsonNode item : days) {
            if (!item.isObject()) {
                throw new HolidayCalendarDataException("holiday-cn days 项不是对象");
            }
            HolidaySourceSupport.rejectUnknownFields(item, DAY_FIELDS, "holiday-cn.days[]");
            String name = HolidaySourceSupport.requiredText(item, "name", "holiday-cn.days[]");
            if (name.length() > 80) {
                throw new HolidayCalendarDataException("holiday-cn 日期名称过长: " + name);
            }
            LocalDate date = HolidaySourceSupport.requiredDate(
                    item, "date", "holiday-cn.days[]");
            if (date.isBefore(windowStart) || date.isAfter(windowEnd)) {
                throw new HolidayCalendarDataException(
                        "holiday-cn 日期 " + date + " 超出公告年 " + year
                                + " 可解释范围 [" + windowStart + ", " + windowEnd + "]");
            }
            boolean offDay = HolidaySourceSupport.requiredBoolean(
                    item, "isOffDay", "holiday-cn.days[]");
            Day day = new Day(name, date, offDay);
            if (byDate.putIfAbsent(date, day) != null) {
                throw new HolidayCalendarDataException(
                        "holiday-cn 同一公告年 " + year + " 重复日期: " + date);
            }
        }
        if (byDate.values().stream().noneMatch(Day::offDay)) {
            throw new HolidayCalendarDataException(
                    "holiday-cn 年度 " + year + " 没有任何休息日，疑似不完整");
        }
        List<Day> sorted = new ArrayList<>(byDate.values());
        sorted.sort(Comparator.comparing(Day::date));
        return List.copyOf(sorted);
    }

    private static void merge(YearData payload,
                              HolidayCalendarCoverage coverage,
                              Map<LocalDate, HolidayCalendarEntry> entries) {
        for (Day day : payload.days()) {
            if (!coverage.covers(day.date())) {
                continue;
            }
            HolidayCalendarDayType type = day.offDay()
                    ? HolidayCalendarDayType.HOLIDAY_REST
                    : HolidayCalendarDayType.MAKEUP_WORK;
            entries.put(day.date(), new HolidayCalendarEntry(day.date(), type, day.name()));
        }
    }

    private String url(int year) {
        try {
            return urlTemplate.formatted(year);
        } catch (RuntimeException ex) {
            throw new HolidayCalendarSourceException(
                    "holiday-cn URL 模板无法展开年度 " + year, ex);
        }
    }

    private record Day(String name, LocalDate date, boolean offDay) {
    }

    private record YearData(int year, List<Day> days, byte[] raw) {
    }

    private record Probe(int year, YearData data) {
    }
}
