# Test Plan

skip_specs: true. No added/modified requirement scenarios; no scenario mappings are invented. These are mechanical checks for test-only work. Each planned named test is unchecked until its source assertions are verified.

## CoreInputPartitionTest

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CoreInputPartitionTest.java::pagingNormal
  - [ ] pandora_server/src/com/pandora/server/tests/CoreInputPartitionTest.java::pagingLowerBoundary
  - [ ] pandora_server/src/com/pandora/server/tests/CoreInputPartitionTest.java::pagingUpperBoundary
  - [ ] pandora_server/src/com/pandora/server/tests/CoreInputPartitionTest.java::pagingNegativePageRejected
  - [ ] pandora_server/src/com/pandora/server/tests/CoreInputPartitionTest.java::pagingZeroSizeRejected
  - [ ] pandora_server/src/com/pandora/server/tests/CoreInputPartitionTest.java::pagingSizeAboveMaxRejected
  - [ ] pandora_server/src/com/pandora/server/tests/CoreInputPartitionTest.java::passwordNormal
  - [ ] pandora_server/src/com/pandora/server/tests/CoreInputPartitionTest.java::passwordMinimumBoundary
  - [ ] pandora_server/src/com/pandora/server/tests/CoreInputPartitionTest.java::passwordBelowMinimumRejected
  - [ ] pandora_server/src/com/pandora/server/tests/CoreInputPartitionTest.java::passwordMaximumBoundary
  - [ ] pandora_server/src/com/pandora/server/tests/CoreInputPartitionTest.java::passwordAboveMaximumRejected
  - [ ] pandora_server/src/com/pandora/server/tests/CoreInputPartitionTest.java::passwordNullRejected
  - [ ] pandora_server/src/com/pandora/server/tests/CoreInputPartitionTest.java::passwordBlankRejected
  - [ ] pandora_server/src/com/pandora/server/tests/CoreInputPartitionTest.java::passwordMultibyteMaximumBoundary
  - [ ] pandora_server/src/com/pandora/server/tests/CoreInputPartitionTest.java::passwordMultibyteOverflowRejected
  - [ ] pandora_server/src/com/pandora/server/tests/CoreInputPartitionTest.java::passwordUtf16MinimumBoundary
  - [ ] pandora_server/src/com/pandora/server/tests/CoreInputPartitionTest.java::generateInitialHasRequiredLength
  - [ ] pandora_server/src/com/pandora/server/tests/CoreInputPartitionTest.java::generateInitialUsesHumanReadableAlphabet
  - [ ] pandora_server/src/com/pandora/server/tests/CoreInputPartitionTest.java::generateInitialMeetsPolicy
- Assertion scope: Paging: normal page=2,size=20; boundaries (0,1),(0,100); reject page=-1,size=0,101 with VALIDATION_FAILED and exact page/size field. Password: normal >=8, UTF16=7/8/9, UTF8=71/72/73, 24/25 Chinese characters, four emojis, null/blank; reject with VALIDATION_FAILED,newPassword. Generator: 12 characters, documented alphabet, policy acceptance; no fake exceptional input for no-argument generator.
- Coverage note: Planned tests; not created/confirmed yet. Full 227-method certification remains outside the achievable claim of this focused improvement. No checkbox means a run result.

## BusinessTimePartitionTest

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::nowUsesInjectedClock
  - [ ] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::zoneUsesConfiguredOffset
  - [ ] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::dateOfNormal
  - [ ] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::dateOfBeforeMidnightBoundary
  - [ ] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::dateOfMidnightBoundary
  - [ ] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::startOfDayNormal
  - [ ] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::startOfDayLeapBoundary
  - [ ] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::startOfDayYearBoundary
  - [ ] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::withTimeNormal
  - [ ] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::withTimeMillisBoundary
  - [ ] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::withTimeYearBoundary
  - [ ] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::effectiveEndNormal
  - [ ] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::effectiveEndLastMillisecondBoundary
  - [ ] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::effectiveEndLeapBoundary
  - [ ] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::startOfMonthNormal
  - [ ] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::startOfMonthLeapBoundary
  - [ ] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::startOfMonthYearBoundary
  - [ ] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::startOfNextMonthNormal
  - [ ] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::startOfNextMonthLeapBoundary
  - [ ] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::startOfNextMonthYearBoundary
  - [ ] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::precisionNormal
  - [ ] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::precisionLastMillisecondBoundary
  - [ ] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::precisionSubMillisecondRejected
  - [ ] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::precisionNullRejected
  - [ ] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::truncateNormal
  - [ ] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::truncateSubMillisecondBoundary
  - [ ] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::truncateNullPreserved
  - [ ] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::parseInstantNormal
  - [ ] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::parseInstantOffsetBounds
  - [ ] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::parseInstantPrecisionBoundary
  - [ ] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::parseInstantMissingOffsetRejected
  - [ ] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::parseInstantExcessPrecisionRejected
  - [ ] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::parseInstantOutOfRangeOffsetRejected
  - [ ] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::parseInstantMissingRejected
  - [ ] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::parseInstantInvalidDateRejected
  - [ ] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::parseOffsetNormal
  - [ ] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::parseOffsetBoundary
  - [ ] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::parseOffsetPrecisionBoundary
  - [ ] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::parseOffsetMissingRejected
  - [ ] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::parseOffsetExcessPrecisionRejected
  - [ ] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::parseOffsetOutOfRangeRejected
  - [ ] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::formatNormal
  - [ ] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::formatZeroMillisecondsBoundary
  - [ ] pandora_server/src/com/pandora/server/tests/BusinessTimePartitionTest.java::formatLastMillisecondBoundary
