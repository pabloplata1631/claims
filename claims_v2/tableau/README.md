# Tableau V2 — planned

Use the validated `Claims_Analytics_Dev.analytics.vw_claims_reporting` reporting contract via an authorized local SQL Server connection. No new Tableau workbook has been built or published.

The reporting view is one row per claim; use COUNTD([claim_id]), COUNTD([customer_id]), SUM([claim_amount]), and the average amount per distinct claim. Do not sum repeated policy amounts/deductibles or interpret recorded amount as actual payment. Legacy status labels are not verified final dispositions.

Align filters, source date range, units, status definitions and quality context with Power BI V2. Compare both tools to the same SQL baseline (999 distinct claims, 713 distinct customers, $52,715,080) under identical filters. Preserve original Tableau reports as historical demonstrations.

Do not upload row-level customer or employee identifiers, extracts, workbook caches or actual data to Tableau Public until source provenance and sharing authorization are confirmed. A release may require a separately approved anonymized or synthetic dataset. Workbooks and screenshots are future deliverables.
