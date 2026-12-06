# Arabic localization coverage

Counts refer to bundled records, independently of any developer database.

| Dataset | Total | Arabic coverage | Missing |
| --- | ---: | ---: | ---: |
| Exercise names | 876 | 21 | 855 |
| Exercise records with translated instructions | 876 | 21 | 855 |
| Individual instruction steps | 3,738 | 94 | 3,644 |
| USDA food names | 8,061 | 29 | 8,032 |
| Team custom food template rows with complete nutrition | 0 | 0 | 0 |

The 29 team CSV template rows lack complete nutrition fields and are excluded by
the importer. The first three added exercises are Dumbbell Bench Press, Pullups and
Romanian Deadlift. Each has five Arabic steps aligned with its original record. Five USDA names were added for plain Greek yogurt, cucumber, lentils and cooked bulgur.
These translations were prepared against the source text and still need a
bilingual reviewer. The legacy sidecars contain no record-level review metadata.
No batch machine translations were imported. The count of legacy translations
with unknown review status is 16 exercises and 24 foods.

Flutter uses the Arabic field when populated and otherwise displays the English
source. Arabic search can find translated entries. Spelling normalization and
alias coverage remain incomplete. The USDA seed has names and nutrient values.
It does not provide preparation instructions or a separate category field to
translate. Personal names and notes retain their original text. Existing UI tests
exercise Arabic and English paths, but a complete screen-by-screen English-only
string inventory and native RTL visual review remain open.

## Offline translation workflow

1. Read the English record and its stable key from the bundled datasets.
2. Add Arabic text only in the keyed sidecars. Keep exercise steps in source
   order and preserve measurements, timing, contraindications and technique cues.
   Keep the identifier and nutrition values in the source files untouched.
3. For each batch, have a bilingual reviewer compare the entire source and
   translation. Record reviewer and batch date before calling it reviewed.
   Keep unreviewed safety or technique text out of the bundled sidecar.
4. From the backend directory, run
   `python -m pytest -q -s tests/test_catalog_ar.py` to validate IDs, Arabic
   text and exercise step counts. Run the Flutter catalog and RTL tests.
5. On a disposable database, run `python scripts/import_foods.py` and check
   the Arabic result and its unchanged nutrition values. Back up any existing
   database before an actual import. Exercise sidecars need no schema migration.

Sources and field conventions are described in [bundled data](../backend/data/README.md).

The resumed batch adds Dumbbell Bicep Curl and Dumbbell Lunges, with four translated steps each. The two records require independent bilingual review. The catalog and import suite passed eight tests after the additions.

Flutter localizes the recorded-evidence ATES explanation in Arabic using the
existing decision and rule code. English continues to display the backend
reason. Other ATES and ANES explanations still need a string-by-string review.
