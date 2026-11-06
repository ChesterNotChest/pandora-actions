import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.nio.file.AtomicMoveNotSupportedException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardCopyOption;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.time.format.DateTimeParseException;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashMap;
import java.util.HashSet;
import java.util.HexFormat;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.TreeMap;
import java.util.regex.Pattern;

/**
 * holiday-calendar@1.5.0（CN）年度 JSON 的独立离线适配器。
 *
 * <p><b>来源边界</b>：固定使用 npm 包版本 1.5.0，不跟随 latest，不接收任意 URL。
 * 只有 {@code fetch} 命令访问公网，且必须由人工在服务端以外的离线环境执行；
 * {@code convert} 只读本地文件。服务端启动和查询不得调用本类。
 *
 * <p><b>实际结构</b>：
 * <pre>
 * {
 *   "year": 2026,
 *   "region": "CN",
 *   "dates": [
 *     {"date":"2026-01-01","name":"元旦","name_cn":"元旦",
 *      "name_en":"New Year's Day","type":"public_holiday"}
 *   ]
 * }
 * </pre>
 *
 * <p><b>跨年</b>：holiday-calendar 数据按日历年组织。任何日期只要不属于 JSON 的
 * {@code year}，即判为非法，绝不把上一/下一年的日期静默并入目标年。
 *
 * <p><b>输出</b>：原样复用现有统一快照合同：
 * {@code version/verifiedAt/coverage/entries}。type 使用公共模块真实枚举名
 * {@code HOLIDAY_REST} 与 {@code MAKEUP_WORK}；名称取 {@code name_cn}。
 */
public final class HolidayCalendar {

    public static final String SOURCE_VERSION = "1.5.0";
    public static final String SOURCE_URL_TEMPLATE =
            "https://unpkg.com/holiday-calendar@1.5.0/data/CN/%d.json";
    public static final String REPOSITORY_URL =
            "https://github.com/cg-zhou/holiday-calendar";
    public static final int MIN_YEAR = 2002;
    public static final int MAX_YEAR = 2100;
    public static final int MAX_YEARS = 50;
    private static final long MAX_SOURCE_BYTES = 4L * 1024L * 1024L;
    private static final Pattern ISO_DATE = Pattern.compile("\\d{4}-\\d{2}-\\d{2}");

    private HolidayCalendar() {
    }

    /** 可展示给离线导入执行者的预期失败。 */
    public static final class AdapterException extends RuntimeException {
        private static final long serialVersionUID = 1L;

        public AdapterException(String message) {
            super(message);
        }

        public AdapterException(String message, Throwable cause) {
            super(message, cause);
        }
    }

    /** 统一标准快照；字段名与 HolidayCalendarSourceData 对齐。 */
    public record Snapshot(
            String version,
            Instant verifiedAt,
            Coverage coverage,
            List<Entry> entries
    ) {
        public Snapshot {
            Objects.requireNonNull(version, "version");
            version = version.strip();
            if (version.isEmpty()) {
                throw new IllegalArgumentException("version 不能为空");
            }
            Objects.requireNonNull(verifiedAt, "verifiedAt");
            Objects.requireNonNull(coverage, "coverage");
            Objects.requireNonNull(entries, "entries");
            entries = List.copyOf(entries);
            LocalDate previous = null;
            for (Entry entry : entries) {
                Objects.requireNonNull(entry, "entry");
                if (!coverage.covers(entry.date())) {
                    throw new IllegalArgumentException("条目超出覆盖区间: " + entry.date());
                }
                if (previous != null && !previous.isBefore(entry.date())) {
                    throw new IllegalArgumentException("entries 必须按日期严格升序");
                }
                previous = entry.date();
            }
        }
    }

    /** 左闭右开覆盖区间。 */
    public record Coverage(LocalDate startInclusive, LocalDate endExclusive) {
        public Coverage {
            Objects.requireNonNull(startInclusive, "startInclusive");
            Objects.requireNonNull(endExclusive, "endExclusive");
            if (!startInclusive.isBefore(endExclusive)) {
                throw new IllegalArgumentException("coverage 必须满足 startInclusive < endExclusive");
            }
            if (ChronoUnit.DAYS.between(startInclusive, endExclusive) > 18_300L) {
                throw new IllegalArgumentException("覆盖区间超过约 50 年上限");
            }
        }

