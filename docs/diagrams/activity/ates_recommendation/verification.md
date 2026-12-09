# ATES recommendation activity verification

The diagram follows **Get and save recommendation** from the exercise-details screen. The left activity covers the Flutter and FastAPI workflow. The right activity expands the call to the recorded ATES 1.1.1 rules.

| Activity | Repository evidence |
|---|---|
| Open the recommendation screen and fetch history | [Exercise details](../../../../mobile/lib/features/workouts/presentation/exercise_detail_screen.dart#L57) · [Initial history and submit guard](../../../../mobile/lib/features/workouts/presentation/ates_recommendations_screen.dart#L41) |
| Validate and submit five form fields | [Flutter validation and submit](../../../../mobile/lib/features/workouts/presentation/ates_recommendations_screen.dart#L91) · [Repository request](../../../../mobile/lib/data/repositories/intelligence_repository.dart#L38) · [Backend schema](../../../../backend/app/routers/intelligence.py#L59) |
| Validate identity and exercise eligibility, then read the evidence | [Bearer identity check](../../../../backend/app/deps.py) · [Supported strength exercises, 42-day lookback and six-session cap](../../../../backend/app/routers/intelligence.py#L77) |
| Check pain before building a comparable series | [Recorded evidence rules](../../../../backend/app/services/intelligence/trends.py#L25) |
| Evaluate the two newest comparable sessions | [Double progression, target ranges and increment caps](../../../../backend/app/services/intelligence/training_engine.py#L31) |
| Check decline and plateau when the base result is maintain | [Recorded trend thresholds and order](../../../../backend/app/services/intelligence/trends.py#L45) |
| Save the decision, return HTTP 201 and display the result | [Server save](../../../../backend/app/routers/intelligence.py#L130) · [Result card](../../../../mobile/lib/features/workouts/presentation/ates_recommendations_screen.dart#L304) |
| Optionally accept or reject a saved result | [Flutter feedback](../../../../mobile/lib/features/workouts/presentation/ates_recommendations_screen.dart#L119) · [Owned and atomic feedback update](../../../../backend/app/routers/intelligence.py#L158) |

The form becomes available for submission once history loads successfully. An uncertain save, such as a transport failure or HTTP 5xx, requires Flutter to reload history before submission is enabled again. Ordinary API rejection is shown separately. [History and uncertain save states](../../../../mobile/lib/features/workouts/presentation/ates_recommendations_screen.dart#L73)

The save endpoint persists all four valid ATES outcomes, including `review` and `insufficient_data`. The latter two have no proposed load. Both `maintain` and `increase_weight` carry a proposed load. Feedback records a user choice. Logged training loads and sets are retained as recorded. [Save and feedback operations](../../../../backend/app/routers/intelligence.py#L130) · [Branch logic](../../../../backend/app/services/intelligence/trends.py#L25)

This workflow uses the save endpoint and its recorded evidence. The repository separately exposes the manual assessment and preview-only recorded endpoint. The AI explanation feature is reached through the saved result card and calls the chat route as a separate user action. [Available assessment endpoints](../../../../mobile/lib/data/repositories/intelligence_repository.dart) · [Saved result discussion](../../../../mobile/lib/features/workouts/presentation/ates_recommendations_screen.dart#L413)

**Verification:** 23 focused backend tests passed using an in-memory database, with one upstream TestClient warning. Test coverage includes double progression, pain, incomplete evidence, trend rules, saving, history and feedback. The four formats use the same flow geometry. PNG and PDF were inspected as rendered images, and the editable Draw.io flow was compared structurally with SVG. [Base rules tests](../../../../backend/tests/test_training_engine.py) · [Trend tests](../../../../backend/tests/test_trends.py) · [End-to-end API test](../../../../backend/tests/test_api.py#L708)
