-- DEV only. Object guards preserve existing data; they do not migrate schemas.
USE [NYC_Operations_Dev];
GO
IF OBJECT_ID(N'core.request_snapshot_run', N'U') IS NULL
BEGIN
    CREATE TABLE core.request_snapshot_run (
        snapshot_id BIGINT IDENTITY(1,1) PRIMARY KEY,
        batch_id BIGINT NOT NULL UNIQUE,
        snapshot_date DATE NOT NULL,
        captured_at_utc DATETIME2(7) NOT NULL,
        source_observed_at_utc DATETIME2(7) NOT NULL,
        cohort_start DATE NOT NULL,
        cohort_end DATE NOT NULL,
        borough NVARCHAR(50) NOT NULL,
        status_rule_version VARCHAR(20) NOT NULL DEFAULT 'v1',
        source_records BIGINT NOT NULL,
        accepted_records BIGINT NOT NULL,
        rejected_records BIGINT NOT NULL,
        CONSTRAINT FK_snapshot_run_batch FOREIGN KEY (batch_id) REFERENCES audit.load_batch(batch_id),
        CONSTRAINT CK_snapshot_run_dates CHECK (cohort_start < cohort_end),
        CONSTRAINT CK_snapshot_run_counts CHECK
            (source_records >= 0 AND accepted_records >= 0 AND rejected_records >= 0
             AND accepted_records + rejected_records = source_records)
    );
END;
GO
IF OBJECT_ID(N'core.request_daily_snapshot', N'U') IS NULL
BEGIN
    CREATE TABLE core.request_daily_snapshot (
        snapshot_id BIGINT NOT NULL,
        request_id NVARCHAR(50) NOT NULL,
        raw_record_id BIGINT NOT NULL,
        request_version_id BIGINT NOT NULL,
        created_at DATETIME2(3) NOT NULL,
        closed_at DATETIME2(3) NULL,
        request_status NVARCHAR(4000) NULL,
        status_group NVARCHAR(7) NOT NULL,
        is_active BIT NOT NULL,
        is_recorded_closed BIT NOT NULL,
        is_unknown_status BIT NOT NULL,
        has_active_closure_conflict BIT NOT NULL,
        is_valid_duration BIT NOT NULL,
        closure_duration_seconds BIGINT NULL,
        age_days INT NULL,
        CONSTRAINT PK_request_daily_snapshot PRIMARY KEY (snapshot_id, request_id),
        CONSTRAINT FK_daily_snapshot_run FOREIGN KEY (snapshot_id) REFERENCES core.request_snapshot_run(snapshot_id),
        CONSTRAINT FK_daily_snapshot_raw FOREIGN KEY (raw_record_id) REFERENCES raw.request_payload(raw_record_id),
        CONSTRAINT FK_daily_snapshot_version FOREIGN KEY (request_version_id) REFERENCES core.request_version(request_version_id),
        CONSTRAINT CK_daily_snapshot_partition CHECK
            (CONVERT(INT, is_active) + CONVERT(INT, is_recorded_closed) + CONVERT(INT, is_unknown_status) = 1)
    );
END;
GO
IF OBJECT_ID(N'audit.pipeline_run', N'U') IS NULL
BEGIN
    CREATE TABLE audit.pipeline_run (
        pipeline_run_id UNIQUEIDENTIFIER PRIMARY KEY,
        started_at_utc DATETIME2(7) NOT NULL DEFAULT SYSUTCDATETIME(),
        completed_at_utc DATETIME2(7) NULL,
        pipeline_status VARCHAR(20) NOT NULL,
        current_stage NVARCHAR(30) NOT NULL,
        cohort_start DATE NOT NULL,
        cohort_end DATE NOT NULL,
        borough NVARCHAR(50) NOT NULL,
        extract_run_id NVARCHAR(100) NULL,
        raw_folder NVARCHAR(2048) NULL,
        batch_id BIGINT NULL,
        snapshot_id BIGINT NULL,
        error_message NVARCHAR(MAX) NULL,
        CONSTRAINT CK_pipeline_run_status CHECK (pipeline_status IN ('Running','Succeeded','Failed')),
        CONSTRAINT FK_pipeline_run_batch FOREIGN KEY (batch_id) REFERENCES audit.load_batch(batch_id),
        CONSTRAINT FK_pipeline_run_snapshot FOREIGN KEY (snapshot_id) REFERENCES core.request_snapshot_run(snapshot_id)
    );
END;
GO
