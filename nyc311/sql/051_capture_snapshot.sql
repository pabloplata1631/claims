USE [NYC_Operations_Dev];
GO
CREATE OR ALTER PROCEDURE core.usp_capture_request_snapshot
    @batch_id BIGINT,
    @cohort_start DATE,
    @cohort_end DATE,
    @borough NVARCHAR(50),
    @source_observed_at_utc DATETIME2(7)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    BEGIN TRY
        BEGIN TRANSACTION;
        DECLARE @lock INT;
        EXEC @lock = sys.sp_getapplock @Resource = N'NYC311.core.load',
            @LockMode = 'Exclusive', @LockOwner = 'Transaction', @LockTimeout = 15000;
        IF @lock < 0 THROW 51500, 'Could not acquire core snapshot lock.', 1;
        IF @cohort_start IS NULL OR @cohort_end IS NULL OR @cohort_start >= @cohort_end
           OR @borough IS NULL OR TRIM(@borough) = '' OR @source_observed_at_utc IS NULL
            THROW 51501, 'Explicit valid cohort and observation metadata are required.', 1;

        IF EXISTS (SELECT 1 FROM core.request_snapshot_run WHERE batch_id = @batch_id)
        BEGIN
            IF EXISTS (SELECT 1 FROM core.request_snapshot_run WHERE batch_id = @batch_id
                AND (cohort_start <> @cohort_start OR cohort_end <> @cohort_end OR borough <> @borough
                     OR source_observed_at_utc <> @source_observed_at_utc))
                THROW 51502, 'Existing snapshot metadata differs from requested run.', 1;
            SELECT 'Already captured' AS result, * FROM core.request_snapshot_run WHERE batch_id = @batch_id;
            COMMIT TRANSACTION;
            RETURN;
        END;

        DECLARE @now DATETIME2(7) = SYSUTCDATETIME();
        DECLARE @today DATE = CONVERT(DATE, @now AT TIME ZONE 'UTC' AT TIME ZONE 'Eastern Standard Time');
        IF @cohort_end > @today
            THROW 51510, 'The cohort end must exclude the partial current NYC day.', 1;
        IF CONVERT(DATE, @source_observed_at_utc AT TIME ZONE 'UTC' AT TIME ZONE 'Eastern Standard Time') <> @today
           OR @source_observed_at_utc > @now
            THROW 51503, 'A new snapshot needs a fresh same-NYC-day source observation; re-extract.', 1;
        IF EXISTS (SELECT 1 FROM core.request_snapshot_run WHERE borough = @borough
            AND cohort_start = @cohort_start AND cohort_end > @cohort_end)
            THROW 51504, 'Do not shrink a tracked cohort under the same borough and start date.', 1;

        DECLARE @source_count BIGINT, @accepted BIGINT, @rejected BIGINT;
        SELECT @source_count = b.loaded_row_count, @accepted = c.accepted_records,
            @rejected = c.rejected_records
        FROM audit.load_batch AS b JOIN audit.core_load_batch AS c ON c.batch_id = b.batch_id
        WHERE b.batch_id = @batch_id AND b.load_status = 'Succeeded'
          AND b.source_name = 'NYC311' AND b.source_dataset_id = 'erm2-nwe9';
        IF @accepted IS NULL OR @source_count IS NULL OR @rejected IS NULL
           OR @source_count <> @accepted + @rejected
            THROW 51505, 'A complete full-source batch processed through core is required.', 1;
        IF @source_count <> (SELECT COUNT_BIG(*) FROM raw.request_payload WHERE batch_id = @batch_id)
            THROW 51509, 'Raw records changed after the completed load.', 1;

        IF EXISTS (SELECT 1 FROM stg.vw_request_typed WHERE batch_id = @batch_id
            AND (created_at IS NULL OR created_at < @cohort_start OR created_at >= @cohort_end
                 OR borough IS NULL OR UPPER(borough) <> UPPER(@borough)))
            THROW 51506, 'Staged records do not all satisfy the explicit cohort bounds.', 1;
        IF (SELECT COUNT_BIG(*) FROM analytics.vw_request_detail WHERE batch_id = @batch_id) <> @accepted
            THROW 51507, 'Current reporting rows no longer match the accepted batch; use a fresh batch.', 1;

        INSERT core.request_snapshot_run (batch_id, snapshot_date, captured_at_utc,
            source_observed_at_utc, cohort_start, cohort_end, borough,
            source_records, accepted_records, rejected_records)
        VALUES (@batch_id, @today, @now, @source_observed_at_utc, @cohort_start,
            @cohort_end, @borough, @source_count, @accepted, @rejected);
        DECLARE @snapshot_id BIGINT = SCOPE_IDENTITY();

        INSERT core.request_daily_snapshot (snapshot_id, request_id, raw_record_id,
            request_version_id, created_at, closed_at, request_status, status_group,
            is_active, is_recorded_closed, is_unknown_status, has_active_closure_conflict,
            is_valid_duration, closure_duration_seconds, age_days)
        SELECT @snapshot_id, request_id, raw_record_id, request_version_id, created_at,
            closed_at, request_status, status_group, is_active, is_recorded_closed,
            is_unknown_status, has_active_closure_conflict, is_valid_duration, closure_duration_seconds,
            CASE WHEN is_active = 1 AND CAST(created_at AS DATE) <= @today
                 THEN DATEDIFF(DAY, CAST(created_at AS DATE), @today) ELSE NULL END
        FROM analytics.vw_request_detail WHERE batch_id = @batch_id;

        IF (SELECT COUNT_BIG(*) FROM core.request_daily_snapshot WHERE snapshot_id = @snapshot_id) <> @accepted
            THROW 51508, 'Snapshot detail does not reconcile.', 1;
        COMMIT TRANSACTION;
        SELECT 'Captured' AS result, * FROM core.request_snapshot_run WHERE snapshot_id = @snapshot_id;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO
