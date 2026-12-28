# Foundation validation

## Daily pipeline and scheduler verification — December 27 2026

Evidence below comes from the user's PowerShell output and SSMS/Task Scheduler
screenshots on the local DEV machine. UTC timestamps fall on December 28;
the local date and New York snapshot date are December 27.

| Check | Observed result |
| --- | --- |
| 052 snapshot fixtures | Passed, 4 scenarios; test data rolled back |
| Fresh October 1 cohort | Batch 11, snapshot 3; 4170 accepted, 0 rejected |
| Core comparison against prior observations | 115 changed, 4055 unchanged, 0 new |
| Resume the same saved extract | Already loaded / Already processed / Already captured; retained batch 11 and snapshot 3 |
| 053 after first run | Passed, 2 check groups |
| October 1–7 expanded cohort | Batch 12, snapshot 4; 25817 accepted, 0 rejected |
| Expanded core comparison | 21647 new, 4170 unchanged, 0 changed |
| 053 after expansion | Passed, 2 check groups |
| Manually launched scheduled task | Succeeded / Completed, batch 13, snapshot 5, error_message NULL |

The expanded pipeline audit ran from 2026-12-28 00:17:41.3489389 UTC to
00:18:29.6804079 UTC: approximately 48 seconds end to end. Extraction alone
took approximately 22 seconds. The task launched through Task Scheduler ran
from 00:27:11.5120986 UTC to 00:28:08.0903182 UTC: approximately 57 seconds.
These are bounded local observations, not a guarantee for larger cohorts.

The source now returned 4170 October 1 requests versus 4172 in the earlier
observation. The cause of the two absent keys is not established. Missing keys
are not treated as deletions from core history. Snapshot counts describe
accepted requests present in that extract; current-state counts may therefore
differ. Repeated core output on resume describes the original batch's counts,
not additional changes.

### Configured daily refresh

Windows Task Scheduler task: NYC Operations - DEV Daily Refresh.

- Daily trigger: 9:00 AM Central, as configured by the user.
- Initial scope: BROOKLYN, created October 1–7, 2026
  (--start 2026-10-01 --end 2026-10-08).
- Uses the repository virtual-environment Python and run_daily.py with Windows
  authentication against NYC_Operations_Dev.
- Run only when the user is logged on; the computer must be awake and connected.
- Missed-start recovery enabled; overlapping task instances disabled per setup
  instructions. No passwords or complete raw extracts are stored in Git.
- Refreshing this fixed cohort observes subsequent changes to its requests;
  newly created requests outside the configured dates are not yet admitted.

The user launched the task manually and SQL audit confirmed success. The first
automatic 9:00 AM trigger is still pending verification. Full failure recovery,
concurrent manual SQL activity, midnight crossing and larger growing-cohort
performance are not established by these results. Power BI, UAT/Prod promotion,
app publication and the AI agent remain later milestones.

## Status enhancement verified December 27 2026

The user applied updated 040 successfully, then reported Passed for all three
status check groups, all ten mapping fixtures in 043, and all five regression
check groups in 041. Observed cohort totals remained 4172 requests, 314 active,
3858 recorded closed, zero unknown and 38 active-with-closure conflicts.
These are validated last-loaded cohort values, not proof of a fresh API refresh.

Daily snapshot and scheduler verification followed these checks; see the newer
record above. Python orchestration tests use doubles and are distinct from the
user's desktop integration evidence.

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
