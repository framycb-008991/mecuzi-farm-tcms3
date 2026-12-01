# Mecuzi Farm Management System rebuild

Build a new application in a new GitHub repository with a fresh Supabase PostgreSQL database. Preserve the farm workflows, role scopes, institutional deadlines and three languages. This package uses Git baseline `6fc3f1f` and the companion specifications from the parent workspace.

## Read in order

1. [Project setup and delivery](01-project-setup.md)
2. [Database and data migration](02-database.md)
3. [Authentication and authorization](03-access.md)
4. [Farm modules and rules](04-farm-modules.md)
5. [Client, API and offline synchronization](05-client-and-sync.md)
6. [Integrations and reporting](06-integrations-and-reporting.md)
7. [Build phases and acceptance](07-acceptance.md)

Copy this entire folder into the new repository, for example as `docs/rebuild/`. The [references](references/) directory contains the business rules, source schema sketches, role and UI detail. Use the new specs for platform decisions, the references for field-level behavior, and the farm SOP for institutional authority. Where references disagree, record the conflict, affected workflow and proposed interpretation in an architecture decision or GitHub issue. Resolve approval authority and formula ambiguity with the farm owner before releasing the affected workflow.

For a coding agent, start with: “Read docs/rebuild/README.md and the linked files. Implement the current phase in 07-acceptance.md. Use versioned Supabase migrations and tests. For each farm workflow, trace every source field, validation, form code, permission, exception, deadline and export to an implementation or an explicit unresolved issue. Report completed and pending acceptance checks after each pull request.”

The package specifies a rebuild. It creates no cloud project, database or GitHub repository and contains no account workbook or real credentials.
