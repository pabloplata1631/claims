# Status mapping version 1

Project reporting rules based on the observed cohort and the agreed definition;
not an official NYC SLA or universal status taxonomy.

| Normalized source status | Reporting group |
| --- | --- |
| Open | Active |
| Assigned | Active |
| In Progress | Active |
| Closed | Closed |
| Other, missing, or blank | Unknown |

analytics.fn_request_status trims surrounding spaces and compares uppercase values.
Original status is preserved. Groups are mutually exclusive; unmapped values are
not silently made active. has_active_closure_conflict flags an active status with
a non-NULL parsed closure timestamp. It does not override status or infer a cause.
Malformed closure text is a separate staging issue, not a parsed closure timestamp.

Duration eligibility stays unchanged: active requests with closure timestamps do
not contribute to closed-duration metrics. Missing closure alone is not used to
define active. Raw records and observed source versions are not rewritten.

Batch 8 contains 4172 Brooklyn requests created October 1, 2026: 3858 Closed,
204 In Progress, 86 Open, 24 Assigned and zero Unknown. Of 314 active requests,
38 have parsed closure timestamps: 12 Assigned, 5 In Progress and 21 Open.
These are last-observed cohort counts, not today's guaranteed source state or
the entire Brooklyn backlog. Aging and daily backlog snapshots remain future work.

Reapply 040_analytics_views.sql, run 042_validate_status.sql and
043_test_status_rules.sql, then rerun 041_validate_analytics.sql for regression.
The new checks are prepared but desktop SQL execution is pending. Python CI is
separate. Expected batch 8 counts may change after future source observations.
