# Claims Analytics V2

## Objective

Reconstruct the original insurance claims portfolio workflow, preserve source values, document the known anomalies, and provide a consistent reporting foundation for Power BI and Tableau.

This is a **validated initial local development snapshot**, not a production pipeline or recurring refresh service. The recovered source is local SQL Server `test_db`; its original external provenance and permission to publish records are still unverified.

## Architecture

```mermaid
flowchart TD
    A["test_db: insurance_claims, policies, employees"] --> R["raw: privacy-minimized selected columns"]
    B["test_db: analytics.customers + dbo.customers"] --> R
    R --> S["stg: typed views"]
    S --> Q["audit: quality checks and result history"]
    S --> C["core: dimensions + claim fact"]
    Q -->|"block FAIL; retain WARN"| C
    C --> L["audit: initial load reconciliation"]
    C --> P["Power BI: star schema (import)"]
    C --> V["analytics.vw_claims_reporting"]
    V --> T["Tableau: planned connection"]
```

See [data contract](docs/data_contract.md) and [reconstruction and validation](docs/validation.md).

## Source manifest

| Local source | Raw destination | Observed rows |
|---|---|---:|
| `test_db.analytics.insurance_claims` | `raw.claims` | 999 |
| `test_db.analytics.customers` | `raw.customers_original` | 713 |
| `test_db.dbo.customers` | `raw.customers_processed` | 713 |
| `test_db.analytics.policies` | `raw.policies` | 2,441 |
| `test_db.analytics.employees` | `raw.employees` | 296 |

Only reporting-relevant columns are copied. Names, addresses, email, telephone, birth dates and login identifiers are excluded. Numeric customer/employee identifiers and other attributes may still be sensitive; do not publish row-level extracts or report caches without confirming authorization. The original customer source is retained locally for quality comparison; the processed customer source matches the claims cohort.

## Reproduce in a clean development environment

Prerequisites: SQL Server 2019 (or compatible), SSMS or a SQL batch runner supporting `GO`, an authorized local `test_db` with the source tables above, read permissions on those tables, and permissions to create the separate development database and objects. No actual source data is included in this repository. If the local source is unavailable, the scripts cannot reconstruct the original dataset by themselves.

Run these files **in order**, individually in SSMS, checking each result before continuing. If using sqlcmd, use fail-fast mode (`-b`) and do not continue after failed batches. The target is `Claims_Analytics_Dev`; no script updates `test_db`. Do not run this as a production deployment.

| Script | Purpose |
|---|---|
| [000_database.sql](sql/000_database.sql) | Create development database and five schemas |
| [010_raw_snapshot.sql](sql/010_raw_snapshot.sql) | Transactional initial source snapshot; refuses overwrite |
| [020_staging.sql](sql/020_staging.sql) | Typed views and staging baseline |
| [030_quality_checks.sql](sql/030_quality_checks.sql) | Reusable validation view and audit result table |
| [031_run_quality_checks.sql](sql/031_run_quality_checks.sql) | Persist a validation run; review failures |
| [040_core_tables.sql](sql/040_core_tables.sql) | Dimension/fact keys and constraints |
| [041_core_load.sql](sql/041_core_load.sql) | Guarded first load; rollback and outcome logging |
| [050_calendar.sql](sql/050_calendar.sql) | Continuous calendar covering complete claim years |
| [060_reporting.sql](sql/060_reporting.sql) | Claim-grain reporting view for Tableau/QA |
| [070_validate.sql](sql/070_validate.sql) | Read-only counts, amounts, status, coverage and audit |

The raw snapshot and initial core load are intentionally **not destructive refreshes**. They refuse to run over populated existing tables; do not drop existing objects merely to rerun them. The author's already-populated development database does not need to run these creation/load scripts again. Apply only relevant new migrations and read-only checks. Quality runs may be repeated and are retained in the audit table.

## Current checkpoint

- [x] Recover historical source and reconcile CSV/SQL/PBIX
- [x] Snapshot five source tables, create five staging views
- [x] Audit quality gates and record two known warnings
- [x] Build and load claim fact, customer/employee/policy dimensions
- [x] Calendar and SQL reporting view reconciled
- [x] Import five core tables in Power BI Desktop (author confirmed)
- [ ] Validate Power BI model relationships, date table and explicit measures
- [ ] Build Power BI V2 pages and test filter contexts
- [ ] Connect and redesign Tableau V2
- [ ] Review data-sharing permissions; publish sanitized report when approved
- [ ] Design recurring/incremental load and additional quality tests if needed

The ordered script checkpoint is a reconstruction of the statements run locally in SSMS, organized into source-controlled files. Minor protective additions include a null-amount check on core reconciliation and an empty-calendar guard. The new files as a whole have not been independently executed in a clean SQL Server instance. The local author-confirmed results are documented separately.
