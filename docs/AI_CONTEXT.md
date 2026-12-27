# IronCoach: Shared Context for AI Assistants (and humans)

> HOW TO USE: paste this whole file into your AI chat at the START of every session.
> At the END of a session, ask your AI: "Update the Decisions log and Status sections of
> this file with what we changed", then commit the updated file. This file is the shared
> memory of the project. Both AIs read the same file, so they stay in sync.

## 1. The project
IronCoach is a mobile app (Flutter) that lets users log strength workouts and meals.
A Python/FastAPI backend stores the data, calculates 1RM (one-rep max), and (later) sends a
compact summary of the user's data to an LLM to produce personalised training and nutrition
advice and a chat assistant. Future idea: rep counting with the camera.

## 2. Team split
- Backend (Python, FastAPI, SQLAlchemy): [NAME]
- Mobile app (Flutter, Dart): [NAME]
- Supervisor: [NAME]

## 3. Hard rules (AIs: follow these)
1. Budget is $0. Suggest only free tools, free tiers, and free/open datasets. Never suggest paid plans.
2. Never commit secrets (.env, API keys). Real keys live only in each developer's local `.env`.
3. The API contract is the source of truth: `docs/openapi.json` (generated from the backend code)
   plus the live docs at http://127.0.0.1:8000/docs. Do NOT invent endpoints or field names.
4. Do NOT rename or remove an API field on your own. If a change is needed, tell your human,
   who coordinates with the other developer. Then update this file and regenerate openapi.json.
5. Mobile and backend developers work in separate folders (`mobile/`, `backend/`) to avoid merge conflicts.
6. Before writing code that touches data, check Section 5 (Glossary) and use those exact names.
7. Adding a new field to a response is safe. Renaming or removing one breaks the other developer.

## 4. Naming conventions
| Thing | Convention | Example |
|---|---|---|
| JSON fields and DB columns | snake_case | `muscle_group`, `weight_kg` |
| Units | always in the field name | `weight_kg`, `height_cm`, `quantity_g`, `protein_g`, `volume_kg` |
| IDs | integers | `"exercise_id": 4` |
| Dates | ISO string `YYYY-MM-DD` | `"2026-10-26"` |
| Date-times | ISO 8601, UTC | `"2026-10-26T14:30:00Z"` |
| Endpoint paths | plural nouns, lowercase | `/workouts`, `/exercises` |
| Errors | JSON `{"detail": "message"}` | 401, 404, 409, 422 |
| Dart classes | PascalCase, same noun as backend | `Workout`, `WorkoutSet`, `Exercise` |
| Dart fields | camelCase, mapped from snake_case in `fromJson` | `estimated1rmKg` <- `estimated_1rm_kg` |

## 5. Glossary: one name per concept
| Concept | DB table | API name / field | Dart class |
|---|---|---|---|
| User | users | `/auth/me`, `user` | `User` |
| Display name | users.display_name | `display_name` | `User.displayName` (`String?`) |
| Exercise (876 in library) | exercises | `/exercises`, `exercise_id`, `muscle_group`, `equipment`, `level`, `category` | `Exercise` (list) / `ExerciseDetail` |
| Exercise detail extras | exercises | `primary_muscles`, `secondary_muscles`, `instructions`, `image_urls`, `thumbnail_url` | `ExerciseDetail` |
| Workout (one gym session) | workout_sessions | `/workouts`, `workout` | `Workout` |
| Set (one set inside a workout) | workout_sets | `sets[]`, `weight_kg`, `reps` | `WorkoutSet` |
| Estimated one-rep max | column on workout_sets | `estimated_1rm_kg` | `estimated1rmKg` |
| Personal record flag | column on workout_sets | `is_pr` | `isPr` |
| Last session (pre-fill) | computed | `/exercises/{id}/last-session` -> `{date, sets[]}` | `LastSession` |
| Activity day (heatmap) | computed | `/stats/activity` -> `{date, workouts, sets, volume_kg}` | `ActivityDay` |
| AI advice | computed | `/advice` -> `{summary, advice, is_mock}` | `AdviceResult` |
| AI chat | request/response | `/chat` -> `{reply, is_mock}`, body `{message, history[{role, content}]}` | `ChatReply`, `ChatTurn` |
| Muscle volume | computed | `/stats/muscle-volume` -> `{muscle_group, sets, volume_kg}` | `MuscleVolume` |
| Food (values per 100 g) | foods | `name`, `name_ar`, `calories`, `protein_g`, `carbs_g`, `fat_g`, `source` | `Food` |
| Meal log entry | meal_logs | `/meals`, `food_id`, `quantity_g`, `meal_type`, `nutrition` (for the amount eaten) | `MealLog` |
| Meal type | meal_logs.meal_type | `breakfast`, `lunch`, `dinner`, `snack` (or null) | `MealType` |
| Day of meals | computed | `/meals?date=` -> `{date, totals, entries[]}` | `DayMeals` |
| Nutrition per day | computed | `/stats/nutrition` -> `{date, calories, protein_g, carbs_g, fat_g, meals}` | `NutritionDay` |
| User goal | users.goal | `goal` (e.g. `build_muscle`) | `goal` |

