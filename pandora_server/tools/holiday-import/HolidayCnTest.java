import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Instant;
import java.time.LocalDate;
import java.util.Comparator;
import java.util.List;

/**
 * 无第三方依赖的测试入口。
 *
 * <p>运行：{@code javac -encoding UTF-8 HolidayCn.java HolidayCnTest.java && java HolidayCnTest}
 * 测试只写临时目录，不访问网络。样本字段结构与 2023/2024/2026/2027 年真实
 * holiday-cn JSON 一致（$schema/$id/year/papers/days[name,date,isOffDay]）。
 */
public final class HolidayCnTest {

    private static int checks;

    private static final Instant VERIFIED_AT = Instant.parse("2026-11-06T12:00:00Z");

    private static final String REAL_2026 = """
            {
              "$schema": "https://raw.githubusercontent.com/NateScarlet/holiday-cn/master/schema.json",
              "$id": "https://raw.githubusercontent.com/NateScarlet/holiday-cn/master/2026.json",
              "year": 2026,
              "papers": ["https://www.gov.cn/zhengce/zhengceku/202511/content_7047091.htm"],
              "days": [
                {"name":"元旦","date":"2026-01-01","isOffDay":true},
                {"name":"元旦","date":"2026-01-02","isOffDay":true},
                {"name":"元旦","date":"2026-01-03","isOffDay":true},
                {"name":"元旦","date":"2026-01-04","isOffDay":false},
                {"name":"春节","date":"2026-02-15","isOffDay":true},
                {"name":"春节","date":"2026-02-16","isOffDay":true},
                {"name":"春节","date":"2026-02-17","isOffDay":true},
                {"name":"春节","date":"2026-02-28","isOffDay":false},
                {"name":"清明节","date":"2026-04-04","isOffDay":true},
                {"name":"劳动节","date":"2026-05-01","isOffDay":true},
                {"name":"端午节","date":"2026-06-19","isOffDay":true},
                {"name":"国庆节","date":"2026-09-20","isOffDay":false},
                {"name":"中秋节","date":"2026-09-25","isOffDay":true},
                {"name":"国庆节","date":"2026-10-01","isOffDay":true},
                {"name":"国庆节","date":"2026-10-07","isOffDay":true},
                {"name":"国庆节","date":"2026-10-10","isOffDay":false}
              ]
            }
            """;

    private static final String REAL_2027 = """
            {
              "$schema": "https://raw.githubusercontent.com/NateScarlet/holiday-cn/master/schema.json",
              "$id": "https://raw.githubusercontent.com/NateScarlet/holiday-cn/master/2027.json",
              "year": 2027,
              "papers": ["https://www.gov.cn/zhengce/zhengceku/202611/content_7085102.htm"],
              "days": [
                {"name":"元旦","date":"2027-01-01","isOffDay":true},
                {"name":"元旦","date":"2027-01-02","isOffDay":true},
                {"name":"元旦","date":"2027-01-03","isOffDay":true},
                {"name":"春节","date":"2027-01-31","isOffDay":false},
                {"name":"春节","date":"2027-02-05","isOffDay":true},
                {"name":"春节","date":"2027-02-14","isOffDay":false}
              ]
            }
            """;

    private static final String REAL_2023 = """
            {
              "$schema": "https://raw.githubusercontent.com/NateScarlet/holiday-cn/master/schema.json",
              "$id": "https://raw.githubusercontent.com/NateScarlet/holiday-cn/master/2023.json",
              "year": 2023,
              "papers": ["http://www.gov.cn/zhengce/zhengceku/2022-12/08/content_5730844.htm"],
              "days": [
                {"name":"元旦","date":"2022-12-31","isOffDay":true},
                {"name":"元旦","date":"2023-01-01","isOffDay":true},
                {"name":"元旦","date":"2023-01-02","isOffDay":true},
                {"name":"春节","date":"2023-01-28","isOffDay":false}
              ]
            }
            """;

    private static final String REAL_2024 = """
            {
              "$schema": "https://raw.githubusercontent.com/NateScarlet/holiday-cn/master/schema.json",
              "$id": "https://raw.githubusercontent.com/NateScarlet/holiday-cn/master/2024.json",
              "year": 2024,
              "papers": ["https://www.gov.cn/zhengce/zhengceku/202310/content_6911528.htm"],
              "days": [
                {"name":"元旦","date":"2024-01-01","isOffDay":true}
              ]
            }
            """;

    private HolidayCnTest() {
    }

