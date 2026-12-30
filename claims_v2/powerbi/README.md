# Power BI V2 — in progress

A fresh PBIX was started and the author confirmed the five core tables imported from the local SQL Server development database. The original PBIX is preserved. No V2 PBIX or report cache is committed.

## Connection and model

In Power BI Desktop select SQL Server, supply the local authorized server and database `Claims_Analytics_Dev`, choose Import, and select only:

- core.fact_claim
- core.dim_customer
- core.dim_employee
- core.dim_policy
- core.dim_date

Verify active single-direction relationships (dimension 1 to fact many):

| Dimension key | Fact key |
|---|---|
| dim_customer.customer_id | fact_claim.customer_id |
| dim_employee.employee_id | fact_claim.employee_id |
| dim_policy.policy_key | fact_claim.policy_key |
| dim_date.calendar_date | fact_claim.claim_date |

Avoid auto-created dimension-to-dimension or many-to-many relationships. Mark the verified continuous calendar as a date table and use its fields for filtering. The imported tables may be shown as `core dim_customer`, etc. The local source data is not a live connection or scheduled refresh. Import refresh requires access to the database.

## Proposed explicit measures (not yet implemented)

If table names are kept as imported:

```dax
Claim Count = DISTINCTCOUNT('core fact_claim'[claim_id])

Unique Customers = DISTINCTCOUNT('core fact_claim'[customer_id])

Recorded Claim Amount = SUM('core fact_claim'[claim_amount])

Average Claim Amount = DIVIDE([Recorded Claim Amount], [Claim Count])
```

Each is a separate measure. Validate the unfiltered card baseline (999; 713; $52,715,080; $52,767.85). Check per-status and date breakdown against SQL, filters and totals. Do not use policy amounts as additive fact rows or use the V1 Paid/Rejected labels as the new source of truth.

## Dashboard plan

1. **Claims Overview:** total claims, unique customers, recorded amount, average amount, status-code and monthly trends, state breakdown, coverage quality warnings and clearly visible snapshot period (2020–2021).
2. **Claims Operations / Workload:** department and employee workload by ID or privacy-safe authorized display labels, status-code distribution, date filters and drill-through if privacy review permits. No fabricated teams, payout or staffing-performance ratios.
3. Optional **Data Quality** detail: checks, audit run summary, 800 claims before coverage and 97 unmatched original-source records, with context.

Design: uncluttered 16:9 layout, navy/teal/neutral palette, clear labels, accessible contrast, consistent slicers. Show status definitions as legacy/unverified where used. Avoid personally identifying row detail.

Pending: visual model validation, measures, layouts, SQL-to-visual reconciliation, privacy review and release. Do not publish or commit an imported PBIX until authorization and anonymization requirements are established.
