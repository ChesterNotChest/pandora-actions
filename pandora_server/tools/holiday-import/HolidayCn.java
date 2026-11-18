import java.io.IOException;
import java.net.URI;
import java.net.URISyntaxException;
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
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashMap;
import java.util.HashSet;
import java.util.HexFormat;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.TreeMap;
import java.util.regex.Pattern;

/**
 * NateScarlet/holiday-cn 年度 JSON 的独立离线适配器。
 *
 * <p><b>边界</b>：本文件不是服务端源码，不参与 pandora_server 的 Maven 构建。只有
 * {@code fetch} 命令会访问公网，且必须由人工在离线导入环境执行；{@code convert} 只读本地
 * 文件。服务端启动、查询和快照读取都不得调用本类。
 *
 * <p><b>输出</b>：顶层包含 version、verifiedAt、coverage、entries，可直接映射为
 * {@code com.pandora.server.services.holiday.HolidayCalendarSourceData}。type 使用公共模块
 * 的真实枚举名：{@code HOLIDAY_REST} 和 {@code MAKEUP_WORK}。普通周末由服务端在 coverage
 * 内按星期六/星期日补齐，因此不写入 entries。{@code verifiedAt} 必须由操作者显式提供，
 * 绝不由 convert/服务启动时的系统时钟生成或刷新。
 *
 * <p><b>覆盖规则</b>：要声明目标年 Y 的完整覆盖，必须同时读取 Y.json 和 Y+1.json。
 * Y+1 可能包含 Y 年 12 月的跨年日期，也可能证明 Y 年 12 月没有额外安排。默认完整模式
 * 缺少 Y+1、年度 404、空 days、公告年不符、日期越界或跨文件冲突都直接失败。
 * 如果下一年度公告尚不存在，调用方必须显式选择
 * {@link CoverageMode#PARTIAL_THROUGH_DECEMBER_1}：只读取已核验的 Y 文件，覆盖截止
 * Y-12-01（不含），12 月及以后保持未知；绝不用当前年数据或空文件补出 12 月。
 */
public final class HolidayCn {

    public static final String SOURCE_URL_TEMPLATE =
            "https://raw.githubusercontent.com/NateScarlet/holiday-cn/master/%d.json";
    public static final String REPOSITORY_URL =
            "https://github.com/NateScarlet/holiday-cn";
    public static final int MIN_YEAR = 2000;
    public static final int MAX_YEAR = 2100;
    public static final int MAX_YEARS = 50;
    private static final long MAX_SOURCE_BYTES = 4L * 1024L * 1024L;
    private static final Pattern ISO_DATE = Pattern.compile("\\d{4}-\\d{2}-\\d{2}");

    private HolidayCn() {
    }

    /** 转换失败。全部是可直接展示给执行导入的人的可预期错误。 */
    public static final class AdapterException extends RuntimeException {
        private static final long serialVersionUID = 1L;

        public AdapterException(String message) {
            super(message);
        }

        public AdapterException(String message, Throwable cause) {
            super(message, cause);
        }
    }

