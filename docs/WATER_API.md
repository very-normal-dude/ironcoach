# Water tracker API for Nour

All routes require the usual account bearer token. Volumes are integer milliliters.

| Request | Result |
|---|---|
| `GET /water?date=2026-12-05` | `200` with `date`, `goal_ml`, `total_ml`, and `entries` (newest first). Each entry has `id`, `date`, and `amount_ml`. An empty day has a zero total and an empty entry list. |
| `POST /water/entries` with `{"date":"2026-12-05","amount_ml":250}` | `201` with the saved entry. Amount defaults to 250 mL and accepts 1–5000 mL. Each successful POST logs one entry. |
| `PATCH /water/goal` with `{"goal_ml":2250}` | `200` with the saved goal. Range is 250–10000 mL. The account default is 2000 mL. |
| `DELETE /water/entries/{entry_id}` | `204` with an empty body. Unknown and other-user IDs return `404`. |

Use the calendar date shown in Nutrition and send it as `YYYY-MM-DD`. Leave UTC conversion to timestamp-based features. History uses the same GET route for earlier days. Goal changes are account-wide and historical views compare their saved totals against the current goal.

Refresh the selected date after writes. If a POST times out, refresh before offering another log, since the first glass may have been saved. Do not retry POST automatically. Invalid dates and values return `422`.

SQLite v7 adds the goal and water entries on startup. A recognized previous file is backed up before upgrade. Restart the backend before testing the updated Flutter app.
