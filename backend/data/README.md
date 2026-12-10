# Bundled data

`free_exercise_db.json`: 876 exercises from the free-exercise-db project
(https://github.com/yuhonas/free-exercise-db), released under the Unlicense (public domain).
Credit: yuhonas and contributors. It is loaded into the `exercises` table automatically the first
time the server starts with an empty database. Exercise images are NOT stored here; the API links
to the images hosted by that project.

## Arabic catalog

The `exercises_ar.json` sidecar covers all 876 bundled exercise names and all 3,736
non-empty source instructions. The API reads it by upstream exercise ID and returns
`name_ar` on list and detail responses and `instructions_ar` on detail responses.
English source text remains available in `name` and `instructions`.

`foods_ar.json` covers the 8,061 USDA foods in the seed. The backend imports these
names on a fresh installation and refreshes the `name_ar` column on existing shared
USDA rows at startup. The update matches source IDs and preserves food IDs, English names,
nutrition values, and meal references. The 29 bilingual entries in `custom_foods.csv` need
nutrition values before they can be imported.

The Arabic sidecars combine the team's existing translations with locally generated
translations reviewed using terminology corrections, targeted samples, and automated
coverage checks. The application reads the sidecars directly. The original food
names and nutrition values come from [USDA FoodData Central](https://fdc.nal.usda.gov/api-guide/)
(CC0 1.0).

Run `python -m pytest -q -s tests/test_catalog_ar.py` from the backend directory to verify sidecar
keys and step counts and print bundled translation coverage.