    public static void main(String[] args) throws Exception {
        Path root = Files.createTempDirectory("holiday-cn-test-");
        try {
            testReal2026Conversion(root.resolve("real-2026"));
            testCrossYear2023(root.resolve("cross-year"));
            testMissingNextYearIsFatal(root.resolve("missing-next"));
            testConflictAcrossAnnouncementYearsIsFatal(root.resolve("conflict"));
            testConflictAcrossAnnouncementYearsIsPreserved(root.resolve("conflict-preserved"));
            testEmptyDaysIsFatal(root.resolve("empty"));
            testWrongYearIsFatal(root.resolve("wrong-year"));
            testDateOutsideWindowIsFatal(root.resolve("out-of-window"));
            testDuplicateDateIsFatal(root.resolve("duplicate"));
            testNonGovPaperIsFatal(root.resolve("paper"));
            test404IsFatal();
            testOrdinaryWeekendOmitted(root.resolve("weekend-omitted"));
            testVerifiedAtIsPreserved(root.resolve("verified-at"));
            testVerifiedAtValidation(root.resolve("verified-at-validation"));
            testPartial2027StopsAtDecember1(root.resolve("partial-2027"));
            testPartialRangeCoversPriorYearFully(root.resolve("partial-range"));
            testPartialIgnoresEmptyNextYear(root.resolve("partial-empty-next"));
            testFullYearRejectsEmptyNextYear(root.resolve("full-empty-next"));
            testVersionIsDeterministic(root.resolve("deterministic"));
            testJsonShape(root.resolve("json-shape"));
        } finally {
            deleteTree(root);
        }
        System.out.println("ALL TESTS PASSED: " + checks + " checks");
    }

    private static void testReal2026Conversion(Path dir) throws IOException {
        write(dir, 2026, REAL_2026);
        write(dir, 2027, REAL_2027);
        HolidayCn.Snapshot snapshot = HolidayCn.convert(dir, 2026, 2026, VERIFIED_AT);

        eq(LocalDate.of(2026, 1, 1), snapshot.coverage().startInclusive(), "2026 coverage start");
        eq(LocalDate.of(2027, 1, 1), snapshot.coverage().endExclusive(), "2026 coverage end");
        eq(HolidayCn.Type.HOLIDAY_REST, entry(snapshot, "2026-10-01").type(), "national holiday type");
        eq(HolidayCn.Type.MAKEUP_WORK, entry(snapshot, "2026-10-10").type(), "makeup type");
        eq("国庆节", entry(snapshot, "2026-10-10").name(), "makeup name");
        eq(VERIFIED_AT, snapshot.verifiedAt(), "explicit verification time");
        check(snapshot.version().startsWith("holiday-cn-2026-2026-"), "version prefix");
        check(snapshot.entries().stream().noneMatch(e -> e.date().equals(LocalDate.of(2026, 1, 10))),
                "omitted ordinary weekend must not become an entry");
        check(snapshot.coverage().covers(LocalDate.of(2026, 1, 10)),
                "coverage still allows local loader to classify omitted weekend");
        pass("actual 2026 JSON -> standard snapshot");
    }

    private static void testCrossYear2023(Path dir) throws IOException {
        write(dir, 2023, REAL_2023);
        write(dir, 2024, REAL_2024);
        HolidayCn.Snapshot snapshot = HolidayCn.convert(dir, 2023, 2023, VERIFIED_AT);

        eq(LocalDate.of(2022, 12, 31), snapshot.coverage().startInclusive(),
                "cross-year date extends coverage start");
        eq(LocalDate.of(2024, 1, 1), snapshot.coverage().endExclusive(), "full 2023 coverage end");
        eq(HolidayCn.Type.HOLIDAY_REST, entry(snapshot, "2022-12-31").type(),
                "2023 announcement's 2022 date");
        check(snapshot.entries().stream().noneMatch(e -> e.date().equals(LocalDate.of(2024, 1, 1))),
                "next year's own Jan date must not leak into target snapshot");
        pass("announcement title year vs cross-year date");
    }

    private static void testMissingNextYearIsFatal(Path dir) throws IOException {
        write(dir, 2026, REAL_2026);
        expectFailure("missing Y+1 must fail", () -> HolidayCn.convert(dir, 2026, 2026, VERIFIED_AT));
        pass("missing next-year JSON rejected");
    }

    private static void testConflictAcrossAnnouncementYearsIsFatal(Path dir) throws IOException {
        write(dir, 2026, source(2026,
                day("2026-12-31", "元旦", true),
                day("2026-10-01", "国庆节", true)));
        write(dir, 2027, source(2027,
                day("2026-12-31", "元旦", false),
                day("2027-01-01", "元旦", true)));
        expectFailure("cross-announcement-year conflict must fail",
                () -> HolidayCn.convert(dir, 2026, 2026, VERIFIED_AT));
        pass("conflicting cross-year date rejected");
    }

