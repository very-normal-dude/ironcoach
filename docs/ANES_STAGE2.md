# ANES Stage 2 — Nutrition data collection

Stage 2 adds an authenticated history layer and a read-only coverage check. It uses the project database and requires no provider or paid service. The Stage 1 maintenance preview remains separate. Bodyweight synchronization, logging, editing, and completeness do not change a calorie target. The pre-existing Flutter calculator continues to use the user's profile or the preserved pre-upgrade local calculator input. Editing profile weight remains an explicit way to change that input.

## Bodyweight history

- GET /bodyweights lists the account's measurements in date and ID order. POST /bodyweights adds a dated weight in kilograms. GET, PUT, and DELETE /bodyweights/{measurement_id} read, replace, and remove an owned measurement. Identical date/weight pairs converge to one row, and distinct same-day readings remain separate. Editing a row into an existing identical pair returns 409. The profile weight and workout loads are separate.
- POST /bodyweights/import accepts at most 180 entries, each with a stable source_id, date, and weight_kg. It returns acknowledged IDs after the transaction commits. Import receipts are scoped to the account and remain after deletion, so an acknowledged retry cannot resurrect a deleted weight. Receipts store the source ID only. The optional X-IronCoach-Account header rejects writes or reads if the token belongs to a different account. Flutter uses this guard and binds pending records and cached history to the server and account.
- Progress → Body loads server history, offers **Sync weight history** for email-scoped legacy data, and supports editing and deleting synced measurements. The app preserves offline captures in a durable upload queue. It clears an imported local entry only after acknowledgment and a successful server history read. Malformed or unattributed legacy records stay local. The old email-only storage format cannot establish which server originally owned a record, so legacy uploads require explicit user confirmation. Offline history reflects the last successful refresh. Server edits and deletes need a connection.

## Daily food log completeness

GET /meals?date=YYYY-MM-DD includes completeness and meal_revision while retaining the legacy totals and entries. Those totals describe logged entries. Empty legacy totals are a display convention. In Nutrition, a user can mark a reviewed day incomplete, reset it to unknown, or explicitly confirm all food and caloric drinks were logged for a finished day with meal entries.

PUT /nutrition/days/{day}/completeness accepts status (complete, incomplete, or unknown), the device's current local calendar date as today, and the meal_revision from the displayed day. The server bounds today against UTC to accommodate time zones and rejects a stale revision with 409. Adding, replacing or deleting a meal clears a complete confirmation in the same transaction. Moving a meal clears confirmations on both dates. Incomplete remains an explicit declaration until changed. A revision mismatch also excludes stale confirmations if nutrient data changed outside the meal API. The user can reconfirm after reviewing the updated log.

## History coverage

GET /nutrition/readiness?today=YYYY-MM-DD describes the 28 finished local calendar days ending yesterday. It reports distinct weight dates, weight span, weekly counts, and separate complete, incomplete, unknown, and usable intake day counts. Unknown includes days with meal entries but no current confirmation. Only confirmed days with finite positive logged energy count as usable evidence. Missing records are never intake evidence.

The provisional gate requires at least three distinct weight dates and six usable intake days in each seven-day block, weekend coverage, and a weight observation span of at least 21 days. data_ready and rule_codes describe the amount and distribution of evidence. A confirmation is self-reported, so coverage cannot establish intake accuracy, eligibility, or whether the history is representative. This stage makes no adaptive estimate, trend adjustment, or target update.

The provider request uses an allowlist of training fields. Legacy in-app advice summary fields remain available to the authenticated app. User-authored chat continues to be sent through the existing coach provider workflow when configured.

## Migration and rollback

SQLite v8 adds three tables without rewriting user, meal, water, or workout rows. The migration detects a recognized v7 file, takes a consistent sibling pre-v8 backup, and commits schema changes and the version together. Follow the [backend backup and restore guide](../backend/README.md) to roll back. Restoring a pre-upgrade backup restores data as of that snapshot. PostgreSQL uses the existing additive metadata initialization path.

The generated API contract is [OpenAPI](openapi.json).

## Verification

- Backend suite: 204 passed. This includes v7 data preservation, failed-upgrade rollback, concurrent meal writes and confirmation, account isolation, idempotent imports and readiness gates.
- Flutter Stage 1 baseline at 6b82221: 30 passed, 1 skipped, 30 failed. Stage 2: 36 passed, 1 skipped, the same 30 failed. All six added tests passed. The full analyzer reported the same four pre-existing diagnostics.
- The 30 inherited failures included 28 pumpAndSettle timeouts and two expectations for missing onboarding or tour controls. In a separate temporary Stage 1 experiment, disabling repeating home/robot animations let the guest welcome test pass and exposed duplicate navigation GlobalKeys in the food-search test. The diagnostic edits were confined to the temporary copy.

## Changed files

- Backend API and services — app/main.py, app/routers/nutrition_history.py, app/routers/meals.py, app/schemas.py, app/services/nutrition_history.py, app/services/coach.py, app/prompts/coach_system.txt.
- Persistence — app/models.py, app/migrations/__init__.py, app/migrations/v8.sql.
- Backend verification — tests/test_migrations.py, tests/test_nutrition_history.py.
- Flutter data and networking — lib/core/network/api_client.dart, lib/data/models/nutrition.dart, lib/data/repositories/bodyweight_repository.dart, lib/data/repositories/local_body_weight_repository.dart, lib/data/repositories/nutrition_history_repository.dart.
- Flutter screens and state — lib/core/l10n/nutrition_history_strings.dart, lib/features/auth/application/auth_provider.dart, lib/features/home/application/home_dashboard_provider.dart, lib/features/home/presentation/home_screen.dart, lib/features/nutrition/presentation/nutrition_history_card.dart, lib/features/nutrition/presentation/nutrition_screen.dart, lib/features/progress/application/body_weight_provider.dart, lib/features/progress/application/progress_providers.dart, lib/features/progress/presentation/progress_body_tab.dart.
- Flutter verification — test/bodyweight_history_test.dart, test/nutrition_history_test.dart.
- Documentation — backend/README.md, docs/AI_CONTEXT.md, docs/ANES_STAGE1.md, docs/ANES_STAGE2.md, docs/openapi.json.
