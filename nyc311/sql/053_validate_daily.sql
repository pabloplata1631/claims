USE [NYC_Operations_Dev];
GO
SELECT TOP (10) * FROM audit.pipeline_run ORDER BY started_at_utc DESC;
SELECT * FROM analytics.vw_daily_snapshot_summary ORDER BY snapshot_date, cohort_start, borough;

IF EXISTS (
    SELECT 1 FROM analytics.vw_daily_snapshot_summary
    WHERE snapshot_requests <> accepted_records
       OR active_requests + recorded_closed_requests + unknown_status_requests <> snapshot_requests
       OR age_0_to_2 + age_3_to_7 + age_8_to_14 + age_15_to_30 + age_31_plus
            + active_age_unavailable <> active_requests
) THROW 51605, 'Snapshot counts, status groups or aging buckets do not reconcile.', 1;

IF EXISTS (
    SELECT 1 FROM core.request_daily_snapshot
    WHERE (is_valid_duration = 0 AND closure_duration_seconds IS NOT NULL)
       OR (is_valid_duration = 1 AND (closure_duration_seconds IS NULL OR closure_duration_seconds < 0))
) THROW 51606, 'Snapshot duration eligibility is inconsistent.', 1;

SELECT 'Passed' AS test_status, 2 AS daily_check_groups;
GO
