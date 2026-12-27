# Daily pipeline and observed snapshots

Implemented as code and locally tested with injected database/extraction doubles;
desktop SQL snapshot tests and a real end-to-end run are still pending.
No Windows scheduled task has been created and no automatic refresh is active.

## Database setup order

1. Apply 050_snapshot_tables.sql to create immutable snapshot storage and pipeline audit.
2. Apply 051_capture_snapshot.sql to create capture logic and daily summary reporting.
3. Run 052_test_snapshots.sql. It tests first capture, repeated capture, daily selection,
   and preservation of earlier observations. Fixtures roll back; identities may advance.
4. Run the initial manual command below, then 053_validate_daily.sql.

## First manual run

From the Windows repository root, use the existing virtual environment:

```powershell
.\.venv\Scripts\python.exe nyc311\etl\run_daily.py `
    --server "DESKTOP-9AFUSCA" `
    --database "NYC_Operations_Dev" `
    --start 2026-10-01 `
    --end 2026-10-02 `
    --trust-server-certificate
```

This obtains a fresh observation of the historical one-day cohort. It does not
pretend that November's existing raw batch is fresh today. Counts may have changed
since the previous extraction. Execution: extract and reconcile, validate/load raw,
process accepted current records and versions, capture snapshot, record success.

The program prints progress, writes a local JSON attempt log under data/logs,
and records stages/outcomes in audit.pipeline_run once database access succeeds.
Failures stop later stages and exit nonzero. No partial snapshot is committed.
An unavailable database or denied overlap lock produces only a local attempt log.
An abrupt process kill can leave a Running audit row; investigate it rather than
interpreting it as success. The pipeline is DEV-only and never opts into sample loads.

## Snapshot semantics

core.request_snapshot_run contains metadata for each captured full-source batch.
core.request_daily_snapshot freezes the accepted batch's request state, status
flags, eligible duration and calendar-day age for active requests. Requests rejected
by core are counted in header metadata, not silently represented as accepted.

Business day is America/New_York, using SQL Server's Eastern Standard Time zone.
Capture time and extract-finished observation time are stored in UTC. A new snapshot
requires a source observation from the same NYC date. Old observations are not
backfilled into invented historical days. History starts at the first real capture.

Every same-day new extraction gets its own raw batch and immutable snapshot. The
daily reporting view selects the latest successful capture for each date, borough
and fixed cohort start. It retains the explicit exclusive cohort end. Earlier same-day
captures remain inspectable and must not be summed as separate days. Capturing an
already-captured batch is a no-op; it cannot be assigned different cohort metadata.

Active age uses NYC calendar days since created date, not exact 24-hour duration.
The snapshot saves mapping version v1 and the flags used at capture. Later rule
changes do not rewrite prior flags. Refresh source observations when rules change;
reprocessing an already-snapshotted batch does not overwrite history.

The snapshot requires accepted reporting rows to still belong to the batch being
captured. A newer manual core load can make an older unsnapshotted batch ineligible;
obtain a new extract in that case. Missing keys do not delete core history, but the
snapshot covers accepted requests present in the selected complete source response,
not all previously tracked requests. Source removals, corrections, rejections and
cohort expansion can affect counts. API data is not transactionally frozen.

## Recovery and safe reruns

For a failed same-NYC-day attempt with a completed extract, repeat the same command
with --resume-run-dir pointing to that extract directory. This validates scope,
checksum and IDs, reuses an identical successful raw batch if present, reuses any
completed core load, and captures a snapshot if still eligible. Different database
payloads are rejected. Manual load_raw.py still rejects duplicate runs by default.

A new command without resume performs a new extraction intentionally; that is a
new observation, not a duplicate run. A SQL session lock prevents two runner
instances from overlapping. The lock does not block people from all manual SQL work;
snapshot/core procedures also serialize their own transactions.

## Expand and schedule after validation

After the bounded run and database checks pass, benchmark a wider cohort before
scheduling. Keep the start date fixed. Omitting --end uses today's NYC date as the
exclusive end, admitting newly created requests through yesterday while continuing
to refresh older requests. Do not slide the start forward to forget older work.
The first implementation re-extracts the entire bounded cohort; it is not an
incremental change-data pipeline. Memory, run duration and source throttling must
be measured before treating a growing cohort as sustainable.

Scheduling will use Windows Task Scheduler on the computer that reaches local SQL
Server. Configure only after a real manual run succeeds: use the virtual environment
python.exe, the absolute run_daily.py path, explicit server/database/start arguments,
and repository root as the working directory. Keep TrustServerCertificate limited
to the documented local DEV SQL connection exception. API HTTPS stays verified.

Use the same Windows identity as the tested SQL connection; do not put a password in
Git. Daily time and execution/logon settings still need to be chosen with the user.
The machine must be available and able to reach SQL Server and the API. A hosted
GitHub runner does not automatically reach the desktop SQL instance. GitHub CI is
for code checks, not this local scheduled refresh. Power BI refresh is a later stage.

## Validation boundary

Local tests cover orchestration order, failures stopping later stages, overlap
rejection, safe resume, stale-extract rejection, scope bounds, and raw-run matching.
Injected doubles do not validate actual SQL transactions, OS scheduling or network
access. SQL 052 and a real runner attempt are required desktop evidence. Failure,
concurrency, midnight-crossing and broader-cohort performance need further checks.
