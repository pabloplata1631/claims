-- Read-only reconciliation. Expected values in docs/validation.md are for the recovered snapshot.
USE Claims_Analytics_Dev;
GO
SELECT 'core.dim_customer' AS TableName, COUNT_BIG(*) AS RecordCount FROM core.dim_customer
UNION ALL SELECT 'core.dim_employee',COUNT_BIG(*) FROM core.dim_employee
UNION ALL SELECT 'core.dim_policy',COUNT_BIG(*) FROM core.dim_policy
UNION ALL SELECT 'core.fact_claim',COUNT_BIG(*) FROM core.fact_claim;

SELECT (SELECT COUNT_BIG(*) FROM core.dim_date) AS CalendarDays,
       COUNT_BIG(*) AS TotalClaims,
       COUNT(DISTINCT claim_id) AS UniqueClaims,
       COUNT(DISTINCT customer_id) AS UniqueCustomers,
       SUM(claim_amount) AS TotalClaimAmount,
       MIN(claim_date) AS EarliestClaimDate, MAX(claim_date) AS LatestClaimDate
FROM analytics.vw_claims_reporting;

SELECT TOP (1) load_status,expected_claims,loaded_claims,expected_amount,loaded_amount,error_message
FROM audit.core_load_run
ORDER BY started_at_utc DESC, run_id DESC;

SELECT CheckName,Severity,IssueCount,CheckResult FROM audit.vw_data_quality_checks ORDER BY CheckName;
SELECT status_code, legacy_status_label, COUNT_BIG(*) AS ClaimCount, SUM(claim_amount) AS RecordedClaimAmount
FROM analytics.vw_claims_reporting GROUP BY status_code,legacy_status_label ORDER BY status_code;
SELECT coverage_validation, COUNT_BIG(*) AS ClaimCount
FROM analytics.vw_claims_reporting GROUP BY coverage_validation ORDER BY coverage_validation;
