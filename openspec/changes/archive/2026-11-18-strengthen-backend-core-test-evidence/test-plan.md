# Test Plan

skip_specs: true. No added/modified requirement scenarios; no scenario mappings are invented. These are mechanical checks for test-only work. Each of the 85 named locators was checked against the current test sources; a checkbox records a locator/assertion mapping, not test execution or certification of all 227 methods. Run evidence is not restated in this plan.

## CoreInputPartitionTest

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/CoreInputPartitionTest.java::pagingNormal
  - [x] pandora_server/src/com/pandora/server/tests/CoreInputPartitionTest.java::pagingLowerBoundary
  - [x] pandora_server/src/com/pandora/server/tests/CoreInputPartitionTest.java::pagingUpperBoundary
  - [x] pandora_server/src/com/pandora/server/tests/CoreInputPartitionTest.java::pagingNegativePageRejected
  - [x] pandora_server/src/com/pandora/server/tests/CoreInputPartitionTest.java::pagingZeroSizeRejected
  - [x] pandora_server/src/com/pandora/server/tests/CoreInputPartitionTest.java::pagingSizeAboveMaxRejected
  - [x] pandora_server/src/com/pandora/server/tests/CoreInputPartitionTest.java::passwordNormal
  - [x] pandora_server/src/com/pandora/server/tests/CoreInputPartitionTest.java::passwordMinimumBoundary
  - [x] pandora_server/src/com/pandora/server/tests/CoreInputPartitionTest.java::passwordBelowMinimumRejected
  - [x] pandora_server/src/com/pandora/server/tests/CoreInputPartitionTest.java::passwordMaximumBoundary
  - [x] pandora_server/src/com/pandora/server/tests/CoreInputPartitionTest.java::passwordAboveMaximumRejected
  - [x] pandora_server/src/com/pandora/server/tests/CoreInputPartitionTest.java::passwordNullRejected
  - [x] pandora_server/src/com/pandora/server/tests/CoreInputPartitionTest.java::passwordBlankRejected
  - [x] pandora_server/src/com/pandora/server/tests/CoreInputPartitionTest.java::passwordMultibyteMaximumBoundary
  - [x] pandora_server/src/com/pandora/server/tests/CoreInputPartitionTest.java::passwordMultibyteOverflowRejected
  - [x] pandora_server/src/com/pandora/server/tests/CoreInputPartitionTest.java::passwordUtf16MinimumBoundary
  - [x] pandora_server/src/com/pandora/server/tests/CoreInputPartitionTest.java::generateInitialHasRequiredLength
  - [x] pandora_server/src/com/pandora/server/tests/CoreInputPartitionTest.java::generateInitialUsesHumanReadableAlphabet
  - [x] pandora_server/src/com/pandora/server/tests/CoreInputPartitionTest.java::generateInitialMeetsPolicy
- Assertion scope: Paging: normal page=2,size=20 and boundaries (0,1),(0,100) accepted; page=-1, size=0, and size=101 rejected with VALIDATION_FAILED and exact page/size field. Password: accept 8/9 UTF-16 units, 71/72 UTF-8 bytes, 24 Chinese characters (72 bytes), and four emojis (8 UTF-16 units); reject 7 UTF-16 units, 73 UTF-8 bytes, 25 Chinese characters (75 bytes), null, and blank with VALIDATION_FAILED/newPassword. Generator: 12 characters, documented alphabet, policy acceptance; no fake exceptional input for no-argument generator.

