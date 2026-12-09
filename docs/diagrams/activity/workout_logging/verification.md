# Workout logging activity verification

The diagram follows the authenticated workout logger from the local draft to the saved summary. The swimlanes identify Flutter responsibilities and server-side calculations.

| Step | Evidence in the repository |
|---|---|
| Start a session or restore the active draft | [Workout logger initialization](../../../../mobile/lib/features/workouts/presentation/log_workout_screen.dart#L232) · [Local draft persistence](../../../../mobile/lib/features/workouts/application/active_workout_provider.dart#L43) |
| Add an exercise and retrieve earlier sets | [Add exercise and load last session](../../../../mobile/lib/features/workouts/presentation/log_workout_screen.dart#L658) · [Last-session endpoint](../../../../backend/app/routers/workouts.py#L52) |
| Validate and submit | [Set validation](../../../../mobile/lib/features/workouts/presentation/log_workout_screen.dart#L1016) · [Submission and completed-set confirmation](../../../../mobile/lib/features/workouts/presentation/log_workout_screen.dart#L1181) · [API request schema](../../../../backend/app/schemas.py#L110) |
| Calculate 1RM, evaluate PR and save | [Save endpoint](../../../../backend/app/routers/workouts.py#L100) · [1RM formulas](../../../../backend/app/services/one_rm.py) |
| Refresh and display the summary | [Successful submission](../../../../mobile/lib/features/workouts/presentation/log_workout_screen.dart#L1301) · [Summary](../../../../mobile/lib/features/workouts/presentation/workout_summary_screen.dart) |

Flutter automatically copies earlier sets when the initial row is blank and auto-fill is enabled. It also offers a manual action to reuse available history. A failed last-session lookup leaves the logger usable. When completed sets and blank unfinished rows coexist, Flutter asks whether to submit only the completed rows. In other cases it validates the rows selected for submission. [Pre-fill conditions](../../../../mobile/lib/features/workouts/presentation/log_workout_screen.dart#L674) · [Selection and validation](../../../../mobile/lib/features/workouts/presentation/log_workout_screen.dart#L1193)

The server uses Epley for saved workouts and uses the logged weight itself for a single repetition. It updates the per-exercise best after processing each set. Therefore, a later set can be a PR even within the first submitted session for an exercise. The UI clears the draft after a successful response and can use loaded history to supplement the server flag in its summary. [PR calculation](../../../../backend/app/routers/workouts.py#L111) · [Single-rep handling](../../../../backend/app/services/one_rm.py) · [Summary PR indicators](../../../../mobile/lib/features/workouts/presentation/workout_summary_screen.dart#L459)

The two rendered files were inspected visually. Draw.io and SVG were compared for matching labels and routes. The shared focused backend run for the workout and meal diagrams passed 19 tests in memory. It retained one existing TestClient deprecation warning. [API regression tests](../../../../backend/tests/test_api.py) · [1RM tests](../../../../backend/tests/test_one_rm.py)
