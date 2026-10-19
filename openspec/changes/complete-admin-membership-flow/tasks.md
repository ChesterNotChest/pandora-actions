# Tasks

## 1. Organization data and authorization

- [x] 1.1 Extend `OrgDepartment`/`OrganizationSnapshot` with real department members and helpers for department teams/leaders; verify model tests and existing fixtures compile.
- [x] 1.2 Add department-member drafts and repository methods backed by `apiUserDepartmentsGet/Post/Delete`; verify adapter tests receive `deptId`/`userId` in GET/POST/DELETE.
- [x] 1.3 Populate `departmentIds`, department members and team candidate facts in `BackendOrganizationRepository.loadOverview`; verify request-level tests show real relations instead of null.
- [x] 1.4 Extend `OrganizationPolicy` with department-member eligibility (admin/founder any, dept head only own-department team leaders, team leader/employee none) and candidate rules; verify policy tests cover every role.

## 2. Organization UI and flows

- [x] 2.1 Add department member add/remove controller actions with validation, duplicate prevention, 403/400 mapping and 400 guidance; verify controller tests for success, forbidden, constraint failure and refresh.
- [x] 2.2 Add department member list/count and authorized actions to the department detail; verify Widget flow admin adds department member -> adds team member -> removes team member -> removes department member.
- [x] 2.3 Filter team member candidates to real department members, exclude existing members, and show actionable guidance when affiliation is missing; verify Widget tests for candidate scope and no silent auto-create.
- [x] 2.4 Add remove-constraint warning and preserve-form behavior for 400; verify Widget test shows guidance and no success banner.
- [x] 2.5 Add initial department/team/user context and focus notice with stale/missing target handling; verify controller and page tests select the requested node and don't show unrelated defaults.
- [x] 2.6 Prevent duplicate submits, preserve data on refresh failure, and react to session-key changes without applying old reads; verify controller tests.
- [x] 2.7 Catch form async exceptions and add a typed "join department" recovery only for a known target leader/department, loaded missing fact and policy permission; verify success-then-resubmit, unauthorized/no-target, idempotent/failure and exception-preservation tests.

## 3. Personnel affiliations and cross-page loop

- [x] 3.1 Add `PersonnelAffiliationController` over the shared organization repository; verify tests for multi-department/multi-team roles, empty success and genuine failure retry.
- [x] 3.2 Render department/team affiliations in personnel detail with authorized maintenance links and return-refresh; verify Widget test navigates with user/department/team context.
- [x] 3.3 Accept `userId` context in personnel page and auto-open that detail; verify Widget test does not show the first list item instead.
- [x] 3.4 Add post-create "continue assigning affiliations" prompt and path; verify Widget test creates a person, chooses continue, and returns with refreshed list.
- [x] 3.5 Wire organization/personnel query parameters and callbacks in `admin_page_bindings.dart`; verify shell/page binding tests or page callback tests.

## 4. Tests, evidence and specs

- [x] 4.1 Update existing organization/personnel fixtures and tests for department members; verify `flutter test test/admin/organization test/admin/personnel test/api_admin` passes.
- [x] 4.2 Add real-adapter HTTP assertions for department membership GET/POST/DELETE and 400/403; verify `backend_organization_repository_test.dart` passes.
- [x] 4.3 Render real Widget screenshots at 1493x722 and 1531x730 in light/dark plus team/form/personnel/recovery entry-and-confirmation scenes under `.cache/ui-audit/admin-membership-final/`; verify layout exceptions are empty.
- [x] 4.4 Update main specs `frontend--admin-organization` and `frontend--admin-personnel`; verify `openspec validate complete-admin-membership-flow --strict` passes (no archive).
- [x] 4.5 Write `.cache/ui-audit/admin-membership-final/REPORT.md` with operation paths, source/test evidence and remaining limitations; verify paths and screenshots referenced exist.

## Workflow follow-up

- Do not archive this change; keep it active for review.
- Do not commit, push or deploy.