## BusinessTimePartitionTest

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::nowUsesInjectedClock
  - [x] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::zoneUsesConfiguredOffset
  - [x] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::dateOfNormal
  - [x] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::dateOfBeforeMidnightBoundary
  - [x] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::dateOfMidnightBoundary
  - [x] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::startOfDayNormal
  - [x] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::startOfDayLeapBoundary
  - [x] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::startOfDayYearBoundary
  - [x] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::withTimeNormal
  - [x] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::withTimeMillisBoundary
  - [x] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::withTimeYearBoundary
  - [x] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::effectiveEndNormal
  - [x] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::effectiveEndLastMillisecondBoundary
  - [x] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::effectiveEndLeapBoundary
  - [x] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::startOfMonthNormal
  - [x] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::startOfMonthLeapBoundary
  - [x] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::startOfMonthYearBoundary
  - [x] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::startOfNextMonthNormal
  - [x] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::startOfNextMonthLeapBoundary
  - [x] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::startOfNextMonthYearBoundary
  - [x] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::precisionNormal
  - [x] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::precisionLastMillisecondBoundary
  - [x] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::precisionSubMillisecondRejected
  - [x] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::precisionNullRejected
  - [x] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::truncateNormal
  - [x] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::truncateSubMillisecondBoundary
  - [x] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::truncateNullPreserved
  - [x] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::parseInstantNormal
  - [x] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::parseInstantOffsetBounds
  - [x] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::parseInstantPrecisionBoundary
  - [x] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::parseInstantMissingOffsetRejected
  - [x] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::parseInstantExcessPrecisionRejected
  - [x] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::parseInstantOutOfRangeOffsetRejected
  - [x] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::parseInstantMissingRejected
  - [x] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::parseInstantInvalidDateRejected
  - [x] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::parseOffsetNormal
  - [x] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::parseOffsetBoundary
  - [x] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::parseOffsetPrecisionBoundary
  - [x] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::parseOffsetMissingRejected
  - [x] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::parseOffsetExcessPrecisionRejected
  - [x] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::parseOffsetOutOfRangeRejected
  - [x] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::formatNormal
  - [x] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::formatZeroMillisecondsBoundary
  - [x] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::formatLastMillisecondBoundary
- Assertion scope: Real BusinessTime using fixed Clock and +08:00. Assert exact UTC/date at midnight-1ms/midnight; leap day and year turnover; retained source time including milliseconds; all-day last millisecond versus non-all-day identity. Static precision: .123/.999 pass, +1ns/null reject with named field; internal truncate keeps null and truncates nanos. parseApiInstant accepts explicit Z/+08:00, -12:00/+14:00 and 0/3 fraction digits, rejects absent offset, 4-digit or padded6-digit fractions, +14:01/-12:01, missing values, and invalid date (2026-02-30). parseApiOffsetDateTime accepts Z/+08:00, -12:00/+14:00 and 0/3 fraction digits, rejects absent offset, 4-digit or padded6-digit fractions, +14:01/-12:01, and missing values; no invalid-date assertion is claimed for it. Assert exact Instant/OffsetDateTime or declared rejection type/field. Formatter assert constant UTC text with .000/.999. Typed conversion helpers have no documented business invalid-input class; do not manufacture NPE coverage.

## TaskReviewPolicyPartitionTest

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::requiresReviewForEmployeeNormal
  - [x] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::requiresReviewBelowTopBoundary
  - [x] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::requiresReviewAtTopBoundary
  - [x] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::requiresReviewForSubordinateActorNormal
  - [x] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::requiresReviewExemptTopActorBoundary
  - [x] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::requiresReviewNegativeActorCannotExempt
  - [x] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::isExemptEmployeeNormal
  - [x] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::isExemptAtTopBoundary
  - [x] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::isExemptNegativeIdentityRejected
- Assertion scope: Creator overload: employee and department-head creators require review; admin creator (top level) does not. Actor overload: a team-lead actor preserves review for an employee creator; a top-level actor exempts without reading the creator level; actor=-1 does not exempt and is not read as a fact. isExempt: employee false, top true, negative false with no fact call. No invented exception throwing behavior for boolean rules.
- Coverage note: The listed class covers employee/department-head creators requiring review and an admin creator not requiring review; it does not cover a team-lead creator. The existing `TaskReviewPolicyLevelBoundaryTest#requiresReviewAtEachKnownLevel` (`pandora_server/src/com/pandora/server/tests/TaskReviewPolicyLevelBoundaryTest.java:22-33`) covers a team-lead creator (level 1) but is outside this change's 85 locators.

