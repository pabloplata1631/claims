USE Claims_Analytics_Dev;
GO
IF OBJECT_ID('audit.core_load_run','U') IS NULL
BEGIN
    CREATE TABLE audit.core_load_run (
        run_id uniqueidentifier PRIMARY KEY,
        started_at_utc datetime2(0) NOT NULL,
        completed_at_utc datetime2(0),
        load_status varchar(20) NOT NULL,
        expected_claims bigint,
        loaded_claims bigint,
        expected_amount decimal(38,2),
        loaded_amount decimal(38,2),
        error_message nvarchar(4000)
    );
END;
GO
SET XACT_ABORT ON;
DECLARE @RunID uniqueidentifier=NEWID();
DECLARE @ExpectedClaims bigint, @LoadedClaims bigint;
DECLARE @ExpectedAmount decimal(38,2), @LoadedAmount decimal(38,2);

INSERT INTO audit.core_load_run (run_id,started_at_utc,load_status)
VALUES (@RunID,SYSUTCDATETIME(),'Running');

BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM audit.vw_data_quality_checks WHERE CheckResult='FAIL')
        THROW 50003, 'Blocking data quality checks failed.', 1;
    IF EXISTS (SELECT 1 FROM core.fact_claim)
       OR EXISTS (SELECT 1 FROM core.dim_customer)
       OR EXISTS (SELECT 1 FROM core.dim_employee)
       OR EXISTS (SELECT 1 FROM core.dim_policy)
        THROW 50004, 'Core tables already contain data. Load stopped.', 1;

    SELECT @ExpectedClaims=COUNT_BIG(*), @ExpectedAmount=SUM(claim_amount)
    FROM stg.vw_claims;
    IF @ExpectedClaims=0
        THROW 50005, 'No staged claims available.', 1;

    INSERT INTO core.dim_customer (customer_id,customer_city,customer_state)
    SELECT customer_id,customer_city,customer_state FROM stg.vw_customers;

    INSERT INTO core.dim_employee (employee_id,department,job_title,employee_status)
    SELECT employee_id,department,job_title,employee_status FROM stg.vw_employees;

    INSERT INTO core.dim_policy (
        policy_number,customer_id,policy_type,policy_amount,policy_deductible,policy_start_date,policy_end_date
    )
    SELECT policy_number,customer_id,policy_type,policy_amount,policy_deductible,policy_start_date,policy_end_date
    FROM stg.vw_policies;

    INSERT INTO core.fact_claim (
        claim_id,customer_id,employee_id,policy_key,claim_date,status_code,claim_amount,
        claim_city,claim_state,incident_type,incident_severity,gender,policy_bind_date
    )
    SELECT c.claim_id,c.customer_id,c.employee_id,p.policy_key,c.claim_date,c.status_code,c.claim_amount,
           c.claim_city,c.claim_state,c.incident_type,c.incident_severity,c.gender,c.policy_bind_date
    FROM stg.vw_claims c
    INNER JOIN core.dim_policy p ON c.customer_id=p.customer_id AND c.policy_number=p.policy_number;

    IF (SELECT COUNT_BIG(*) FROM core.dim_customer)<>(SELECT COUNT_BIG(*) FROM stg.vw_customers)
        THROW 50006, 'Customer count reconciliation failed.', 1;
    IF (SELECT COUNT_BIG(*) FROM core.dim_employee)<>(SELECT COUNT_BIG(*) FROM stg.vw_employees)
        THROW 50007, 'Employee count reconciliation failed.', 1;
    IF (SELECT COUNT_BIG(*) FROM core.dim_policy)<>(SELECT COUNT_BIG(*) FROM stg.vw_policies)
        THROW 50008, 'Policy count reconciliation failed.', 1;

    SELECT @LoadedClaims=COUNT_BIG(*), @LoadedAmount=SUM(claim_amount)
    FROM core.fact_claim;
    IF @LoadedClaims<>@ExpectedClaims
        THROW 50009, 'Claim count reconciliation failed.', 1;
    IF @LoadedAmount IS NULL OR @ExpectedAmount IS NULL OR @LoadedAmount<>@ExpectedAmount
        THROW 50010, 'Claim amount reconciliation failed.', 1;

    UPDATE audit.core_load_run
    SET completed_at_utc=SYSUTCDATETIME(), load_status='Succeeded',
        expected_claims=@ExpectedClaims, loaded_claims=@LoadedClaims,
        expected_amount=@ExpectedAmount, loaded_amount=@LoadedAmount
    WHERE run_id=@RunID;
    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    UPDATE audit.core_load_run
    SET completed_at_utc=SYSUTCDATETIME(), load_status='Failed',
        expected_claims=@ExpectedClaims, expected_amount=@ExpectedAmount, error_message=ERROR_MESSAGE()
    WHERE run_id=@RunID;
    THROW;
END CATCH;

SELECT * FROM audit.core_load_run WHERE run_id=@RunID;
