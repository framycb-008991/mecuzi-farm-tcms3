# TCMS3 Farm integration

Mecuzi Farm keeps its separate Supabase project. The Portal owns sign-in, passwords, recovery and global account state. Farm owns memberships, access decisions, production points and its database.

## Portal contract to confirm with Fernando

This adapter implements a proposed version-1 broker. The Portal counterpart and its production contract still require agreement. Serve the Farm build with `VITE_FARM_MODE=portal` and `VITE_TCMS_PORTAL_URL` set to the Portal entry URL. Configure the Farm Edge Function with `TCMS_PORTAL_ORIGIN`, `TCMS_PORTAL_CONTEXT_URL` and `TCMS_PORTAL_ISSUER`. Use an exact origin, an HTTPS context endpoint, and the exact issuer identifier supplied by the Portal. Farm's service key stays in its Edge Function environment.

The Portal opens its allowlisted Farm URL in a new window and keeps a reference to that exact window. The Portal tab must stay open. Farm sends `{ type: 'tcms.module.request', version: 1, module: 'TCMS3', id, operation }`. The Portal accepts messages only from that exact window and configured Farm origin. It pins the broker to the initial verified Portal user and session. For every request, confirm they are still current, allowlist the requested operation and call Farm's `tcms-farm` function with the current Portal access token. Never send a token to the Farm window. Reply to the exact Farm origin and window with `{ type: 'tcms.module.response', version: 1, module: 'TCMS3', id, ok, result, error }` using the matching request ID. On logout or account switch, stop forwarding and send `{ type: 'tcms.module.closed', version: 1, module: 'TCMS3' }`. An old Farm window must never be rebound to the new account.

The Farm gateway sends `POST` to the trusted Portal context endpoint with the bearer credential. That endpoint must verify the credential, expiry, trusted issuer and current Portal session, then return `{ issuer, userId, active, passwordChangeRequired, globalLocked }` from authoritative account state. Return `401` for invalid or ended sessions. An explicit global lock can be returned with a valid context and `globalLocked: true` so Farm can evaluate its protected owner mapping. The gateway fails closed on malformed context, timeout or dependency failure. It checks Farm membership on every protected request. The GET endpoint reports configuration and contract version without probing dependencies.

## Farm operations

POST `{ operation, payload }` to the gateway. The actor is derived from the Portal response. Every reply has a correlation ID.

| Operation | Input and scope |
| --- | --- |
| `access.status` | Current membership, permissions, version and check time |
| `access.request` | Idempotent initial request for the current user |
| `access.review` | Administrator-only pending queue with central UUID and version |
| `access.decide` | Administrator-only `userId`, expected `version`, `state`, `reason` and `role` for approvals |
| `points.read` | Approved reader or administrator, production-point names and codes for Mecuzi |

`reader` is the narrow initial Farm role. `administrator` can review and decide reader access and read production points. Decisions and audit events share a transaction. The protected System Owner manages administrator access. Ordinary administrators cannot change the protected owner binding or decide their own access. Bootstrap the single owner binding only through reviewed, audited database maintenance after Fernando's exact issuer and UUID are verified. Administrative operations are available through the gateway and still need Portal review controls. Other Farm submodules need their own capability and record-scope mapping before activation.

## WF-01 Portal handoff for Fernando

WF-01 defaults to disabled. Set `VITE_FARM_FIELD_REPORTS=true` for the local Farm build and `TCMS_FIELD_REPORTS_ENABLED=true` on the local gateway to test against synthetic assignments and grants. Leave both settings unset for the live release until the Portal payload change is confirmed and the database migration and grants are ready.

Keep the TCMS3 launch URL [Mecuzi Farm](https://framycb-008991.github.io/mecuzi-farm-tcms3/) and allow the exact Farm origin `https://framycb-008991.github.io`. Keep the original Portal window reference and pinned Portal session. Support an optional JSON-object `payload` in the existing version 1 request.

```js
{ type: 'tcms.module.request', version: 1, module: 'TCMS3', id, operation, payload }
```

After checking the sender window, exact origin and active pinned session, forward `{ operation, payload }` to the [Farm gateway](https://qkcqjaihdrrmrkmgiejy.supabase.co/functions/v1/tcms-farm) with the current Portal bearer token. Treat omitted payload as `{}` so existing callers continue to work. Confirm the proposed 256 KiB UTF-8 JSON limit with Farm before rollout. Keep the token in the Portal and preserve the Farm request fields, including `clientCommandId`, `expectedVersion` and `reason`. Farm derives the actor from trusted Portal context and enforces the permissions for each plot and production point.

Add these exact operations to the TCMS3 broker allowlist in coordination with the Farm gateway release.

| Operation | Payload |
| --- | --- |
| `fields.read` | `{}` |
| `field_reports.create` | `{ clientCommandId, capturedAt, schemaVersion: 1, type, fieldId, cropCycleId?, data, attachmentIds: [] }` |
| `field_reports.list_own` | `{ since?, page }` |
| `field_reports.review_queue` | `{ point?, field?, type?, status?, page }` |
| `field_reports.review` | `{ id, expectedVersion, decision, reason? }` |

Return the existing `tcms.module.response` message with the same request ID to the pinned Farm window and exact origin. Use `ok: true` with the gateway's `result` or `ok: false` with the gateway's `error` code. Preserve `ACCESS_DENIED`, `VALIDATION_ERROR`, `CONFLICT` and `SERVICE_UNAVAILABLE` so Farm can handle these separately. Keep sending `tcms.module.closed` when the user signs out or switches accounts. Test that the broker preserves creation and review payloads, still serves `access.status`, rejects an unlisted operation and drops requests from a Farm window after its Portal session ends.

### Live Farm baseline

A read-only catalog check of project `qkcqjaihdrrmrkmgiejy` found PostgreSQL 17.12, `public.farms`, `public.production_points`, `farm_private.memberships`, `farm_private.access_audit` and `public.tcms3_dispatch`. The dispatch routine uses security-definer execution and grants execution to `service_role`, with execution denied to `anon` and `authenticated`. The catalog did not contain the WF-01 tables, scoped grants, `public.tcms3_production` or the standard `supabase_migrations.schema_migrations` ledger. Use the observed schema when preparing an additive migration and reconcile migration tracking before a CLI push. The Farm release still needs scoped permissions, plot assignments, report storage and the review dispatcher.

## Release and verification

Apply the additive Farm migration, deploy `tcms-farm`, configure the Portal adapter and run the shared acceptance checks before enabling the TCMS3 catalogue entry. Redeploy the legacy `employee-sign-in` function with its disabled-by-default guard and keep `FARM_ENABLE_LEGACY_LOGIN` unset on integrated deployments. Inventory any legacy accounts and preserve existing records under an approved migration plan. Never configure the legacy authentication endpoint as a Portal fallback.

Run the Farm CI suite against synthetic users in one Farm. Verify live Portal opening, revocation, account switching, global lock, the protected owner exception, outages, direct API denial and the original logbook flow before sign-off. Keep the catalogue entry unavailable until these integrated checks pass. Portal endpoint values, protected owner bootstrap, remaining Farm capability mappings, private file access and operational acceptance evidence are still pending.
