# SatriaPlay

SatriaPlay is an Android Flutter client based on the existing Omnify UI and MIT-licensed source. The visual shell, navigation, artwork treatment, refresh behaviour, and player styling are retained; the app is rebranded and its public catalog API is changed to HaidarPlay.

## App identity and access

- Android package / application ID: `com.satria.play`.
- Opens directly to Home. No Telegram-issued app ID, Google sign-in, Firebase Auth token, or login gate is required to browse the catalog.
- API base: `https://anime.haidarxd.my.id/api`; requests use HTTPS and no app-ID header.
- The mixed `/api/items?type=all` feed is intentionally not used. Separate typed endpoints are used so unrelated media such as music does not enter the anime/film/series/comics/TV catalogs.

## Catalog and playback

- Anime: typed home sections, schedule, search, genres/studios/years/types, detail, episodes, and the API-returned stream servers.
- Film and series: `/movie/filter` with explicit `MOVIE` or `TV` types, detail, seasons/episodes, and stream lookup when supplied by the API.
- Comics: list/search, detail, chapters, and vertical chapter reader.
- Live TV: country selection, country-filtered channels, and stream playback when the API returns a source.
- Providers may not return a playable stream for every title. The app reports unavailable sources rather than inventing a video link.

## Firebase / FCM

Android Firebase client config is registered for `com.satria.play`. The original Firebase Messaging client integration is retained, initialized from the project config, and uses the `satriaplay_news` topic. No Firebase Admin service-account key is included. Such keys belong only on a trusted server or secret store and must never be bundled in the app or committed to this public repository.

## Build and CI

Requires the Flutter/Dart SDK declared by `pubspec.yaml`, Android SDK, and JDK 17.

```sh
flutter pub get
flutter analyze --no-fatal-infos
flutter test
flutter build apk --release
```

GitHub Actions runs analysis, tests when test files exist, and builds the APK. Tag pushes matching `v*` publish a GitHub Release. CI uses a debug key for a testable APK; add a private production signing key before Play Store distribution. No signing key is stored in this repository.

## Rights and media

SatriaPlay does not bundle video files. Availability and rights are determined by the API/provider; use streams only when you have permission to access them. The upstream MIT license is preserved in `LICENSE`.