Muscle names are lowercase strings from the library, e.g. `chest`, `quadriceps`, `lats`, `middle back`.
`muscle_group` = the exercise's first primary muscle.

## 6. Auth
- `POST /auth/register` accepts JSON `{email, password, age, accepted_terms, display_name?}` (password 8 to 64 characters).
- Registration and `GET /auth/me` and `PATCH /auth/me` return nullable `display_name`. Names are trimmed and limited to 100 characters. A PATCH with `null` or a blank name clears it. Omitting the field preserves the stored name.
- `POST /auth/login`: **form-encoded** (not JSON): `username` (the email) and `password`. Returns `{access_token, token_type}`
- All protected routes need header: `Authorization: Bearer <access_token>`
- Android emulator reaches the backend at `http://10.0.2.2:8000` (not localhost).

## 7. Endpoints (v0.4). Full details in docs/openapi.json
| Method | Path | Auth |
|---|---|---|
| POST | /auth/register | no |
| POST | /auth/login | no |
| GET / PATCH | /auth/me | yes |
| GET | /exercises?q=&muscle=&equipment=&limit=&offset= (default limit 50, max 200) | no |
| GET | /exercises/{id} | no |
| GET | /exercises/{id}/last-session | yes |
| GET | /exercises/{id}/progress | yes |
| GET | /tools/1rm?weight_kg=&reps=&formula= | no |
| POST / GET | /workouts | yes |
| DELETE | /workouts/{id} | yes |
| GET | /stats/activity?days=365 | yes |
| GET | /stats/muscle-volume?days=7 | yes |
| GET | /foods?q=&mine=&limit=&offset= (default limit 30, max 100) | yes |
| GET | /foods/{id} | yes |
| POST | /foods | yes |
| POST | /meals | yes |
| GET | /meals?date=YYYY-MM-DD | yes |
| DELETE | /meals/{id} | yes |
| GET | /stats/nutrition?days=7 | yes |
| POST | /advice?lang=en or ar | yes |
| POST | /chat?lang=auto, en or ar | yes |
| GET | /chat/conversations?limit=&offset= | yes |
| GET / PATCH / DELETE | /chat/conversations/{conversation_id} | yes |
| GET | /advice/daily?lang=en or ar | yes |

Rules the app can rely on:
- **PR rule:** `is_pr` is true only when a set's `estimated_1rm_kg` beats the user's previous best for
  that exercise (across all saved history). All sets in the first saved workout for an exercise have
  `is_pr: false`. In later workouts each record-setting set raises the mark for the next set.
- **Reps** must be 1 to 30 (1RM formulas are unreliable above that). `weight_kg` must be > 0.
- **Activity** only returns days that had training. Missing days mean zero.
- **Food values are per 100 g.** A meal entry's `nutrition` is already scaled to `quantity_g`; do not scale it again.
- **Food search** matches every word in any order, in the English or Arabic name. Users can add private foods with `POST /foods`.
  Result order: (1) foods this user logs most often, (2) names that start with the first search word, (3) own/team foods, then USDA Foundation,
  then USDA SR Legacy, (4) whole foods with raw/cooked etc. before processed items, (5) shorter names. With NO search text, `GET /foods`
  returns the user's frequent foods first, so the app can use it as a "my foods" list.
