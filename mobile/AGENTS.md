# IronCoach Mobile: Agent & Architecture Guide

## Scope & Boundaries
- All mobile work lives strictly inside `mobile/`.
- **NEVER** create, edit, rename, or delete any file inside `../backend/`, `../docs/`, or the root `../AGENTS.md`.
- `../docs/openapi.json` is the single source of truth for API paths, query parameters, request bodies, and response shapes. `../docs/AI_CONTEXT.md` and `../docs/API_EXAMPLES.md` document shared conventions and examples.
- **NEVER** invent endpoints, query parameters, or JSON field names.
- Budget is **$0**: use only free, open-source packages from pub.dev. Never put secrets or API keys in code.

## Technical Stack
- **Framework**: Flutter 3.x / Dart (`sdk: ^3.11.0`)
- **State Management**: `flutter_riverpod`
- **Networking**: `dio` (with Bearer token interceptor and typed `ApiException`)
- **Routing**: `go_router`
- **Charts**: `fl_chart`
- **Local Storage**: `shared_preferences` (preferences, locale, web token storage, local AI chat history) & `flutter_secure_storage` (native secure token storage)
- **Typography & i18n**: `google_fonts` (`IBM Plex Sans Arabic`), `flutter_localizations`, `intl`

## API & Data Conventions
- JSON fields are `snake_case` with units in names (`weight_kg`, `height_cm`, `quantity_g`, `protein_g`, `volume_kg`, `estimated_1rm_kg`).
- Dart model fields are `camelCase` mapped from `snake_case` in `fromJson` / `toJson`.
- Dates use `YYYY-MM-DD` strings; timestamps use ISO 8601 UTC.
- **Auth Login**: `POST /auth/login` MUST send `application/x-www-form-urlencoded` body with `username` (the user's email) and `password` — NEVER JSON.
- **Foods & Meals**: Food values are per 100 g. Meal `nutrition` is already scaled to `quantity_g` by the backend — NEVER re-scale meal `nutrition` on the client.
- **AI Coach (`/advice`, `/chat`)**:
  - Always pass the active locale (`ar` or `en`) as `lang` query parameter.
  - Chat history is stored locally on the device (up to 20 turns sent in `history`, max 1000 chars per message).
  - Clearly flag responses with `is_mock: true` as **Demo text**, never as real AI advice.
- **Errors**: All API errors use `{"detail": ...}`. Handle `401`, `404`, `409`, `422`, `429`, `502`, and `504` gracefully.

## Visual Identity (Mandatory)
- **Brand**: IRON COACH — powerful, modern, athletic, minimal, uncluttered dark fitness aesthetic.
- **Strict Color Palette**:
  - Primary Accent (Kiwi Lime): `#C7FF35` (strategic use ONLY: primary buttons, highlights, active indicators, progress bars — NEVER as a dominant background)
  - Main Background (Near Black): `#080A07`
  - Surface / Cards (Charcoal): `#191D19`
  - Primary Text (Off White): `#F5F7F0`
  - Secondary Text (Gray): `#777E75`
  - Optional Secondary Accent (Electric Blue): `#4D8DFF`
  - Error Only (Red): `#FF4545`
- **FORBIDDEN**: Do NOT use orange (`#FF5722` or any orange shade) anywhere in the interface.
- **UI Style**: Rounded cards with subtle borders/depth, crisp contrast, smooth animations. No cartoon illustrations, no childish graphics, no excessive gradients, no visual clutter.

## Bilingual Experience (Arabic + English)
- Support BOTH `Locale('ar')` (RTL, default) and `Locale('en')` (LTR) with instant in-app switching persisted via `shared_preferences`.
- Typography: `IBM Plex Sans Arabic` via `google_fonts`.
- Catalog exercise names and instructions follow the app locale. Render Arabic translations RTL and English source text LTR, including English fallback from an older server.
- UI labels, muscle groups, equipment, levels, meal types, and API error messages are translated in both Arabic and English.
- Foods display `nameAr` (falling back to `name`) in Arabic mode, and `name` in English mode.

## Planned Navigation Structure
- Home + 4 main sections:
  1. Workouts / التمارين
  2. Nutrition / التغذية
  3. Progress / التقدم
  4. AI Coach / المدرب الذكي
- Plus Profile / Settings.

## Verification
Run from `mobile/`:
- `flutter pub get`
- `flutter analyze`
- `flutter test`
