# ANES Stage 5 — Personal recommendation history

From Nutrition, request an initial, adaptive or macronutrient preview and tap **Save this preview**. **Saved nutrition previews** opens the signed-in account's history in English or Arabic. Each entry identifies when it was calculated and saved, the source of the energy estimate, its uncertainty and applicable evidence period. Feedback records the user's stated preference at that moment. Adherence and nutritional effectiveness require independent observations.

## API for Nour

All operations require the bearer token. Flutter includes `X-IronCoach-Account` on both preview and history requests so that a request prepared for a previous account cannot act on a new login. Existing preview JSON bodies are unchanged. The three preview endpoints add an optional response header, `X-IronCoach-Nutrition-Preview`, exposed to Flutter web through CORS. [OpenAPI](openapi.json)

| Operation | Contract |
| --- | --- |
| Save | POST `/intelligence/nutrition/recommendations` with `{"receipt":"…"}`. One explicit save stores the actual previewed outputs. Repeating the request during its lifetime returns the same record, including any subsequently recorded feedback. |
| Read | GET the same collection, newest ID first. The default limit is 20, maximum 100. Pass the last visible ID as `before_id` for the next page. GET `/{id}` on the collection reads an individual record. |
| Feedback | PUT `/{id}/feedback` with `{"feedback":"accepted"}` or `{"feedback":"rejected"}`. First choice wins. The same choice is idempotent and preserves its UTC timestamp. A conflicting choice returns 409. |
| Delete | DELETE `/{id}` returns 204. The snapshot and feedback disappear from history and subsequent reads return 404. Save retries with the old receipt cannot recreate the record. |

The server issues a signed, account-bound receipt with a random ID for each eligible preview. It expires after 15 minutes. A new preview may be saved separately even if its numbers match. The client keeps the receipt in dialog memory. Editing inputs clears the result. Unavailable adaptive or macro decisions receive no receipt, even when they contain an eligible initial fallback. Requesting the initial preview explicitly can still save that result. A successful macro preview based on the initial equation records that source. An expired receipt requires a fresh preview. An unavailable server, empty history, pending request or failed action is handled in the dialog.

As in ATES, the recommendation and its version are immutable through the API. Feedback is separate from the decision, and the collection uses owner-scoped cursor pagination. Nutrition has its own table and routes. A per-account database write lock and unique receipt constraint protect concurrent retries. Accepting a record changes only its feedback and timestamp. The implementation uses the installed local libraries and has no provider dependency.

## Snapshot and privacy

Records include initial kcal/day and equation RMSE, adaptive kcal/day when issued, selected source, uncertainty, applicable macro ranges and energy-matched example grams, rule codes, algorithm versions, evidence dates, and UTC preview/save times. The API returns historical values without recalculating from edited meals, weights or newer algorithm versions. Raw screening answers, raw measurements, meals, reported daily nutrient totals and the login token are excluded from the snapshot. Preview generation alone writes no history.

Derived energy ranges and rule codes are still personal data. Someone with access to the database or backups can read them and may infer training or dietary context. The short-lived receipt is signed, readable and requires the authenticated owner to save. Keep receipt headers and request bodies out of proxy and analytics logs. The application adds no new at-rest encryption. Deletion clears the snapshot and feedback in the live database. Until receipt expiry, account-linked IDs and timestamps prevent a retry from recreating it. Expired deletion markers are purged at the next successful save or delete for that account and may otherwise remain. Backups and underlying SQLite pages follow their own retention lifecycle.

## Migration and recovery

Version 9 adds one indexed nutrition recommendation table. On a recognized v8 database, startup takes a SQLite backup named `<database>.pre-v9-<UTC timestamp>.db` and runs the upgrade in a transaction. The schema and foreign keys are checked before the version stamp is committed. A failure rolls back the live database and keeps the backup. For recovery after a completed upgrade, stop writes and restore the matching pre-upgrade backup with the repository's existing recovery process. Restoring a backup returns data to its snapshot time. [Backend backup and recovery](../backend/README.md)

## Verification

Run the full backend suite from `backend` with `python -m pytest -q`. Run the nutrition preview, history and bodyweight Flutter tests from `mobile`. Tests exercise both languages, initial/macro/adaptive saves, duplicate and concurrent saves, account isolation, stale evidence, first-choice feedback, deletion and replay, populated v8 preservation and failure rollback. The Flutter tests use an in-memory API transport. Backend integration tests use synthetic records and temporary databases.

The full backend run passed 241 tests with one upstream TestClient deprecation warning. The three focused Flutter files passed 14 tests. The full Flutter run passed 42, skipped one and failed the same 30 named tests as Stage 4. Static analysis reported the four existing findings outside the Stage 5 files. OpenAPI regeneration preserved all 64 previous schemas and the request and response bodies of all 42 previous paths.