- **Meals:** `quantity_g` must be > 0 and <= 5000. `date` defaults to today. Days without meals are missing from stats.
- **AI coach:** `POST /advice` returns `{summary, advice, is_mock}`; `POST /chat` takes `{message, history[]}` (roles `user` or `assistant`,
  max 1000 characters each, at most 20 turns, the last 10 are used) and returns `{reply, is_mock}` for legacy requests.
  For saved history, pass `save: true` on the first message and `conversation_id` on subsequent messages. See [Coach API](COACH_API.md).
  Send `stream=true` to receive provider text as NDJSON from chat, weekly advice, and consented ANES discussions.
  `is_mock: true` means demo text because no AI provider is configured; the app should show it as a demo, not as advice.
  Errors the app must handle: 429 (daily allowance or provider quota), 502 (provider problem), 504 (provider too slow). `detail` is safe to show to the user.
- **Images** are hosted by the free-exercise-db project; the API returns full `https://` URLs.
- Exercise list returns a SHORT version; call `/exercises/{id}` for instructions and all images.

## 8. Status

- Profile and measurement writes use 25–350 kg, 100–250 cm and ages 18–100 where applicable. Logged sets use (0, 1000] kg and 1–30 reps. Mobile calculators warn above 10 reps.


- Coach chat supports personalized context through an opt-in switch in Settings, off by default and stored locally per account and server. While enabled, Flutter sends consent on every applicable message. The backend reads the authenticated profile, dated bodyweight, recent exercise progress, recorded intake and water, and saved ANES results; the client supplies its selected experience level. Fresh ANES receipts can be attached from the chat calculator with separate consent. ATES and ANES remain authoritative, and historical estimates are dated.

- Signed-in users can change their password from Settings via `POST /auth/change-password`.

- Personal advice posts mode=weekly to /advice. One button requests the weekly plan. After eligible ANES setup and consent, Flutter stores the setup locally per account and server, calculates a fresh estimate from the latest profile and dated weight each time, and sends its signed nutrition_receipt with consent. Users can choose training only or reset their setup in Settings. ATES recomputes up to three exercises using the latest non-rejected targets per exercise (no fallback to older targets on rejection). No automatic history writes. The mobile app uses the complete validated plan.
- The glass tap replaces only tap.wav. Sound triggers and settings stay unchanged.
- Flutter Home prioritizes starting or resuming a session, nutrition and compact expandable coach advice. Shared loading placeholders, empty messages and Arabic numeric input are available.

- Flutter bundles 13 offline audio cues including the 2.4 s cold-start signature. Android and web use the IronCoach dumbbell and leaf mark. Email/password clicks follow both the global sound switch and a separate typing preference. Rest countdown and finish follow the existing rest sound switch.

Registration requires an integer age of 18–100 and explicit accepted_terms=true (both documents, checked on submission without a separate consent log). Older clients must update before registering. PATCH /auth/me rejects clearing age or setting it below 18. ANES estimates remain 19+. Selecting male fixes pregnant_or_lactating to false and changing categories clears the answer. Arabic and English terms and privacy notices are accessible before registration and in Settings.

Flutter's floating bottom navigation expands the selected tab to show its label beside the icon. The five tabs support English and Arabic.

Flutter displays streamed provider text in coach chat and ANES explanations. Weekly plans display after validation.

Android Debug and Release have Internet permission. Flutter stores sessions by API base URL and checks the selected server's session after a server change. The first saved workout for each exercise establishes its PR baseline.

The coach retries a provider HTTP 503 once when the provider gives no retry interval and the request has time remaining. Flutter explains persistent provider unavailability in Arabic or English.

Flutter stores downloaded exercise images in the device cache for the library and detail screens. The web app uses the browser's image loading and caching.

Saved coach conversations and their messages return UTC timestamps in the conversation detail response.

Flutter Settings offers a 1–30 day streak freeze in Arabic and English. Protection starts on the activation date and ends after the selected number of local calendar days. The weekly plan menu still offers PDF export and routine creation from workout history. Settings no longer offers JSON plan backup or restore.

The Activity & Consistency heatmap marks protected days in blue. A workout on a protected day keeps its green intensity and has a blue border.

Stage 8 stabilization evidence and open verification are tracked in the [progress report](STAGE8_PROGRESS.md). Authentication rejects overlong UTF-8 passwords before bcrypt and requires the expiration claim issued by the server.