    private static void testConflictAcrossAnnouncementYearsIsPreserved(Path dir) throws IOException {
        write(dir, 2026, source(2026,
                day("2026-12-31", "旧公告放假", true),
                day("2026-10-01", "国庆节", true)));
        write(dir, 2027, source(2027,
                day("2026-12-31", "新公告补班", false),
                day("2027-01-01", "元旦", true)));

        HolidayCn.Snapshot snapshot = HolidayCn.convertPreservingConflicts(
                dir, 2026, 2026, VERIFIED_AT, HolidayCn.CoverageMode.FULL_YEAR);

        eq(1, snapshot.conflicts().size(), "one cross-year conflict preserved");
        HolidayCn.Conflict conflict = snapshot.conflicts().get(0);
        eq(LocalDate.of(2026, 12, 31), conflict.date(), "conflict date");
        eq(HolidayCn.Type.HOLIDAY_REST, conflict.existingType(), "existing type");
        eq(HolidayCn.Type.MAKEUP_WORK, conflict.candidateType(), "candidate type");
        check(snapshot.entries().stream().noneMatch(e -> e.date().equals(conflict.date())),
                "conflict date must not be published as a known entry");
        String json = HolidayCn.toJson(snapshot);
        check(json.contains("\"conflicts\"")
                        && json.contains("2026-12-31")
                        && json.contains("旧公告放假")
                        && json.contains("新公告补班"),
                "snapshot JSON must carry conflict evidence");
        pass("cross-announcement-year conflict evidence preserved");
    }

    private static void testEmptyDaysIsFatal(Path dir) throws IOException {
        write(dir, 2026, source(2026));
        write(dir, 2027, REAL_2027);
        expectFailure("empty days must fail", () -> HolidayCn.convert(dir, 2026, 2026, VERIFIED_AT));
        pass("empty days rejected");
    }

    private static void testWrongYearIsFatal(Path dir) throws IOException {
        write(dir, 2026, REAL_2027);
        write(dir, 2027, REAL_2027);
        expectFailure("file/year mismatch must fail", () -> HolidayCn.convert(dir, 2026, 2026, VERIFIED_AT));
        pass("file/year mismatch rejected");
    }

    private static void testDateOutsideWindowIsFatal(Path dir) throws IOException {
        write(dir, 2026, source(2026, day("2027-01-01", "元旦", true)));
        write(dir, 2027, REAL_2027);
        expectFailure("date outside title-year window must fail",
                () -> HolidayCn.convert(dir, 2026, 2026, VERIFIED_AT));
        pass("out-of-window date rejected");
    }

    private static void testDuplicateDateIsFatal(Path dir) throws IOException {
        write(dir, 2026, source(2026,
                day("2026-01-01", "元旦", true),
                day("2026-01-01", "元旦", true)));
        write(dir, 2027, REAL_2027);
        expectFailure("duplicate source date must fail", () -> HolidayCn.convert(dir, 2026, 2026, VERIFIED_AT));
        pass("duplicate source date rejected");
    }

    private static void testNonGovPaperIsFatal(Path dir) throws IOException {
        write(dir, 2026, """
                {"year":2026,"papers":["https://example.com/notice"],
                 "days":[{"name":"元旦","date":"2026-01-01","isOffDay":true}]}
                """);
        write(dir, 2027, REAL_2027);
        expectFailure("non-gov.cn paper must fail", () -> HolidayCn.convert(dir, 2026, 2026, VERIFIED_AT));
        pass("non-gov.cn paper rejected");
    }

    private static void test404IsFatal() {
        expectFailure("HTTP 404 must fail", () -> HolidayCn.requireHttpOk(404, 2028));
        pass("HTTP 404 rejected (not treated as no-holiday)");
    }

    private static void testOrdinaryWeekendOmitted(Path dir) throws IOException {
        write(dir, 2026, REAL_2026);
        write(dir, 2027, REAL_2027);
        HolidayCn.Snapshot snapshot = HolidayCn.convert(dir, 2026, 2026, VERIFIED_AT);
        check(snapshot.entries().stream().noneMatch(e -> e.type() == HolidayCn.Type.MAKEUP_WORK
                && e.date().equals(LocalDate.of(2026, 1, 10))), "weekend not invented");
        pass("ordinary weekend omission preserved");
    }

