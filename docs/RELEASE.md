# Android release: signing, build, Play upload

Owner steps. Nothing here creates a key for you. Run commands in PowerShell.

## How signing works now

`app/android/app/build.gradle.kts` reads `app/android/key.properties`.

- File exists: release builds are signed with your upload key.
- File missing: release builds fall back to the **debug key** and print a `WARNING` line. The build never breaks,
  but **Play Console rejects a debug-signed bundle**. Check the Gradle output for the warning before every upload.
- `key.properties`, `*.jks` and `*.keystore` are gitignored. Never commit them.

Release builds also have R8 minify and resource shrinking on (rules: `app/android/app/proguard-rules.pro`).
`versionName` and `versionCode` come from `version:` in `app/pubspec.yaml` (`1.0.0+1` means name 1.0.0, code 1).

## 1. Create the upload key (once)

Use a folder outside the repo and outside OneDrive, for example `C:\keys\maximus\`.

```powershell
New-Item -ItemType Directory -Force C:\keys\maximus
keytool -genkeypair -v -keystore C:\keys\maximus\upload-keystore.jks -alias upload -keyalg RSA -keysize 2048 -validity 10000
```

`keytool` ships with the JDK (`bin\keytool.exe`). Type the passwords at the prompt. Do not pass `-storepass` or
`-keypass` on the command line. Save both passwords in a password manager and copy the `.jks` to an offline drive.
If you lose the upload key, you must request an upload key reset in Play Console (see `docs/store/LAUNCH_CHECKLIST.md`
section 4).

## 2. Create `key.properties`

Path: `app/android/key.properties` (next to `app/android/build.gradle.kts`). Gitignored.

```properties
storeFile=C:/keys/maximus/upload-keystore.jks
storePassword=YOUR_KEYSTORE_PASSWORD
keyAlias=upload
keyPassword=YOUR_KEY_PASSWORD
```

Use forward slashes in `storeFile`. A relative path resolves against `app/android/`. This file holds plain-text
passwords, so keep it on your machine only.

## 3. Bump the version (every upload)

In `app/pubspec.yaml`, raise the number after `+` for each upload (`1.0.0+2`, `1.0.0+3`). Play rejects a repeated
`versionCode`. Change the part before `+` for user-visible releases.

## 4. Build

Run from `app/`:

```powershell
flutter clean
flutter pub get
flutter analyze
flutter build appbundle --release
```

Output: `app\build\app\outputs\bundle\release\app-release.aab`

Optional, install-test APK on a phone (same signing and R8):

```powershell
flutter build apk --release
```

Pass the production settings with `--dart-define`, for example:

```powershell
flutter build appbundle --release --dart-define=API_BASE_URL=https://YOUR_API_HOST --dart-define=GOOGLE_CLIENT_ID=YOUR_ID
```

`API_BASE_URL` defaults to `http://10.0.2.2:8000` (`app/lib/data/api/api_client.dart`). A release build without the
flag would call that cleartext address and fail, because release blocks cleartext. `GOOGLE_CLIENT_ID` is read in
`app/lib/features/auth/google_auth.dart`.

### Verify the bundle is signed with your key, not debug

```powershell
jarsigner -verify -verbose -certs app\build\app\outputs\bundle\release\app-release.aab | Select-String "Android Debug"
```

No output means it is not debug-signed. Any line containing `Android Debug` means `key.properties` was not found:
fix it and rebuild.

## 5. Network and permissions (checked 2026-12-14)

- `INTERNET` is declared in `src/main/AndroidManifest.xml` (the app calls the `/v1` API). It is present in the merged
  release manifest.
- Cleartext HTTP is debug only: `src/debug/AndroidManifest.xml` sets `networkSecurityConfig` to allow `10.0.2.2`,
  `localhost` and `127.0.0.1`. The release manifest has no `networkSecurityConfig` and no `usesCleartextTraffic`, so
  Android's HTTPS-only default applies. The release API URL must be `https://`.

## 6. Play Console upload checklist

1. [ ] `key.properties` exists, build output has no `WARNING ... DEBUG key` line, `jarsigner` check above is clean.
2. [ ] `versionCode` is higher than any version already uploaded.
3. [ ] Test the release build (APK) on a real device or emulator: sign-in, sync, chat, TTS, account deletion.
       Minify is on, so a plugin can break only in release.
4. [ ] Play Console, your app, Test and release, Internal testing (or the track you use), Create new release.
5. [ ] First upload only: accept **Play App Signing** (Google holds the app signing key, you keep the upload key).
6. [ ] Upload `app-release.aab`.
7. [ ] Fill in release name and release notes.
8. [ ] Upload `mapping.txt` if the Console offers it (optional: Flutter bundles native debug symbols and R8 mapping
       in the AAB for most cases). Check the Console warnings.
9. [ ] Read every warning and error on the review page. Fix errors, then Save, then Roll out.
10. [ ] After the first upload, copy the **app signing certificate SHA-1** from Play Console (Test and release, App
        integrity) into the Google Cloud Android OAuth client, or Google sign-in fails in Play builds.
11. [ ] Complete the remaining store forms (listing, data safety, content rating, privacy policy URL, account deletion
        URL) using `docs/store/LAUNCH_CHECKLIST.md`.