Stage 8.1 updates legacy Flutter tests for the current onboarding, navigation, and confirmation flows. IBM Plex Sans Arabic loads from local assets. [Flutter stabilization and frontend handoff](STAGE8_1.md)

ANES Stage 7.1 adds a disjoint synthetic holdout, factorial baselines and paired comparisons. The original Stage 7 benchmark remains available. [Revised scientific evaluation](ANES_EVALUATION_V2.md)

ANES Stage 7 evaluates the implementation offline with seeded synthetic scenarios, sensitivity checks and regression tests. [Scientific and technical evaluation](ANES_EVALUATION.md)

ANES Stage 6 adds optional English and Arabic explanations of one selected saved ANES result. Each request requires explicit provider consent. [Stage 6 API and privacy](ANES_STAGE6.md)

ANES Stage 5 supports explicit saves, personal history, accept/reject feedback and deletion in the English and Arabic nutrition screen. [Stage 5 contract and privacy](ANES_STAGE5.md)

ANES Stage 4 adds an optional bilingual macronutrient preview with maintenance source, energy-matched ranges and recorded intake comparisons. [Stage 4 rules and mobile contract](ANES_STAGE4.md)

ANES Stage 3 adds an authenticated, read-only adaptive preview in the existing English and Arabic maintenance dialog. See [Stage 3](ANES_STAGE3.md) for the evidence window, abstentions, evaluation and mobile contract.

- [x] ANES Stage 2 collects dated bodyweight and explicit daily food log completeness. The bilingual UI shows historical coverage. See [Stage 2 data collection](ANES_STAGE2.md).
- [x] ANES Stage 1 adds a read-only adult maintenance preview in the API and in Flutter Nutrition (English and Arabic). See [ANES Stage 1 and Flutter handoff](ANES_STAGE1.md).
- [x] Nutrition includes authenticated water logging, goals, and daily history. See [Water API for Nour](WATER_API.md).
- [x] Backend persists optional account display names across sign-ins.
- [x] Optional server-side coach history and a rules-based home recommendation in Arabic and English.
- Password recovery is available in Flutter and the API. `python scripts/setup_smtp.py` configures a dedicated Gmail sender locally after an SMTP test; each backend needs its own private `.env` configuration. Live inbox delivery must be verified by the developer. See [Password recovery API](PASSWORD_RESET_API.md) for the contract and SMTP setup.
- Arabic exercise catalog rollout is partial. Flutter selects optional Arabic exercise fields, and the food importer populates the existing Arabic name column.
- [x] Versioned SQLite upgrades and backup/restore commands.
- [x] Backend requires a private HS256 signing key at startup.
- [x] Backend: auth, workouts, 1RM, progress, mock advice
- [x] Exercise library (876, free-exercise-db), search/filter, detail
- [x] Last-session pre-fill, PR flag, activity heatmap data, muscle volume
- [x] Foods, meal logging, nutrition stats (code + tests done)
- [x] USDA seed includes 8,061 foods. Arabic sidecars cover all seeded foods and all 876 bundled exercises and their instructions. Flutter selects the catalog language using the application locale.
- [ ] Fill the missing nutrition values in `backend/data/custom_foods.csv`
- [x] Real LLM call in /advice and a /chat endpoint (provider-agnostic, code + 82 tests done)
- [x] Helper commands: `scripts/check_setup.py` (checks the whole setup) and `scripts/check_ai.py` (tests the AI key)
- [x] `scripts/eval_ai.py`: 14 fixed AI questions (advice, chat, safety) with a readable report; to be run once a provider key exists
- [ ] Choose a free provider, get a key, put it in backend/.env, and try it for real
- [x] Flutter records per-set ATES observations and displays saved training recommendations and feedback.
- [x] Coach chat can explain a selected saved ATES decision. Backend fake-provider and Flutter unavailable-state tests cover it.
- [x] Native Pixel 7 emulator journey passed for workout set feedback, saved recommendations, accept and reject, history and the provider-disabled state.
- [ ] Verify a live Gemini response with confirmed zero-cost provider configuration. See [Stage 6 verification](ATES_STAGE6.md).

## 9. Decisions log (newest first; AIs: add a line when something is decided)

