USE Claims_Analytics_Dev;
GO
CREATE OR ALTER VIEW audit.vw_data_quality_checks AS
WITH Checks AS (
    SELECT 'Duplicate Claim IDs' AS CheckName, 'ERROR' AS Severity, COUNT_BIG(*) AS IssueCount
    FROM (SELECT claim_id FROM stg.vw_claims GROUP BY claim_id HAVING COUNT(*)>1) d
    UNION ALL
    SELECT 'Invalid Claim Fields','ERROR',COUNT_BIG(*)
    FROM stg.vw_claims
    WHERE claim_id IS NULL OR customer_id IS NULL OR policy_number IS NULL
       OR employee_id IS NULL OR claim_date IS NULL OR claim_amount IS NULL
    UNION ALL
    SELECT 'Duplicate Customer IDs','ERROR',COUNT_BIG(*)
    FROM (SELECT customer_id FROM stg.vw_customers GROUP BY customer_id HAVING COUNT(*)>1) d
    UNION ALL
    SELECT 'Duplicate Policy Keys','ERROR',COUNT_BIG(*)
    FROM (SELECT customer_id, policy_number FROM stg.vw_policies GROUP BY customer_id, policy_number HAVING COUNT(*)>1) d
    UNION ALL
    SELECT 'Duplicate Employee IDs','ERROR',COUNT_BIG(*)
    FROM (SELECT employee_id FROM stg.vw_employees GROUP BY employee_id HAVING COUNT(*)>1) d
    UNION ALL
    SELECT 'Missing Processed Customers','ERROR',COUNT_BIG(*)
    FROM stg.vw_claims c
    WHERE NOT EXISTS (SELECT 1 FROM stg.vw_customers cu WHERE cu.customer_id=c.customer_id)
    UNION ALL
    SELECT 'Missing Policies','ERROR',COUNT_BIG(*)
    FROM stg.vw_claims c
    WHERE NOT EXISTS (SELECT 1 FROM stg.vw_policies p WHERE p.customer_id=c.customer_id AND p.policy_number=c.policy_number)
    UNION ALL
    SELECT 'Missing Employees','ERROR',COUNT_BIG(*)
    FROM stg.vw_claims c
    WHERE NOT EXISTS (SELECT 1 FROM stg.vw_employees e WHERE e.employee_id=c.employee_id)
    UNION ALL
    SELECT 'Missing Original Customers','WARNING',COUNT_BIG(*)
    FROM stg.vw_claims c
    WHERE NOT EXISTS (SELECT 1 FROM stg.vw_customers_original cu WHERE cu.customer_id=c.customer_id)
    UNION ALL
    SELECT 'Claims Before Policy Coverage','WARNING',COUNT_BIG(*)
    FROM stg.vw_claims c
    WHERE EXISTS (SELECT 1 FROM stg.vw_policies p WHERE p.customer_id=c.customer_id AND p.policy_number=c.policy_number AND c.claim_date<p.policy_start_date)
    UNION ALL
    SELECT 'Claims After Policy Coverage','WARNING',COUNT_BIG(*)
    FROM stg.vw_claims c
    WHERE EXISTS (SELECT 1 FROM stg.vw_policies p WHERE p.customer_id=c.customer_id AND p.policy_number=c.policy_number AND c.claim_date>p.policy_end_date)
    UNION ALL
    SELECT 'Unrecognized Status Codes','WARNING',COUNT_BIG(*)
    FROM stg.vw_claims
    WHERE status_code IS NULL OR status_code NOT IN ('A2','DR07','F1','F2','P1','R1')
)
SELECT CheckName, Severity, IssueCount,
       CASE WHEN IssueCount=0 THEN 'PASS' WHEN Severity='ERROR' THEN 'FAIL' ELSE 'WARN' END AS CheckResult
FROM Checks;
GO
IF OBJECT_ID('audit.data_quality_result','U') IS NULL
BEGIN
    CREATE TABLE audit.data_quality_result (
        validation_id bigint IDENTITY(1,1) PRIMARY KEY,
        run_id uniqueidentifier NOT NULL,
        checked_at_utc datetime2(0) NOT NULL,
        check_name varchar(100) NOT NULL,
        severity varchar(10) NOT NULL,
        issue_count bigint NOT NULL,
        check_result varchar(10) NOT NULL
    );
END;
GO
