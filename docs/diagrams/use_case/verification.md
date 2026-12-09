# IronCoach use-case diagram verification

The diagram models the combined Flutter application and FastAPI backend at repository revision `df54ce1`. Its scope is the principal user journeys. The Email service and LLM provider sit outside the system boundary.

## Actors and associations

| Actor | Connected use cases and repository evidence |
|---|---|
| App user | Abstract role for exercise browsing, food browsing, the 1RM calculator and shared settings. Visitors in Guest Mode can use the bundled catalog or the public exercise routes. Both guests and signed-in users can open Settings and adjust local preferences. [Guest data](../../../mobile/lib/data/repositories/guest_catalog_data.dart) · [Routing](../../../mobile/lib/core/router/app_router.dart) · [Settings controls](../../../mobile/lib/features/settings/presentation/settings_screen.dart) |
| Visitor | Specializes App user. The signed-out entry flow supports registration, sign-in and password recovery. A visitor browsing as a guest can exit Guest Mode to use this flow. [Welcome](../../../mobile/lib/features/auth/presentation/welcome_screen.dart) · [Guest gate](../../../mobile/lib/core/widgets/guest_auth_gate.dart) · [Auth state](../../../mobile/lib/features/auth/application/auth_provider.dart) |
| Registered user | Specializes App user. In the authenticated role, uses profile, personal training and nutrition, progress, saved recommendations, coaching and the account controls in Settings. [Router guards](../../../mobile/lib/core/router/app_router.dart) · [API identity dependency](../../../backend/app/deps.py) · [Account controls](../../../mobile/lib/features/settings/presentation/settings_screen.dart#L814) |
| Email service | Participates in requesting or resending a password reset code for a qualifying account when SMTP is configured. [Reset routes](../../../backend/app/routers/auth.py) · [SMTP delivery](../../../backend/app/services/reset_mail.py) |
| LLM provider | Participates in weekly advice and the shared **Provide a coach reply** case when configured. The daily recommendation and the ATES and ANES calculations use internal rules. [Provider](../../../backend/app/services/llm.py) · [Advice](../../../backend/app/routers/advice.py) · [Chat](../../../backend/app/routers/chat.py) |

## Use cases

| Use case | Implementation evidence |
|---|---|
| Browse exercise catalog | [Workout catalog provider](../../../mobile/lib/features/workouts/application/workouts_providers.dart) · [Public exercise routes](../../../backend/app/routers/workouts.py) |
| Browse food catalog | [Food browser provider and Guest Mode branch](../../../mobile/lib/features/nutrition/application/nutrition_providers.dart) · [Authenticated catalog](../../../backend/app/routers/foods.py) |
| Estimate one-rep max (1RM) | [Calculator screen](../../../mobile/lib/features/workouts/presentation/one_rm_calculator_tab.dart) · [Equations](../../../backend/app/services/one_rm.py) |
| Manage app settings | [Settings route](../../../mobile/lib/core/router/app_router.dart#L167) · [Settings screen](../../../mobile/lib/features/settings/presentation/settings_screen.dart) |
| Change app language | [Arabic and English controls](../../../mobile/lib/features/settings/presentation/settings_screen.dart#L321) · [Persisted locale](../../../mobile/lib/core/l10n/locale_provider.dart) |
| Adjust workout and display preferences | [Settings controls](../../../mobile/lib/features/settings/presentation/settings_screen.dart#L359) · [Settings state](../../../mobile/lib/features/settings/application/settings_provider.dart) · [SharedPreferences persistence](../../../mobile/lib/data/repositories/local_settings_repository.dart). Covers exercise display mode, experience level, sound effects, weight precision and increments, rest timer cues and Streak Freeze. |
| Replay the app tour | [Replay action](../../../mobile/lib/features/settings/presentation/settings_screen.dart#L107) · [Tour state](../../../mobile/lib/features/home/application/home_tour_provider.dart) |
| Create an account | [Registration screen](../../../mobile/lib/features/auth/presentation/register_screen.dart) · [`POST /auth/register`](../../../backend/app/routers/auth.py) |
| Sign in | [Login screen](../../../mobile/lib/features/auth/presentation/login_screen.dart) · [`POST /auth/login`](../../../backend/app/routers/auth.py) |
| Request a password reset code | [Reset sheet](../../../mobile/lib/features/auth/presentation/password_reset_sheet.dart) · [Reset request route](../../../backend/app/routers/auth.py) |
| Reset password with a code | [Reset sheet](../../../mobile/lib/features/auth/presentation/password_reset_sheet.dart) · [Code confirmation and session revocation](../../../backend/app/services/password_reset.py) |
| Set up or update profile | [Onboarding and editing actions](../../../mobile/lib/features/auth/application/auth_provider.dart) · [`PATCH /auth/me`](../../../backend/app/routers/auth.py) |
| Plan weekly workouts | [Weekly plan tab](../../../mobile/lib/features/workouts/presentation/weekly_plan_tab.dart) · [Local storage](../../../mobile/lib/data/repositories/local_plan_repository.dart) |
| Log a workout | [Workout logger](../../../mobile/lib/features/workouts/presentation/log_workout_screen.dart) · [`POST /workouts`](../../../backend/app/routers/workouts.py) |
| Record sets, loads and reps | [Required set payload](../../../backend/app/schemas.py) · [Workout logger](../../../mobile/lib/features/workouts/presentation/log_workout_screen.dart) |
| Record optional set feedback | [Set feedback dialog](../../../mobile/lib/features/workouts/presentation/ates_set_feedback_dialog.dart) · [Nullable set fields](../../../backend/app/schemas.py) |
| Track training and body progress | [Progress screen](../../../mobile/lib/features/progress/presentation/progress_screen.dart) · [Activity statistics](../../../backend/app/routers/stats.py) · [Bodyweight history](../../../backend/app/routers/nutrition_history.py) |
| Log a meal | [Meal logger](../../../mobile/lib/features/nutrition/presentation/log_meal_screen.dart) · [`POST /meals`](../../../backend/app/routers/meals.py) |
| Calculate portion nutrients | [Portion calculation](../../../backend/app/services/nutrition.py) · [Meal response conversion](../../../backend/app/routers/meals.py) |
| Track water intake | [Water card](../../../mobile/lib/features/nutrition/presentation/water_card.dart) · [Water routes](../../../backend/app/routers/water.py) |
| Get and save an ATES decision | [Get and save action](../../../mobile/lib/features/workouts/presentation/ates_recommendations_screen.dart) · [Save route](../../../backend/app/routers/intelligence.py) |
| Evaluate recorded ATES evidence | [Recorded progression route and its call from save](../../../backend/app/routers/intelligence.py) · [Trend rules](../../../backend/app/services/intelligence/trends.py) |
| Review saved ATES decisions | [Training recommendation history UI](../../../mobile/lib/features/workouts/presentation/ates_recommendations_screen.dart) · [History and feedback API](../../../backend/app/routers/intelligence.py) |
| Ask AI to explain an ATES decision | [Saved decision discussion](../../../mobile/lib/features/workouts/presentation/ates_recommendations_screen.dart) · [Owned ATES context in chat](../../../backend/app/routers/chat.py) |
| Preview ANES nutrition estimates | [Nutrition preview dialog](../../../mobile/lib/features/nutrition/presentation/nutrition_preview_dialog.dart) · [Initial, adaptive and macronutrient routes](../../../backend/app/routers/nutrition_intelligence.py) |
| Save an eligible ANES preview | [Conditional save control](../../../mobile/lib/features/nutrition/presentation/nutrition_preview_dialog.dart) · [Signed receipt](../../../backend/app/services/intelligence/nutrition_snapshot.py) · [Save route](../../../backend/app/routers/nutrition_recommendations.py) |
| Review saved ANES results | [Saved nutrition dialog](../../../mobile/lib/features/nutrition/presentation/saved_nutrition_dialog.dart) · [Owned records API](../../../backend/app/routers/nutrition_recommendations.py) |
| Ask AI to explain an ANES result | [Consent dialog](../../../mobile/lib/features/nutrition/presentation/nutrition_discussion_dialog.dart) · [Consent and ownership checks](../../../backend/app/routers/chat.py) |
| Get weekly coaching advice | [Coach UI and repository](../../../mobile/lib/data/repositories/ai_coach_repository.dart) · [`POST /advice`](../../../backend/app/routers/advice.py) |
| Chat with the AI coach | [Coach chat screen](../../../mobile/lib/features/coach/presentation/coach_screen.dart) · [`POST /chat`](../../../backend/app/routers/chat.py). Sending a turn is the scope shown here. The prior audit reproduced an error when parsing saved conversation messages. [Affected response model](../../../backend/app/schemas.py) |
| Provide a coach reply | Both chat routes return an AI-generated reply through the provider adapter when configured, or a marked demo reply otherwise. Each caller supplies its own context. [Chat routes and shared provider adapter](../../../backend/app/routers/chat.py) |
| View daily recommendation | [Home dashboard](../../../mobile/lib/features/home/presentation/home_screen.dart) · [`GET /advice/daily`](../../../backend/app/routers/advice.py) |
| Sign out or switch account | [Signed-in account controls](../../../mobile/lib/features/settings/presentation/settings_screen.dart#L814) · [Session cleanup](../../../mobile/lib/features/auth/application/auth_provider.dart#L298). Sign-out returns to Welcome. Switching accounts opens sign-in. |
| Clear local account data | The action signs out and clears selected on-device data. The server retains the account and its records. [Confirmation and cleanup call](../../../mobile/lib/features/settings/presentation/settings_screen.dart#L217) · [Local session and data cleanup](../../../mobile/lib/features/auth/application/auth_provider.dart#L313) |

## Coach reply context

| Conversation entry point | Data used for the reply |
|---|---|
| General coach chat | The question, up to 10 earlier messages, and an allowlisted summary of recent training, including workout count, sets per muscle group and best estimated 1RM. [Chat history and prompt selection](../../../backend/app/routers/chat.py) · [Training summary and allowlist](../../../backend/app/services/coach.py) |
| ATES explanation | The API loads the owned `training_recommendations` row selected by `recommendation_id`. The prompt uses the exercise name, decision date and stored decision, including rules, reason and weights. [ATES context](../../../backend/app/routers/chat.py) · [Stored record](../../../backend/app/models.py) |
| ANES explanation | With explicit consent, the API loads the owned `nutrition_recommendations` row selected by `record_id`. The prompt uses selected derived values, rule versions, uncertainty and applicable ranges, with at most two prior messages. [Ownership and retrieval](../../../backend/app/routers/nutrition_recommendations.py) · [Prompt fields](../../../backend/app/services/intelligence/nutrition_explanation.py) · [Consent and history](../../../backend/app/routers/chat.py) |

## Dependency directions

| Relationship | Source → target | Evidence and condition |
|---|---|---|
| «include» | Log a workout → Record sets, loads and reps | A successful workout submission requires at least one set with weight and repetitions. |
| «include» | Log a meal → Calculate portion nutrients | The response calculates nutrients for the logged quantity on every successful submission. |
| «include» | Get and save an ATES decision → Evaluate recorded ATES evidence | The save route calls recorded progression before persisting its result. |
| «include» | Chat with the AI coach → Provide a coach reply | A successful chat turn returns a generated or demo reply. |
| «include» | Ask AI to explain an ATES decision → Provide a coach reply | The selected saved decision supplies the context for the reply. |
| «include» | Ask AI to explain an ANES result → Provide a coach reply | After consent and ownership checks, the saved nutrition snapshot supplies the context for the reply. |
| «extend» | Change app language → Manage app settings | The user optionally selects Arabic or English. |
| «extend» | Adjust workout and display preferences → Manage app settings | The user optionally changes local training, display or feedback preferences. |
| «extend» | Replay the app tour → Manage app settings | The user optionally reopens the tour from Settings. |
| «extend» | Record optional set feedback → Log a workout | The user can open the feedback control and supply nullable per-set observations. |
| «extend» | Ask AI to explain an ATES decision → Review saved ATES decisions | The user can request a discussion from an owned saved result. |
| «extend» | Save an eligible ANES preview → Preview ANES nutrition estimates | The user explicitly saves a preview when the server issued an eligible receipt and it is still valid. |
| «extend» | Ask AI to explain an ANES result → Review saved ANES results | The user selects an owned result and explicitly consents before sending a question. |

The Draw.io file contains editable shapes and attached connectors. Its node labels, positions, connector routes and dependency directions were checked against the SVG. The PNG and single-page vector PDF were exported from that SVG, then opened as rendered images to check labels, boundaries, and arrowheads.