    private static void testVerifiedAtIsPreserved(Path dir) throws IOException {
        write(dir, 2026, REAL_2026);
        write(dir, 2027, REAL_2027);
        Instant explicit = Instant.parse("2024-02-03T04:05:06Z");
        HolidayCn.Snapshot snapshot = HolidayCn.convert(dir, 2026, 2026, explicit);
        eq(explicit, snapshot.verifiedAt(), "old explicit verifiedAt must not be replaced by now");
        contain(HolidayCn.toJson(snapshot), "\"verifiedAt\": \"2024-02-03T04:05:06Z\"",
                "verifiedAt JSON field");
        pass("verifiedAt is explicit and preserved");
    }

    private static void testVerifiedAtValidation(Path dir) {
        eq(Instant.parse("2026-11-06T12:00:00Z"),
                HolidayCn.parseVerifiedAt("2026-11-06T12:00:00Z"), "Z form accepted");
        eq(Instant.parse("2026-11-06T12:00:00Z"),
                HolidayCn.parseVerifiedAt("2026-11-06T12:00:00+00:00"), "+00:00 form accepted");
        expectIllegalArgument("missing verifiedAt",
                () -> HolidayCn.parseVerifiedAt(" "));
        expectIllegalArgument("date-only verifiedAt",
                () -> HolidayCn.parseVerifiedAt("2026-11-06"));
        expectIllegalArgument("missing offset",
                () -> HolidayCn.parseVerifiedAt("2026-11-06T12:00:00"));
        expectIllegalArgument("non-UTC offset",
                () -> HolidayCn.parseVerifiedAt("2026-11-06T20:00:00+08:00"));
        expectIllegalArgument("null convert verifiedAt",
                () -> HolidayCn.convert(dir, 2026, 2026, null));
        pass("verifiedAt missing/invalid rejected");
    }

    private static void testPartial2027StopsAtDecember1(Path dir) throws IOException {
        write(dir, 2027, source(2027,
                day("2027-01-01", "元旦", true),
                day("2027-11-30", "测试", true),
                day("2027-12-01", "测试", true),
                day("2027-12-31", "测试", true)));
        HolidayCn.Snapshot snapshot = HolidayCn.convert(dir, 2027, 2027, VERIFIED_AT,
                HolidayCn.CoverageMode.PARTIAL_THROUGH_DECEMBER_1);

        eq(LocalDate.of(2027, 1, 1), snapshot.coverage().startInclusive(),
                "partial coverage start");
        eq(LocalDate.of(2027, 12, 1), snapshot.coverage().endExclusive(),
                "partial coverage must end at Dec 1 exclusive");
        check(snapshot.coverage().covers(LocalDate.of(2027, 11, 30)),
                "November 30 is covered");
        check(!snapshot.coverage().covers(LocalDate.of(2027, 12, 1)),
                "December 1 is unknown");
        check(!snapshot.coverage().covers(LocalDate.of(2027, 12, 31)),
                "December 31 is unknown");
        check(snapshot.entries().stream().noneMatch(e -> e.date().getMonthValue() == 12),
                "explicit December source rows must not leak into partial entries");
        contain(HolidayCn.toJson(snapshot), "\"endExclusive\": \"2027-12-01\"",
                "partial JSON coverage end");
        pass("partial 2027 is usable through November, December remains unknown");
    }

    private static void testPartialRangeCoversPriorYearFully(Path dir) throws IOException {
        write(dir, 2026, REAL_2026);
        write(dir, 2027, REAL_2027);
        HolidayCn.Snapshot snapshot = HolidayCn.convert(dir, 2026, 2027, VERIFIED_AT,
                HolidayCn.CoverageMode.PARTIAL_THROUGH_DECEMBER_1);
        check(snapshot.coverage().covers(LocalDate.of(2026, 12, 31)),
                "prior target year December remains covered");
        check(!snapshot.coverage().covers(LocalDate.of(2027, 12, 1)),
                "last target year December remains unknown");
        eq(LocalDate.of(2027, 12, 1), snapshot.coverage().endExclusive(),
                "partial range end");
        pass("partial range keeps prior years full and caps last year");
    }

    private static void testPartialIgnoresEmptyNextYear(Path dir) throws IOException {
        write(dir, 2027, source(2027, day("2027-01-01", "元旦", true)));
        Files.writeString(dir.resolve("2028.json"), "", StandardCharsets.UTF_8);
        HolidayCn.Snapshot snapshot = HolidayCn.convert(dir, 2027, 2027, VERIFIED_AT,
                HolidayCn.CoverageMode.PARTIAL_THROUGH_DECEMBER_1);
        eq(LocalDate.of(2027, 12, 1), snapshot.coverage().endExclusive(),
                "partial mode does not consume a fake empty next-year file");
        pass("partial mode does not use empty next-year file");
    }

