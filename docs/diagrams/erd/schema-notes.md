# IronCoach data model verification

The diagram documents the complete SQLite v9 relational model and summarizes the persistent client data in Flutter. The PDF, PNG, SVG and editable Draw.io file show the same diagram.

## Database source

The diagram was generated from the read-only SQLite catalog. Table and column definitions, primary keys, foreign keys, nullability and uniqueness were cross-checked against the [SQLAlchemy models](../../../backend/app/models.py) and [versioned migrations](../../../backend/app/migrations/__init__.py). The local schema reported revision 9, `quick_check=ok` and no rows in `foreign_key_check`. Schema metadata was read without reading personal records. Values shown are types and constraint names.

| Domain | Physical tables |
|---|---|
| Account and security | `users`, `password_reset_codes`, `password_reset_limits` |
| Training and ATES | `exercises`, `workout_sessions`, `workout_sets`, `training_recommendations` |
| Nutrition, water and ANES | `foods`, `meal_logs`, `water_entries`, `bodyweight_measurements`, `bodyweight_imports`, `nutrition_day_confirmations`, `nutrition_recommendations` |
| Coach and chat | `chat_conversations`, `chat_messages`, `daily_recommendations` |

## Relationship details

- Every workout set references one session and one exercise. The database allows a session to temporarily have zero sets. The create-workout API requires at least one set. [Workout models](../../../backend/app/models.py#L130) · [Request validation](../../../backend/app/schemas.py#L120)
- A food may be shared or owned by one account. A meal entry has exactly one food and one user. Portion nutrients and daily totals are calculated from the food and the entered quantity. [Food ownership](../../../backend/app/routers/foods.py) · [Portion calculation](../../../backend/app/services/nutrition.py)
- A user has at most one password reset code row. The schema declares `ON DELETE CASCADE` for reset codes and chat messages. The password reset limit table uses independent hashed keys for rate-limiting buckets. [Account and chat schema](../../../backend/app/models.py) · [Reset rate limiting](../../../backend/app/services/password_reset.py)
- `bodyweight_imports`, `nutrition_day_confirmations` and `daily_recommendations` have composite primary keys. The confirmation associates an account and a date with a specific revision of the meal evidence. Import receipts are for deduplication by account and source identifier. [Models](../../../backend/app/models.py#L233) · [Weight import API](../../../backend/app/routers/nutrition_history.py#L135) · [Meal evidence](../../../backend/app/services/nutrition_history.py)
- An ATES decision belongs to an authenticated user and references one exercise. A saved chat conversation can optionally reference one saved ATES decision through `chat_conversations.recommendation_id`. An ANES discussion reads an owned `nutrition_recommendations` snapshot at request time and is transient. Its retrieval is an application flow. [ATES save](../../../backend/app/routers/intelligence.py#L130) · [Chat models](../../../backend/app/models.py#L48) · [ANES discussion](../../../backend/app/routers/chat.py#L232)
- Connection-wide SQLite foreign-key enforcement is a separate runtime property from the declared constraints shown here. The SQLAlchemy engine configuration sets `check_same_thread`, and the migration code checks existing relationships. [Engine](../../../backend/app/database.py) · [Migration verification](../../../backend/app/migrations/__init__.py#L151)

## Flutter persistence and derived data

- **Device settings:** app settings, locale, API server override, guest/session flags, walkthrough completion and avatar data. [Settings store](../../../mobile/lib/data/repositories/local_settings_repository.dart) · [Locale](../../../mobile/lib/core/l10n/locale_provider.dart) · [API override](../../../mobile/lib/core/config/api_base_url_provider.dart) · [Tour](../../../mobile/lib/features/home/application/home_tour_provider.dart) · [Avatar](../../../mobile/lib/features/profile/application/profile_avatar_provider.dart)
- **Local work:** active workout draft, weekly plan, favorites and meal templates. Logging a workout or a meal uses the corresponding API. A custom meal template uses or creates a private food record when entered in the diary. [Draft](../../../mobile/lib/data/repositories/local_active_workout_repository.dart) · [Plan](../../../mobile/lib/data/repositories/local_plan_repository.dart) · [Favorites](../../../mobile/lib/data/repositories/local_exercise_favorites_repository.dart) · [Custom meal logging](../../../mobile/lib/features/nutrition/application/custom_meals_providers.dart)
- **History and session storage:** Flutter keeps local bodyweight history, cached server measurements and pending uploads. It supports legacy local chats and server-saved chats. The access token uses Secure Storage on native and SharedPreferences on Web. [Weight synchronization](../../../mobile/lib/features/progress/application/body_weight_provider.dart) · [Legacy chat history](../../../mobile/lib/data/repositories/local_chat_history_repository.dart) · [Chat repositories](../../../mobile/lib/data/repositories/ai_coach_repository.dart) · [Token storage](../../../mobile/lib/core/network/token_storage.dart)
- **Bundled and computed data:** the mobile guest catalog and Arabic fonts are bundled assets or code. Exercise translations are read from a backend sidecar keyed by source ID. Activity, muscle volume, nutrition statistics and exercise progress are computed from the relational records. [Guest catalog](../../../mobile/lib/data/repositories/guest_catalog_data.dart) · [Flutter assets](../../../mobile/pubspec.yaml) · [Exercise translation](../../../backend/app/services/catalog_ar.py) · [Aggregations](../../../backend/app/routers/stats.py) · [Exercise progress](../../../backend/app/routers/workouts.py#L183)