- Assertion scope: Real BusinessTime using fixed Clock and +08:00. Assert exact UTC/date at midnight-1ms/midnight; leap day and year turnover; retained source time including milliseconds; all-day last millisecond versus non-all-day identity. Static precision: .123/.999 pass, +1ns/null reject with named field; internal truncate keeps null and truncates nanos. Parsers accept explicit Z/+08:00, -12:00/+14:00 and 0/3 fraction digits, reject absent offset, 4-digit or padded6-digit fractions, +14:01/-12:01, missing and invalid date. Assert exact Instant/OffsetDateTime or declared rejection type/field. Formatter assert constant UTC text with .000/.999. Typed conversion helpers have no documented business invalid-input class; do not manufacture NPE coverage.
- Coverage note: Planned tests; not created/confirmed yet. Full 227-method certification remains outside the achievable claim of this focused improvement. No checkbox means a run result.

## TaskReviewPolicyPartitionTest

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::requiresReviewForEmployeeNormal
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::requiresReviewBelowTopBoundary
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::requiresReviewAtTopBoundary
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::requiresReviewForSubordinateActorNormal
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::requiresReviewExemptTopActorBoundary
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::requiresReviewNegativeActorCannotExempt
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::isExemptEmployeeNormal
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::isExemptAtTopBoundary
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::isExemptNegativeIdentityRejected
- Assertion scope: Creator overload: employee/team lead/department head require review; level=2 below top and level=3 at top. Actor overload: lower actor preserves review, top actor exempts; actor=-1 must not exempt or read facts for negative actor. isExempt: ordinary false, top true, negative false and verify no fact call. No invented exception throwing behavior for boolean rules.
- Coverage note: Planned tests; not created/confirmed yet. Full 227-method certification remains outside the achievable claim of this focused improvement. No checkbox means a run result.

## JournalFacadePartitionTest

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/JournalFacadePartitionTest.java::saveNormal
  - [ ] pandora_server/src/com/pandora/server/tests/JournalFacadePartitionTest.java::saveNullGenerationBoundary
  - [ ] pandora_server/src/com/pandora/server/tests/JournalFacadePartitionTest.java::saveWriteFailureRejected
  - [ ] pandora_server/src/com/pandora/server/tests/JournalFacadePartitionTest.java::saveSubmitFailureContained
  - [ ] pandora_server/src/com/pandora/server/tests/JournalFacadePartitionTest.java::saveTagsNormal
  - [ ] pandora_server/src/com/pandora/server/tests/JournalFacadePartitionTest.java::saveTagsEmptyBoundary
  - [ ] pandora_server/src/com/pandora/server/tests/JournalFacadePartitionTest.java::saveTagsWriteFailureRejected
  - [ ] pandora_server/src/com/pandora/server/tests/JournalFacadePartitionTest.java::saveTagsSubmitFailureContained
  - [ ] pandora_server/src/com/pandora/server/tests/JournalFacadePartitionTest.java::saveTagsNullGenerationBoundary
  - [ ] pandora_server/src/com/pandora/server/tests/JournalFacadePartitionTest.java::rewriteNormal
  - [ ] pandora_server/src/com/pandora/server/tests/JournalFacadePartitionTest.java::rewriteNullGenerationBoundary
  - [ ] pandora_server/src/com/pandora/server/tests/JournalFacadePartitionTest.java::rewriteWriteFailureRejected
  - [ ] pandora_server/src/com/pandora/server/tests/JournalFacadePartitionTest.java::rewriteSubmitFailureContained
- Assertion scope: Real JournalService, mocked writer and report port. For save(4), save(5), rewrite(3): successful save returns same committed journal with generation and writer-before-submit order; absent generation maps saved=true,FAILED,INTERNAL_ERROR. Tags: singleton/empty list forwarded unchanged. Writer BusinessException propagates and no report interaction. Submission RuntimeException is contained with saved=true,accepted=false,FAILED,INTERNAL_ERROR,report=null. Null generation is dependency-output boundary, not external-input validation. No claim of real DB transaction from mocks.
- Coverage note: Planned tests; not created/confirmed yet. Full 227-method certification remains outside the achievable claim of this focused improvement. No checkbox means a run result.

## Reproducible checks

- Test/check:
  - [ ] mvn -B -ntp -f pandora_server/pom.xml clean verify
  - [ ] python outputs/backend-test-statistics/analyze_backend_tests.py
  - [ ] python outputs/backend-test-statistics/build_report.py
- Assertion scope: Current-source compilation, JUnit/MySQL results and JaCoCo XML/HTML; declaration counts, executed cases and semantic partitions reported separately. Method evidence links actual signatures, input classes, assertions and current execution records. Report retains process, design, conclusions, screenshots and prompts.
- Coverage note: Isolated MySQL instance and schemas; real-model test not enabled. Preserve first-run artifacts and leave unresolved methods explicit.