        public boolean covers(LocalDate date) {
            return !date.isBefore(startInclusive) && date.isBefore(endExclusive);
        }
    }

    /** 与 HolidayCalendarDayType 的当前枚举名互通。 */
    public enum Type {
        HOLIDAY_REST,
        MAKEUP_WORK
    }

    public record Entry(LocalDate date, Type type, String name) {
        public Entry {
            Objects.requireNonNull(date, "date");
            Objects.requireNonNull(type, "type");
            Objects.requireNonNull(name, "name");
            name = name.strip();
            if (name.isEmpty()) {
                throw new IllegalArgumentException("节日名称不能为空: " + date);
            }
        }
    }

    /**
     * 完整年要求 Y+1 年度文件作为“下一年度数据已存在”的完整性信号；部分模式只读
     * fromYear..toYear，覆盖终点固定为 toYear-12-01（不含），12 月及以后未知。
     */
    public enum CoverageMode {
        FULL_YEAR,
        PARTIAL_THROUGH_DECEMBER_1
    }

    private record SourceDay(String name, LocalDate date, Type type) {
    }

    private record YearData(int year, List<SourceDay> days, byte[] raw) {
    }

    /** 默认完整年。 */
    public static Snapshot convert(Path inputDirectory, int fromYear, int toYear,
                                   Instant verifiedAt) {
        return convert(inputDirectory, fromYear, toYear, verifiedAt,
                CoverageMode.FULL_YEAR);
    }

    /**
     * 将本地年度 JSON 转换为统一快照。
     *
     * @param verifiedAt 操作者显式声明的整组输入核验时间；本方法不读取系统时钟
     * @param mode 完整年或显式部分覆盖；部分覆盖不会读取 Y+1
     */
    public static Snapshot convert(Path inputDirectory, int fromYear, int toYear,
                                   Instant verifiedAt, CoverageMode mode) {
        Objects.requireNonNull(inputDirectory, "inputDirectory");
        Objects.requireNonNull(mode, "mode");
        if (verifiedAt == null) {
            throw new IllegalArgumentException(
                    "verifiedAt 必须显式提供：不得用 convert 时的当前时间冒充来源核验时间");
        }
        validateTargetRange(fromYear, toYear, mode);
        Path directory = inputDirectory.toAbsolutePath().normalize();
        if (!Files.isDirectory(directory)) {
            throw new AdapterException("输入目录不存在: " + directory);
        }

        boolean fullYear = mode == CoverageMode.FULL_YEAR;
        int lastSourceYear = fullYear ? toYear + 1 : toYear;
        Map<Integer, YearData> sources = new TreeMap<>();
        for (int year = fromYear; year <= lastSourceYear; year++) {
            sources.put(year, loadYear(directory, year));
        }

        LocalDate start = LocalDate.of(fromYear, 1, 1);
        LocalDate end = fullYear
                ? LocalDate.of(toYear + 1, 1, 1)
                : LocalDate.of(toYear, 12, 1);
        Coverage coverage = new Coverage(start, end);

        TreeMap<LocalDate, Entry> entries = new TreeMap<>();
        Set<LocalDate> seen = new HashSet<>();
        for (YearData source : sources.values()) {
            for (SourceDay day : source.days()) {
                if (!coverage.covers(day.date())) {
                    continue;
                }
                if (!seen.add(day.date())) {
                    throw new AdapterException("跨年度文件出现重复日期: " + day.date());
                }
                Entry entry = new Entry(day.date(), day.type(), day.name());
                entries.put(day.date(), entry);
            }
        }
        if (entries.values().stream().noneMatch(e -> e.type() == Type.HOLIDAY_REST)) {
            throw new AdapterException("转换结果没有任何 HOLIDAY_REST，拒绝生成空快照");
        }

        ByteArrayOutputStream merged = new ByteArrayOutputStream();
        for (YearData source : sources.values()) {
            merged.writeBytes(source.raw());
        }
        String sourceHash = sha256(merged.toByteArray());
        String version = "holiday-calendar-" + SOURCE_VERSION + "-" + fromYear
                + "-" + toYear + "-" + sourceHash.substring(0, 16);
        return new Snapshot(version, verifiedAt, coverage, List.copyOf(entries.values()));
    }

