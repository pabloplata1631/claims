# Insurance Claims Analytics

A SQL Server and business intelligence portfolio project by Jose Pablo Plata. The repository preserves the historical reports and now includes a rebuilt, source-reconciled analytics foundation.

## Version 2 — SQL foundation

Start with **[Claims Analytics V2](claims_v2/README.md)** for the architecture, setup sequence, data dictionary, validation results and Power BI/Tableau plans.

| Reconciled SQL snapshot | Result |
|---|---:|
| Distinct claims | 999 |
| Distinct customers | 713 |
| Recorded claim amount | $52,715,080.00 |
| Claim date range | Apr 7, 2020 – Dec 12, 2021 |
| Data quality checks | 10 passed, 2 warnings, 0 blocking failures |

The initial SQL development load has been tested on the author's local SQL Server. Power BI Desktop has imported the five model tables; relationship validation, DAX, dashboard design and Tableau V2 remain in progress. The source database is external and not committed; the published code does not include raw records or claim/customer extracts.

## Version 1 — Historical demonstration

The [original PBIX](dashboards/Claims%20Dashboard.pbix) and historical SQL under [scripts/](scripts/) are preserved for comparison. The original report used a local CSV with dates and amounts edited for an interview demonstration, not an independently validated operational report. V1 and V2 metrics are not interchangeable.

- [Original Power BI report](https://app.powerbi.com/view?r=eyJrIjoiYjU4YTk1NDgtYWJmNy00YmZlLTg5YzktMzQzNWI4NGM0NzdjIiwidCI6IjhiNzkzMGVlLWRhNDctNGI2Yi05MjMyLTc2MDJkN2ZhMmU3OCJ9)
- [Original Tableau claims report](https://public.tableau.com/app/profile/jose.plata/viz/ClaimsReportingDashboard/ClaimsDashboard)
- [Original Tableau team report](https://public.tableau.com/app/profile/jose.plata/viz/ClaimsTeamDashboard/Claims-TeamBreakdown)

Source provenance and authorization to share historical identifying fields have not been established. The V2 checkpoint adds no source records, report caches or direct personal identifiers; review data-sharing permissions before republishing any report or embedding actual data.

## Repository boundaries

- `claims_v2/`: new SQL development pipeline, documentation and BI setup plans.
- `scripts/`, `dashboards/`: original claims artifacts, unchanged.
- `data/raw/`: accounting artifacts from a historical commit; not the claims source. Preserved pending separate cleanup review.
- The independent NYC 311 operations project is on [PR #8](https://github.com/pabloplata1631/claims/pull/8) (`feature/nyc311-foundation`); it is not an input to either claims version.
