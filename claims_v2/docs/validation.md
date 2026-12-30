# Reconstruction and validation checkpoint

## Historical lineage and deliberate scenario edits

The original Power BI file imported a local Claims_Data.csv through Power Query (promote headers and assign types). The four original SQL source tables and the CSV were recovered on the author's computer. A 38-row CSV sample matched the committed PBIX, and a subsequent local read-only comparison matched all 999 CSV claim IDs against SQL Server.

| Comparison | SQL source / recovered CSV result |
|---|---|
| Claim IDs | 999 of 999 matched |
| Customer IDs | 999 of 999 matched |
| Status codes | 999 of 999 matched |
| Claim amounts | 471 matched; 528 differed |
| Dates | 0 identical; 481 exactly three years later |
| Customer names (processed source) | 999 matched |
| SQL recorded claim amount | $52,715,080 |
| Historical PBIX recorded claim amount | $51,089,526 |
| SQL incident dates | 2020-04-07 to 2021-12-12 |
| Historical PBIX claim dates | 2023-01-01 to 2024-12-12 |

The author recalls intentionally changing dates/amounts for a contemporary interview demonstration, and may have altered binary status classifications. The exact transformation rules were not recovered. These are scenario edits, not actual business results. V1 is preserved; V2 uses the original source claim dates/amounts/codes. No private names or row-level values are published in this checkpoint.

Other original findings: two V1 rejected-gender visuals are filtered to Paid; the Power BI client count visual used claim rows instead of unique customers; original Tableau and Power BI displayed different years despite matching monetary totals. The old SQL also omitted required reporting fields and contained an unsafe/first-run archive step. V2 builds separate non-destructive initial snapshots with explicit columns and constraints.

## Raw and core counts

| Object | Observed rows |
|---|---:|
| raw.claims | 999 |
| raw.customers_original | 713 |
| raw.customers_processed | 713 |
| raw.policies | 2,441 |
| raw.employees | 296 |
| core.fact_claim | 999 |
| core.dim_customer | 713 |
| core.dim_employee | 296 |
| core.dim_policy | 2,441 |
| core.dim_date | 731 |

Raw total: 5,162 selected-column records. Staging preserved 999 distinct claims and 713 unique customer IDs with zero invalid claim IDs, dates or recorded amounts.

## Join tests

| Policy join | Output rows | No match | One match | Multiple matches |
|---|---:|---:|---:|---:|
| Customer ID alone | 999 | 0 | 999 | 0 |
| Policy Number alone | 10,956 | 0 | 3 | 996 |
| Customer ID + Policy Number | 999 | 0 | 999 | 0 |

The composite join preserves exactly one matching policy per claim in this snapshot. 97 claims (46 distinct customer IDs) did not match the original raw customer table, even after numeric conversion. All 999 claim customer IDs matched the processed customer table. This choice is supported by the CSV comparison and does not establish real-world customer identity.

## Data quality audit (author-executed in development)

| Check | Severity | Issues | Result |
|---|---|---:|---|
| Duplicate Claim IDs | ERROR | 0 | PASS |
| Invalid Claim Fields | ERROR | 0 | PASS |
| Duplicate Customer IDs | ERROR | 0 | PASS |
| Duplicate Policy Keys | ERROR | 0 | PASS |
| Duplicate Employee IDs | ERROR | 0 | PASS |
| Missing Processed Customers | ERROR | 0 | PASS |
| Missing Policies | ERROR | 0 | PASS |
| Missing Employees | ERROR | 0 | PASS |
| Missing Original Customers | WARNING | 97 | WARN |
| Claims Before Policy Coverage | WARNING | 800 | WARN |
| Claims After Policy Coverage | WARNING | 0 | PASS |
| Unrecognized Status Codes | WARNING | 0 | PASS |

10 PASS, 2 WARN, 0 FAIL. The original-source coverage comparison returned 199 within coverage, 800 before coverage, zero after. Retain all claims and investigate the source policy dates. Do not infer a coverage-based denial.

The quality view checks current staging data; running the audit script persists each result to `audit.data_quality_result`. A FAIL blocks the initial core load. Further tests for dimension null keys, policy date validity, refresh/rebuild behavior, uniqueness of future keys, and synthetic test fixtures remain planned; current constraints also protect the initial core load.

## Core load and reporting reconciliation

Author-provided SQL Server load audit:

| Load status | Expected claims | Loaded claims | Expected amount | Loaded amount | Error |
|---|---:|---:|---:|---:|---|
| Succeeded | 999 | 999 | $52,715,080.00 | $52,715,080.00 | NULL |

The reporting validation confirmed 731 calendar days, 999 rows, 999 distinct claims, 713 distinct customers, $52,715,080.00 recorded amount. The source status-code baseline is A2 163, DR07 93, F1 113, F2 157, P1 448 and R1 25. The six code counts match historical PBIX records, not a confirmed Paid/Rejected classification.

Evidence consists of the original committed PBIX inspection and the author's pasted query outputs, including successful local initial load. No independent execution of the newly organized scripts on a clean database has been performed. The core snapshot requires an authorized local source, and scheduled or production refresh is not implemented.
