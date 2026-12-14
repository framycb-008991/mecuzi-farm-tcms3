# Build phases and acceptance

| Phase | Deliverable and acceptance gate |
|---|---|
| 1 Foundation | New GitHub repo and local Supabase stack, migration reset and CI, synthetic employees, role routes, employee-number and password sign-in, session binding, RLS and audit. Prove role and record access within Mecuzi Farm. |
| 2 Daily administration | Attendance and rotation, water, fuel, energy and meals. Import a sample clock file twice with no duplicated events. Validate alerts around thresholds and skipped readings. |
| 3 Assets and facilities | Inventory, tools, vehicles, drying, facilities, first aid and operations review. Reconcile movement balances, concurrent stock issues, unit access and sensitive data restrictions. |
| 4 Finance and workforce | CFW plans and output verification, payments, monthly budgets, Foundation review, approval locks and deviation escalation. Test concurrent approval and duplicate payout retry. |
| 5 Production and offline | Annual plans, assignments, diaries, crop cycles, tractor operations, harvest, post-harvest and KPI evaluation. Simulate a network outage, browser restart, pending evidence and batch replay. Verify work is retained and each command commits once. |
| 6 Integration and reporting | Weather and wildfire, notifications, translations and approved institutional exports. Verify stale feeds, local-time deadlines, access to generated files and end-to-end staging restore. |

## Release checks

- A new developer can clone, configure, reset, seed, run tests and sign in using documented synthetic fixtures.
- All three locales work through login, field capture, validation, dashboard and exported reports. Screen sizes and touch controls work on the field devices.
- Test valid and invalid employee-number and password sign-in, temporary password activation, recovery, suspended accounts and revoked sessions with synthetic staff. Wrong role, field, unit, owner and workflow state tests cover every exposed surface.
- Report and transfer records reconcile with source approvals, timestamps and balances. Every high-value write records its actor and change in the same transaction.
- Backups and file restore produce a usable staging system. There is an approved recovery owner and a release rollback procedure.
- The farm owner signs off on formulas, SOP form mappings, approval authorities, reporting templates and deadlines. Use [farm requirements](references/farm-requirements.md) §§5–10 and [proposal](references/proposal.md) §§3–11 for traceability.

Maintain a migration, task and evidence checklist in GitHub. Merge phase work through reviewed pull requests. Keep unresolved source disagreements and environment decisions visible in the release record.
