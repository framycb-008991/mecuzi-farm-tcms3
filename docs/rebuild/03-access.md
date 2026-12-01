# Authentication and authorization

Disable public signup. Provision an employee with employee number, farm, role, scopes and verified-by-administrator phone on file. Use Supabase Auth as the credential authority. Preserve the employee-number sign-in screen by resolving it in a rate-limited server endpoint to a unique Auth login identifier. A hidden provisioned Auth alias and temporary password can implement this without requiring a staff email. Disable self-service recovery for aliases and provide an audited administrator recovery flow. Validate the farm PIN policy against Supabase password settings on staging and obtain SOP owner approval if the required format differs.

## Sign in and activation

1. Validate employee number and PIN/password through Supabase Auth with generic failure responses. Permit AAL1 for activation and MFA only.
2. For initial activation, enroll the organization-approved E.164 phone under server control, verify the SMS challenge, and require a permanent credential change. Store the approved factor ID and activation state in private tables.
3. On each new sign-in challenge the approved phone factor and require AAL2. Bind an application session to the verified Auth session ID, employee ID and approved factor after successful verification in the server-controlled flow. Require the binding for every business read, command and Storage authorization. AAL2 alone is insufficient because an additional user-enrolled factor could satisfy it. Revoke bindings on suspension, approved factor reset and logout. Keep Auth tokens in secure HTTP-only cookies if using a same-origin backend. Protect cookie-backed mutation routes from CSRF.
4. Use an admin-mediated, audited process for number and factor replacement. Test stolen-temporary-credential, wrong phone, expired challenge, replay, new factor and suspended account cases. Configure SMS delivery for Mozambique before rollout. [Supabase phone MFA](https://supabase.com/docs/guides/auth/auth-mfa/phone)

## Authorization model

| Role | Read and command scope |
|---|---|
| top_management | Approved aggregate reports and KPIs across assigned farms. Operational writes denied. |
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

Enable RLS on every table exposed to the Data API. Default deny. Check an active employee, AAL2, verified session binding and farm, unit, field or owner scope in read policies. Apply the same conditions to RPC authorization and private file access. Keep sensitive tables in an unexposed schema or behind narrow views and RPCs with explicit grants. Use invoker views where appropriate. For privileged SQL functions, fix the search path, schema-qualify references and restrict execute grants. Keep server admin keys outside browsers and use them only for provisioning and designated jobs. Unit wellbeing notes stay restricted and are excluded from recurrent exports unless approved aggregations are configured.

Test allowed and denied requests through the Data API, RPC, Edge Functions and Storage using real test sessions. Include wrong role, wrong farm, wrong unit, unassigned field, stale role, AAL1 and anonymous cases. [Supabase row-level security](https://supabase.com/docs/guides/database/postgres/row-level-security)