    /** 输出与现有统一快照完全相同的 JSON 结构。 */
    public static String toJson(Snapshot snapshot) {
        Objects.requireNonNull(snapshot, "snapshot");
        StringBuilder out = new StringBuilder(8192);
        out.append("{\n  \"version\": ").append(quote(snapshot.version()))
                .append(",\n  \"verifiedAt\": ").append(quote(snapshot.verifiedAt().toString()))
                .append(",\n  \"coverage\": {\n")
                .append("    \"startInclusive\": ")
                .append(quote(snapshot.coverage().startInclusive().toString()))
                .append(",\n    \"endExclusive\": ")
                .append(quote(snapshot.coverage().endExclusive().toString()))
                .append("\n  },\n  \"entries\": [");
        for (int i = 0; i < snapshot.entries().size(); i++) {
            Entry entry = snapshot.entries().get(i);
            out.append(i == 0 ? "\n" : ",\n")
                    .append("    {\n      \"date\": ")
                    .append(quote(entry.date().toString()))
                    .append(",\n      \"type\": ").append(quote(entry.type().name()))
                    .append(",\n      \"name\": ").append(quote(entry.name()))
                    .append("\n    }");
        }
        if (!snapshot.entries().isEmpty()) {
            out.append('\n');
        }
        out.append("  ]\n}\n");
        return out.toString();
    }

    /**
     * 唯一联网入口：固定 URL，下载后先严格解析，再原子写入。
     * 404 明确失败，不把未发布年度当作无假日。
     */
    public static void fetch(Path outputDirectory, int fromYear, int toYear, boolean force) {
        Objects.requireNonNull(outputDirectory, "outputDirectory");
        validateSourceRange(fromYear, toYear);
        Path directory = outputDirectory.toAbsolutePath().normalize();
        try {
            Files.createDirectories(directory);
        } catch (IOException ex) {
            throw new AdapterException("无法创建输出目录: " + directory, ex);
        }
        HttpClient client = HttpClient.newBuilder()
                .connectTimeout(Duration.ofSeconds(15))
                .followRedirects(HttpClient.Redirect.NORMAL)
                .build();
        for (int year = fromYear; year <= toYear; year++) {
            Path target = directory.resolve(year + ".json");
            if (Files.exists(target) && !force) {
                throw new AdapterException("目标已存在，未覆盖（需要时加 --force）: " + target);
            }
            String url = SOURCE_URL_TEMPLATE.formatted(year);
            HttpRequest request = HttpRequest.newBuilder(URI.create(url))
                    .timeout(Duration.ofSeconds(30))
                    .header("Accept", "application/json")
                    .header("User-Agent", "pandora-holiday-import/1 (offline operator tool)")
                    .GET()
                    .build();
            HttpResponse<byte[]> response;
            try {
                response = client.send(request, HttpResponse.BodyHandlers.ofByteArray());
            } catch (InterruptedException ex) {
                Thread.currentThread().interrupt();
                throw new AdapterException("下载年度 " + year + " 被中断", ex);
            } catch (IOException ex) {
                throw new AdapterException("下载年度 " + year + " 失败，不能当作无假日: " + url, ex);
            }
            requireHttpOk(response.statusCode(), year);
            byte[] body = response.body();
            if (body == null || body.length == 0) {
                throw new AdapterException("年度 " + year + " 响应为空，拒绝生成覆盖");
            }
            if (body.length > MAX_SOURCE_BYTES) {
                throw new AdapterException("年度 " + year + " 响应超过大小上限");
            }
            String json = new String(body, StandardCharsets.UTF_8);
            parseYear(year, json);
            writeAtomically(target, json, force);
            System.out.println("FETCHED " + year + " -> " + target);
        }
    }

