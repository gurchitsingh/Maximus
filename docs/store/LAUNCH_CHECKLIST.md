# Play Console launch checklist (new personal developer account)

**Source status.** Rules marked VERIFIED (or in a section headed "verified") were read on the official page at the
URL beside them on 2026-12-10. Anything still marked UNVERIFIED was not found on a page; the note says what was tried.
Play changes these pages often, so recheck in the Console on the day you use them. Never commit keystores, `key.properties` or passwords (`.gitignore` already lists
`*.jks` and `key.properties`).

## 0. Blockers found in this repo (fix before any upload)

- [ ] **No upload key yet.** `build.gradle.kts` now reads `app/android/key.properties` and falls back to the debug
      key when the file is missing, so a build without the key succeeds but Play rejects it. Create the upload key
      (section 4, steps in `docs/RELEASE.md`).
- [ ] The backend is **not deployed yet**. It is ready to deploy (region Singapore): follow `docs/DEPLOY.md`
      section 6. The privacy and deletion URLs must work before you fill the forms.
- [ ] **No title is published** (all 31 files in `backend/data/titles` are `draft`), so a production server shows an
      empty catalogue until you review and publish them (`docs/DEPLOY.md` 6.5).
- [ ] **Image storage is undecided** (DECISIONS D44, `backend/DEPLOY.md` 10): `/media` images 404 on Render's free disk, and title files
      still point at the emulator address `10.0.2.2`.
- [ ] Final app name and package id (`com.gurchit.maximus.maximus`) are undecided; the package name is permanent once uploaded.
- [ ] Privacy page and deletion page need the edits listed at the end of `PRIVACY_POLICY.md`.
- [ ] Security audits: `docs/SECURITY_AUDIT.md` and `SECURITY_AUDIT_2.md` exist; the client IP check on the live
      server (M6, `docs/DEPLOY.md` 7) is still open.

## 1. Account (Play rules, verified 2026-12-10)

| Step | Rule | Source |
|---|---|---|
| One-time fee | US$25 registration fee, one time. Mastercard, Visa, American Express, Discover (US only), Visa Electron (outside the US). No prepaid cards | https://support.google.com/googleplay/android-developer/answer/6112435 |
| Age and agreement | At least 18; accept the Developer Distribution Agreement | same page |
| Identity | Link a Google Payments profile; a personal account without a verified one must provide an official government ID. Google may require a government ID and a credit card, both in your legal name; if the information is invalid the fee is not refunded | same page and https://support.google.com/googleplay/android-developer/answer/10841920 |
| Contact | A developer email shown on Google Play and a contact email and phone not shown on Play, verified by 6-digit codes. Phone verification cannot start until identity and device verification are done | https://support.google.com/googleplay/android-developer/answer/10841920 |
| Shown publicly | Legal name and address (from the Payments profile) are listed under information shown on Google Play. TODO owner: accept this before registering | same page |
| Device verification | New personal accounts must verify access to a real Android device with the Play Console mobile app before they can make an app available | same page |
| Documents (India) | ID: Indian passport, driving licence, Voter ID or PAN card. Address proof with the same name and address, issued within the last 90 days (utility bill, bank or card statement, insurance statement, or ID showing the address). The page differs by country; this is the India text it served to this PC | https://support.google.com/googleplay/android-developer/answer/15633622 |

- [ ] Choose the developer name carefully: it is shown on the listing and must appear in or match the privacy policy.

## 2. Testing requirement for new personal accounts

