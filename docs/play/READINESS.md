# Play readiness: what stands between the app and the store

Checked 2026-12-11 against the repo on `push-no-workflow`, version `1.4.0+8`.

Three items are blocked on a decision, not on work. Everything else is ready or
already done.

## 1. The package id

| | |
| --- | --- |
| Current | `com.example.flutter_application_2` (`android/app/build.gradle.kts:19`) |
| Needed | a real id owned by the developer account |
| Proposed | `com.aboudzama.shla` |

This is the one decision that is expensive to get wrong. Play treats the package
id as the app's permanent identity: it cannot be changed after the first upload,
and changing it later means publishing a new app with no installs, no reviews and
no listing history. It also cannot be reused once taken.

The change itself is three lines and one directory rename:

1. `applicationId = "com.aboudzama.shla"` in `android/app/build.gradle.kts`.
2. `namespace = "com.aboudzama.shla"` in the same file.
3. `android/app/src/main/kotlin/com/example/flutter_application_2/MainActivity.kt`
   moves to `.../com/aboudzama/shla/MainActivity.kt` with its `package` line
   changed, and the `package=` attribute in the manifest if present.
4. `android/app/src/main/AndroidManifest.xml` keeps no `package=` attribute on
   modern Gradle, so nothing to change there.

Not applied. The id stays as it is until the answer is yes.

## 2. The signing key

| | |
| --- | --- |
| Current | `signingConfig = signingConfigs.getByName("debug")` (`build.gradle.kts:40`) |
| On the box | only `/home/sandbox/shla-signing-debug.keystore` |
| Needed | a release/upload keystore, its password held by the owner, and `android/key.properties` (never committed) |

Play will reject a debug-signed upload. The upload key is the owner's to create:
it is the only copy, losing it means a support request to Google to reset it, and
anyone holding it can publish as him. The steps, once he agrees, are: generate
the keystore on his machine or here with a password he supplies through the vault,
write `android/key.properties` from it, point `signingConfigs.release` at it, and
record the SHA-256 fingerprint in the Play console.

Not started. The debug key stays until the answer is yes.

## 3. The privacy policy contact

| | |
| --- | --- |
| Current | `docs/play/privacy-policy.html` line 38 and section 9 both say `CONTACT_EMAIL` |
| Needed | an address he is willing to publish, that he actually reads |

Play requires a reachable contact in the policy. It is also the address a user
writes to when they ask for their data to be deleted, and the policy promises an
answer within 30 days.

Not filled. One string, once he names the address.

## 4. CI

There is no workflow in the repo and nothing is pushed. `.github/workflows/` is
empty because the push is the owner's call, not a technical gap: the build runs
here in about two minutes for a split arm64 release.

A draft workflow sits at `.github/workflows/release.yml`, disabled by its own
`if: false` until the push happens. It builds the AAB for arm64 and uploads it as
a run artifact. It does not publish anything to Play.

## 5. Already ready

- Store listing text: `docs/play/full_description.txt`, `short_description.txt`.
- Graphics: `store_icon_512.png`, `store_feature_1024x500.png`, screenshots.
- Privacy policy: written, in Arabic, one placeholder left.
- Version: `1.4.0+8`.

## 6. What Play will ask for that is not in the repo

- **Data safety form**: the app stores progress locally and uses no analytics, no
  ads and no third-party SDK that collects data. That is a short form, but it must
  match the policy exactly.
- **Microphone declaration**: `RECORD_AUDIO` is in the manifest. Play asks for the
  in-app use case; the answer is the voice features in the party games.
- **Bluetooth declaration**: `BLUETOOTH_SCAN` / `ADVERTISE` / `CONNECT` are in the
  manifest for local multiplayer. `neverForLocation` is already set on `SCAN`,
  which is the flag Play checks.
- **Content rating questionnaire** and the **target audience** declaration: both
  are console forms, no code.

## The three questions, in the order they cost money if wrong

1. Is the package id `com.aboudzama.shla`? (permanent after first upload)
2. Who creates the upload keystore, and is it here or on his machine?
3. Which email goes in the privacy policy?