- 2026-12-27: Keep password recovery provider-agnostic. Add an optional Gmail SMTP setup helper for local development, testing on STARTTLS before saving credentials in the ignored backend `.env`. No API, database or Flutter changes.

- 2026-12-21: Reject future workout, meal and water writes against server calendar day. Stats cover N days including today. Replay PRs for affected exercises on insertion/deletion by date and ID, excluding warmups and using first working session as baseline. Custom foods use 4/4/9 kcal per gram with tolerance max(10 kcal per 100 g, 25% of estimate), rejecting zero kcal with nonzero macros. Serving conversion accounts for total macro mass.

- 2026-12-21 — Move chat consent to Settings and persist it per server and account. Reset only the optional one-message nutrition attachment between messages and conversations. Replace the weekly nutrition button with first-use setup and automatic fresh estimates on subsequent advice requests. Save eligible setup and recurring consent locally; use the existing receipt and consent API contract. Users can disable or redo setup in Settings, and clearing local account data removes these preferences.

- 2026-12-21 — Keep general chat's existing provider context. Opt-in `POST /chat` fields `share_personal_context`, `experience_level`, and `nutrition_receipt` allow fuller read-only coaching context. Exclude identity, raw screening answers, private food names and individual meal records; send derived results only. Fresh receipts are account-bound and require consent. Flutter resets the per-message opt-in and receipt after sending. No data migration.

- 2026-12-17 — Flutter checks confirmation locally and sends only `current_password` and `new_password`. The API rejects reuse, invalidates reset codes and old tokens, and returns a replacement token for this device.

- 2026-12-17: Weekly mode keeps expert results authoritative. The AI selects priorities from eligible actions. Invalid responses, provider failure or quota exhaustion fall back to local rules. Only derived estimates and ranges can accompany training decisions after consent. No screening answers, raw logs or receipts go to the provider. Legacy requests without a body are unchanged.
- 2026-12-17: Keep detailed coach actions expandable on Home. Normalize Arabic and Persian digits before numeric filters and share UI metrics and higher contrast secondary text.

- 2026-12-17: Draw the supplied brand as Flutter paths. Play the 2.4 s intro at two-thirds of the original tempo once at process startup while auth loads. Skip it for reduced motion and respect the sound preference. Regenerate Android and web icons from mobile/ with `flutter test tool/export_brand.dart` after changing the mark.

- 2026-12-17: Hybrid mobile audio uses one completion cue per workout, with the summary PR result taking priority. Credential clicks use one identical sample for single insertions. No API changes.

- 2026-12-17 — Academic use only, 18+ with Gemini retained. Reject known minors on login and authenticated requests, and require an adult profile for external coaching. Server deletion is requested by email. Clearing local data does not delete server records.

- 2026-12-16 — Use saved freeze dates in all three activity windows and metrics through today. The legend and day details explain the colors. Protection alone never adds active days, workouts, sets or volume.

- 2026-12-16 — Store freeze dates locally per server and account. Only logged workouts increase streaks. A protected Sunday bridges an otherwise empty Monday–Sunday week. Ending a freeze preserves completed protected days. Old weekly allowances supply a duration in days and require activation because they had no start date. Remove clipboard plan backup and restore from Settings while preserving saved plans and PDF export.

- 2026-12-14 — Add opt-in NDJSON streaming for provider replies. Save complete chat exchanges and send the usual JSON result in the final event. Use ordinary JSON for demo replies.

- 2026-12-13 — Show the selected tab's label inside an expanding pill. Show icons for inactive tabs and expose localized names and selection state to screen readers.

- 2026-12-13 — Declare Android Internet permission in the shared manifest. Bind Flutter session storage and API clients to the selected server URL. Legacy tokens lack a server binding, so users sign in again after upgrading. Require saved workout history before setting PR flags for an exercise.

- 2026-12-10 — Retry a transient provider 503 within the existing request timeout budget. Respect the provider's Retry-After response and return the existing 502 error contract for persistent outages.

- 2026-12-10 — Share cached exercise image files by URL across native Flutter screens and size decoded images for their display. Keep the existing exercise URLs and browser image loading.

- 2026-12-10 — Use the same UTC datetime validator for saved chat conversations and messages. Backend tests override local AI provider settings before test collection.

- 2026-12-10 — Put clipboard-based JSON plan backup and restore in Settings. Restore replaces the current local weekly schedule and custom routines using the existing plan format.

