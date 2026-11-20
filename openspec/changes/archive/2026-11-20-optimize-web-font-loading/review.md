# Plan Review

## Review Record

- Change: optimize-web-font-loading
- Reviewer: independent fresh-context subagent /root/font_plan_review
- Access: read-only; this file is the only write
- Reviewed plan: proposal.md, specs/standard--self-contained-build/spec.md, specs/standard--backend-admin-web-hosting/spec.md, design.md, test-plan.md, including current decision 7: the reference and subset use identical initial fonts, WOFF2 format, fallback loading, coordinates and DPR; fallback responses differ between full-source WOFF2 and subset WOFF2. Private reference resources are excluded from release artifacts. Reference dynamic-glyph crops exclude ASCII, numbers and titles, must be pairwise distinct at 100/400/700/900, and must match their corresponding subset crops with zero tolerance. Nonempty and before/after-change assertions remain. These checks isolate subsetting effects and detect shared weight collapse. Reported experiment results and implementation are outside this review.
- Current decision 8 also reviewed: a repository-stored, source-attributed and digest-recorded 150-codepoint CJK auto-hint reference set is intersected with source coverage and retained in the initial font and every emitted candidate; per-candidate validation and a negative case reject missing reference glyphs even when the global union is complete. Generation caches include the extended character set. Build-time use is offline and introduces no additional prefetch. The unchanged initial-font budget and browser zero-difference checks still constrain the result; this review does not treat the reported private experiment as validation evidence or assert that this reference set is sufficient for every future renderer version.
- Current mapping revision reviewed: checked rows were compared read-only with scripts/ci/tests/test_web_fonts.py, scripts/check_web_fonts_browser.py, its font_loading_probe.dart fixture, the validation helpers reached by those checks, and AdminWebConfigTest.java. The Java locators resolve by their exact DisplayName. Checked status records existing locator/assertion correspondence only; no test execution, pass result, implementation verdict or archive readiness is inferred. Coverage notes continue to expose manual visual review, native-install and final-image boundaries.
- Planning root: D:/project/pandora-actions, source nearest repository, resolved by OpenSpec CLI; schema anvil. Fetch succeeded; origin/dev is 85d23442.
- Invalidation scope: any semantic change to a requirement, scenario, design decision, scenario mapping, test/check locator, Assertion scope, or Coverage note. Recomputing a checkbox after checking unchanged assertions, or external run/log changes alone, does not invalidate this review.
- Scope limit: planning only. Implementation, task completion, test execution, and archive readiness are out of scope. Reported subset experiments were not treated as reviewed test results.

## Findings

### Blocking

None.

### Non-blocking

None.

## Verdict

VERDICT: APPROVE
