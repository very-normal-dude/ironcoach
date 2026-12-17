# IronCoach use cases · Revision 2

The diagram covers the Flutter client and FastAPI backend. It retains the [original diagram](../use_case/ironcoach-use-case.drawio) and adds three use cases to the weekly advice flow. The daily recommendation and saved-result discussions remain separate.

| Relationship | Implementation |
| --- | --- |
| Weekly advice «include» Reassess ATES training targets | [weekly_progressions](../../../backend/app/routers/intelligence.py) checks for targets and reassesses up to three exercises. A rejected latest target is excluded. Missing evidence is reported without inventing a weight or saving a decision. |
| Add a fresh ANES estimate «extend» Weekly advice | The [coach screen](../../../mobile/lib/features/coach/presentation/coach_screen.dart) offers an optional new preview to signed-in users. The plan works without nutrition. |
| Add a fresh ANES estimate «include» Confirm sharing for this request | The [preview dialog](../../../mobile/lib/features/nutrition/presentation/nutrition_preview_dialog.dart) requires explicit consent. The [weekly endpoint](../../../backend/app/routers/advice.py) verifies the signed preview and consent. |
| Weekly advice — LLM provider | The [planner](../../../backend/app/services/weekly_plan.py) allows the provider to prioritise eligible actions. Rules supply the numerical results and fallback plan. |

The five actors include two external services. ATES and ANES are internal. The diagram has 37 use cases and 44 relationships. Edit the attached connectors in Draw.io or move grouped artwork in Excalidraw. Use PDF for printing, SVG for scalable graphics, and PNG for slides.
