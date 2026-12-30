USE Claims_Analytics_Dev;
GO
CREATE OR ALTER VIEW analytics.vw_claims_reporting AS
SELECT
    c.claim_id,c.customer_id,c.employee_id,c.policy_key,p.policy_number,
    c.claim_date,d.calendar_year,d.calendar_quarter,d.calendar_month,d.month_name,d.year_month,
    c.status_code,
    -- Historical SQL labels only; not a verified actual disbursement or final disposition.
    CASE c.status_code
        WHEN 'R1' THEN 'Rejected'
        WHEN 'DR07' THEN 'Received'
        WHEN 'F1' THEN 'Paid Out'
        WHEN 'F2' THEN 'Information Requested'
        WHEN 'A2' THEN 'Pending'
        WHEN 'P1' THEN 'Approved'
        ELSE 'Unknown'
    END AS legacy_status_label,
    c.claim_amount,c.gender,c.incident_type,c.incident_severity,c.claim_city,c.claim_state,
    cu.customer_city,cu.customer_state,e.department,e.job_title,e.employee_status,
    p.policy_type,p.policy_amount,p.policy_deductible,p.policy_start_date,p.policy_end_date,
    CASE
        WHEN p.policy_start_date IS NULL OR p.policy_end_date IS NULL OR p.policy_start_date>p.policy_end_date
            THEN 'Unknown Coverage'
        WHEN c.claim_date<p.policy_start_date THEN 'Before Coverage'
        WHEN c.claim_date>p.policy_end_date THEN 'After Coverage'
        ELSE 'Within Coverage'
    END AS coverage_validation
FROM core.fact_claim c
INNER JOIN core.dim_customer cu ON c.customer_id=cu.customer_id
INNER JOIN core.dim_employee e ON c.employee_id=e.employee_id
INNER JOIN core.dim_policy p ON c.policy_key=p.policy_key AND c.customer_id=p.customer_id
INNER JOIN core.dim_date d ON c.claim_date=d.calendar_date;
GO
