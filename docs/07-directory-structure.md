# 07 · Repository structure

One repository for the whole product. ✅ = exists now (M01-A, M01-B); ⏳ = planned, with its
milestone.

```
.
├── AGENTS.md                      ✅ rules for everyone changing the code, people and AI agents
├── CLAUDE.md                      ✅ imports AGENTS.md
├── README.md                      ✅ what this is, status, how to run
├── .github/
│   ├── workflows/ci.yml           ✅ backend checks; PostgreSQL 17 tests; Flutter, Android, iOS
│   └── dependabot.yml             ✅ weekly update proposals
├── .claude/launch.json            ✅ local run configurations
├── .editorconfig  .gitattributes  .gitignore  .nvmrc (Node 24)
│
├── docs/                          ✅ planning and reference documents (start at docs/README.md)
│   ├── 00-plan-review.md … 08-milestones.md
│   └── milestone-briefs/          ✅ implementation checklists, written when a milestone starts
│
├── contracts/
│   └── openapi.json               ✅ generated API contract (never edit by hand)
│
├── database/
│   ├── migrations/NNNN_*.sql      ✅ schema, rules and access catalogue (SQL-first)
│   └── seed/
│       ├── reference/             ✅ clinic reference data, every environment
│       └── dev/                   ✅ synthetic demonstration data, never production
│
├── backend/                       ✅ NestJS API (TypeScript)
│   ├── src/
│   │   ├── main.ts  app.module.ts  configure-app.ts  openapi.ts
│   │   ├── cli/                   db-migrate, db-seed, export-openapi
│   │   ├── core/                  auth, config, database, errors, http, logging
│   │   ├── modules/health/        ✅; other domain modules ⏳ M02–M08 (02-architecture.md §4.1)
│   │   └── worker/                ⏳ M05 background jobs (pg-boss)
│   ├── test/
│   │   ├── database/              ✅ rule tests per migration area
│   │   ├── e2e/                   ✅ HTTP tests through the real Nest application
│   │   └── helpers/               ✅ test database, fixtures (ids of the synthetic seed)
│   ├── .env.example               ✅ copy to .env (ignored)
│   └── package.json, tsconfig*.json, vitest.config.mts, eslint.config.mjs, nest-cli.json
│
├── apps/
│   └── cimhans_care/              ✅ Flutter app (Android, iOS, web)
│       ├── lib/
│       │   ├── main.dart  app.dart
│       │   ├── core/              ✅ api/, branding/, config/, design_system/, routing/, session/
│       │   ├── features/          ✅ auth/ (welcome), shells/, shared/, dev/ (gallery, diagnostics);
│       │   │                         parent/, therapist/, admin/ ⏳ M03–M08
│       │   └── l10n/              ✅ app_en.arb; generated/ (committed, checked in CI)
│       ├── config/                ✅ dev.json, staging.json, prod.json (no secrets)
│       ├── assets/fonts/          ✅ Noto Sans, Telugu, Devanagari (with their OFL licences)
│       ├── assets/branding/       official logo files copied from /assets/branding (⏳ D1)
│       ├── android/ ios/ web/     ✅ platform projects (Android flavors; iOS flavors ⏳ need Xcode)
│       ├── test/                  ✅ unit, widget, accessibility and rule tests;
│       │   └── golden/            ✅ golden images (goldens/) and their font set-up
│       └── tool/                  ✅ check_branding.dart, build_release.*, generate_api_client.*
│
├── packages/
│   └── cimhans_api/               ✅ Dart client generated from contracts/openapi.json
│
├── assets/
│   └── branding/                  ✅ README with the official-logo rules; logo files ⏳ D1
│
├── infrastructure/
│   ├── local/compose.yaml         ✅ PostgreSQL 17 for local work (password from an ignored .env)
│   └── gcp/                       ⏳ M10 infrastructure as code (proposed: Terraform)
│
└── prototypes/
    └── patient-pwa-v0/            archived first prototype; not part of the product
```

## Rules

- **Generated code is never edited by hand:** `contracts/openapi.json` (backend export) and
  `packages/cimhans_api` (generated from the contract). Change the source and regenerate.
- **SQL lives only in `database/`.** Backend code does not create or alter tables.
- **No real data anywhere in the repository**, including tests, fixtures, screenshots and
  documents. Synthetic data uses `Sample …` names and `@example.com` addresses.
- **No secrets in the repository.** `.env` files are ignored; `.env.example` files contain only
  placeholders and safe local defaults.
- **Feature code goes in the feature's folder** (`backend/src/modules/<domain>/`,
  `apps/cimhans_care/lib/features/<role>/<feature>/`); shared code moves to `core/` only when a
  second feature needs it.
- **Tests sit next to what they test:** unit tests as `*.spec.ts` beside the source file; database
  rule tests in `backend/test/database/`; HTTP tests in `backend/test/e2e/`. Flutter tests mirror
  `lib/` under `apps/cimhans_care/test/` (Dart's convention); golden tests live in `test/golden/`.
