# Graduation release readiness

Status: **verification is incomplete**. Use
[the progress tracker](STAGE8_PROGRESS.md) for the latest results.

| Criterion | Evidence or open work |
| --- | --- |
| Flutter suite and static analysis | Final run at concurrency two passed 75, including the new bilingual ATES explanation regression, with one opt-in skip. Analyzer found zero issues. The initial default-concurrency run timed out during the avatar test. |
| Backend regression and installation | The final temporary-virtual-environment run passed 251 tests with the existing TestClient deprecation warning. A fresh virtual environment installed the requirements and passed pip check. |
| API compatibility | OpenAPI remains byte-for-byte identical. The auth changes standardize rejection of overlong input and require expiration claims already present on issued tokens. |
| Records and migrations | Existing backend regression tests cover data preservation, rollback and backup restore. The final verification uses disposable databases. |
| ATES and ANES | Existing deterministic tests cover the decision engines and provider-independent behavior. A disposable HTTP request verified the ATES no-history decision and null proposed weight. Native submission and rendering remain unverified. |
| Arabic coverage | Measured in the [localization report](LOCALIZATION_REPORT.md). Catalog completion and native RTL review remain open. |
| Android | Debug APK built, installed and launched on the Pixel 7 emulator. Native onboarding, session restoration and catalog navigation passed. An x86_64 release-mode APK built using the existing debug signing configuration before the Arabic ATES explanation fix. Rebuild and rehearse the current source for the demo. See the [Android report](END_TO_END_TEST_REPORT.md). |
| Live Gemini | Blocked pending valid configuration and confirmed zero-cost use. Synthetic fake-provider tests remain available. |
| Security | See the [defensive review](SECURITY_REVIEW.md). Public deployment controls are unresolved. |
| Handoff and demo | [Frontend handoff](NOUR_HANDOFF.md) and [demo instructions](DEMO_GUIDE.md) are available. Nour was asked for the patch and base commit in [GitHub issue #1](https://github.com/very-normal-dude/ironcoach/issues/1). The comparison awaits private delivery. |
| Secrets and cost | Use synthetic fixtures and isolated databases. No paid service was enabled. |

The existing debug APK is suitable for rehearsal of the verified flows. Full graduation demonstration readiness requires a current build and native rehearsal of the remaining recommendation and logging journeys. Production release also requires reviewing Nour’s unpublished work and closing the deployment gates below.

## Production release gates

- The current Android release build type uses the debug signing config. A
  production artifact requires a separately managed signing key, a verified
  release certificate, and a production API URL. Keep signing credentials
  outside the repository and verify the resulting APK or app bundle.
- Bind demo servers to loopback. Before public service, configure TLS,
  explicit web origins, request limits, login abuse controls, and an API docs
  exposure policy. Keep internal errors out of client responses and redact logs.
- Define authorized access, encryption, expiry and restore drills for SQLite
  backups. Test restoration into a new disposable database first. A backup can
  retain records deleted after it was taken.
- Confirm the provider deployment policy and retention terms before sending
  external data. Keep ANES consent and data minimization in force. A provider
  failure must leave the expert-system decisions available.
- Reconcile Nour's patch against its base and rehearse the remaining native
  logging and recommendation flows before declaring the full demo ready.

## Stage 9 graduation demo gate

The current x86-64 debug APK demonstrated native onboarding, language switching,
exercise instructions, workout logging and history, food logging, and bodyweight
sync on the Pixel 7 emulator. The ATES refusal and disabled-provider discussion
were demonstrated in English. These flows are ready for targeted rehearsal.
Full demonstration readiness remains open pending stable-device verification of
login and session restoration, Arabic ATES and discussion, eligible ATES, adaptive
ANES and its saved-preview lifecycle, and offline behavior. The Samsung was not
detected. See the [per-journey record and APK details](END_TO_END_TEST_REPORT.md#stage-9-native-integration).
The [Nour handoff issue](https://github.com/very-normal-dude/ironcoach/issues/1)
still awaits a base commit and reviewable patch or accessible branch.

## Physical integration checkpoint

The checksum-verified ARM64 debug APK and the
[physical device instructions](END_TO_END_TEST_REPORT.md#physical-android-follow-up)
are ready for a Samsung S24 FE run. This checkpoint found no authorized phone
in ADB. No emulator was restarted and no new native journey passed. The
previously demonstrated flows are ready for rehearsal. Full graduation demo
sign-off still requires the seven physical checks, and production work remains
outside this checkpoint. The [checkpoint proposal](STAGE8_PROGRESS.md#proposed-stabilization-checkpoint)
lists the branch contents and records the GitHub noreply metadata rewrite.

Current regressions passed 251 backend tests and, on retry, 75 Flutter tests
with one existing opt-in skip. The first Flutter run had one failure that
did not recur. Static analysis found zero issues, and generated OpenAPI
matched the published contract. The regression results support rehearsal
while the remaining device checks and Nour's integration stay open.
