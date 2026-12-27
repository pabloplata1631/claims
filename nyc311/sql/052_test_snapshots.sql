-- DEV-only integration test. Fixture rows are rolled back; identities may advance.
USE [NYC_Operations_Dev];
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;
IF DB_NAME() <> N'NYC_Operations_Dev' THROW 51600, 'Use DEV only.', 1;
BEGIN TRY
    BEGIN TRANSACTION;
    DECLARE @today DATE = CONVERT(DATE, SYSUTCDATETIME() AT TIME ZONE 'UTC' AT TIME ZONE 'Eastern Standard Time');
    DECLARE @start DATE = DATEADD(DAY, -2, @today);
    DECLARE @key NVARCHAR(50) = CONCAT('qa-snapshot-', CONVERT(NVARCHAR(36), NEWID()));
    DECLARE @created NVARCHAR(30) = CONCAT(CONVERT(NVARCHAR(10), @start, 126), 'T00:00:00');
    DECLARE @payload NVARCHAR(MAX) = (
        SELECT @key AS unique_key, @created AS created_date, 'DEP' AS agency,
            'Snapshot test' AS complaint_type, 'Open' AS status, 'BROOKLYN' AS borough
        FOR JSON PATH, WITHOUT_ARRAY_WRAPPER);
    INSERT audit.load_batch (source_name, source_dataset_id, run_id, load_status, loaded_row_count)
    VALUES ('NYC311', 'erm2-nwe9', CONCAT(@key, '-1'), 'Succeeded', 1);
    DECLARE @batch1 BIGINT = SCOPE_IDENTITY();
    INSERT raw.request_payload (batch_id, request_id, payload_json) VALUES (@batch1, @key, @payload);
    EXEC core.usp_load_request_batch @batch_id = @batch1;
    DECLARE @observed DATETIME2(7) = SYSUTCDATETIME();
    EXEC core.usp_capture_request_snapshot @batch1, @start, @today, N'BROOKLYN', @observed;
    DECLARE @snapshot1 BIGINT = (SELECT snapshot_id FROM core.request_snapshot_run WHERE batch_id = @batch1);
    IF @snapshot1 IS NULL OR NOT EXISTS (SELECT 1 FROM core.request_daily_snapshot
        WHERE snapshot_id = @snapshot1 AND request_id = @key AND is_active = 1 AND age_days = 2)
        THROW 51601, 'First snapshot did not preserve the active observation and age.', 1;

    EXEC core.usp_capture_request_snapshot @batch1, @start, @today, N'BROOKLYN', @observed;
    IF (SELECT COUNT_BIG(*) FROM core.request_snapshot_run WHERE batch_id = @batch1) <> 1
       OR (SELECT COUNT_BIG(*) FROM core.request_daily_snapshot WHERE snapshot_id = @snapshot1) <> 1
        THROW 51602, 'Repeat capture created duplicates.', 1;

    SET @payload = JSON_MODIFY(@payload, '$.status', 'Closed');
    SET @payload = JSON_MODIFY(@payload, '$.closed_date', CONCAT(CONVERT(NVARCHAR(10), @start, 126), 'T00:01:00'));
    INSERT audit.load_batch (source_name, source_dataset_id, run_id, load_status, loaded_row_count)
    VALUES ('NYC311', 'erm2-nwe9', CONCAT(@key, '-2'), 'Succeeded', 1);
    DECLARE @batch2 BIGINT = SCOPE_IDENTITY();
    INSERT raw.request_payload (batch_id, request_id, payload_json) VALUES (@batch2, @key, @payload);
    EXEC core.usp_load_request_batch @batch_id = @batch2;
    SET @observed = SYSUTCDATETIME();
    EXEC core.usp_capture_request_snapshot @batch2, @start, @today, N'BROOKLYN', @observed;
    DECLARE @snapshot2 BIGINT = (SELECT snapshot_id FROM core.request_snapshot_run WHERE batch_id = @batch2);
    IF NOT EXISTS (SELECT 1 FROM analytics.vw_daily_snapshot_summary WHERE snapshot_id = @snapshot2
        AND snapshot_requests = 1 AND active_requests = 0 AND recorded_closed_requests = 1)
        THROW 51603, 'Daily reporting did not select the latest successful capture.', 1;
    IF NOT EXISTS (SELECT 1 FROM core.request_daily_snapshot WHERE snapshot_id = @snapshot1 AND is_active = 1)
       OR NOT EXISTS (SELECT 1 FROM core.request_daily_snapshot WHERE snapshot_id = @snapshot2
           AND is_recorded_closed = 1 AND closure_duration_seconds = 60 AND age_days IS NULL)
        THROW 51604, 'Earlier observation was changed or later snapshot data is incorrect.', 1;

    ROLLBACK TRANSACTION;
    SELECT 'Passed' AS test_status, 4 AS snapshot_scenarios;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO
