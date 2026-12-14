# Database and data migration

Use UUID primary keys, UTC `timestamptz` for events, `date` for farm business dates, fixed-precision numeric values for money and measured quantities, and explicit units. Use MZN for local financial records and retain currency on each monetary transaction. Seed Points A, B and C and assign the main office to Point B. Add farm IDs to scoped records and enforce same-farm relationships through composite foreign keys where applicable. Prefer typed columns and lookup codes. Use JSONB for versioned checklists, job metadata and other intentionally flexible payloads.

## Schema inventory and invariants

Mecuzi Farm is the single farm in this deployment and in test fixtures. Farm IDs remain as relational keys. Employee access is scoped by role, unit, field or ownership within Mecuzi Farm.

| Group | Tables and critical relations |
|---|---|
| Identity | farms, production_points, employees, roles, permissions, role_permissions, employee_assignments, staff_auth_sessions. Link each employee to a unique Auth user and unique employee number. Field and unit scopes use explicit assignment rows. |
| Attendance and facilities | attendance_imports, clock_events, attendance_records, rotations, facility_checks, maintenance_requests, first_aid_incidents, wellbeing_notes. Deduplicate source clock events. Separate health and wellbeing from general operations. |
| Resources and logistics | boreholes, water_readings, equipment, equipment_usage, fuel_movements, energy_logs, vehicles, trips, stock_items, warehouses, stock_movements, tool_allocations, drying_slots. Use movement ledgers for quantity changes and prevent overlapping exclusive drying allocations. Record corrections with history. |
| Food | meal_plans, meal_services and food inventory movements. Link ingredient consumption to the source service and inventory ledger. |
| Finance | budgets, budget_lines, expenses, budget_approvals, cfw_workers, cfw_plans, cfw_attendance, cfw_output_verifications, cfw_payments. Link spend to its budget line. Give approval decisions and payouts unique command IDs and keep payment evidence private. |
| Production | field_plots, field_assignments, crop_cycles, annual_plans, plan_targets, scheduled_tasks, field_reports, report_reviews, field_anomalies, mechanization_logs, harvest_batches, processing_batches, yield_movements and kpi_evaluations. Link reports to actor, field and crop cycle when applicable. Trace harvested stock through processing, drying and transfer. |
| Shared services | attachments, sync_receipts, audit_events, alerts, alert_acknowledgments, weather_observations, fire_detections, fire_reports, report_runs, report_artifacts and background_jobs. Preserve source, issue time, decision history and scope. |

Create schema in dependency order: reference tables and staff → scopes and policies → ledgers and domain tables → workflow procedures and audit → Storage metadata, sync, integrations and reporting. Index access-policy join columns, parent foreign keys, reporting date ranges and queue status. Use row constraints for allowed states and valid quantities. Use transactional commands and row locks for approval, stock and payment invariants. Grant clients no ability to mutate an audit event or approved ledger directly.

For each module, turn the field lists in [farm requirements](references/farm-requirements.md) and the examples in [proposal §9](references/proposal.md) into explicit DDL, indexes and tests. Record nullability, units, retention and legacy mappings in the implementing pull request. Source SQL is a schema sketch. Supabase Auth owns login credentials.

## Initial data

The inspected prototype contains seeded JavaScript data and a separate test account workbook. Start the new database with synthetic fixtures. Set real staff up through authorized provisioning. If approved real data exists in spreadsheets or exports, stage it privately, map legacy IDs, validate duplicate/orphan records and reconcile totals. Import on staging first, with a repeatable import ID and rejection report. Reconcile counts, stock balances and budget totals before any production import. Never import plaintext PINs or publish worker records in Git.
