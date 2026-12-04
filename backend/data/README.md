# Bundled data

`free_exercise_db.json`: 876 exercises from the free-exercise-db project
(https://github.com/yuhonas/free-exercise-db), released under the Unlicense (public domain).
Credit: yuhonas and contributors. It is loaded into the `exercises` table automatically the first
time the server starts with an empty database. Exercise images are NOT stored here; the API links
to the images hosted by that project.

## Arabic catalog

Arabic exercise names and steps are read from `exercises_ar.json` using the upstream exercise ID.
Exercise list and detail responses include `name_ar`. Details also include `instructions_ar`.
Missing translations are null and Flutter uses the original English text. Exercise translations
are available on existing databases without a schema update.

`foods_ar.json` maps USDA source IDs to Arabic names. For an existing SQLite installation, take
a backup using the procedure in the backend README, then run `python scripts/import_foods.py`
from the backend directory. It updates existing rows by source ID and uses the existing
`name_ar` column. USDA FoodData Central is the source of the nutrition data and English names
(https://fdc.nal.usda.gov/api-guide/, CC0 1.0). Exercise attribution is above.

Run `python -m pytest -q -s tests/test_catalog_ar.py` from the backend directory to verify sidecar
keys and step counts and print bundled translation coverage.
