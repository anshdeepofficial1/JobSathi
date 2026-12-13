# Olive

**Government & private careers, simplified.**

Flutter career companion built on the original Job Finder Portal UI (upstream commit 089ce295). Build workflow overlays the feature source from `overlay/` onto the pinned original project. The four supplied Olive brand assets are preserved in `overlay/branding/`; app-sized derivatives live in the Flutter and Android resource directories. Appearance supports Light, Dark, and System (Auto), saved locally.

Job sources: FreeJobAlert and Indian Govt Jobs RSS. Applications are handled by external recruitment portals; verify official notices. Profile, documents and tracker are local to this device. Previously released APKs were development-signed previews. Background updates depend on Android scheduling and permissions.

The package ID is intentionally retained from the previous Oilver build for continuity.

Version 1.2: Five-tab bottom navigation, grouped drawer, company-logo welcome and employer identity on vacancy cards. Private jobs use public Lever postings boards for CRED, 100ms, JumpCloud, Drivetrain, Acceldata, Entrata and Saviynt, filtered to India or worldwide locations. The app displays published salary, age, experience, qualifications and deadlines where extractable; missing values are explicitly not disclosed. Logos use bundled examples and employer-domain favicons, with initials when unavailable. A logo on the welcome screen is not a claim of current hiring.

## Android 16 migration

Olive now targets and compiles against API 36 using Flutter 3.35.7, Android Gradle Plugin 8.10.1, Gradle 8.11.1 and Java 17. The Android display name and Flutter app title are both exactly Olive. The minimum supported version is Android 6.0 (API 23); the existing application ID is retained. Android notification permission is requested from Notifications, and background jobs can retain in-app alerts when notification permission is denied.

Every push to `main` that changes Android/Flutter overlay files or the build workflow runs tests, validates the manifest and compiles Kotlin, builds a release APK, verifies its signature, uploads the APK as an Actions artifact and publishes it under GitHub Releases. Manual builds are also available through `workflow_dispatch`. Build numbers increase with the workflow run number. A durable release signature requires four protected signing secrets: `OLIVE_KEYSTORE_BASE64`, `OLIVE_KEYSTORE_PASSWORD`, `OLIVE_KEY_ALIAS`, and `OLIVE_KEY_PASSWORD`. If any are missing, the build is explicitly published as a preview with a temporary key; previews cannot reliably update one another in place. Back up local data before uninstalling an incompatible build. No signing material is placed in source control. Correct SDK targeting does not guarantee Play Protect approval.

## Grant-ready MVP improvements

- Olive Match compares listing evidence with a local profile and clearly distinguishes matching evidence, missing fields and manual review. It is not an official eligibility decision.
- Feed refresh distinguishes a successful empty result from a source failure; saved, applied and reminded jobs remain available when absent from a live feed. Cached jobs display an unconfirmed-status warning.
- A new `web/` public explorer provides live job search, sector filters and browser-local saved listings using the same source families. It still needs deployment and domain verification.
- Build/device QA and any grant registration remain separate steps.