**VERIFIED** (https://support.google.com/googleplay/android-developer/answer/14151465, verified 2026-12-10): personal developer accounts created after 13 November 2023 need a
**closed test with at least 12 testers opted in continuously for at least 14 days** before applying for production
access.

Also on that page: a tester who opts out and back in counts only if the 14 days are consecutive; apply from the
Dashboard ("Apply for production") and answer questions about the closed test, the app and production readiness;
review usually takes seven days or less, sometimes longer; internal testing has no requirement; open testing and
production need production access.

Plan: recruit 15 or more testers (a margin above 12), by Google Group or email list in the closed track. TODO:
who they are. Testers should use the app on real phones for the full period and give feedback you can cite in the application.

## 3. App content and forms (Policy, App content) (Play rules, verified 2026-12-10)

| Item | What to enter | Doc and source |
|---|---|---|
| Privacy policy URL | `https://maximus-api.onrender.com/privacy` (TODO owner: final). Active, public, non-geofenced, non-editable, not a PDF; also a link or text inside the app (Settings has it). It must name the developer or the app, give a privacy contact, state retention and deletion, and be labelled a privacy policy | https://support.google.com/googleplay/android-developer/answer/10144311 |
| Account deletion URL and answers | `/account/delete` and in-app path | `ACCOUNT_DELETION.md`; https://support.google.com/googleplay/android-developer/answer/13327111 |
| Data safety form | Required for closed, open and production tracks (apps only on internal testing are exempt) | `DATA_SAFETY.md`; https://support.google.com/googleplay/android-developer/answer/10787469 |
| App access instructions | Reusable login the reviewer can use; see below | https://support.google.com/googleplay/android-developer/answer/15748846 |
| Ads | No ads | |
| Content rating | IARC questionnaire in Play Console; misrepresenting content can lead to removal or suspension | `STORE_LISTING.md`; https://support.google.com/googleplay/android-developer/answer/9859655 |
| Target audience | TODO owner. If any selected age group includes children, the Families policy applies. See also the Gemini age rule in `DATA_SAFETY.md` | https://support.google.com/googleplay/android-developer/answer/9893335 |
| Store listing | Name (30 characters), short (80) and full (4,000) description, icon, feature graphic, 2 to 8 phone screenshots | `STORE_LISTING.md`; https://support.google.com/googleplay/android-developer/answer/9859152 |

### App access instructions for reviewers

VERIFIED (https://support.google.com/googleplay/android-developer/answer/15748846): sign-in details must be accessible at all times, reusable, valid regardless of user
location, provided in English, and must work without a 2-step or one-time code (give reusable credentials that
bypass them). For this app:

- [ ] Create a dedicated account such as `TODO-review@<your domain>` with a password of 10 to 128 characters.
      Because email verification was removed (D48) the account signs in at once, with no mail step.
- [ ] Put in the instructions: "Tap Create account or Sign in, choose email and password, and use the
      credentials below. Google sign-in is also available." Give email and password here in the Console only
      (never in git or chat).
- [ ] The account must keep working. Do not delete it, and keep its rate limits in mind (5 failed sign-ins per
      15 minutes per email).
- [ ] Say that the server is on a free tier and **the first request after idle can take about a minute**
      (`backend/DEPLOY.md` 11 item 1); the app shows a "Waking the server" state. Warm it up just before review.
- [ ] Say that chat has a daily limit per account (20 per UTC day) and may show "chat is resting" if the AI
      providers are unavailable.
- [ ] Reset-password email needs the mail provider to be live (Resend, `backend/DEPLOY.md` 5); not needed for review.

## 4. App signing and the upload key (Play rules, verified 2026-12-10)

Source: https://support.google.com/googleplay/android-developer/answer/9842756

- Use **Play App Signing**: Google holds the app signing key; you hold an **upload key** (RSA 2048 bits or more) and
  sign each bundle with it. A lost or compromised upload key can be reset: create a new key, export its certificate
  as PEM with `keytool`, "Request upload key reset". An app signing key you manage yourself cannot be reset if lost.
  The two keys should be different.
- Once an app is published to an open track the signing key is fixed (https://support.google.com/googleplay/android-developer/answer/9859348).
- [ ] Generate the upload keystore **outside the repo** (for example under `%USERPROFILE%\keys\`), back it up to
      a private place, and record its password in a password manager. Create `app/android/key.properties`
      (gitignored); `build.gradle.kts` already reads it. Exact commands: `docs/RELEASE.md`.
- [ ] After the first upload, copy the **app signing certificate SHA-1** from Play Console (Test and release,
      App integrity) into the Google Cloud **Android** OAuth client (`backend/DEPLOY.md` section 4). Without it Google
      sign-in fails in Play builds. Also keep the upload key's SHA-1 there if you test with it.

## 5. Build facts (Play rules, verified 2026-12-10)

| Item | Value now | Rule |
|---|---|---|
| Format | Build an **app bundle** (`flutter build appbundle`) | Build, sign and upload one app bundle; https://support.google.com/googleplay/android-developer/answer/9859152 |
| versionCode | `1` (from `version: 1.0.0+1` in `app/pubspec.yaml`) | Must increase with every update; maximum 2100000000 (same page). Bump the number after `+` for each upload |
| Package name | `com.gurchit.maximus.maximus` | Unique and permanent; cannot be deleted or re-used (same page). TODO owner |
| Target API | Flutter in this PC's SDK sets `targetSdkVersion = 36` (`flutter/packages/flutter_tools/gradle/.../FlutterExtension.kt`, version of the local SDK folder) | From 31 Aug 2026 new apps and updates must target Android 16 (API 36) or higher; the extension date, 1 Nov 2026, has passed. https://support.google.com/googleplay/android-developer/answer/11926878 |
| minSdk | `flutter.minSdkVersion` | No minimum for an app this size found (apps over 1 GB need API 21 or higher, https://support.google.com/googleplay/android-developer/answer/9859372). TODO owner: which Android versions to support |
| App size | not measured | Compressed download limit: 500 MB for the base module; a mobile-data warning above 200 MB (https://support.google.com/googleplay/android-developer/answer/9859372) |

- [ ] Recheck the target-API page on the day you build: Play raises the level yearly, and the Flutter SDK must be recent enough.
- [ ] Confirm the release build actually has `targetSdk` 36 (inspect the merged manifest in the built bundle).

## 6. Release track order (Play rules, verified 2026-12-10)

Sources: https://support.google.com/googleplay/android-developer/answer/9859348 (releases), https://support.google.com/googleplay/android-developer/answer/14151465 (testing requirement).

1. **Internal testing** (up to 100 testers, no extra requirements). Upload the first signed bundle here, install
   from the Play link, test sign-in (Google and email), sync, chat, deletion.
2. **Closed testing**, 12 or more testers for 14 or more consecutive days (section 2). A new release cannot be
   created while you have outstanding releases.
3. **Apply for production** from the Dashboard.
4. **Production.** A first release cannot use a staged rollout; staged rollouts work for updates only
   (https://support.google.com/googleplay/android-developer/answer/6346149). Use a staged percentage (for example 10 %, then raise manually: it does not increase by itself)
   from the second release on.
5. Open testing is optional and requires production access.

## 7. Pre-launch report (Play rules, verified 2026-12-10)

Source: https://support.google.com/googleplay/android-developer/answer/9842757

- Generated automatically when you upload a bundle, subject to device-lab capacity. It tests stability, Android
  compatibility, performance and accessibility; a crawler types, taps and swipes for several minutes.
- Test devices are in the United States; the app needs a main launch activity.
- Credentials: use a test account, not a real one. None are needed in this setting if you gave them on the App
  content page, or for "Sign-in with Google" (the crawler logs in automatically). Credentials are only typed into
  standard Android widgets; UNVERIFIED (inference): Flutter draws its own fields, so the crawler may not manage the
  email form. Mention the server's cold start.
- [ ] Read the report for every upload to closed testing and production; fix crashes and accessibility issues first.

## 8. Rollback plan (Play rules, verified 2026-12-10)

Sources: https://support.google.com/googleplay/android-developer/answer/6346149 (staged rollout), https://support.google.com/googleplay/android-developer/answer/16285429 (full rollout). Neither page offers any way back to an
older build other than halting. What exists:

- **Halt a staged rollout:** no further users get the version; those who have it keep it.
- **Halt a fully rolled-out release** (not for the first release on a track, not on internal tracks): the previous
  fully rolled-out version takes its place; users already updated stay on the halted version. A previous release
  with a policy violation cannot be used.
- **Fix forward:** build a fixed bundle with a **higher versionCode** and roll it out.

Plan:
- [ ] Keep the previous release's bundle and keystore reference so you can ship it again under a new versionCode if halting is not enough.
- [ ] First production release goes to everyone at once (no staged option); so test hard in closed testing.
- [ ] Server side: sync and API changes must stay compatible with older app versions (API is `/v1`; a breaking change needs `/v2`), so a halt does not break the old app.
- [ ] Deployment: Render `autoDeploy` is off; deploy the backend after CI is green (`docs/DEPLOY.md`), and run `backend/tools/backup.ps1` first. Render can roll back to a recent successful deploy (Deploys page, Rollback); it reuses that build but keeps most current settings, turns autodeploy off, and only reaches builds Render still retains (https://render.com/docs/rollbacks, verified 2026-12-10).
- [ ] Kill switch: nothing exists to disable the app remotely. TODO decide if one is needed.

## 9. Final pre-submit pass

- [ ] Privacy URL, deletion URL open in a private window on a phone, with the server asleep first.
- [ ] Data safety answers match the privacy policy and the shipped build (`DATA_SAFETY.md`).
- [ ] Content rating answers recorded; screenshots show no personal data.
- [ ] Credits screen present (CC BY-SA); store text does not claim more than the build does.
- [ ] Backups: run `backup.ps1` once, test one restore (`docs/DEPLOY.md` 4).
- [ ] Contact email set as `CONTACT_EMAIL` on Render so `/privacy` shows it.
