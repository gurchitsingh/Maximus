# QA baseline

- Date: 2026-12-13
- Branch: `qa/baseline-check` (clean; head `b2ede3b`)
- Machine: Windows 11, Flutter 3.50.1 (stable), Python 3.12 (fresh venv, outside the repo)
- No source file was changed. Build output is git-ignored.

## Result

| # | Step | Result | Counts |
|---|------|--------|--------|
| 1 | `flutter pub get` (app/) | PASS | no errors |
| 2 | `flutter analyze` (app/) | PASS | 0 issues |
| 3 | `flutter test` (app/) | PASS | 371 passed, 0 failed, 0 skipped |
| 4 | `python -m pytest` (backend/) | PASS | 668 passed, 0 failed, 1 skipped, 8 warnings |
| 5 | `flutter build apk --debug` (app/) | PASS | built `build\app\outputs\flutter-apk\app-debug.apk`; 1 warning |

## 1. flutter pub get

- Command: `cd app && flutter pub get`
- Result: PASS, "Got dependencies!"
- Note: "33 packages have newer versions incompatible with dependency constraints." Informational only. Examples: `drift 2.35.4 (2.36.0 available)`, `go_router 18.1.4 (18.2.0 available)`, `material_ui 1.11.1 (1.13.0 available)`, `cached_network_image 4.0.7 (4.1.1 available)`, `flutter_svg 2.5.0 (2.6.0 available)`. Run `flutter pub outdated` for the full list.

## 2. flutter analyze

- Command: `cd app && flutter analyze`
- Result: PASS. Output: `No issues found! (ran in 53.5s)`
- Warnings: none.

## 3. flutter test

- Command: `cd app && flutter test --no-pub`
- Result: PASS. Final line: `+371: All tests passed!`
- Counts: 371 passed, 0 failed, 0 skipped.
- Warnings: none. The word "skip" appears only in test names (for example `feed_data_test.dart: pools an unknown title is skipped`), not as skipped tests.

## 4. backend pytest

- Setup: Python is not on PATH. I made a venv outside the repo (`py -3.12 -m venv`) and ran `pip install -r requirements-dev.txt`.
- Command: `cd backend && <venv>\Scripts\python.exe -m pytest -rsxX -p no:cacheprovider`
- Result: PASS. `668 passed, 1 skipped, 8 warnings in 170.84s`
- Counts: 668 passed, 0 failed, 1 skipped, 0 xfail, 0 xpass.

Skipped (1):
- `backend/tests/test_sync.py:253`: "row locks are a Postgres property; SQLite serialises writers itself". The suite runs on SQLite, so row-lock behaviour is not tested anywhere.

Warnings (8, in 2 groups):
1. `fastapi/testclient.py:1` (1 warning): `StarletteDeprecationWarning: Using httpx with starlette.testclient is deprecated; install httpx2 instead.`
2. `alembic/config.py:604` (7 warnings): `DeprecationWarning: No path_separator found in configuration; falling back to legacy splitting on spaces, commas, and colons for prepend_sys_path. Consider adding path_separator=os to Alembic config.` Raised by these tests:
   - `tests/test_chat.py::test_migration_0002_creates_only_chat_usage` (x3)
   - `tests/test_import.py::test_alembic_migration_matches_models` (x1)
   - `tests/test_security_audit_2.py::test_l15_migration_0005_creates_only_chat_usage_global` (x3)

   The source is `backend/alembic.ini`, which has no `path_separator` setting.

## 5. Android debug build

- Toolchain: present. `flutter doctor -v` shows Android SDK 36.0.0, build-tools 36.0.0, Android Studio JBR, licenses accepted.
- Command: `cd app && flutter build apk --debug --no-pub`
- Result: PASS. `Built build\app\outputs\flutter-apk\app-debug.apk` (Gradle `assembleDebug` 98.5s).

Warning (1), copied from the build output:

```
WARNING: Your app uses the following plugins that apply Kotlin Gradle Plugin (KGP): flutter_tts
Future versions of Flutter will fail to build if your app uses plugins that apply KGP.
Please check the changelogs of these plugins and upgrade to a version that supports Built-in Kotlin.
```

No file or line is reported. The cause is the `flutter_tts` plugin (declared in `app/pubspec.yaml`).

## Fix first (ranked)

No failures, so this list is about warnings and gaps.

1. **`flutter_tts` and Kotlin Gradle Plugin.** Flutter says future versions will fail to build. Check for a newer `flutter_tts`, or replace it. Do this before the next Flutter upgrade.
2. **Postgres row-lock test is skipped** (`backend/tests/test_sync.py:253`). Production runs Postgres (Neon, per `render.yaml`), and the sync locking is never exercised. Run that one test against a Postgres service in CI.
3. **`backend/alembic.ini`: add `path_separator = os`.** One line, removes 7 warnings.
4. **starlette `TestClient` deprecation.** Install `httpx2` (or pin) before a Starlette bump turns the warning into an error.
5. **33 outdated Flutter packages.** Low risk. Look at `drift` / `drift_dev` (2.35 to 2.36) first, because they generate code and need a schema check.
