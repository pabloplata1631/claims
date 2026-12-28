-- Apply updated 040 first. Read-only DEV checks.
USE [NYC_Operations_Dev];
GO
SELECT COUNT_BIG(*) AS cohort_requests,
    SUM(CAST(is_active AS BIGINT)) AS active_requests,
    SUM(CAST(is_recorded_closed AS BIGINT)) AS recorded_closed_requests,
    SUM(CAST(is_unknown_status AS BIGINT)) AS unknown_status_requests,
    SUM(CAST(has_active_closure_conflict AS BIGINT)) AS active_with_closure_timestamp
FROM analytics.vw_request_detail WHERE batch_id = 8;

SELECT request_status, status_group, COUNT_BIG(*) AS request_count,
    SUM(CAST(has_active_closure_conflict AS BIGINT)) AS closure_conflicts
FROM analytics.vw_request_detail WHERE batch_id = 8
GROUP BY request_status, status_group ORDER BY request_status;

IF EXISTS (
    SELECT 1 FROM analytics.vw_request_detail
    WHERE CONVERT(INT, is_active) + CONVERT(INT, is_recorded_closed)
        + CONVERT(INT, is_unknown_status) <> 1
       OR has_active_closure_conflict <> CASE WHEN is_active = 1 AND closed_at IS NOT NULL THEN 1 ELSE 0 END
) OR EXISTS (
    SELECT 1 FROM analytics.vw_request_detail_sample
    WHERE CONVERT(INT, is_active) + CONVERT(INT, is_recorded_closed)
        + CONVERT(INT, is_unknown_status) <> 1
       OR has_active_closure_conflict <> CASE WHEN is_active = 1 AND closed_at IS NOT NULL THEN 1 ELSE 0 END
) THROW 51401, 'Status classification or closure conflict flags are inconsistent.', 1;

IF COALESCE((SELECT SUM(CAST(is_active AS BIGINT)) FROM analytics.vw_request_detail), 0)
   <> COALESCE((SELECT SUM(active_in_created_cohort) FROM analytics.vw_request_summary), 0)
   OR COALESCE((SELECT SUM(CAST(has_active_closure_conflict AS BIGINT)) FROM analytics.vw_request_detail), 0)
   <> COALESCE((SELECT SUM(active_with_closure_timestamp) FROM analytics.vw_request_summary), 0)
    THROW 51402, 'Full-source summary does not reconcile.', 1;

IF COALESCE((SELECT SUM(CAST(is_active AS BIGINT)) FROM analytics.vw_request_detail_sample), 0)
   <> COALESCE((SELECT SUM(active_in_created_cohort) FROM analytics.vw_request_summary_sample), 0)
   OR COALESCE((SELECT SUM(CAST(has_active_closure_conflict AS BIGINT)) FROM analytics.vw_request_detail_sample), 0)
   <> COALESCE((SELECT SUM(active_with_closure_timestamp) FROM analytics.vw_request_summary_sample), 0)
    THROW 51403, 'Sample summary does not reconcile.', 1;

SELECT 'Passed' AS test_status, 3 AS status_check_groups;
GO
