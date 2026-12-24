# Book Reader Mobile App

Flutter mobile reader app for the Book Store system. It now has a working local DB, remote sync layer, download manager, bottom navigation, and reader UI wired to the admin panel's mobile endpoints.

## What is implemented

- `lib/data/remote/` — `ApiClient` (Dio), `BookRemoteSource`, `ChapterRemoteSource`, `DownloadManager`, and `SyncManager`.
- `lib/data/local/` — SQLite schema, DAOs, and local models now use string CUIDs to match the admin panel.
- `lib/ui/screens/` — splash/onboarding flow, bottom tab navigation with `HomeScreen`, `DownloadsScreen`, `SettingsScreen`; `BookDetailsScreen` lists chapters; `ChapterReaderScreen` reads text, images, and plays downloaded audio.
- `lib/main.dart` — registers all services and initializes the sync manager.
- Admin panel mobile endpoints under `/api/mobile/*` are protected by a shared `MOBILE_API_KEY` and expose only published, non-hidden books.

## Quick start

### Local development on a USB Android device

Start the admin panel from its directory with `npm run dev`. Its MySQL connection is configured in `admin_panel/.env`.

From the mobile app directory, forward the development port and launch Flutter:

```powershell
adb -s DEVICE_SERIAL reverse tcp:3000 tcp:3000
flutter run -d DEVICE_SERIAL --dart-define=API_BASE_URL=http://127.0.0.1:3000/api/ --dart-define=APP_ENV=development
```

Use `adb devices` to find `DEVICE_SERIAL`. Repeat the reverse command after reconnecting the device. For an Android emulator, use `http://10.0.2.2:3000/api/` as the API URL. For Wi-Fi, use the computer's LAN IP and ensure port 3000 is reachable from the phone.

The current `AppConfig` reads Dart defines at build time. Changing `mobile_app/.env` alone does not change the API URL. Supply `API_KEY` and `AUTHOR_ID` as Dart defines when using endpoints that require them.

For a fresh local database, configure `DATABASE_URL` in `admin_panel/.env` and run `npx prisma migrate deploy` from the admin panel directory. Install Flutter dependencies with `flutter pub get` before launching the app.

## How it works

- On first launch the bundled book from `assets/data/first_book.json` is seeded into SQLite.
- On the **HomeScreen**, tap `+` to fetch the list of published books from the admin panel.
- Tap a remote book to download its metadata, chapter text, and media (images/audio) to the device.
- Tap a local book to see its chapters, and tap a chapter to read it.
- `TEXT` chapters are displayed as scrollable text with a bottom audio player when audio is downloaded.
- `IMAGE` chapters are displayed as a zoomable `PageView` over the downloaded image files.
- The **Downloads** tab shows the active download queue with retry for failed chapters and lets you delete downloaded books.
- The app starts with a splash/onboarding flow on first launch.

## Key admin panel endpoints

- `GET /api/mobile/books?authorId=<id>` — list published books.
- `GET /api/mobile/books/<bookId>` — book details with chapter summaries.
- `GET /api/mobile/chapters/<chapterId>` — chapter metadata, pages/texts, and audio info.
- `GET /api/mobile/chapters/<chapterId>/pages` — pages/texts plus `audios` for media download.
- Static assets at `/uploads/images/<bookId>/<chapterId>/<file>` and `/uploads/audio/<bookId>/<chapterId>/<file>`.

## Next steps

- Add search/filter to `HomeScreen` and `DownloadsScreen`.
- Add richer media controls (playback speed, bookmarks, sleep timer).
- Add unit/widget tests for DAOs, sync manager, and UI flows.
