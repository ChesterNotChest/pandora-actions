import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.time.Instant;
import java.time.LocalDate;
import java.util.Comparator;
import java.util.HexFormat;
import java.util.List;

/**
 * holiday-calendar@1.5.0 适配器的无依赖测试入口。
 *
 * <p>运行：{@code javac -encoding UTF-8 HolidayCalendar.java HolidayCalendarTest.java}
 * 后执行 {@code java HolidayCalendarTest}。测试只读 fixtures，不访问网络。
 * 2026/2027 源文件为 unpkg 上 1.5.0 的实际文件，SHA-256 与随服务快照 README 一致。
 */
public final class HolidayCalendarTest {

    private static int checks;

    private static final Instant VERIFIED_AT = Instant.parse("2026-11-06T09:21:39Z");
    private static final String EXPECTED_VERSION =
            "holiday-calendar-1.5.0-2026-2027-f57b991e604ba5e2";
    private static final String EXPECTED_FALLBACK_JSON_SHA =
            "1520715d26d020ae55124d34af27996177e4083eff40820f7bc46e9ae33176d8";
    private static final String SOURCE_2026_SHA =
            "5293761984a3702ecf9766057d56ab77b5b1de02699c1cde3c93a765c4886903";
    private static final String SOURCE_2027_SHA =
            "2ecdd11c79b432ec03560fee931665b61814a2c6b1e4bad276abcf928187e5e0";

    private HolidayCalendarTest() {
    }

    public static void main(String[] args) throws Exception {
        Path root = Files.createTempDirectory("holiday-calendar-test-");
        try {
            testFixtureIntegrity();
            testFallbackRegression();
            testFull2026UsesNextYearAsCompletenessCheck(root.resolve("full-2026"));
            testFull2027Requires2028(root.resolve("full-2027"));
            testEmpty2028DoesNotFakeFullYear(root.resolve("empty-2028"));
            testPartial2027Without2028(root.resolve("partial-2027"));
            testPartialExcludesDecemberRows(root.resolve("partial-december"));
            testMissingFileIsFatal(root.resolve("missing"));
            testEmptyDatesIsFatal(root.resolve("empty"));
            testDuplicateDateIsFatal(root.resolve("duplicate"));
            testCrossYearDateIsFatal(root.resolve("cross-year"));
            testWrongYearIsFatal(root.resolve("wrong-year"));
            testWrongRegionIsFatal(root.resolve("region"));
            testUnknownTypeIsFatal(root.resolve("type"));
            testVerifiedAtValidation(root.resolve("verified-at"));
            test404IsFatal();
        } finally {
            deleteTree(root);
        }
        System.out.println("ALL TESTS PASSED: " + checks + " checks");
    }

    private static void testFixtureIntegrity() throws IOException {
        eq(SOURCE_2026_SHA, sha256(Files.readAllBytes(
                fixtures().resolve("2026.json"))), "2026 fixture SHA-256");
        eq(SOURCE_2027_SHA, sha256(Files.readAllBytes(
                fixtures().resolve("2027.json"))), "2027 fixture SHA-256");
        pass("fixture source hashes match published package data");
    }

    private static void testFallbackRegression() {
        HolidayCalendar.Snapshot snapshot = HolidayCalendar.convert(
                fixtures(), 2026, 2027, VERIFIED_AT,
                HolidayCalendar.CoverageMode.PARTIAL_THROUGH_DECEMBER_1);

        eq(EXPECTED_VERSION, snapshot.version(), "fallback snapshot version");
        eq(VERIFIED_AT, snapshot.verifiedAt(), "verifiedAt");
        eq(LocalDate.of(2026, 1, 1), snapshot.coverage().startInclusive(),
                "coverage start");
        eq(LocalDate.of(2027, 12, 1), snapshot.coverage().endExclusive(),
                "coverage end");
        eq(73, snapshot.entries().size(), "73 explicit entries");
        eq(HolidayCalendar.Type.HOLIDAY_REST,
                entry(snapshot, "2026-01-01").type(), "2026 New Year type");
        eq("元旦补班", entry(snapshot, "2026-01-04").name(), "makeup name from name_cn");
        eq(HolidayCalendar.Type.MAKEUP_WORK,
                entry(snapshot, "2027-10-09").type(), "2027 last makeup type");
        check(snapshot.entries().stream().noneMatch(e -> e.date().getYear() == 2027
                && e.date().getMonthValue() == 12), "partial 2027 has no December entries");
        String json = HolidayCalendar.toJson(snapshot);
        eq(EXPECTED_FALLBACK_JSON_SHA,
                sha256(json.getBytes(StandardCharsets.UTF_8)),
                "byte-for-byte fallback snapshot SHA-256");
        pass("actual 2026/2027 fixtures reproduce fallback snapshot byte-for-byte");
    }