    private static void testFullYearRejectsEmptyNextYear(Path dir) throws IOException {
        write(dir, 2027, source(2027, day("2027-01-01", "元旦", true)));
        Files.writeString(dir.resolve("2028.json"), "", StandardCharsets.UTF_8);
        expectFailure("full year with empty next-year file must fail",
                () -> HolidayCn.convert(dir, 2027, 2027, VERIFIED_AT));
        pass("full year rejects empty next-year file");
    }

    private static void testVersionIsDeterministic(Path dir) throws IOException {
        write(dir, 2026, REAL_2026);
        write(dir, 2027, REAL_2027);
        String first = HolidayCn.convert(dir, 2026, 2026, VERIFIED_AT).version();
        String second = HolidayCn.convert(dir, 2026, 2026, VERIFIED_AT).version();
        eq(first, second, "same inputs produce same version");
        pass("version is deterministic");
    }

    private static void testJsonShape(Path dir) throws IOException {
        write(dir, 2026, REAL_2026);
        write(dir, 2027, REAL_2027);
        String json = HolidayCn.toJson(HolidayCn.convert(dir, 2026, 2026, VERIFIED_AT));
        contain(json, "\"version\"", "version field");
        contain(json, "\"verifiedAt\": \"2026-11-06T12:00:00Z\"", "verifiedAt field");
        contain(json, "\"coverage\"", "coverage field");
        contain(json, "\"startInclusive\"", "startInclusive field");
        contain(json, "\"endExclusive\"", "endExclusive field");
        contain(json, "\"entries\"", "entries field");
        contain(json, "\"type\": \"HOLIDAY_REST\"", "HOLIDAY_REST enum name");
        contain(json, "\"type\": \"MAKEUP_WORK\"", "MAKEUP_WORK enum name");
        check(!json.contains("\"type\": \"PUBLIC_HOLIDAY\""), "obsolete enum name absent");
        System.out.println(json.lines().limit(12).reduce("", (a, b) -> a + b + "\n"));
        pass("JSON is directly mappable to HolidayCalendarSourceData");
    }

    private static HolidayCn.Entry entry(HolidayCn.Snapshot snapshot, String date) {
        return snapshot.entries().stream()
                .filter(e -> e.date().equals(LocalDate.parse(date)))
                .findFirst()
                .orElseThrow(() -> new AssertionError("missing entry " + date));
    }

    private static String source(int year, String... days) {
        String paper = "https://www.gov.cn/zhengce/zhengceku/test-" + year + ".htm";
        return "{\"year\":" + year + ",\"papers\":[\"" + paper + "\"],\"days\":["
                + String.join(",", days) + "]}";
    }

    private static String day(String date, String name, boolean off) {
        return "{\"name\":\"" + name + "\",\"date\":\"" + date
                + "\",\"isOffDay\":" + off + "}";
    }

    private static void write(Path dir, int year, String json) throws IOException {
        Files.createDirectories(dir);
        Files.writeString(dir.resolve(year + ".json"), json, StandardCharsets.UTF_8);
    }

    private static void expectFailure(String label, Runnable action) {
        try {
            action.run();
        } catch (HolidayCn.AdapterException ex) {
            check(ex.getMessage() != null && !ex.getMessage().isBlank(), label + " message");
            return;
        }
        throw new AssertionError(label + " did not fail");
    }

    private static void expectIllegalArgument(String label, Runnable action) {
        try {
            action.run();
        } catch (IllegalArgumentException ex) {
            check(ex.getMessage() != null && !ex.getMessage().isBlank(), label + " message");
            return;
        }
        throw new AssertionError(label + " did not fail");
    }

    private static void eq(Object expected, Object actual, String label) {
        if (!expected.equals(actual)) {
            throw new AssertionError(label + ": expected " + expected + ", got " + actual);
        }
        checks++;
    }

    private static void check(boolean condition, String label) {
        if (!condition) {
            throw new AssertionError(label);
        }
        checks++;
    }

    private static void contain(String text, String needle, String label) {
        check(text.contains(needle), label + " missing " + needle);
    }

    private static void pass(String label) {
        System.out.println("PASS " + label);
    }

    private static void deleteTree(Path root) throws IOException {
        if (!Files.exists(root)) {
            return;
        }
        try (var paths = Files.walk(root)) {
            List<Path> all = paths.sorted(Comparator.reverseOrder()).toList();
            for (Path path : all) {
                Files.deleteIfExists(path);
            }
        }
    }
}
