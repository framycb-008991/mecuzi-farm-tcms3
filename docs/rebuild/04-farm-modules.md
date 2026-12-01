# Farm modules and rules

Build both daily administration and production, connected by staff, plots, stock, assets, budget and reporting. The [farm requirements](references/farm-requirements.md) contain each SOP form, field and validation. Use them together with the [proposal](references/proposal.md) and [administrative operations spec](references/ADMIN_OPERATIONS_DASHBOARD_SPEC.md).

| Module | End-to-end workflow to implement |
|---|---|
| ADM-ATT-01 | Import biometric events, resolve missing punches and link attendance to the 14-day on-site and two-day off rotation. Preserve manual adjustments and reviewer identity. |
| ADM-WTR-01 | Record weekly meter readings by borehole, derive use, flag unusual readings and route inspections. Track the Monday 08:30 deadline and the threshold above 120% of the trailing 30-day average. Confirm how to normalize weekly intervals to the rolling baseline. |
| ADM-FOOD-01 and ADM-GEN-01 | Record meal service, received and consumed foods, stock balances, energy readings, generator use and linked fuel. |
| ADM-FUEL-01 | Track fuel receipts, stock and dispensing to approved equipment or vehicles. Flag fuel variance above 10% using the documented comparison basis. |
| ADM-INV-01, ADM-DRY-01 and ADM-TOOL-01 | Receive and issue inventory through the movement ledger, track lot location, schedule drying, hand off output to stock, and record tool checkout and return. |
| ADM-FAK-01 and facilities | Maintain first-aid stock, restricted incident records, hygiene checks and assigned maintenance follow-up. |
| ADM-CFW | Plan and obtain approval, register workers, capture attendance and verified output, calculate due amounts, and track approved payment and exceptions against budget. |
| ADM-BDG-01 | Prepare and submit budget, record Foundation decisions, lock approved versions and reconcile expenses. Require written justification for deviations above 15%. |
| PROD-PAP | Publish the reviewable annual production plan and targets by plot, crop and period. |
| PROD-FIELD | Schedule and assign activities, capture field diaries with GPS/photo evidence offline, review anomalies and track the one-hour escalation SLA. Below 90% weekly task completion, capture cause and recovery plan. |
| PROD-MECH | Log tractor/operator assignments, hours, fuel and maintenance. Surface immobilized equipment and keep schedule history. |
| PROD-KPI | Evaluate role performance per reporting cycle using source-defined indicators, formulas and review records. |
| PROD-HARVEST | Record harvest weights and lots, processing and drying, trace warehouse transfers and record commercialization. |

Each auditable transition records actor, time, entity, version, reason where required and command ID. Implement draft, submission, review, return and approval only where the source workflow calls for them. Lock records at the appropriate approval step. Correct approved records by a traceable reversal, amendment or new version according to the domain.

The operations console exposes Finance and Compliance, Operations Support and HR and Facility Services. Drivers and warehouse assistants submit to Operations Support. Cooks and cleaning assistants submit to HR and Facility Services. Unit leads review their own submissions and pass consolidated views to the Administrative Manager. The Administrative Manager consolidates for the Farm Coordinator. Apply deadlines using Mozambique business time and test threshold equality, crossing and missing baseline separately.
