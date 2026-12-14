# Project setup and delivery

## Chosen stack

Use a TypeScript React PWA (Vite), Supabase Auth, hosted Supabase PostgreSQL, private Storage, Edge Functions and scheduled jobs. Use IndexedDB for the field client. Use a separate worker for document generation or import workloads that exceed Edge Function limits. Host the PWA over HTTPS on a GitHub-connected static host. GitHub stores source and runs checks. Farm records stay in Supabase.

## Department module boundary

Build Mecuzi Farm as an independently runnable department module. Its internal workflows, data, employee sign-in and access rules are owned by the Farm module. Other departments will have separate modules. The Farm module must run and pass its acceptance checks on its own. When the broader system is ready, agree on the integration interface for navigation and any shared identity or data exchange before implementing it.

```text
Point B web dashboards   Field PWA and IndexedDB
              \          /
              HTTPS and Supabase Auth
                       |
           Edge Functions and scoped RPCs
           /           |                 \
   PostgreSQL       Private Storage     Integration jobs
  RLS and audit     Evidence/exports   Weather/reports
```

## Start a greenfield project

1. Create a new private GitHub repository. Clone it into its own directory and copy this spec folder into it. Add a branch protection rule to require CI and review before merging to `main`.
2. Create separate Supabase projects for staging and production. Use the local Supabase stack for development. Record project refs and deployment owners. Choose region and plan with the organization, factoring in access and backup needs.

   Use synthetic staff accounts with employee-number and password sign-in in staging.
3. Scaffold React TypeScript. Pin Node and the Supabase CLI and commit the package lockfile. Install Docker for the local Supabase services. Run these once from the new checkout:

```sh
npm create vite@latest . -- --template react-ts
npm install
npx supabase init
npx supabase start
```

If the scaffolder prompts because the checkout contains documentation, preserve the existing files or scaffold into a temporary directory and copy the scaffold in. Add the pinned CLI to the project dev dependencies before using it in CI. Keep local Docker and CLI prerequisites in the root README.

4. Put the local Supabase URL and publishable key in `.env.local` and provide placeholder variables in `.env.example`. Limit browser configuration to `VITE_SUPABASE_URL` and `VITE_SUPABASE_PUBLISHABLE_KEY`. Configure integration provider keys, worker credentials and Supabase admin credentials as server-side or GitHub environment secrets.
5. Keep app code in `src/`, tests in `tests/` and database work in `supabase/migrations/`, `supabase/tests/`, `supabase/functions/` and `supabase/seed.sql`. Make a fresh local reset reproduce all schema and demo data.
6. Run reset, SQL/RLS tests, frontend checks, build and smoke tests on pull requests. Deploy from a dedicated staging job after merge. Use a protected GitHub production environment and confirm the expected project ref before a production migration. Use `supabase link --project-ref <ref>` and `supabase db push` only in the intended deployment context. Deploy functions and frontend in a compatible order. Prefer additive migrations, then remove old fields in a later release.
7. Maintain a restore runbook covering PostgreSQL and Storage objects, environment config and scheduled jobs. Rehearse on a disposable project before production. Track failed jobs, sync backlog, alert freshness and export failures without logging PINs, OTPs or sensitive payloads.

[Local Supabase migrations](https://supabase.com/docs/guides/local-development/database-migrations) · [Migration deployment](https://supabase.com/docs/guides/deployment/database-migrations)