- 2026-12-10 — Use the app locale for catalog names and instructions, including the bundled guest catalog. The backend refreshes Arabic names for existing shared USDA rows by source ID on startup, preserving nutrition data, identifiers and meal references.

- 2026-12-06 — Whole-app widget tests advance finite Home transitions while its decorative animations continue. Restart tests unmount the previous app and reuse the preferences whose persistence they verify.

- 2026-12-06 — ANES discussions are transient and use a minimal historical snapshot plus the last exchange. ATES and ANES remain the decision engines. The provider adapter shares the existing quota.

- 2026-12-06 — SQLite v9 stores only selected derived nutrition outputs on explicit save. The client submits a signed account-bound preview receipt. Feedback records a preference and has no target-setting or model-training side effects.

- 2026-12-05 — Macro ranges use screened maintenance energy and explicit current training and goal inputs. Persistent patterns require usable confirmed food logs in each of two weeks. Previewing a range performs no target update.

- 2026-12-05 — Only stable-weight, fully confirmed historical blocks can inform an adaptive maintenance preview. Recompute from the initial equation on each request. The result is never persisted or applied to targets.

- 2026-12-05: SQLite v8 adds bodyweight, import receipts and day confirmations. Flutter imports legacy device weights after confirmation and preserves the existing calculator input. Readiness counts only finished days and explicitly confirmed usable intake. The coach provider summary excludes nutrition, bodyweight, age and profile goal.
- 2026-12-05: ANES 0.1.0 uses the 2023 NASEM adult EER equations with explicit screening and inputs. Dated bodyweight is local to Flutter, and meal logs have no completeness signal. Adaptive estimation awaits both. No schema upgrade.
- 2026-12-05: SQLite v7 adds water entries and an account-wide daily goal. The client sends the selected local calendar date.
- 2026-12-04: SQLite v6 adds nullable `users.display_name`. Dart maps JSON `display_name` to `User.displayName`. The coach excludes account email and display name from its generated context.
- Coach chat storage is opt-in. SQLite v5 adds conversations, messages and per-user UTC-date recommendation snapshots. The daily recommendation uses local rules and never uses an AI provider.
- 2026-12-04: Password recovery uses a six-digit email code and revokes existing account tokens on success. SQLite v4 adds the reset tables and account token version.
- Store bundled Arabic translations by upstream ID and keep English API fields and workout references stable. Coach demo responses use the requested language.
- 2026-12-04: Recorded rules 1.1.1 return review if any set reports pain within the most recent six sessions in the 42-day lookback. Unflagged later sessions do not clear a prior flag within that window. Existing saved decisions keep their original rules and results.
- 2026-12-04: Optional `recommendation_id` on `POST /chat` selects an owned decision. Flutter sends it only when a user opens a saved recommendation discussion and submits a question. Response schema stays the same. The selected snapshot is the provider's context and direct ATES results remain authoritative.
- 2026-12-04: Flutter uses the existing ATES save, history and feedback endpoints from exercise detail. Set feedback stays optional and persists in active workout drafts. Only an explicit recommendation request creates history. Feedback records the user's choice without applying a load change.
- 2026-11-29: SQLite initialization recognizes both released layouts, snapshots existing files before versioning and preserves IDs. See backend/README.md for recovery.
- 2026-11-29: Each backend environment supplies its own SECRET_KEY. Rotating it requires users to sign in again. The Flutter bearer-token contract stays the same.
- 2026-11-29: Added scripts/eval_ai.py so the AI coach can be evaluated (and the safety rules in the prompt actually tested) with a real provider. Its checks are rough keyword checks; a human must read the answers.
- 2026-11-27: Added scripts/check_setup.py and scripts/check_ai.py after repeated setup mistakes (wrong folder, venv not active, .env.txt, stale database). AI client made forgiving: a pasted /chat/completions address works, optional LLM_REASONING_EFFORT, clear error when a thinking model returns nothing.
- 2026-11-27: AI layer built to talk to ANY OpenAI-compatible provider (Gemini, Groq, OpenRouter) via LLM_BASE_URL, LLM_MODEL and LLM_API_KEY in .env, so the provider is not fixed yet. Without them /advice and /chat return demo text (is_mock true). Daily allowance per user (default 20). Chat history is kept by the app, not the server. The model only sees a data summary, never email or name.
- 2026-11-27: Food search ranking changed from "shortest name first" to the order above, because plain `chicken` returned `Fat, chicken` and `Gravy, chicken, dry` first. One-word searches are still broad; two words (`chicken breast`) are precise.
- 2026-11-26: Foods and meals added. Food search matches all words in any order (English or Arabic). USDA seed is built by script from raw CSVs (raw folder git-ignored, seed file committed). Local dishes live in backend/data/custom_foods.csv.
- 2026-10-28: Exercise library bundled as backend/data/free_exercise_db.json and loaded on first start.
- 2026-10-28: Added is_pr, last-session, /stats/activity, /stats/muscle-volume (ideas inspired by openGym; none of its code or images used).
- 2026-10-26: Budget is $0. SQLite for development; PostgreSQL optional later.
- 2026-10-26: Exercise data source = free-exercise-db (Unlicense). Food data = USDA FoodData Central (CC0).
- 2026-10-26: openGym (AGPL v3) is used for ideas only. We do not copy its code or its images.