## JournalFacadePartitionTest

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/JournalFacadePartitionTest.java::saveNormal
  - [x] pandora_server/src/com/pandora/server/tests/JournalFacadePartitionTest.java::saveNullGenerationBoundary
  - [x] pandora_server/src/com/pandora/server/tests/JournalFacadePartitionTest.java::saveWriteFailureRejected
  - [x] pandora_server/src/com/pandora/server/tests/JournalFacadePartitionTest.java::saveSubmitFailureContained
  - [x] pandora_server/src/com/pandora/server/tests/JournalFacadePartitionTest.java::saveTagsNormal
  - [x] pandora_server/src/com/pandora/server/tests/JournalFacadePartitionTest.java::saveTagsEmptyBoundary
  - [x] pandora_server/src/com/pandora/server/tests/JournalFacadePartitionTest.java::saveTagsWriteFailureRejected
  - [x] pandora_server/src/com/pandora/server/tests/JournalFacadePartitionTest.java::saveTagsSubmitFailureContained
  - [x] pandora_server/src/com/pandora/server/tests/JournalFacadePartitionTest.java::saveTagsNullGenerationBoundary
  - [x] pandora_server/src/com/pandora/server/tests/JournalFacadePartitionTest.java::rewriteNormal
  - [x] pandora_server/src/com/pandora/server/tests/JournalFacadePartitionTest.java::rewriteNullGenerationBoundary
  - [x] pandora_server/src/com/pandora/server/tests/JournalFacadePartitionTest.java::rewriteWriteFailureRejected
  - [x] pandora_server/src/com/pandora/server/tests/JournalFacadePartitionTest.java::rewriteSubmitFailureContained
- Assertion scope: Real JournalService, mocked writer and report port. Normal-case success for save(4-arg), save(5-arg with tags), and rewrite(3-arg) returns the same committed journal with accepted generation and writer-before-submit order; the empty-tag boundary asserts accepted generation and empty-list forwarding. Absent generation maps saved=true,FAILED,INTERNAL_ERROR. Tags: singleton/empty list forwarded unchanged. Writer BusinessException propagates and no report interaction. Submission RuntimeException is contained with saved=true,accepted=false,FAILED,INTERNAL_ERROR,report=null. Null generation is dependency-output boundary, not external-input validation. No claim of real DB transaction from mocks.

## Evidence ownership

- This change owns the four test classes above and their 85 test/check locators. It does not own the shared 227-method ledger, the shared full-run summary, or the sole use-case report. Full 227-method certification remains outside this change; the class-level locators do not claim method-level signatures or execution records.
- The shared run/coverage summary, method ledger, and sole report belong to `complete-backend-core-test-coverage`; that change owns and writes the shared record `openspec/changes/complete-backend-core-test-coverage/evidence/current-run-results.json`. This change only cites the shared run's four class-level results; this plan does not restate counts or outcomes and does not write the shared record. The shared record's `reproduction_recipe` records the exact invocation for a future rerun, with working directory `pandora_server` and `DB_NAME`/`TEST_DB_NAME` for the isolated test database; this plan references it rather than duplicating the command.
- The 09394af1 baseline artifacts (`test-results-current.csv` -> `historical/test-results-09394af1-1383-1.csv`, `jacoco.xml`, `results.junit.xml`, `current-coverage-overview.png`, `full-regression-exit-code.txt`, `publication-manifest.json`, `execution-manifest.json`, `audit-B1..B4.json`, midterm report DOCX) are historical. They are not current results and must not be cited as current.
- Local `.cache/pr75-current-full-configured-1118.log` and `pandora_server/target/` Surefire/JaCoCo outputs are Git-ignored (`.gitignore:96`, `.gitignore:43`), are not tracked evidence, and cannot be inspected from a clean checkout.
