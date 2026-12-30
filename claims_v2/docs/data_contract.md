# Source-to-target contract

## Grain and joins

- Claim fact grain: one row per unique `claim_id` (`analytics.insurance_claims.claim_number`).
- Customer: one row per processed `customer_id`. The raw original customer table is retained for validation only.
- Employee: one row per `employee_id`, department/title/status only; no names or personal contact data.
- Policy: unique `(customer_id, policy_number)`, generated integer `policy_key` as surrogate. Policy number alone is not unique; the legacy source join on that field alone returned 10,956 rows for 999 claims. The fact foreign key enforces policy/customer membership. The policy population may contain customers outside the claims cohort; no FK is imposed from all policies to the claim-customer dimension.
- Calendar: one row per day, covering entire years represented by fact dates. The date relation is one-to-many into claim date.

## Selected field mapping

| Raw/source column | Staging and core contract |
|---|---|
| claim_number | claim_id (bigint, fact PK) |
| statu_code | status_code (trimmed uppercase text; preserve original code semantics) |
| customer_id | customer_id (bigint, customer FK) |
| policy_number + customer_id | lookup to dim_policy.policy_key (bigint) |
| employee_id | employee_id (bigint, employee FK) |
| incident_date | claim_date (date; incident date, not paid date) |
| total_claim_amount | claim_amount (decimal(19,2); recorded amount, not actual payout) |
| incident_city/state | claim_city/state (text) |
| incident_type/severity | incident_type/severity (text) |
| insured_sex | gender (text, for local aggregate analysis if appropriate) |
| policy_bind_date | policy_bind_date (date) |
| dbo.customers.city/state | customer_city/state (text) |
| analytics.employees.department/title/status | department, job_title, employee_status |
| policy_type, policy_amount, policy_deductible | dimension attributes; amounts decimal(19,2), not additive across claims |
| policies.start_date/end_date | policy_start_date/policy_end_date (date) |
| claim_date + calendar | calendar_year, calendar_quarter, calendar_month, month_name, year_month |

Date parsing accepts ISO style 23 and U.S. style 101; invalid casts return NULL for validation. Direct identifiers such as names, street addresses, contact details and login IDs are excluded at the raw snapshot step. Numerical IDs are internal join keys, not automatically anonymous.

## Status and coverage

Original reporting SQL contained the historical code mapping used in the new reporting view:

| Code | Legacy label |
|---|---|
| A2 | Pending |
| DR07 | Received |
| F1 | Paid Out |
| F2 | Information Requested |
| P1 | Approved |
| R1 | Rejected |

Labels are **unverified historical definitions**, not an actual disbursement ledger or authoritative final status rule. V1's binary status labels cannot be derived from these codes alone: several codes occurred under both reported outcomes. V2 preserves codes instead of fabricating Paid/Rejected classifications. Use a clearly labeled status-code distribution until business definitions are established.

The reporting view assigns Before Coverage, Within Coverage, After Coverage or Unknown Coverage based on claim date and the policy range. This is a consistency check, not a claim eligibility or denial determination.

## BI measure contract

- Claim count: distinct nonblank claim IDs. Row count agrees for the validated one-row-per-claim snapshot.
- Unique customers: distinct customer IDs; group totals need not add to total across overlapping groups.
- Recorded claim amount: sum of claim amounts at the validated claim grain.
- Average recorded amount: recorded amount divided by distinct claim count.
- Policy amounts and deductibles repeat when flattened to claim rows; do not sum repeated policy values.
- Department and employee ID are available, but the original Team field is not in the recovered source contract; do not invent a team mapping or rate agent quality based on claim volume.
- No SLA, resolution time, payment-date or actual disbursement metrics are supported by the fields available.
