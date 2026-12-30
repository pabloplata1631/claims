-- One-time, privacy-minimized snapshot. The source is an existing local database;
-- no data is downloaded or written back to test_db. Stop rather than overwrite.
USE Claims_Analytics_Dev;
GO
SET XACT_ABORT ON;
BEGIN TRY
    BEGIN TRANSACTION;

    IF OBJECT_ID('raw.claims','U') IS NOT NULL
       OR OBJECT_ID('raw.customers_original','U') IS NOT NULL
       OR OBJECT_ID('raw.customers_processed','U') IS NOT NULL
       OR OBJECT_ID('raw.policies','U') IS NOT NULL
       OR OBJECT_ID('raw.employees','U') IS NOT NULL
        THROW 50001, 'Raw tables already exist. Load stopped.', 1;

    SELECT claim_number, statu_code, customer_id, policy_number,
           employee_id, incident_date, incident_city, incident_state,
           incident_type, incident_severity, insured_sex, policy_bind_date,
           total_claim_amount
    INTO raw.claims
    FROM test_db.analytics.insurance_claims;

    SELECT customer_id, city, state
    INTO raw.customers_original
    FROM test_db.analytics.customers;

    SELECT customer_id, city, state
    INTO raw.customers_processed
    FROM test_db.dbo.customers;

    SELECT policy_number, customer_id, policy_type, policy_amount,
           policy_deductible, start_date, end_date
    INTO raw.policies
    FROM test_db.analytics.policies;

    SELECT employee_id, department, title, status
    INTO raw.employees
    FROM test_db.analytics.employees;

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO
SELECT 'raw.claims' AS TableName, COUNT_BIG(*) AS RecordCount FROM raw.claims
UNION ALL SELECT 'raw.customers_original', COUNT_BIG(*) FROM raw.customers_original
UNION ALL SELECT 'raw.customers_processed', COUNT_BIG(*) FROM raw.customers_processed
UNION ALL SELECT 'raw.policies', COUNT_BIG(*) FROM raw.policies
UNION ALL SELECT 'raw.employees', COUNT_BIG(*) FROM raw.employees;
