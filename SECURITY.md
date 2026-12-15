# Security Policy

## Public Client Identifiers vs Private Secrets

Omnime is a Flutter Android client for the Omnify Anime API. Because anything compiled into an Android APK can be extracted from the binary, access control and abuse prevention live on the backend (`Authorization: Bearer <Firebase JWT>` + per-UID rate limits) and in Cloud Firestore security rules (`firestore.rules`).

| Category | Items | Status in This Repository |
| :--- | :--- | :--- |
| Public Firebase config | Android `apiKey`, `projectId`, `appId`, `messagingSenderId`, `storageBucket`, Google OAuth Web Client ID | Committed in [firebase_options.dart](lib/firebase_options.dart) and [google-services.json](android/app/google-services.json); public by design on mobile clients. |
| Public client routing | Default `OMNIFY_BASE_URL` and `OMNIFY_APP_ID` (`X-App-Id`) | Committed as fallback defaults in [app_config.dart](lib/core/config/app_config.dart); non-privileged without a verified Firebase user token. |
| Release signing material | `*.jks`, `*.keystore`, `android/key.properties`, `android/local.properties` | Excluded via [.gitignore](.gitignore) and [android/.gitignore](android/.gitignore). Never tracked in Git. |
| Backend & Firebase admin secrets | Service account JSON, `API_KEY_SECRET`, `STREAM_TOKEN_SECRET`, `ADMIN_API_SECRET` | Never stored in this client repository. |

> [!IMPORTANT]
> **Notice for forks and custom builds**
>
> - Always configure your own Firebase project (`flutterfire configure` + `android/app/google-services.json`) and your own `OMNIFY_APP_ID` from `@omnifylabs1_bot` instead of shipping builds tied to someone else's project.
> - Restrict your Google Cloud Android API key to your `applicationId` and release certificate SHA-1.
> - Remove debug SHA-1 OAuth clients before publishing builds to external users so re-signed debug APKs cannot use production OAuth clients.

## Firestore Isolation Model

User data (`saved`, `watch_progress`, and `watch_history`) is stored under `users/{uid}` and governed by [firestore.rules](firestore.rules):

- Every read and write requires an authenticated owner (`request.auth.uid == uid`).
- Allowed fields, string lengths, HTTPS URL formats, and progress bounds (`positionSeconds <= durationSeconds`) are validated at the rule boundary.
- A catch-all deny rule blocks access to any unspecified collection or path.

## Supported Versions

Security fixes apply to the latest release on `main`. When building directly from source, pull the latest commits and rebuild with `--obfuscate --split-debug-info`.

## Scope

| In Scope | Out of Scope |
| :--- | :--- |
| Flutter client code in `lib/`, local download path confinement (`omnime_downloads`), WebView embed host filtering, Android native platform channels in `MainActivity.kt` & `NetworkSecurityGuard.kt`, and `firestore.rules`. | Upstream third-party media hosts and the backend API server (maintained in its own repository). |

## Reporting a Vulnerability

Please do not open a public GitHub issue for vulnerabilities that could expose user data, bypass access control, or compromise signing keys.

Report issues privately through **GitHub Security Advisories** in this repository or contact the maintainer on Telegram via **@omnifylabs1_bot**, including:

- App version and Android version
- Steps to reproduce and affected file or flow
- Expected behavior versus observed behavior (plus redacted logs or screen recording if helpful)