## ATES v1.0 (training expert system)

POST /intelligence/training/{exercise_id} requires a bearer token. Read-only recommendation; no external AI calls or database changes. Only supported externally loaded strength exercises. Two latest sessions on different dates must have matching load and working-set count. User confirms technique, effort reserve and working-set classification for both sessions. Example JSON request:

```json
{"weight_kg":60,"increment_kg":2.5,"target_min":6,"target_max":10,"working_sets":3,"all_logged_sets_are_working_sets":true,"technique_ok_in_both_sessions":true,"rir_at_least_two_in_both_sessions":true,"pain":false}
```

Response fields: decision (review, insufficient_data, maintain, increase_weight), triggered_rules, reason, current_weight_kg, recommended_weight_kg (nullable), requires_user_approval, source, rule_version. No automatic application. Rules are provisional and require expert validation. Flutter must explicitly collect confirmations rather than default them to true. HTTP 401 for unauthenticated, 404 for unknown exercise, 422 for invalid input or unsupported exercise.


## ATES v1.1 stage 1 (pending verification)
Workout sets accept and return optional `rir` (0–10), `set_type` (`working` or `warmup`), `technique_ok`, and `pain_reported`. Omitted values remain null, including historical records. SQLite schema v2 adds nullable columns and snapshots existing v1 files before upgrade. Existing v1.0 recommendation behavior is unchanged. Flutter should send explicit user observations only, never assume missing feedback. Trend analysis and recommendation storage are later stages.


## ATES v1.1 Stage 2
POST /intelligence/training/{exercise_id}/recorded uses saved metadata, up to six sessions in 42 days, and the same response contract as v1.0. Request: weight_kg, increment_kg, target_min, target_max, working_sets. No manual confirmations. Unknown metadata blocks progression. Trend thresholds are provisional. No automatic changes.

## ATES v1.1 Stage 3 — recommendation history
- SQLite schema v3 adds training_recommendations. Older databases are backed up and upgraded; all workout records are retained.
- POST /intelligence/training/{exercise_id}/recommendations (201) computes and saves a decision using the Stage 2 request. The existing /recorded endpoint remains a preview and does not save anything. Call the save endpoint once per explicit request, not on screen refresh. Repeated POSTs create separate records.
- GET /intelligence/recommendations?exercise_id=&limit=20&before_id= returns only the authenticated user's records, newest first. limit 1–100; before_id is an optional cursor.
- PATCH /intelligence/recommendations/{recommendation_id}/feedback accepts {"feedback":"accepted"} or {"feedback":"rejected"}. First feedback is final; repeated identical feedback is idempotent, conflicting feedback is 409. Unknown or other user's ID returns 404. Feedback is intention, not proof of adherence or training success.
- Each record contains id, exercise_id, request, recommendation (same decision contract including rule_version), created_at (UTC), feedback and feedback_at (nullable). Decisions and parameters are immutable snapshots. No automatic workout changes. No provider calls. No raw session evidence snapshot yet; a decision cannot necessarily be reproduced if workout history later changes.
- Stage 3 tests: authenticated recorded progression, metadata round trip, snapshot, user isolation, feedback, pagination and migration preservation. Regenerate docs/openapi.json after tests.
