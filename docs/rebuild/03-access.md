# Authentication and authorization

Disable public signup. Provision each employee with a unique employee number, a role and explicit scopes within Mecuzi Farm. Supabase Auth owns passwords. Resolve the employee number to a unique provisioned Auth alias in a rate-limited server endpoint. Staff use their employee number and password through the same flow in each environment. Provide an audited, administrator-mediated recovery flow.

## Sign in and activation

1. Validate the employee number and password through Supabase Auth. Return generic failures and enforce rate limits.
2. Require a permanent password change before business access when an administrator issues a temporary password for activation or recovery.
3. After successful sign-in, bind the application session to the verified Auth session ID and active employee. Require the binding for business reads, commands and Storage access. Revoke bindings on suspension, credential recovery and logout. Keep Auth tokens in secure HTTP-only cookies if using a same-origin backend and protect cookie-backed mutation routes from CSRF.

## Authorization model

| Role | Read and command scope |
|---|---|
| top_management | Approved aggregate reports and KPIs for Mecuzi Farm. Operational writes denied. |
| farm_technician | Assigned fields and owned field reports. Create and amend within permitted states. |
| production_manager | Scoped field planning, assignment, reviews and production reports. |
| administrator | Account lifecycle, role assignments, system settings and authorized audit access. Business approvals require explicit permissions. |
| admin_manager | Cross-unit view and consolidation inside the assigned farm. |
| finance_compliance_lead | Unit finance and compliance records and assigned review steps. |
| operations_support_lead | Operations and logistics records and entry review. |
| hr_facility_lead | Staff and facility unit records, including authorized restricted data. |
| driver and warehouse_assistant | Own operational drafts and submissions to Operations Support. |
| cook and cleaning_assistant | Own operational drafts and submissions to HR and Facilities. |

Map N1–N7 and Foundation approval responsibilities through explicit capabilities. Farm Coordinator, CEO and Foundation Finance rules live in the business references. Keep approval actions unavailable until the verified role mapping is configured. Role and scope changes take effect from database membership, with any optional JWT claims used only for UI hints.

Enable RLS on every table exposed to the Data API. Default deny. Check for an active employee, verified session binding, required role and applicable unit, field or ownership scope in read policies. Apply the same conditions to RPC authorization and private file access. Keep sensitive tables in an unexposed schema or behind narrow views and RPCs with explicit grants. Use invoker views where appropriate. For privileged SQL functions, fix the search path, schema-qualify references and restrict execute grants. Keep server admin keys outside browsers and use them only for provisioning and designated jobs. Unit wellbeing notes stay restricted and are excluded from recurrent exports unless approved aggregations are configured.

Test allowed and denied requests through the Data API, RPC, Edge Functions and Storage using synthetic employees in Mecuzi Farm. Include wrong role, wrong unit, unassigned field, records owned by another employee, revoked roles, suspended employees, unbound sessions and anonymous requests. [Supabase row-level security](https://supabase.com/docs/guides/database/postgres/row-level-security)
