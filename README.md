# Mecuzi Digital Farm

This checkout starts the rebuild for the Mecuzi Farm Management System. Follow the [rebuild package](docs/rebuild/README.md), the [setup guide](docs/rebuild/01-project-setup.md), and the [phase gates](docs/rebuild/07-acceptance.md).

Mecuzi Farm is one independent module in a broader system that will have separate modules for other departments. Build and test the Farm module as a standalone application now. Its internal workflows belong to Mecuzi Farm. The broader system will add the Farm module later through an agreed integration interface.

## Existing logbook contract

The original visitor logbook specification and SQL are preserved in [docs/logbook-baseline](docs/logbook-baseline/). They govern the existing visitor check-in flow, including the `events` and `attendees` relationship and the current access policies. Keep farm data and staff authorization in the separate farm Supabase project. In particular, the logbook's `authenticated` attendee-read policy applies only to the logbook and does not grant farm access. Any future integration needs to preserve the logbook contract while enforcing farm permissions at the integration boundary.

## Foundation setup

Use Node 24, npm, and Docker. Create a private GitHub repository and obtain the staging and production Supabase project assignments before configuring hosted environments. The project setup guide lists the deployment and CI requirements.

Run these commands from this checkout to install the locked dependencies and verify the foundation.

```sh
npm ci
npm run lint
npm run build
npx --no-install supabase start
npx --no-install supabase db reset
npx --no-install supabase test db
```

The seed creates one farm, Mecuzi Farm, with Points A, B, and C. Point B is the main office. The reference tables deny browser access pending staff authorization policies.

Phase 1 gates include a repeatable local database reset, synthetic employees, employee-number and password sign-in, role and record access tests within Mecuzi Farm, and audit. Track evidence for each gate in the repository before advancing to the daily administration modules.