    /** 标准快照；字段名与 HolidayCalendarSourceData 完全对齐。 */
    public record Snapshot(
            String version,
            Instant verifiedAt,
            Coverage coverage,
            List<Entry> entries,
            List<Conflict> conflicts
    ) {
        public Snapshot(String version, Instant verifiedAt, Coverage coverage,
                        List<Entry> entries) {
            this(version, verifiedAt, coverage, entries, List.of());
        }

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
            conflicts = List.copyOf(Objects.requireNonNull(conflicts, "conflicts"));
            for (Conflict conflict : conflicts) {
                Objects.requireNonNull(conflict, "conflict");
                if (!coverage.covers(conflict.date())) {
                    throw new IllegalArgumentException("冲突日期超出覆盖区间: " + conflict.date());
                }
            }
        }
    }

    /** 同一日期在两个公告年中的明确冲突证据。 */
    public record Conflict(
            LocalDate date,
            Type existingType,
            String existingName,
            Type candidateType,
            String candidateName,
            String evidence
    ) {
        public Conflict {
            Objects.requireNonNull(date, "date");
            Objects.requireNonNull(existingType, "existingType");
            Objects.requireNonNull(candidateType, "candidateType");
            Objects.requireNonNull(evidence, "evidence");
            evidence = evidence.strip();
            if (evidence.isEmpty()) {
                throw new IllegalArgumentException("冲突证据不能为空");
            }
        }
    }

    /** 左闭右开覆盖区间，语义与 HolidayCalendarCoverage 一致。 */
    public record Coverage(LocalDate startInclusive, LocalDate endExclusive) {
        public Coverage {
            Objects.requireNonNull(startInclusive, "startInclusive");
            Objects.requireNonNull(endExclusive, "endExclusive");
            if (!startInclusive.isBefore(endExclusive)) {
                throw new IllegalArgumentException("coverage 必须满足 startInclusive < endExclusive");
            }
            if (java.time.temporal.ChronoUnit.DAYS.between(startInclusive, endExclusive) > 18_300L) {
                throw new IllegalArgumentException("覆盖区间超过约 50 年上限");
            }
        }

        public boolean covers(LocalDate date) {
            return !date.isBefore(startInclusive) && date.isBefore(endExclusive);
        }
    }

    /** 与 HolidayCalendarDayType 的同名枚举值互通。 */
    public enum Type {
        HOLIDAY_REST,
        MAKEUP_WORK
    }

    /**
     * 目标年 Y 的覆盖模式。
     *
     * <ul>
     *   <li>{@link #FULL_YEAR}：必须读取 Y.json 与 Y+1.json，覆盖到 (Y+1)-01-01；</li>
     *   <li>{@link #PARTIAL_THROUGH_DECEMBER_1}：只读取已核验的 Y 文件，覆盖到
     *       Y-12-01（不含）。12 月及以后未知，不能把来源文件里的 12 月日期当作已证明覆盖。</li>
     * </ul>
     */
    public enum CoverageMode {
        FULL_YEAR,
        PARTIAL_THROUGH_DECEMBER_1
    }

    /** 显式异常日；普通日不进入 entries。 */
    public record Entry(LocalDate date, Type type, String name) {
        public Entry {
            Objects.requireNonNull(date, "date");
            Objects.requireNonNull(type, "type");
            Objects.requireNonNull(name, "name");
            name = name.strip();
            if (name.isEmpty()) {
                throw new IllegalArgumentException("公告日名称不能为空: " + date);
            }
        }
    }

    private record Day(String name, LocalDate date, boolean offDay) {
    }

    private record YearData(int year, List<String> papers, List<Day> days, String sha256) {
    }

    /**
     * 从本地目录读取 fromYear..toYear+1 年度 JSON，生成目标区间
     * {@code [fromYear-01-01 或首个跨年日期, (toYear+1)-01-01)} 的标准快照。
     *
     * @param verifiedAt 操作者声明的整组输入核验时间，必须是显式提供的真实时间；
     *                   本方法不使用系统时钟，也不会自动刷新旧快照的时间
     */
    public static Snapshot convert(Path inputDirectory, int fromYear, int toYear,
                                   Instant verifiedAt) {
        return convert(inputDirectory, fromYear, toYear, verifiedAt,
                CoverageMode.FULL_YEAR);
    }

    /**
     * 显式选择覆盖模式。默认完整年；只有调用方明确要求部分覆盖时，才允许不读取 Y+1。
     *
     * <p>部分模式只加载 fromYear..toYear，覆盖终点固定为 toYear-12-01（不含）。
     * 即使输入目录里存在 toYear+1.json，也不会被读取或用来自动扩展覆盖；因此不会把
     * 2027 年 12 月误标为已知。需要完整年时仍必须使用 {@link CoverageMode#FULL_YEAR}
     * 并提供 Y+1 文件。
     */
    public static Snapshot convert(Path inputDirectory, int fromYear, int toYear,
                                   Instant verifiedAt, CoverageMode coverageMode) {
        return convertInternal(inputDirectory, fromYear, toYear, verifiedAt,
                coverageMode, false);
    }

    /**
     * 与 {@link #convert(Path, int, int, Instant, CoverageMode)} 相同，但把跨公告年
     * 冲突保留为证据，不静默选择也不整份丢弃。
     *
     * <p>冲突日期不进入 {@code entries}，由服务端查询层标为 UNKNOWN；其余日期仍可
     * 正常发布。调用方可用 {@link #toJson(Snapshot)} 写出带 {@code conflicts} 的本地
     * 快照。
     */
    public static Snapshot convertPreservingConflicts(
            Path inputDirectory, int fromYear, int toYear,
            Instant verifiedAt, CoverageMode coverageMode) {
        return convertInternal(inputDirectory, fromYear, toYear, verifiedAt,
                coverageMode, true);
    }

    private static Snapshot convertInternal(Path inputDirectory, int fromYear, int toYear,
                                            Instant verifiedAt, CoverageMode coverageMode,
                                            boolean preserveConflicts) {
        Objects.requireNonNull(inputDirectory, "inputDirectory");
        Objects.requireNonNull(coverageMode, "coverageMode");
        if (verifiedAt == null) {
            throw new IllegalArgumentException(
                    "verifiedAt 必须显式提供：不得用 convert 时的当前时间冒充来源核验时间");
        }
        validateTargetRange(fromYear, toYear, coverageMode);
        Path directory = inputDirectory.toAbsolutePath().normalize();
        if (!Files.isDirectory(directory)) {
            throw new AdapterException("输入目录不存在: " + directory);
        }

        boolean fullYear = coverageMode == CoverageMode.FULL_YEAR;
        int lastSourceYear = fullYear ? toYear + 1 : toYear;
        Map<Integer, YearData> sources = new TreeMap<>();
        for (int year = fromYear; year <= lastSourceYear; year++) {
            sources.put(year, loadYear(directory, year));
        }

        LocalDate start = LocalDate.of(fromYear, 1, 1);
        for (Day day : sources.get(fromYear).days()) {
            if (day.date().isBefore(start)) {
                start = day.date();
            }
        }
        LocalDate end = fullYear
                ? LocalDate.of(toYear + 1, 1, 1)
                : LocalDate.of(toYear, 12, 1);
        Coverage coverage = new Coverage(start, end);

        TreeMap<LocalDate, Entry> entries = new TreeMap<>();
        Map<LocalDate, Integer> sourceYear = new HashMap<>();
        List<Conflict> conflicts = new ArrayList<>();
        Set<LocalDate> conflicted = new HashSet<>();
        for (YearData source : sources.values()) {
            for (Day day : source.days()) {
                if (!coverage.covers(day.date()) || conflicted.contains(day.date())) {
                    continue;
                }
                Type type = day.offDay() ? Type.HOLIDAY_REST : Type.MAKEUP_WORK;
                Entry candidate = new Entry(day.date(), type, day.name());
                Entry existing = entries.get(day.date());
                if (existing != null) {
                    if (existing.type() == candidate.type()
                            && Objects.equals(existing.name(), candidate.name())) {
                        continue; // 两个年度文件的一致重复，保留一条。
                    }
                    String evidence = "跨公告年冲突 " + day.date()
                            + " 在 " + sourceYear.get(day.date()) + " 与 " + source.year()
                            + " 中分别被标为 " + existing.type() + "/" + existing.name()
                            + " 和 " + candidate.type() + "/" + candidate.name();
                    if (preserveConflicts) {
                        entries.remove(day.date());
                        sourceYear.remove(day.date());
                        conflicted.add(day.date());
                        conflicts.add(new Conflict(day.date(),
                                existing.type(), existing.name(),
                                candidate.type(), candidate.name(), evidence));
                        continue;
                    }
                    throw new AdapterException(evidence + "；拒绝静默选择。");
                }
                entries.put(day.date(), candidate);
                sourceYear.put(day.date(), source.year());
            }
        }
        if (entries.values().stream().noneMatch(e -> e.type() == Type.HOLIDAY_REST)) {
            throw new AdapterException("转换结果没有任何 HOLIDAY_REST，拒绝生成空节假日快照");
        }

        StringBuilder seed = new StringBuilder("holiday-cn-adapter/v1\n")
                .append("mode=").append(coverageMode.name()).append('\n')
                .append(fromYear).append("..").append(toYear).append('\n');
        sources.forEach((year, data) -> seed.append(year).append(':')
                .append(data.sha256()).append('\n'));
        for (Conflict conflict : conflicts) {
            seed.append("conflict=").append(conflict.date()).append(':')
                    .append(conflict.existingType()).append('/').append(conflict.existingName())
                    .append("->").append(conflict.candidateType()).append('/')
                    .append(conflict.candidateName()).append('\n');
        }
        String digest = sha256(seed.toString().getBytes(StandardCharsets.UTF_8));
        String version = "holiday-cn-" + fromYear + "-" + toYear + "-"
                + digest.substring(0, 16);
        // version 标识来源内容与目标范围；verifiedAt 是独立的新鲜度声明，不参与内容版本。
        return new Snapshot(version, verifiedAt, coverage,
                List.copyOf(entries.values()), List.copyOf(conflicts));
    }

    /** 输出可直接交给本地 loader 的标准 JSON。 */
    public static String toJson(Snapshot snapshot) {
        Objects.requireNonNull(snapshot, "snapshot");
        StringBuilder out = new StringBuilder(4096);
        out.append("{\n  \"version\": ").append(quote(snapshot.version()))
                .append(",\n  \"verifiedAt\": ").append(quote(snapshot.verifiedAt().toString()))
                .append(",\n  \"coverage\": {\n")
                .append("    \"startInclusive\": ").append(quote(snapshot.coverage().startInclusive().toString()))
                .append(",\n    \"endExclusive\": ").append(quote(snapshot.coverage().endExclusive().toString()))
                .append("\n  },\n  \"entries\": [");
        for (int i = 0; i < snapshot.entries().size(); i++) {
            Entry entry = snapshot.entries().get(i);
            out.append(i == 0 ? "\n" : ",\n")
                    .append("    {\n      \"date\": ").append(quote(entry.date().toString()))
                    .append(",\n      \"type\": ").append(quote(entry.type().name()))
                    .append(",\n      \"name\": ").append(quote(entry.name()))
                    .append("\n    }");
        }
        if (!snapshot.entries().isEmpty()) {
            out.append('\n');
        }
        out.append("  ]");
        if (!snapshot.conflicts().isEmpty()) {
            out.append(",\n  \"conflicts\": [");
            for (int i = 0; i < snapshot.conflicts().size(); i++) {
                Conflict conflict = snapshot.conflicts().get(i);
                out.append(i == 0 ? "\n" : ",\n")
                        .append("    {\n      \"date\": ")
                        .append(quote(conflict.date().toString()))
                        .append(",\n      \"existingType\": ")
                        .append(quote(conflict.existingType().name()))
                        .append(",\n      \"existingName\": ")
                        .append(nullableQuote(conflict.existingName()))
                        .append(",\n      \"candidateType\": ")
                        .append(quote(conflict.candidateType().name()))
                        .append(",\n      \"candidateName\": ")
                        .append(nullableQuote(conflict.candidateName()))
                        .append(",\n      \"evidence\": ")
                        .append(quote(conflict.evidence()))
                        .append("\n    }");
            }
            out.append("\n  ]");
        }
        out.append("\n}\n");
        return out.toString();
    }

    private static String nullableQuote(String value) {
        return value == null ? "null" : quote(value);
    }

    /**
     * 唯一联网入口：按公告年抓取原始 JSON，校验后原子写入 outDir/&lt;year&gt;.json。
     * 404 明确失败，绝不把未公布年度当作无假日。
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
            parseYear(year, json); // 下载后立即校验，坏 JSON 不落盘。
            writeAtomically(target, json, force);
            System.out.println("FETCHED " + year + " -> " + target);
        }
    }

    /** fetch 的 HTTP 状态校验；404 单独表达“年度尚未公布/不可用”。 */
    static void requireHttpOk(int status, int year) {
        if (status == 404) {
            throw new AdapterException("年度 " + year
                    + " 尚无 holiday-cn 数据（HTTP 404）；404 不等于无假日，也不能生成完整覆盖");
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
            if ("force".equals(key) || "partial-through-december-1".equals(key)
                    || "preserve-conflicts".equals(key)
                    || "strict-conflicts".equals(key)) {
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
                        "force", "partial-through-december-1", "preserve-conflicts",
                        "strict-conflicts"));
                boolean partial = flags.contains("partial-through-december-1");
                // 正式导入默认保留冲突证据，避免记录只留在失败日志里而到不了查询层。
                boolean preserveConflicts = !flags.contains("strict-conflicts");
                Snapshot snapshot = preserveConflicts
                        ? convertPreservingConflicts(
                                Path.of(required(options, "input-dir")),
                                integer(options, "from-year"),
                                integer(options, "to-year"),
                                parseVerifiedAt(required(options, "verified-at")),
                                partial
                                        ? CoverageMode.PARTIAL_THROUGH_DECEMBER_1
                                        : CoverageMode.FULL_YEAR)
                        : convert(Path.of(required(options, "input-dir")),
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
                HolidayCn — holiday-cn 年度 JSON 离线适配器

                用法:
                  java HolidayCn fetch --from-year 2026 --to-year 2027 --out-dir raw [--force]
                      唯一联网命令；只在服务端以外的离线导入环境执行。
                  java HolidayCn convert --input-dir raw --from-year 2026 --to-year 2026 \\
                      --verified-at 2026-11-06T12:00:00Z [--out snapshot.json] [--force] \\
                      [--partial-through-december-1] [--strict-conflicts]
                      只读本地 raw/<year>.json。完整年要求 Y.json 与 Y+1.json；缺失直接失败。
                      --partial-through-december-1 明确只覆盖到 toYear-12-01（不含），
                      只读 fromYear..toYear，2027 可用于 1–11 月，12 月及以后未知。
                      默认把跨公告年冲突写入 conflicts 证据，冲突日期不进入 entries；
                      --strict-conflicts 恢复整份失败。--preserve-conflicts 仍兼容接受。
                      --verified-at 必填，是整组输入的真实核验时间（ISO UTC），不由系统时钟生成。
                  java HolidayCn help

                输出 JSON:
                  {"version":"...","verifiedAt":"2026-11-06T12:00:00Z",
                   "coverage":{"startInclusive":"...","endExclusive":"..."},
                   "entries":[{"date":"...","type":"HOLIDAY_REST|MAKEUP_WORK","name":"..."}],
                   "conflicts":[{"date":"...","existingType":"...","existingName":"...",
                                 "candidateType":"...","candidateName":"...","evidence":"..."}]}

                默认完整覆盖需要 Y.json 与 Y+1.json。部分覆盖必须显式使用
                --partial-through-december-1，终点固定为 toYear-12-01（不含），
                即使目录里存在 Y+1 也不会读取。404、空 days、年度不符、日期越界和
                缺失完整年所需文件都不会生成“部分但看似完整”的快照；默认保留跨年冲突
                证据并交由查询层标 UNKNOWN，--strict-conflicts 才整份失败。""");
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
     * 显式核验时间：只接受 ISO-8601 且 UTC 偏移的即时时间。
     * 输出统一规范化为 {@link Instant#toString()}（以 Z 结尾，可能有小数秒）。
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
                    "--verified-at 格式非法，必须是 ISO-8601 UTC，例如 2026-11-06T12:00:00Z: "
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

    private static void validateTargetRange(int fromYear, int toYear,
                                            CoverageMode coverageMode) {
        validateSourceRange(fromYear, toYear);
        if (coverageMode == CoverageMode.FULL_YEAR && toYear >= MAX_YEAR) {
            throw new IllegalArgumentException("完整目标年 " + toYear
                    + " 需要下一年度文件，超出支持范围；如只需到 12-01 请显式使用部分覆盖");
        }
    }

    private static YearData loadYear(Path directory, int year) {
        Path path = directory.resolve(year + ".json");
        if (!Files.isRegularFile(path)) {
            throw new AdapterException("缺少 " + year + ".json；完整年需要 Y 和 Y+1 两个公告年文件。"
                    + "若只接受截至 Y-12-01（不含）的部分覆盖，可显式使用 "
                    + "--partial-through-december-1，但仍必须有已核验的 Y.json。"
                    + "缺失文件、404、空文件或空数据都不能当作无假日。");
        }
        try {
            long size = Files.size(path);
            if (size > MAX_SOURCE_BYTES) {
                throw new AdapterException("来源文件超过大小上限: " + path);
            }
            byte[] bytes = Files.readAllBytes(path);
            if (bytes.length == 0) {
                throw new AdapterException("来源文件为空: " + path);
            }
            String text = new String(bytes, StandardCharsets.UTF_8);
            if (text.startsWith("\uFEFF")) {
                text = text.substring(1);
            }
            YearData parsed = parseYear(year, text);
            return new YearData(parsed.year(), parsed.papers(), parsed.days(),
                    sha256(bytes));
        } catch (AdapterException ex) {
            throw ex;
        } catch (IOException ex) {
            throw new AdapterException("读取来源失败: " + path, ex);
        }
    }

    /** 严格解析实际 holiday-cn 结构：year/papers/days[{name,date,isOffDay}]。 */
    static YearData parseYear(int expectedYear, String json) {
        Object root = new Json(json).parse();
        Map<String, Object> object = object(root, "$");
        rejectFields(object, Set.of("$schema", "$id", "year", "papers", "days"), "$");

        long yearValue = integer(object, "year", "$");
        if (yearValue != expectedYear) {
            throw new AdapterException("JSON year=" + yearValue + " 与文件/请求年度 "
                    + expectedYear + " 不一致");
        }
        List<String> papers = papers(object.get("papers"));
        List<Day> days = days(object.get("days"), expectedYear);
        return new YearData(expectedYear, papers, days, "");
    }

    private static List<String> papers(Object value) {
        List<Object> raw = array(value, "$.papers");
        if (raw.isEmpty() || raw.size() > 20) {
            throw new AdapterException("papers 必须包含 1..20 个国务院公告 URL");
        }
        List<String> papers = new ArrayList<>();
        Set<String> seen = new HashSet<>();
        for (Object item : raw) {
            if (!(item instanceof String text)) {
                throw new AdapterException("papers 的每一项必须是字符串");
            }
            String url = text.strip();
            try {
                URI uri = new URI(url);
                String host = uri.getHost() == null
                        ? null
                        : uri.getHost().toLowerCase(java.util.Locale.ROOT);
                if (uri.getScheme() == null || host == null
                        || (!uri.getScheme().equalsIgnoreCase("http")
                        && !uri.getScheme().equalsIgnoreCase("https"))
                        || (!host.equals("gov.cn") && !host.endsWith(".gov.cn"))
                        || uri.getUserInfo() != null) {
                    throw new AdapterException("papers 必须指向 gov.cn 的 HTTP(S) 公告: " + url);
                }
            } catch (URISyntaxException ex) {
                throw new AdapterException("papers 含非法 URL: " + url);
            }
            if (!seen.add(url)) {
                throw new AdapterException("papers 含重复 URL: " + url);
            }
            papers.add(url);
        }
        return List.copyOf(papers);
    }

    private static List<Day> days(Object value, int year) {
        List<Object> raw = array(value, "$.days");
        if (raw.isEmpty()) {
            throw new AdapterException("年度 " + year + " 的 days 为空；空数组不能证明该年"
                    + "没有假日，不能生成完整覆盖");
        }
        if (raw.size() > 400) {
            throw new AdapterException("年度 " + year + " 的 days 行数异常");
        }
        LocalDate windowStart = LocalDate.of(year - 1, 12, 1);
        LocalDate windowEnd = LocalDate.of(year, 12, 31);
        Map<LocalDate, Day> byDate = new HashMap<>();
        for (Object item : raw) {
            Map<String, Object> object = object(item, "$.days[]");
            rejectFields(object, Set.of("name", "date", "isOffDay"), "$.days[]");
            String name = text(object, "name", "$.days[]");
            String rawDate = text(object, "date", "$.days[]");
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
                throw new AdapterException("日期 " + date + " 超出公告年 " + year
                        + " 可解释的范围 [" + windowStart + ", " + windowEnd
                        + "]；跨年只允许上一年 12 月");
            }
            Object off = object.get("isOffDay");
            if (!(off instanceof Boolean)) {
                throw new AdapterException("isOffDay 必须是 boolean: " + date);
            }
            Day day = new Day(name, date, (Boolean) off);
            if (byDate.putIfAbsent(date, day) != null) {
                throw new AdapterException("同一公告年内重复日期: " + date);
            }
        }
        if (byDate.values().stream().noneMatch(Day::offDay)) {
            throw new AdapterException("年度 " + year + " 没有任何休息日，疑似不完整");
        }
        List<Day> days = new ArrayList<>(byDate.values());
        days.sort(Comparator.comparing(Day::date));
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
            Path temp = Files.createTempFile(parent, ".holiday-cn-", ".tmp");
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
                        out.append("\\u").append(String.format("%04x", (int) c));
                    } else {
                        out.append(c);
                    }
                }
            }
        }
        return out.append('"').toString();
    }

    /**
     * 最小严格 JSON 解析器，避免给独立工具引入依赖；只接受实际来源需要的类型。
     * 重复键、尾随内容、未知结构均由上层拒绝。
     */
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
                            out.append((char) Integer.parseInt(text.substring(index, index + 4), 16));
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