    static void requireHttpOk(int status, int year) {
        if (status == 404) {
            throw new AdapterException("年度 " + year
                    + " 尚无 holiday-calendar@1.5.0 数据（HTTP 404）；"
                    + "404 不等于无假日，也不能生成完整覆盖");
        }
        if (status != 200) {
            throw new AdapterException("年度 " + year + " 下载失败，HTTP " + status);
        }
    }

    public static void main(String[] args) {
        try {
            run(args);
        } catch (AdapterException ex) {
            System.err.println("ERROR: " + ex.getMessage());
            System.exit(2);
        } catch (IllegalArgumentException ex) {
            System.err.println("USAGE: " + ex.getMessage());
            printUsage();
            System.exit(64);
        } catch (RuntimeException ex) {
            System.err.println("UNEXPECTED: " + ex.getClass().getSimpleName()
                    + ": " + ex.getMessage());
            System.exit(1);
        }
    }

    private static void run(String[] args) {
        if (args.length == 0 || "help".equals(args[0]) || "--help".equals(args[0])) {
            printUsage();
            return;
        }
        Map<String, String> options = new LinkedHashMap<>();
        Set<String> flags = new HashSet<>();
        for (int i = 1; i < args.length; i++) {
            if (!args[i].startsWith("--")) {
                throw new IllegalArgumentException("不支持的位置参数: " + args[i]);
            }
            String key = args[i].substring(2);
            if ("force".equals(key) || "partial-through-december-1".equals(key)) {
                flags.add(key);
            } else {
                if (i + 1 >= args.length || args[i + 1].startsWith("--")) {
                    throw new IllegalArgumentException("--" + key + " 缺少值");
                }
                if (options.put(key, args[++i]) != null) {
                    throw new IllegalArgumentException("参数重复: --" + key);
                }
            }
        }

        switch (args[0]) {
            case "fetch" -> {
                rejectUnknown(options, Set.of("from-year", "to-year", "out-dir"));
                rejectUnknownFlags(flags, Set.of("force"));
                fetch(Path.of(required(options, "out-dir")),
                        integer(options, "from-year"),
                        integer(options, "to-year"),
                        flags.contains("force"));
            }
            case "convert" -> {
                rejectUnknown(options, Set.of(
                        "input-dir", "from-year", "to-year", "verified-at", "out"));
                rejectUnknownFlags(flags, Set.of(
                        "force", "partial-through-december-1"));
                boolean partial = flags.contains("partial-through-december-1");
                Snapshot snapshot = convert(Path.of(required(options, "input-dir")),
                        integer(options, "from-year"),
                        integer(options, "to-year"),
                        parseVerifiedAt(required(options, "verified-at")),
                        partial
                                ? CoverageMode.PARTIAL_THROUGH_DECEMBER_1
                                : CoverageMode.FULL_YEAR);
                if (partial) {
                    System.err.println("PARTIAL COVERAGE: ["
                            + snapshot.coverage().startInclusive() + ", "
                            + snapshot.coverage().endExclusive() + "); "
                            + "12 月及以后保持未知，未读取 Y+1 文件");
                }
                if (options.containsKey("out")) {
                    Path out = Path.of(options.get("out"));
                    writeAtomically(out, toJson(snapshot), flags.contains("force"));
                    System.out.println("CONVERTED -> " + out.toAbsolutePath().normalize());
                } else {
                    System.out.print(toJson(snapshot));
                }
            }
            default -> throw new IllegalArgumentException("未知命令: " + args[0]);
        }
    }

    private static void printUsage() {
        System.out.println("""
                HolidayCalendar — holiday-calendar@1.5.0 CN 离线适配器

                用法:
                  java HolidayCalendar fetch --from-year 2026 --to-year 2027 --out-dir raw [--force]
                      唯一联网命令；固定 unpkg holiday-calendar@1.5.0，仅在离线导入环境执行。
                  java HolidayCalendar convert --input-dir raw --from-year 2026 --to-year 2026 \\
                      --verified-at 2026-11-06T09:21:39Z [--out snapshot.json] [--force] \\
                      [--partial-through-december-1]
                      只读本地 raw/<year>.json。完整年要求 Y+1；部分覆盖只读 from..to，
                      覆盖截止 toYear-12-01（不含），不读取 Y+1，12 月及以后未知。
                  java HolidayCalendar help

                输出 JSON:
                  {"version":"holiday-calendar-1.5.0-...","verifiedAt":"...",
                   "coverage":{"startInclusive":"...","endExclusive":"..."},
                   "entries":[{"date":"...","type":"HOLIDAY_REST|MAKEUP_WORK","name":"..."}]}

                holiday-calendar 按日历年组织数据；日期不在 JSON year 的源文件直接拒绝。
                缺失文件、404、空 dates、重复日期、越界日期、未知 region/type 都会失败。""");
    }

