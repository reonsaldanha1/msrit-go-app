# MSRIT GO

A minimalist, dark-themed Material 3 Android companion app for MSRIT students built with Flutter (`com.msritgo.app`).

## Features

- **Minimalist Dark UI:** `#0B0E14` background, `#151A23` elevated cards, and high-contrast status accents (Safe `>= 85%`, Warning `75%–84.9%`, Critical `< 75%`) with a bunk/attend calculator per course.
- **Cache-First & Cloudflare-Safe:** Immediately loads locally cached attendance and CIE marks via `shared_preferences`, enforces a 60-second client-side cooldown between API syncs, and handles `429 Retry-After` and `403` responses gracefully.
- **On-Demand Contineo Portal Refresh:** Stores USN and password in `flutter_secure_storage` (Android Keystore), opens `https://parents.msrit.edu/newparents/` in an embedded `webview_flutter` WebView, auto-fills credentials so you only enter the CAPTCHA, extracts attendance & CIE tables from the DOM, updates local cache, and optionally pushes a sanitized payload to `POST /api/v1/desktop/academics`.
- **Demo Mode:** Toggleable sample MSRIT dataset in Settings for immediate UI preview.

## API Discovery Notes (`api.university.nawaablabs.com`)

- Public metadata endpoints: `GET /api/v1/client-config` and `GET /api/feature-flags`.
- Push endpoint: `POST /api/v1/desktop/academics` (requires `DesktopSession` Bearer token; refuses identity fields such as USN/name/email with `422 identity_fields_not_accepted`).
- Mobile `retrieve` routes are restricted to the official app's OAuth client, so MSRIT GO uses cache-first storage + on-demand Contineo WebView extraction + optional desktop push.

## Automated APK Releases

Every push to `main` or `v*` tag triggers [`.github/workflows/release-apk.yml`](.github/workflows/release-apk.yml), which runs `flutter analyze`, `flutter test`, `flutter build apk --release`, and publishes the APK under **GitHub Releases**.
