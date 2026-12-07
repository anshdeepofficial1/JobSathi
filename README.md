# Olive – Government Careers

**Government Careers, Simplified.**

Flutter government recruitment companion built on the original Job Finder Portal UI (upstream commit 089ce295). Build workflow overlays the feature source from `overlay/` onto the pinned original project. The four supplied Olive brand assets are preserved in `overlay/branding/`; app-sized derivatives live in the Flutter and Android resource directories. Appearance supports Light, Dark, and System (Auto), saved locally.

Job sources: FreeJobAlert and Indian Govt Jobs RSS. Applications are handled by external recruitment portals; verify official notices. Profile, documents and tracker are local to this device. APK releases are development-signed previews. Background updates depend on Android scheduling and permissions.

The package ID is intentionally retained from the previous Oilver build for continuity.

Version 1.2: Five-tab bottom navigation, grouped drawer, company-logo welcome and employer identity on vacancy cards. Private jobs use public Lever postings boards for CRED, 100ms, JumpCloud, Drivetrain, Acceldata, Entrata and Saviynt, filtered to India or worldwide locations. The app displays published salary, age, experience, qualifications and deadlines where extractable; missing values are explicitly not disclosed. Logos use bundled examples and employer-domain favicons, with initials when unavailable. A logo on the welcome screen is not a claim of current hiring.