    private static void rejectUnknown(Map<String, String> options, Set<String> allowed) {
        for (String key : options.keySet()) {
            if (!allowed.contains(key)) {
                throw new IllegalArgumentException("未知参数: --" + key);
            }
        }
    }

    private static void rejectUnknownFlags(Set<String> flags, Set<String> allowed) {
        for (String flag : flags) {
            if (!allowed.contains(flag)) {
                throw new IllegalArgumentException("未知参数: --" + flag);
            }
        }
    }

    private static String required(Map<String, String> options, String key) {
        String value = options.get(key);
        if (value == null || value.isBlank()) {
            throw new IllegalArgumentException("缺少参数 --" + key);
        }
        return value;
    }

    private static int integer(Map<String, String> options, String key) {
        try {
            return Integer.parseInt(required(options, key));
        } catch (NumberFormatException ex) {
            throw new IllegalArgumentException("--" + key + " 必须是整数");
        }
    }

    /**
     * 显式核验时间：ISO-8601，且只接受 UTC 偏移（输出规范化为 Z）。
     * 未提供、无时区或非 UTC 偏移均拒绝。
     */
    static Instant parseVerifiedAt(String raw) {
        if (raw == null || raw.isBlank()) {
            throw new IllegalArgumentException(
                    "--verified-at 必填：必须提供输入文件通过人工/来源核验的真实时间");
        }
        String value = raw.strip();
        try {
            OffsetDateTime parsed = OffsetDateTime.parse(value);
            if (!ZoneOffset.UTC.equals(parsed.getOffset())) {
                throw new IllegalArgumentException(
                        "--verified-at 必须是 UTC（Z 或 +00:00），不接受其他时区偏移: " + value);
            }
            return parsed.toInstant();
        } catch (DateTimeParseException ex) {
            throw new IllegalArgumentException(
                    "--verified-at 格式非法，必须是 ISO-8601 UTC，例如 2026-11-06T09:21:39Z: "
                            + value);
        }
    }

    private static void validateSourceRange(int fromYear, int toYear) {
        if (fromYear < MIN_YEAR || toYear > MAX_YEAR || fromYear > toYear) {
            throw new IllegalArgumentException("年度范围必须在 " + MIN_YEAR + ".." + MAX_YEAR
                    + " 且 from-year <= to-year");
        }
        if (toYear - fromYear + 1 > MAX_YEARS) {
            throw new IllegalArgumentException("一次最多处理 " + MAX_YEARS + " 个公告年");
        }
    }

    private static void validateTargetRange(int fromYear, int toYear, CoverageMode mode) {
        validateSourceRange(fromYear, toYear);
        if (mode == CoverageMode.FULL_YEAR && toYear >= MAX_YEAR) {
            throw new IllegalArgumentException("完整目标年 " + toYear
                    + " 需要下一年度文件，超出支持范围；如只需到 12-01 请显式使用部分覆盖");
        }
    }

    private static YearData loadYear(Path directory, int year) {
        Path path = directory.resolve(year + ".json");
        if (!Files.isRegularFile(path)) {
            throw new AdapterException("缺少 " + year + ".json；完整年需要 Y 和 Y+1。"
                    + "若只接受截至 Y-12-01（不含）的部分覆盖，可显式使用 "
                    + "--partial-through-december-1，但仍必须有已核验的 Y.json。"
                    + "缺失文件、404、空文件或空数据都不能当作无假日。");
        }
        try {
            long size = Files.size(path);
            if (size > MAX_SOURCE_BYTES) {
                throw new AdapterException("来源文件超过大小上限: " + path);
            }
            byte[] raw = Files.readAllBytes(path);
            if (raw.length == 0) {
                throw new AdapterException("来源文件为空: " + path);
            }
            String text = new String(raw, StandardCharsets.UTF_8);
            if (text.startsWith("\uFEFF")) {
                text = text.substring(1);
            }
            List<SourceDay> days = parseYear(year, text);
            return new YearData(year, days, raw);
        } catch (AdapterException ex) {
            throw ex;
        } catch (IOException ex) {
            throw new AdapterException("读取来源失败: " + path, ex);
        }
    }