CREATE OR ALTER VIEW analytics.vw_daily_snapshot_summary
AS
WITH ranked AS (
    SELECT *, ROW_NUMBER() OVER (
        PARTITION BY snapshot_date, borough, cohort_start
        ORDER BY captured_at_utc DESC, snapshot_id DESC) AS day_rank
    FROM core.request_snapshot_run
)
SELECT r.snapshot_id, r.batch_id, r.snapshot_date, r.captured_at_utc,
    r.source_observed_at_utc, r.cohort_start, r.cohort_end, r.borough,
    r.source_records, r.accepted_records, r.rejected_records, r.status_rule_version,
    COUNT_BIG(d.request_id) AS snapshot_requests,
    COALESCE(SUM(CONVERT(BIGINT, d.is_active)), 0) AS active_requests,
    COALESCE(SUM(CONVERT(BIGINT, d.is_recorded_closed)), 0) AS recorded_closed_requests,
    COALESCE(SUM(CONVERT(BIGINT, d.is_unknown_status)), 0) AS unknown_status_requests,
    COALESCE(SUM(CONVERT(BIGINT, d.has_active_closure_conflict)), 0) AS active_closure_conflicts,
    SUM(CASE WHEN d.age_days BETWEEN 0 AND 2 THEN CAST(1 AS BIGINT) ELSE 0 END) AS age_0_to_2,
    SUM(CASE WHEN d.age_days BETWEEN 3 AND 7 THEN CAST(1 AS BIGINT) ELSE 0 END) AS age_3_to_7,
    SUM(CASE WHEN d.age_days BETWEEN 8 AND 14 THEN CAST(1 AS BIGINT) ELSE 0 END) AS age_8_to_14,
    SUM(CASE WHEN d.age_days BETWEEN 15 AND 30 THEN CAST(1 AS BIGINT) ELSE 0 END) AS age_15_to_30,
    SUM(CASE WHEN d.age_days >= 31 THEN CAST(1 AS BIGINT) ELSE 0 END) AS age_31_plus,
    SUM(CASE WHEN d.is_active = 1 AND d.age_days IS NULL THEN CAST(1 AS BIGINT) ELSE 0 END) AS active_age_unavailable
FROM ranked AS r LEFT JOIN core.request_daily_snapshot AS d ON d.snapshot_id = r.snapshot_id
WHERE r.day_rank = 1
GROUP BY r.snapshot_id, r.batch_id, r.snapshot_date, r.captured_at_utc,
    r.source_observed_at_utc, r.cohort_start, r.cohort_end, r.borough,
    r.source_records, r.accepted_records, r.rejected_records, r.status_rule_version;
GO
