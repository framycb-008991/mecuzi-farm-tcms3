# Mecuzi Digital Farm

[Open Mecuzi Farm with TCMS](https://fernandocossa-bot.github.io/tcms-portal/home.html#farm) · [Farm permissions](https://fernandocossa-bot.github.io/tcms-portal/permissions.html#farm)

Sign in with your own TCMS account, choose Open module and keep the Portal tab open. The Farm gateway verifies your membership. GitHub access only controls the repository.

This repository contains the standalone TCMS3 Farm Management module. Build from the repository root with `npm ci`, `npm run lint`, and `npm run build`. Deploy the generated `dist/` independently. [TCMS integration](TCMS-INTEGRATION.md) defines the current authentication and handoff contract. The rebuild documents in `docs/rebuild/` retain the earlier requirements and planning material.

## GitHub Pages

Push reviewed changes to `main` to build and deploy the frontend at [Mecuzi Farm on GitHub Pages](https://framycb-008991.github.io/mecuzi-farm-tcms3/). The workflow publishes the built `dist/` artifact with the Portal entry URL. The Portal launch configuration must use this URL and allow its exact origin. Supabase migrations and Edge Functions are managed separately.

## Farm Supabase setup

The default build is TCMS3 Portal mode. See [TCMS integration](TCMS-INTEGRATION.md) for the gateway and broker contract. The instructions below describe the pre-integration standalone test setup. To use that setup deliberately in an isolated test environment, set `VITE_FARM_MODE=standalone` and set the test Edge Function secret `FARM_ENABLE_LEGACY_LOGIN=true`.

Use a dedicated Farm Supabase project for Auth, migrations, and the `employee-sign-in` Edge Function. In `.env.local`, set the Farm project URL and publishable key from `.env.example`. Apply migrations from this directory to the Farm project and deploy `employee-sign-in`. Disable public signup in hosted Auth settings and keep the Auth password endpoint rate limit enabled. The Edge Function relays that limit and returns generic credential errors.

Provision staff in Farm Auth with a confirmed email alias of `<employee-number>@staff.mecuzi.invalid` and a password through your administrator workflow. Use lowercase letters, digits and hyphens for the alias prefix. Staff enter their employee number and password. The module stores its session under a dedicated browser storage key. Use synthetic accounts during integration testing.

The current scaffold provides a sign-in screen and a signed-in landing view. Business workflow screens, role and record authorization, and account lifecycle features are pending. The included SQL migrations deny direct browser access to the Farm reference tables. Apply synthetic seed data only in development and CI.
