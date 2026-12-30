USE Claims_Analytics_Dev;
GO
CREATE OR ALTER VIEW stg.vw_claims AS
SELECT
    TRY_CONVERT(bigint, NULLIF(TRIM(claim_number), '')) AS claim_id,
    UPPER(NULLIF(TRIM(statu_code), '')) AS status_code,
    TRY_CONVERT(bigint, NULLIF(TRIM(customer_id), '')) AS customer_id,
    TRY_CONVERT(bigint, NULLIF(TRIM(policy_number), '')) AS policy_number,
    TRY_CONVERT(bigint, NULLIF(TRIM(employee_id), '')) AS employee_id,
    COALESCE(TRY_CONVERT(date, incident_date, 23),
             TRY_CONVERT(date, incident_date, 101)) AS claim_date,
    NULLIF(TRIM(incident_city), '') AS claim_city,
    UPPER(NULLIF(TRIM(incident_state), '')) AS claim_state,
    NULLIF(TRIM(incident_type), '') AS incident_type,
    NULLIF(TRIM(incident_severity), '') AS incident_severity,
    UPPER(NULLIF(TRIM(insured_sex), '')) AS gender,
    COALESCE(TRY_CONVERT(date, policy_bind_date, 23),
             TRY_CONVERT(date, policy_bind_date, 101)) AS policy_bind_date,
    TRY_CONVERT(decimal(19,2), NULLIF(TRIM(total_claim_amount), '')) AS claim_amount
FROM raw.claims;
GO
CREATE OR ALTER VIEW stg.vw_customers_original AS
SELECT TRY_CONVERT(bigint, NULLIF(TRIM(customer_id), '')) AS customer_id,
       NULLIF(TRIM(city), '') AS customer_city,
       UPPER(NULLIF(TRIM(state), '')) AS customer_state
FROM raw.customers_original;
GO
CREATE OR ALTER VIEW stg.vw_customers AS
SELECT TRY_CONVERT(bigint, customer_id) AS customer_id,
       NULLIF(TRIM(city), '') AS customer_city,
       UPPER(NULLIF(TRIM(state), '')) AS customer_state
FROM raw.customers_processed;
GO
CREATE OR ALTER VIEW stg.vw_policies AS
SELECT TRY_CONVERT(bigint, NULLIF(TRIM(policy_number), '')) AS policy_number,
       TRY_CONVERT(bigint, NULLIF(TRIM(customer_id), '')) AS customer_id,
       NULLIF(TRIM(policy_type), '') AS policy_type,
       TRY_CONVERT(decimal(19,2), NULLIF(TRIM(policy_amount), '')) AS policy_amount,
       TRY_CONVERT(decimal(19,2), NULLIF(TRIM(policy_deductible), '')) AS policy_deductible,
       COALESCE(TRY_CONVERT(date, start_date, 23),
                TRY_CONVERT(date, start_date, 101)) AS policy_start_date,
       COALESCE(TRY_CONVERT(date, end_date, 23),
                TRY_CONVERT(date, end_date, 101)) AS policy_end_date
FROM raw.policies;
GO
CREATE OR ALTER VIEW stg.vw_employees AS
SELECT TRY_CONVERT(bigint, NULLIF(TRIM(employee_id), '')) AS employee_id,
       NULLIF(TRIM(department), '') AS department,
       NULLIF(TRIM(title), '') AS job_title,
       NULLIF(TRIM(status), '') AS employee_status
FROM raw.employees;
GO
SELECT COUNT(*) AS TotalClaims,
       COUNT(DISTINCT claim_id) AS UniqueClaims,
       COUNT(DISTINCT customer_id) AS UniqueCustomers,
       SUM(CASE WHEN claim_id IS NULL THEN 1 ELSE 0 END) AS InvalidClaimIDs,
       SUM(CASE WHEN claim_date IS NULL THEN 1 ELSE 0 END) AS InvalidClaimDates,
       SUM(CASE WHEN claim_amount IS NULL THEN 1 ELSE 0 END) AS InvalidClaimAmounts,
       SUM(claim_amount) AS TotalClaimAmount,
       MIN(claim_date) AS EarliestClaimDate, MAX(claim_date) AS LatestClaimDate
FROM stg.vw_claims;
