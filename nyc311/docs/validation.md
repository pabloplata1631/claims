# Foundation validation

## Status enhancement verified December 27 2026

The user applied updated 040 successfully, then reported Passed for all three
status check groups, all ten mapping fixtures in 043, and all five regression
check groups in 041. Observed cohort totals remained 4172 requests, 314 active,
3858 recorded closed, zero unknown and 38 active-with-closure conflicts.
These are validated last-loaded cohort values, not proof of a fresh API refresh.

Daily snapshot SQL, four snapshot scenarios, and the end-to-end runner are newly
prepared. Python orchestration/recovery tests use doubles; actual SQL snapshot
execution, a real daily run and Windows scheduling are not yet verified or active.

## Full cohort and analytics verified November 12 2026

The user executed 040 and 041 and reported all five analytics check groups passed.
Full extract run 20261113T055153462014Z_90092612 returned 4172 distinct Brooklyn
requests created October 1, with source counts before and after also 4172.
Raw load succeeded as batch 8, source NYC311. Core accepted all 4172 with zero
rejected; all were new in the full-source namespace. Analytics reported 4172
requests and 3849 eligible durations. Other classifications were 276 No recorded
closure, 38 Status not closed and 9 Closure precedes creation.

The user's status profile showed 3858 Closed, 204 In Progress, 86 Open and 24
Assigned. Of 314 active-by-project-definition requests, 38 had parsed closure
timestamps: 12 Assigned, 5 In Progress and 21 Open. This is the last-observed
one-day cohort. The new status mapping and SQL checks 042-043 are pending desktop
execution and have not been marked passed.


## Core desktop validation confirmed November 12 2026

The user executed scripts 030 and 031 successfully, then 032 reported batch 1
Processed with 100 accepted, zero rejected, 100 new, zero changed and zero
unchanged. Core held 100 current sample requests and 100 initial versions.
Request 70592679 retained request validity and its NULL ineligible duration.
Repeating batch 1 returned Already processed, with both counts unchanged at 100.

The user executed 033_test_core_history.sql; the supplied result showed Passed
with scenario_count 7. The script's seven controlled scenarios cover new,
repeated, unchanged, changed, invalid, sample/full separation, and retention
invariants. Test data is rolled back. These observations establish the tested
scenarios, not concurrency, older-batch rejection or full production readiness.

Analytics scripts 040 and 041 are the next milestone; desktop execution pending.

## Subsequent desktop validation confirmed November 12 2026

The user executed the updated staging view and SQL validations in SSMS:
batch 1 contains 100 sample observations and 100 valid requests, with 95 eligible
durations, 4 without a recorded closure, and 1 closure preceding creation.
Request 70592679 retains valid-request eligibility, has is_valid_duration = 0,
and NULL closure_duration_seconds. Original timestamps were preserved.
The user executed 026_test_staging_rules.sql and reported Passed with 9 fixtures.
These are user-reported desktop integration results, distinct from hosted CI.
Core execution was subsequently verified as recorded above.

## Earlier foundation check record

Executed November 11, 2026, America/Chicago (run timestamp November 12 UTC).

- Six local Python tests passed: pagination/sample limits, duplicate rejection,
  request-ID ordering across dates, missing ID rejection, partial-extract
  reconciliation, and scope/date quoting.
- `git diff --check` passed for tracked changes.
- Live API sample completed: Brooklyn requests created October 1, 2026, with
  exclusive upper date October 2, 2026. Retrieved 100 distinct request IDs.
- Source count before and after sample extraction was 4,172. This is a sample,
  not a full cohort reconciliation and not eligible for SQL production loading.
- Source metadata, original JSONL, SSMS-oriented CSV and manifest were generated.
- A broader preliminary sample query was slow and canceled. Pagination now
  orders by created date and request ID rather than request ID alone. Full-cohort
  performance is not validated.

Not executed: SQL Server load, history persistence, repeat-load recovery, daily
scheduler, hosted GitHub CI, Power BI Desktop, workspace deployment, gateway
refresh, UAT, app publication, or agent evaluation. At the time of these local
checks no remote GitHub publication had occurred; consult the pull request for
subsequent publication and hosted CI results.