    /** 严格解析 holiday-calendar 的 year/region/dates[name,name_cn,name_en,type]。 */
    static List<SourceDay> parseYear(int expectedYear, String json) {
        Object root = new Json(json).parse();
        Map<String, Object> object = object(root, "$");
        rejectFields(object, Set.of("year", "region", "dates"), "$");

        long yearValue = integer(object, "year", "$");
        if (yearValue != expectedYear) {
            throw new AdapterException("JSON year=" + yearValue + " 与文件/请求年度 "
                    + expectedYear + " 不一致");
        }
        Object regionValue = object.get("region");
        if (!(regionValue instanceof String region) || !"CN".equals(region)) {
            throw new AdapterException("region 必须是 CN，实际: " + regionValue);
        }
        List<Object> rawDates = array(object.get("dates"), "$.dates");
        if (rawDates.isEmpty()) {
            throw new AdapterException("年度 " + expectedYear + " 的 dates 为空；"
                    + "空数组不能证明没有假日，不能生成完整覆盖");
        }
        if (rawDates.size() > 400) {
            throw new AdapterException("年度 " + expectedYear + " 的 dates 行数异常");
        }

        LocalDate windowStart = LocalDate.of(expectedYear, 1, 1);
        LocalDate windowEnd = LocalDate.of(expectedYear, 12, 31);
        Map<LocalDate, SourceDay> byDate = new HashMap<>();
        for (Object item : rawDates) {
            Map<String, Object> day = object(item, "$.dates[]");
            rejectFields(day,
                    Set.of("date", "name", "name_cn", "name_en", "type"), "$.dates[]");
            String rawDate = text(day, "date", "$.dates[]");
            if (!ISO_DATE.matcher(rawDate).matches()) {
                throw new AdapterException("日期必须为 YYYY-MM-DD: " + rawDate);
            }
            LocalDate date;
            try {
                date = LocalDate.parse(rawDate);
            } catch (DateTimeParseException ex) {
                throw new AdapterException("非法日期: " + rawDate);
            }
            if (date.isBefore(windowStart) || date.isAfter(windowEnd)) {
                throw new AdapterException("日期 " + date + " 不属于 JSON year " + expectedYear
                        + "；holiday-calendar 按日历年组织，跨年日期必须拒绝");
            }
            String name = text(day, "name", "$.dates[]");
            String nameCn = text(day, "name_cn", "$.dates[]");
            String nameEn = text(day, "name_en", "$.dates[]");
            if (name.length() > 80 || nameCn.length() > 80 || nameEn.length() > 160) {
                throw new AdapterException("日期 " + date + " 的名称字段过长");
            }
            String rawType = text(day, "type", "$.dates[]");
            Type type = switch (rawType) {
                case "public_holiday" -> Type.HOLIDAY_REST;
                case "transfer_workday" -> Type.MAKEUP_WORK;
                default -> throw new AdapterException("未知 date type: " + rawType);
            };
            SourceDay sourceDay = new SourceDay(nameCn, date, type);
            if (byDate.putIfAbsent(date, sourceDay) != null) {
                throw new AdapterException("年度 " + expectedYear + " 含重复日期: " + date);
            }
        }
        if (byDate.values().stream().noneMatch(d -> d.type() == Type.HOLIDAY_REST)) {
            throw new AdapterException("年度 " + expectedYear + " 没有任何 public_holiday，"
                    + "疑似不完整");
        }
        List<SourceDay> days = new ArrayList<>(byDate.values());
        days.sort(Comparator.comparing(SourceDay::date));
        return List.copyOf(days);
    }

