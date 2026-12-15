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

## Release and verification

Apply the additive Farm migration, deploy `tcms-farm`, configure the Portal adapter and run the shared acceptance checks before enabling the TCMS3 catalogue entry. Redeploy the legacy `employee-sign-in` function with its disabled-by-default guard and keep `FARM_ENABLE_LEGACY_LOGIN` unset on integrated deployments. Inventory any legacy accounts and preserve existing records under an approved migration plan. Never configure the legacy authentication endpoint as a Portal fallback.

Run the Farm CI suite against synthetic users in one Farm. Verify live Portal opening, revocation, account switching, global lock, the protected owner exception, outages, direct API denial and the original logbook flow before sign-off. Keep the catalogue entry unavailable until these integrated checks pass. Portal endpoint values, protected owner bootstrap, remaining Farm capability mappings, private file access and operational acceptance evidence are still pending.
