# Stage 8.1 — Flutter test stabilization

Baseline commit `40b67b913191be2eedcb1867ecb68f73b958c203`. The complete Flutter test run reproduced **44 passed, 30 failed, and one pre-existing skip**. It used Flutter 3.41.4 and the installed packages. The live HTTP test is opt-in and was skipped in this run.

## Root causes and corrections

- **Animation and test timing.** Home's coach centerpiece and avatar continuously request frames. Legacy whole-app tests waited for the entire widget tree to stop animating. The shared test helper pumps finite transition frames when the centerpiece's ticker is active and otherwise waits for scheduled frames to finish. Screen and behavior assertions still determine success.
- **Outdated onboarding and tour expectations.** The current flow has four steps, includes training experience, and persists the display name in the profile PATCH. The tour starts at a welcome card before its five feature steps. The tests now exercise these steps, including the welcome on replay.
- **Restart handling.** Several tests mounted a new app and provider scope in the same frame as the previous router. Both briefly shared the root navigator key. The test restart now explicitly unmounts the old tree. The guest restart reuses the saved preference instead of reseeding the guest flag.
- **Current routes, dialogs, and layouts.** Tests reveal scrollable sections before interacting, use stable control identifiers when available, select the Lifts and History tabs explicitly, and respond to the current workout summary and confirmation dialogs. Empty Home nutrition assertions check the empty state and target. The tests still verify totals and remaining calories after logging.
- **Avatar engine work and fixture.** A valid PNG replaces the invalid fixture. The test lets the engine decode the preview and capture the crop, confirms the crop and removal dialogs, and verifies that the saved output decodes to the expected crop size. The test uses a bounded wait for this specific engine work.
- **Offline font assets.** Running the avatar test across the engine event loop exposed Google Fonts asset lookup failures. The app now bundles the Regular, Medium, SemiBold, and Bold IBM Plex Sans Arabic variants it already requests. The SHA-256 values match the installed Google Fonts package. The assets include the upstream SIL Open Font License. [Google Fonts source](https://github.com/google/fonts/tree/main/ofl/ibmplexsansarabic)
- **Dependency resolution.** Flutter 3.41.4 resolves its test dependencies to `matcher` 0.12.19 and `test_api` 0.7.10. The tracked lockfile had the previous versions while the local package configuration already used the newer ones. Offline resolution in a disposable copy changed only these two packages. The lockfile now records the versions used by the tests.
- **Static analysis.** Two unused imports and two null-aware collection literals were cleaned up. The test helper uses the supported ticker-mode API.

## Inherited failures

These were the first failing points in the complete baseline run. Some cases then exposed the additional fixture, navigation, and lifecycle issues above.

| Test file | Baseline case | First failure |
| --- | --- | --- |
| `guest_mode_test.dart` | Welcome -> Continue as Guest enters shell without auth API calls and persists flag | Home animation timeout |
| `guest_mode_test.dart` | Login screen Continue as Guest enters Guest Mode and persists across restart | Home animation timeout |
| `guest_mode_test.dart` | Guests can browse Exercises, Foods (EN/AR), and local 1RM/BMI calculators with offline server | Home animation timeout |
| `guest_mode_test.dart` | Restricted tabs/actions trigger Auth Gate Modal and AI Coach never fires requests | Home animation timeout |
| `guest_mode_test.dart` | Arabic RTL Guest Mode, Profile/Settings badge, language toggle, and clean exit to Login | Home animation timeout |
| `phase2_flow_test.dart` | Register -> 3-step onboarding -> Home Dashboard -> Profile -> Logout | Outdated onboarding flow |
| `phase2_flow_test.dart` | Home Dashboard shows retry state when server is unreachable | Home animation timeout |
| `phase3_workouts_test.dart` | Exercise search & filter works in EN and preserves LTR names in AR | Home animation timeout |
| `phase3_workouts_test.dart` | Arabic RTL mode preserves LTR exercise names and translates labels | Home animation timeout |
| `phase3_workouts_test.dart` | Exercise detail renders metadata, instructions, 1RM chart, and log CTA | Home animation timeout |
| `phase3_workouts_test.dart` | 1RM calculator validates bounds and displays API result | Home animation timeout |
| `phase3_workouts_test.dart` | Workout logging prefills last session, shows PR celebration, and supports deletion | Home animation timeout |
| `phase4_nutrition_test.dart` | Food search, mine filter, detail view, and AR/EN name display work accurately | Home animation timeout |
| `phase4_nutrition_test.dart` | Meal logging validates quantity, displays backend-scaled nutrition without re-scaling, and updates 7-day chart & home | Home animation timeout |
| `phase4_nutrition_test.dart` | Date navigation, meal deletion, and error/retry states work cleanly | Home animation timeout |
| `phase5_progress_coach_test.dart` | Progress screen renders activity with missing days as 0, muscle volume chart, and 1RM inspector | Home animation timeout |
| `phase5_progress_coach_test.dart` | AI Coach renders /advice & /chat with is_mock Demo badge, enforces 1000-char & 20-turn history caps, and localizes AR/EN | Home animation timeout |
| `phase5_progress_coach_test.dart` | AI Coach surfaces localized 429, 502, and 504 errors using backend detail | Home animation timeout |
| `phase6_polish_test.dart` | LogWorkoutScreen keeps Weight before Reps visually in both EN (LTR) and AR (RTL) | Home animation timeout |
| `phase6_polish_test.dart` | Guided walkthrough shows once after onboarding, steps through all 5 sections, and replays from Profile | Outdated onboarding flow |
| `phase6_polish_test.dart` | Profile hides Server Base URL until unlocked by 5 taps in EN and AR | Home animation timeout |
| `phase7a_visual_chat_test.dart` | Curved floating bottom nav bar, IronCoachRobotIcon, and softer radii render cleanly | Home animation timeout |
| `phase7a_visual_chat_test.dart` | Profile avatar upload persists base64 in shared_preferences, displays on Home, and supports removal | Home animation timeout |
| `phase7a_visual_chat_test.dart` | Nutrition food cards hide USDA badges, keep user badge, and fix active filter chip contrast | Home animation timeout |
| `phase7a_visual_chat_test.dart` | AI Coach supports New Chat, Chat History switching, continuing, and deletion in EN and AR | Home animation timeout |
| `task1_auth_account_test.dart` | Mid-session 401 expires session gracefully and routes to Login with notice | Home animation timeout |
| `task1_auth_account_test.dart` | Settings shows placeholder Privacy Policy & Terms of Service, and Delete Account clears local account data while preserving unrelated settings | Home animation timeout |
| `task2_dashboard_custom_meals_test.dart` | Home Dashboard updates reactively on meal log/delete, workout completion/delete, and profile/goal changes | Home animation timeout |
| `task2_dashboard_custom_meals_test.dart` | Custom meals: validation, create, persist across restart, log to diary, edit without altering history, delete, and RTL Arabic | Home animation timeout |
| `task2_dashboard_custom_meals_test.dart` | Custom meal logging prevents duplicate submits while request is in flight | Home animation timeout |

## Frontend handoff for Nour

GitHub showed only `main` and zero open pull requests during the overlap check. This change touches the nine legacy widget test files listed above, their new shared helper, the font assets and declaration, the two test-package lock entries, and four analysis-only cleanup sites in Home, the walkthrough overlay, the workout muscle map, and the app root. Compare those paths with any unpublished local edits before integrating. The test flows exercise the current UI and both locales. The production training and nutrition decision engines were outside this stabilization work.

## Verification

Run the Flutter checks from `mobile` with its dependencies present. Run the backend suite from `backend` in a Python virtual environment.

```powershell
flutter pub get
flutter test --no-pub --reporter json
flutter analyze --no-pub
python -m pytest -q
```

| Check | Result |
| --- | --- |
| Full Flutter baseline | 44 passed, 30 failed, one opt-in skip |
| Full Flutter after corrections | 74 passed, zero failed, the same opt-in skip |
| Flutter static analysis | No issues found |
| Full backend suite | 249 passed, one TestClient deprecation warning |
 The opt-in live HTTP test requires a separately configured backend and credentials.