    private static void rejectFields(Map<String, Object> object, Set<String> allowed, String path) {
        for (String key : object.keySet()) {
            if (!allowed.contains(key)) {
                throw new AdapterException(path + " 含未知字段: " + key);
            }
        }
    }

    @SuppressWarnings("unchecked")
    private static Map<String, Object> object(Object value, String path) {
        if (!(value instanceof Map<?, ?>)) {
            throw new AdapterException(path + " 必须是 JSON object");
        }
        return (Map<String, Object>) value;
    }

    @SuppressWarnings("unchecked")
    private static List<Object> array(Object value, String path) {
        if (!(value instanceof List<?>)) {
            throw new AdapterException(path + " 必须是 JSON array");
        }
        return (List<Object>) value;
    }

    private static long integer(Map<String, Object> object, String field, String path) {
        Object value = object.get(field);
        if (!(value instanceof Long number)) {
            throw new AdapterException(path + "." + field + " 必须是整数");
        }
        return number;
    }

    private static String text(Map<String, Object> object, String field, String path) {
        Object value = object.get(field);
        if (!(value instanceof String text) || text.isBlank()) {
            throw new AdapterException(path + "." + field + " 必须是非空字符串");
        }
        return text.strip();
    }

    private static void writeAtomically(Path target, String content, boolean overwrite) {
        Path absolute = target.toAbsolutePath().normalize();
        Path parent = absolute.getParent();
        if (parent == null) {
            throw new AdapterException("输出路径没有父目录: " + target);
        }
        try {
            Files.createDirectories(parent);
            if (Files.exists(absolute) && !overwrite) {
                throw new AdapterException("输出已存在，未覆盖（需要时加 --force）: " + absolute);
            }
            Path temp = Files.createTempFile(parent, ".holiday-calendar-", ".tmp");
            try {
                Files.writeString(temp, content, StandardCharsets.UTF_8);
                try {
                    Files.move(temp, absolute, StandardCopyOption.ATOMIC_MOVE,
                            StandardCopyOption.REPLACE_EXISTING);
                } catch (AtomicMoveNotSupportedException ex) {
                    Files.move(temp, absolute, StandardCopyOption.REPLACE_EXISTING);
                }
            } finally {
                Files.deleteIfExists(temp);
            }
        } catch (AdapterException ex) {
            throw ex;
        } catch (IOException ex) {
            throw new AdapterException("写入失败: " + absolute, ex);
        }
    }

