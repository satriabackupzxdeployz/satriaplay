# SatriaPlay

Flutter Android client recoded and rebranded from the latest public `omnifyproject/omnime-app` HEAD (`fa2de6a0e4f8265140c5c5438a74e2c2d7164a9c`) for the requested SatriaPlay concept. Upstream MIT notices remain in `LICENSE`; this is a fork, not a claim that the original code is new. The old Firebase/Google/Telegram/Omnify application-ID flow and its leftover feature tree have been removed from this working copy.

## Android application identity

The Android `applicationId`, Gradle `namespace`, and Kotlin `MainActivity` package are all `com.satria.play`.

## Firebase and FCM (Android)

The Android Firebase client configuration is registered for `com.satria.play`. The app initializes Firebase Messaging, requests notification permission, subscribes to the `satriaplay_news` topic, displays foreground notification text in an in-app banner, and lets Android display notification messages while backgrounded. Send test messages to that topic from the Firebase Console.

Only `android/app/google-services.json` (client configuration) belongs in the app. **Never package or commit a Firebase Admin service-account JSON/private key**: it can send messages and must stay on a trusted backend/secret store. If a service-account key has been shared outside a trusted secret manager, revoke that key in Google Cloud IAM and issue a replacement only for a server that actually needs Admin SDK access. No Firebase Admin sender/backend is deployed by this Android client.

## API integration

Uses the public API at `https://anime.haidarxd.my.id`. Its root response documents no-key access (100 req/min). The app sends no `X-App-Id`, Firebase token, or API key.

- All: the unified `/api/items?page=&limit=&search=&type=all` catalogue provides a cross-category browse/search page.
- Anime: home, explore, all-days schedule, search, and API-backed genre/studio/year/type filters; detail → episode list → stream.
- Film & Series: home, Movies/TV/Animation/Kids/ShortTV catalogues, rank, API-defined genre/country/year/language/pay/sort filter options, search, detail, seasons, recommendations, and playback when a stream exists.
- Komik: all-series listing, trending, latest, hot, popular, recommendations, manga/manhua/manhwa latest, search, paged listing, detail, chapters, and vertical image reader.
- Live TV: country picker, country-specific channels, channel search, paged channel results, and HLS playback.
- Branded loading states use the SatriaPlay emblem under a clearly rotating inner whirl ring; the same ring is used while catalogues, episode lists, comic pages, and video streams load.

API response shapes were checked live before wiring screens. Home feeds have different envelopes (for example `data.items/subjects`, `data.trending.data`, anime episode sections), so the catalogue normalizes those nested collections rather than assuming a universal `items` array. Image fields such as `cover.url`, `image_poster` and `thumbnail`, and streaming fields such as anime `servers[].stream_url` and live `stream_url` are handled.

## UI and current scope

- Dark blue/black entertainment UI with a prominent hero, poster grid, search, collection chips, bottom navigation, responsive loading/error states.
- Dedicated detail screens, anime episode playback through `video_player`, a vertical comic reader, and a Live TV player.
- A movie stream may legitimately return `watch.mp4: null` / empty `mp4_list` for a given title; the app reports this rather than fabricating a source. Season data may omit a full episode list; the UI uses the API's season episode count to request individual episodes.
- API-backed anime filters and movie filter values are surfaced in sheets; movie/live/komik pagers expose next/previous navigation where the API supplies pager metadata. Anime detail supports choosing a returned stream server, and movie playback lets the user choose a resolution request (the API may still have no stream for that item). The built-in video controls are intentionally lightweight; advanced subtitle rendering, HLS track selection, and cross-session watch history are not implemented yet.
- Streaming availability/rights are determined by the API/provider. No media files are bundled. Use only streams you have permission to access.

## Logo files

- `assets/images/satriaplay_mark.png`: production mark, transparent PNG.
- `assets/svg/satriaplay_mark.svg`: self-contained SVG wrapper of the same raster mark so it matches exactly.
- `assets/svg/satriaplay_animated.svg`: looping SVG animation preview.
- `assets/images/satriaplay_logo_animation.mp4`: short looping logo animation, dark background, breathing scale and blue halo.
- `assets/images/satriaplay_loading_preview.mp4`: preview of the in-app loading state; the S/play emblem stays visible while a bright ring rotates around its center.
- `tools/render_satriaplay_logo.py`: rebuilds both MP4 previews from the transparent PNG (requires Python, NumPy, and OpenCV).

The mark intentionally follows the selected generated concept: a standalone blue S, a white play triangle, and orbital accents—no long wordmark.

## Build

Requires Flutter/Dart SDK compatible with `pubspec.yaml`, Android SDK/JDK 17.

```sh
flutter pub get
flutter run
```

No Firebase project, Telegram setup, login, API key, deploy, or backend provisioning is required. This sandbox did not include the Flutter SDK, so an APK build/test has not been run here; please run the commands above in a Flutter environment before distributing.