    private static void testFull2026UsesNextYearAsCompletenessCheck(Path dir)
            throws IOException {
        copyFixture(dir, "2026.json");
        copyFixture(dir, "2027.json");
        HolidayCalendar.Snapshot snapshot = HolidayCalendar.convert(
                dir, 2026, 2026, VERIFIED_AT, HolidayCalendar.CoverageMode.FULL_YEAR);
        eq(LocalDate.of(2026, 1, 1), snapshot.coverage().startInclusive(),
                "full 2026 start");
        eq(LocalDate.of(2027, 1, 1), snapshot.coverage().endExclusive(),
                "full 2026 end");
        eq(39, snapshot.entries().size(), "full 2026 only includes 2026 entries");
        check(snapshot.entries().stream().noneMatch(e -> e.date().getYear() == 2027),
                "2027 entries must not leak into 2026 coverage");
        pass("full year requires/reads Y+1 but does not merge its dates");
    }

    private static void testFull2027Requires2028(Path dir) throws IOException {
        copyFixture(dir, "2027.json");
        expectFailure("full 2027 without 2028 must fail",
                () -> HolidayCalendar.convert(dir, 2027, 2027, VERIFIED_AT));
        pass("full 2027 without next-year file rejected");
    }

    private static void testEmpty2028DoesNotFakeFullYear(Path dir) throws IOException {
        copyFixture(dir, "2027.json");
        Files.createDirectories(dir);
        Files.writeString(dir.resolve("2028.json"), "", StandardCharsets.UTF_8);
        expectFailure("empty next-year file must not fake full coverage",
                () -> HolidayCalendar.convert(dir, 2027, 2027, VERIFIED_AT));
        pass("empty next-year file rejected for full coverage");
    }

    private static void testPartial2027Without2028(Path dir) throws IOException {
        copyFixture(dir, "2027.json");
        HolidayCalendar.Snapshot snapshot = HolidayCalendar.convert(
                dir, 2027, 2027, VERIFIED_AT,
                HolidayCalendar.CoverageMode.PARTIAL_THROUGH_DECEMBER_1);
        eq(LocalDate.of(2027, 12, 1), snapshot.coverage().endExclusive(),
                "partial 2027 end");
        eq(34, snapshot.entries().size(), "partial 2027 entries");
        check(snapshot.coverage().covers(LocalDate.of(2027, 11, 30)),
                "November 30 known");
        check(!snapshot.coverage().covers(LocalDate.of(2027, 12, 1)),
                "December 1 unknown");
        pass("partial 2027 is usable through November without 2028");
    }

    private static void testPartialExcludesDecemberRows(Path dir) throws IOException {
        write(dir, 2027, source(2027,
                date("2027-01-01", "元旦", "public_holiday"),
                date("2027-12-01", "测试", "public_holiday"),
                date("2027-12-31", "测试", "transfer_workday")));
        HolidayCalendar.Snapshot snapshot = HolidayCalendar.convert(
                dir, 2027, 2027, VERIFIED_AT,
                HolidayCalendar.CoverageMode.PARTIAL_THROUGH_DECEMBER_1);
        check(snapshot.entries().stream().noneMatch(
                        e -> e.date().getMonthValue() == 12),
                "December source rows must not enter partial coverage");
        eq(1, snapshot.entries().size(), "only non-December row retained");
        pass("partial mode excludes unproven December rows");
    }

    private static void testMissingFileIsFatal(Path dir) throws IOException {
        copyFixture(dir, "2026.json");
        expectFailure("missing 2027 file must fail",
                () -> HolidayCalendar.convert(dir, 2026, 2027, VERIFIED_AT,
                        HolidayCalendar.CoverageMode.PARTIAL_THROUGH_DECEMBER_1));
        pass("missing annual file rejected");
    }

    private static void testEmptyDatesIsFatal(Path dir) throws IOException {
        write(dir, 2026, source(2026));
        write(dir, 2027, source(2027, date("2027-01-01", "元旦", "public_holiday")));
        expectFailure("empty dates must fail",
                () -> HolidayCalendar.convert(dir, 2026, 2027, VERIFIED_AT,
                        HolidayCalendar.CoverageMode.PARTIAL_THROUGH_DECEMBER_1));
        pass("empty dates rejected");
    }

    private static void testDuplicateDateIsFatal(Path dir) throws IOException {
        write(dir, 2026, source(2026,
                date("2026-01-01", "元旦", "public_holiday"),
                date("2026-01-01", "元旦", "public_holiday")));
        expectFailure("duplicate date must fail",
                () -> HolidayCalendar.convert(dir, 2026, 2026, VERIFIED_AT,
                        HolidayCalendar.CoverageMode.PARTIAL_THROUGH_DECEMBER_1));
        pass("duplicate date rejected");
    }

    private static void testCrossYearDateIsFatal(Path dir) throws IOException {
        write(dir, 2026, source(2026,
                date("2027-01-01", "元旦", "public_holiday")));
        expectFailure("date outside JSON year must fail",
                () -> HolidayCalendar.convert(dir, 2026, 2026, VERIFIED_AT,
                        HolidayCalendar.CoverageMode.PARTIAL_THROUGH_DECEMBER_1));
        pass("cross-year date rejected (civil-year source)");
    }

