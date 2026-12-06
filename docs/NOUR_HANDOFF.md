# Frontend integration handoff for Nour

Compare your unpublished work with the paths reported by
`git diff --name-only 40b67b913191be2eedcb1867ecb68f73b958c203` and
`git ls-files --others --exclude-standard` in Madean's checkout. Likely overlap
areas are the app root, Home, the walkthrough overlay, workout muscle painter,
font assets and pubspec files, and the nine legacy widget test files.
No direct coordination has taken place. GitHub only exposed main during the
published-branch check.

The [OpenAPI document](openapi.json) remains the contract. The localization
sidecars keep source IDs, numerical nutrients, and machine-readable codes.
No database migration is required for these exercise translations. Read the
[localization report](LOCALIZATION_REPORT.md) for missing coverage.

From mobile run `flutter pub get`, `flutter analyze` and `flutter test`.
From backend run `python -m pytest -q`. See the [demo guide](DEMO_GUIDE.md)
for isolated setup. Review the Arabic technique text for the five new exercise
records, check RTL visually on Android and reconcile your unpublished changes.
The backend still owns ATES and ANES decisions. Provider explanations are
optional, and ANES external sharing requires explicit consent.

## Request for Nour's unpublished changes

Please share the base commit and a reviewable patch or a branch you authorize us
to read. Include the names of new files and whether the patch includes changes
from the working tree. Exclude credentials, SQLite files, caches and build
output. We'll compare both file lists against the shared base before proposing
a merge. The two updated exercise records also need a bilingual technique review.
Madean's GitHub account tagged Nour in [GitHub issue #1](https://github.com/very-normal-dude/ironcoach/issues/1) and requested private delivery. The patch and its base commit are pending. No merge was attempted.