    private static String sha256(byte[] bytes) {
        try {
            return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(bytes));
        } catch (NoSuchAlgorithmException ex) {
            throw new IllegalStateException("JDK 缺少 SHA-256", ex);
        }
    }

    private static String quote(String value) {
        StringBuilder out = new StringBuilder(value.length() + 2).append('"');
        for (int i = 0; i < value.length(); i++) {
            char c = value.charAt(i);
            switch (c) {
                case '"' -> out.append("\\\"");
                case '\\' -> out.append("\\\\");
                case '\n' -> out.append("\\n");
                case '\r' -> out.append("\\r");
                case '\t' -> out.append("\\t");
                default -> {
                    if (c < 0x20) {
                        out.append("\\u").append(String.format(Locale.ROOT, "%04x", (int) c));
                    } else {
                        out.append(c);
                    }
                }
            }
        }
        return out.append('"').toString();
    }

    /** 最小严格 JSON 解析器；避免为独立工具引入第三方依赖。 */
    private static final class Json {
        private final String text;
        private int index;

        Json(String text) {
            this.text = text;
        }

        Object parse() {
            Object value = value(0);
            skipWhitespace();
            if (index != text.length()) {
                fail("根节点后还有多余内容");
            }
            return value;
        }

        private Object value(int depth) {
            if (depth > 50) {
                fail("JSON 嵌套过深");
            }
            skipWhitespace();
            if (index >= text.length()) {
                fail("JSON 意外结束");
            }
            char c = text.charAt(index);
            return switch (c) {
                case '{' -> object(depth + 1);
                case '[' -> array(depth + 1);
                case '"' -> string();
                case 't' -> literal("true", Boolean.TRUE);
                case 'f' -> literal("false", Boolean.FALSE);
                case 'n' -> literal("null", null);
                default -> {
                    if (c == '-' || (c >= '0' && c <= '9')) {
                        yield number();
                    }
                    throw fail("非法 JSON 值");
                }
            };
        }

        private Map<String, Object> object(int depth) {
            expect('{');
            Map<String, Object> result = new LinkedHashMap<>();
            skipWhitespace();
            if (peek('}')) {
                index++;
                return result;
            }
            while (true) {
                skipWhitespace();
                if (!peek('"')) {
                    fail("object 的键必须是字符串");
                }
                String key = string();
                skipWhitespace();
                expect(':');
                Object value = value(depth);
                if (result.containsKey(key)) {
                    fail("JSON 重复键: " + key);
                }
                result.put(key, value);
                skipWhitespace();
                if (peek('}')) {
                    index++;
                    return result;
                }
                expect(',');
            }
        }

        private List<Object> array(int depth) {
            expect('[');
            List<Object> result = new ArrayList<>();
            skipWhitespace();
            if (peek(']')) {
                index++;
                return result;
            }
            while (true) {
                result.add(value(depth));
                skipWhitespace();
                if (peek(']')) {
                    index++;
                    return result;
                }
                expect(',');
            }
        }

        private String string() {
            expect('"');
            StringBuilder out = new StringBuilder();
            while (index < text.length()) {
                char c = text.charAt(index++);
                if (c == '"') {
                    return out.toString();
                }
                if (c < 0x20) {
                    fail("字符串含未转义控制字符");
                }
                if (c != '\\') {
                    out.append(c);
                    continue;
                }
                if (index >= text.length()) {
                    fail("字符串转义不完整");
                }
                char escape = text.charAt(index++);
                switch (escape) {
                    case '"' -> out.append('"');
                    case '\\' -> out.append('\\');
                    case '/' -> out.append('/');
                    case 'b' -> out.append('\b');
                    case 'f' -> out.append('\f');
                    case 'n' -> out.append('\n');
                    case 'r' -> out.append('\r');
                    case 't' -> out.append('\t');
                    case 'u' -> {
                        if (index + 4 > text.length()) {
                            fail("\\u 转义不完整");
                        }
                        try {
                            out.append((char) Integer.parseInt(
                                    text.substring(index, index + 4), 16));
                        } catch (NumberFormatException ex) {
                            fail("\\u 转义不是十六进制");
                        }
                        index += 4;
                    }
                    default -> fail("非法字符串转义: \\" + escape);
                }
            }
            throw fail("字符串未闭合");
        }

        private Object number() {
            int start = index;
            if (peek('-')) {
                index++;
            }
            int digitsStart = index;
            while (index < text.length() && Character.isDigit(text.charAt(index))) {
                index++;
            }
            if (index == digitsStart) {
                fail("非法数字");
            }
            if (index < text.length()) {
                char c = text.charAt(index);
                if (c == '.' || c == 'e' || c == 'E') {
                    fail("只支持整数，不支持小数或指数");
                }
            }
            try {
                return Long.parseLong(text.substring(start, index));
            } catch (NumberFormatException ex) {
                fail("数字超出范围");
                return null;
            }
        }

        private Object literal(String expected, Object value) {
            if (!text.startsWith(expected, index)) {
                fail("非法 JSON 字面量");
            }
            index += expected.length();
            return value;
        }

        private void expect(char c) {
            skipWhitespace();
            if (index >= text.length() || text.charAt(index) != c) {
                fail("期望 '" + c + "'");
            }
            index++;
        }

        private boolean peek(char c) {
            return index < text.length() && text.charAt(index) == c;
        }

        private void skipWhitespace() {
            while (index < text.length()) {
                char c = text.charAt(index);
                if (c == ' ' || c == '\n' || c == '\r' || c == '\t') {
                    index++;
                } else {
                    return;
                }
            }
        }

        private AdapterException fail(String message) {
            int line = 1;
            int column = 1;
            for (int i = 0; i < Math.min(index, text.length()); i++) {
                if (text.charAt(i) == '\n') {
                    line++;
                    column = 1;
                } else {
                    column++;
                }
            }
            throw new AdapterException("JSON 非法（行 " + line + "，列 " + column + "）: "
                    + message);
        }
    }
}