    private static void testWrongYearIsFatal(Path dir) throws IOException {
        write(dir, 2026, source(2027,
                date("2027-01-01", "元旦", "public_holiday")));
        expectFailure("JSON year mismatch must fail",
                () -> HolidayCalendar.convert(dir, 2026, 2026, VERIFIED_AT,
                        HolidayCalendar.CoverageMode.PARTIAL_THROUGH_DECEMBER_1));
        pass("JSON year mismatch rejected");
    }

    private static void testWrongRegionIsFatal(Path dir) throws IOException {
        write(dir, 2026, sourceWithRegion(2026, "US",
                date("2026-01-01", "New Year", "public_holiday")));
        expectFailure("non-CN region must fail",
                () -> HolidayCalendar.convert(dir, 2026, 2026, VERIFIED_AT,
                        HolidayCalendar.CoverageMode.PARTIAL_THROUGH_DECEMBER_1));
        pass("non-CN region rejected");
    }

    private static void testUnknownTypeIsFatal(Path dir) throws IOException {
        write(dir, 2026, source(2026,
                date("2026-01-01", "元旦", "statutory_holiday")));
        expectFailure("unknown type must fail",
                () -> HolidayCalendar.convert(dir, 2026, 2026, VERIFIED_AT,
                        HolidayCalendar.CoverageMode.PARTIAL_THROUGH_DECEMBER_1));
        pass("unknown date type rejected");
    }

    private static void testVerifiedAtValidation(Path dir) {
        eq(Instant.parse("2026-11-06T09:21:39Z"),
                HolidayCalendar.parseVerifiedAt("2026-11-06T09:21:39Z"),
                "Z verifiedAt");
        eq(Instant.parse("2026-11-06T09:21:39Z"),
                HolidayCalendar.parseVerifiedAt("2026-11-06T09:21:39+00:00"),
                "+00:00 verifiedAt");
        expectIllegalArgument("blank verifiedAt",
                () -> HolidayCalendar.parseVerifiedAt(" "));
        expectIllegalArgument("date-only verifiedAt",
                () -> HolidayCalendar.parseVerifiedAt("2026-11-06"));
        expectIllegalArgument("non-UTC verifiedAt",
                () -> HolidayCalendar.parseVerifiedAt("2026-11-06T17:21:39+08:00"));
        expectIllegalArgument("null verifiedAt",
                () -> HolidayCalendar.convert(dir, 2026, 2026, null,
                        HolidayCalendar.CoverageMode.PARTIAL_THROUGH_DECEMBER_1));
        pass("verifiedAt is explicit and rejects missing/invalid/non-UTC");
    }

    private static void test404IsFatal() {
        expectFailure("HTTP 404 must fail", () -> HolidayCalendar.requireHttpOk(404, 2028));
        pass("HTTP 404 rejected (not treated as no-holiday)");
    }

    private static Path fixtures() {
        List<Path> candidates = List.of(
                Path.of("fixtures/holiday-calendar"),
                Path.of("pandora_server/tools/holiday-import/fixtures/holiday-calendar"));
        for (Path candidate : candidates) {
            if (Files.isDirectory(candidate)) {
                return candidate;
            }
        }
        throw new IllegalStateException("找不到 fixtures/holiday-calendar 目录；"
                + "请在 pandora_server/tools/holiday-import 下运行测试");
    }

    private static void copyFixture(Path dir, String file) throws IOException {
        Files.createDirectories(dir);
        Files.copy(fixtures().resolve(file), dir.resolve(file));
    }

    private static HolidayCalendar.Entry entry(HolidayCalendar.Snapshot snapshot, String date) {
        return snapshot.entries().stream()
                .filter(e -> e.date().equals(LocalDate.parse(date)))
                .findFirst()
                .orElseThrow(() -> new AssertionError("missing entry " + date));
    }

    private static String source(int year, String... dates) {
        return sourceWithRegion(year, "CN", dates);
    }

    private static String sourceWithRegion(int year, String region, String... dates) {
        return "{\"year\":" + year + ",\"region\":\"" + region + "\",\"dates\":["
                + String.join(",", dates) + "]}";
    }

    private static String date(String date, String nameCn, String type) {
        return "{\"date\":\"" + date + "\",\"name\":\"" + nameCn
                + "\",\"name_cn\":\"" + nameCn
                + "\",\"name_en\":\"" + nameCn + "\",\"type\":\"" + type + "\"}";
    }

    private static void write(Path dir, int year, String json) throws IOException {
        Files.createDirectories(dir);
        Files.writeString(dir.resolve(year + ".json"), json, StandardCharsets.UTF_8);
    }

    private static void expectFailure(String label, Runnable action) {
        try {
            action.run();
        } catch (HolidayCalendar.AdapterException ex) {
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

    private static void pass(String label) {
        System.out.println("PASS " + label);
    }

    private static String sha256(byte[] bytes) {
        try {
            return HexFormat.of().formatHex(
                    MessageDigest.getInstance("SHA-256").digest(bytes));
        } catch (NoSuchAlgorithmException ex) {
            throw new IllegalStateException("JDK 缺少 SHA-256", ex);
        }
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
