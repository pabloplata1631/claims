USE Claims_Analytics_Dev;
GO
SET XACT_ABORT ON;
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM audit.vw_data_quality_checks WHERE CheckResult='FAIL')
        THROW 50002, 'Blocking data quality issues exist.', 1;

    IF OBJECT_ID('core.dim_customer','U') IS NULL
    BEGIN
        CREATE TABLE core.dim_customer (
            customer_id bigint PRIMARY KEY,
            customer_city nvarchar(100),
            customer_state nvarchar(50)
        );
    END;

    IF OBJECT_ID('core.dim_employee','U') IS NULL
    BEGIN
        CREATE TABLE core.dim_employee (
            employee_id bigint PRIMARY KEY,
            department nvarchar(200),
            job_title nvarchar(200),
            employee_status nvarchar(100)
        );
    END;

    -- The policy population can include customers outside the claim cohort.
    -- The fact FK below enforces that the chosen policy belongs to the claim's customer.
    IF OBJECT_ID('core.dim_policy','U') IS NULL
    BEGIN
        CREATE TABLE core.dim_policy (
            policy_key bigint IDENTITY(1,1) PRIMARY KEY,
            policy_number bigint NOT NULL,
            customer_id bigint NOT NULL,
            policy_type nvarchar(100),
            policy_amount decimal(19,2),
            policy_deductible decimal(19,2),
            policy_start_date date,
            policy_end_date date,
            CONSTRAINT UQ_Policy_Customer UNIQUE (customer_id,policy_number),
            CONSTRAINT UQ_PolicyKey_Customer UNIQUE (policy_key,customer_id)
        );
    END;

    IF OBJECT_ID('core.fact_claim','U') IS NULL
    BEGIN
        CREATE TABLE core.fact_claim (
            claim_id bigint PRIMARY KEY,
            customer_id bigint NOT NULL,
            employee_id bigint NOT NULL,
            policy_key bigint NOT NULL,
            claim_date date NOT NULL,
            status_code nvarchar(20) NOT NULL,
            claim_amount decimal(19,2) NOT NULL,
            claim_city nvarchar(100),
            claim_state nvarchar(50),
            incident_type nvarchar(200),
            incident_severity nvarchar(200),
            gender nvarchar(50),
            policy_bind_date date,
            CONSTRAINT FK_Claim_Customer FOREIGN KEY (customer_id)
                REFERENCES core.dim_customer(customer_id),
            CONSTRAINT FK_Claim_Employee FOREIGN KEY (employee_id)
                REFERENCES core.dim_employee(employee_id),
            CONSTRAINT FK_Claim_Policy FOREIGN KEY (policy_key,customer_id)
                REFERENCES core.dim_policy(policy_key,customer_id)
        );
    END;
    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
