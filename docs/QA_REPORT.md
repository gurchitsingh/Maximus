# QA report: release smoke test

Branch `qa/release-smoke`, base commit `3293f61`, app version `1.0.0+1`. Run on 2026-12-10, Windows 11, Flutter 3.50.1.

## Summary

| Check | Result |
|---|---|
| `flutter analyze` | No issues found |
| `flutter test` | 371 passed, 0 failed |
| Release APK / app bundle | **Not built.** `app/android/key.properties` is missing, so the upload key is not set up (see `docs/RELEASE_SIGNING.md`). Built debug instead |
| Debug APK | Built: `app/build/app/outputs/flutter-apk/app-debug.apk` (173.2 MB) |
| Debug app bundle | Built: `app/build/app/outputs/bundle/debug/app-debug.aab` (88.6 MB) |
| Backend (local, dev settings) | Set up from `backend/README.md`: venv, `.env` from `.env.example`, `alembic upgrade head`, `seed-samples`, 31 title imports, all OK |
| Emulator walkthrough | **Not run yet.** See "Blocked" below |

Build notes (not bugs): both Gradle builds print a warning that a plugin still uses the Kotlin Gradle plugin instead
of Flutter's built-in Kotlin. The builds succeed.

## Blocked

The Pixel_8 emulator was cold-booted (`-no-snapshot -no-boot-anim`) and was stopped by the host before it finished
booting because the PC was critically low on memory (about 4.3 GB of 15.7 GB free afterwards, with several other
sessions open). The walkthrough (sign-up, sign-in, onboarding, library, open a title, study list, quiz, feed,
settings, sign-out) has not been done.

## Walkthrough findings

None yet: the walkthrough has not run.

| # | Screen | Type | Steps to reproduce | Expected | Actual | Blocker? |
|---|---|---|---|---|---|---|
