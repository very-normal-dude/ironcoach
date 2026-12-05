# ANES Stage 6 — Explaining a saved recommendation

Open **Saved nutrition previews** in Nutrition and select **Discuss with AI** on one record. The English and Arabic dialog presents the dated ANES result above the conversational explanation. Each send requires a fresh affirmative checkbox. The app clears the discussion when it closes or the account changes. A deleted or inaccessible record closes the discussion. A quota or provider error leaves the saved result available.

## API for Nour

POST /chat/nutrition/{record_id}?lang=en|ar|auto accepts a question in message, a strict consent boolean and optional history containing up to two ChatTurn objects. Include the bearer token and X-IronCoach-Account. A successful response uses the existing ChatOut reply and is_mock fields. Missing or false consent returns 422. Missing or deleted records and records owned by another user return 404. An account mismatch returns 409. An unconfigured provider returns is_mock with a localized offline message. Configured calls share the existing per-user daily allowance with Coach chat and advice and can return 429, 502 or 504. [OpenAPI](openapi.json)

The discussions are transient. Flutter holds the transcript in memory and sends at most the last question and reply plus the current question. Each question fetches the selected record again. The existing ATES discussions still use POST /chat and its existing conversation contract. Ordinary chat and advice have no access to the ANES context. The integration uses the same provider adapter, with a nutrition-specific prompt and no tools or state-changing capabilities. Provider error logging records only the HTTP status.

## Data sent and retained

The provider receives the historical preview day, preview kind, estimate source, stored initial and available adaptive values, equation RMSE, qualitative uncertainty, applicable macro limits, algorithm versions, rule codes and maintenance evidence dates if present. The context omits record and account IDs, raw eligibility answers, personal identifiers, bodyweight observations, food logs, food balance observations, feedback, and receipts. The question and previous exchange are supplied as text. Any personal or medical details typed by the user into the message may reach the provider. The consent notice asks users to leave them out.

The prompt directs the provider to explain the historical result, use the stored numbers, leave decisions to ANES and ATES, and avoid diagnoses or restrictive prescriptions. A response remains untrusted text that can be wrong or contradict ANES. The app displays it separately. The backend performs no target, profile, history or recommendation writes in this flow.

Local deletion blocks subsequent lookups. A request that had already read the record may finish. Data sent to a provider is subject to that provider and deployment's retention policy. Local deletion cannot retract it. No schema migration, scheduled requests or new dependencies are required. Provider-independent previews, saves, feedback and deletion work when the explanation service is unavailable. Verification uses only fake provider responses.

## Verification

Run the full backend suite with pytest. For mobile, run nutrition_preview_test.dart, nutrition_history_test.dart, bodyweight_history_test.dart and ates_stage6_test.dart. Coverage includes strict consent, ownership, account-header mismatch, deleted records, the exact provider payload, absence of ANES context from general chat and advice, provider offline and failure responses, rate limits, and a contradictory answer that cannot modify account or recommendation data.

Stage 5 was rechecked before publication with 241 backend tests and 14 focused Flutter tests passing. Stage 6 passed all 244 backend tests and all 19 focused Flutter tests. The full Flutter comparison passed 44 tests, skipped one and failed the same 30 named tests as Stage 5. Static analysis reported four inherited findings outside the Stage 6 files. The generated contract retains all 45 prior paths and 68 schemas as-is.
