# Google Play Data safety form: proposed answers

Derived from the code and docs on 2026-11-25 (CONTRACTS 11, 14 to 17, BACKEND.md, `AndroidManifest.xml`,
`pubspec.yaml`). **Source status:** Play rules and definitions below were read on
https://support.google.com/googleplay/android-developer/answer/10787469 and the provider terms on the linked pages on
2026-12-10. Anything still marked UNVERIFIED was not found there.
**The owner is responsible for the final answers.** Anything marked UNVERIFIED or TODO needs a decision first.
The form must match the privacy policy (`PRIVACY_POLICY.md`).

VERIFIED definitions (https://support.google.com/googleplay/android-developer/answer/10787469): **Collect** = transmitting data from the app off the user's device. **Share** =
transferring collected data to a third party, including server to server. Not "sharing": transfers to a **service
provider** (processes user data on behalf of the developer and on the developer's instructions), for legal purposes,
after a user-initiated action or prominent in-app disclosure and consent, or of fully anonymised data.

## Section 1: Data collection and security

| Question | Answer | Basis |
|---|---|---|
| Does the app collect or share any required user data types? | **Yes** | Accounts are required; email is sent to the server |
| Is all user data encrypted in transit? | **Yes** | All app traffic is HTTPS; HSTS in production; cleartext only in debug builds (CONTRACTS 11, DEPLOY.md 11). Confirm after deploy that no code path uses `http://` |
| Do you provide a way for users to request data deletion? | **Yes** | In-app Settings, Delete my account; web page `/account/delete` (see `ACCOUNT_DELETION.md`) |

## Section 2: Data types

Permissions in the manifest: `INTERNET` only. No location, contacts, camera, microphone, storage or advertising id.
No analytics, ads or crash-reporting SDK (`pubspec.yaml` dependencies: `google_sign_in`, `dio`, `drift`,
`flutter_secure_storage`, `connectivity_plus`, `flutter_tts`, `cached_network_image`, `url_launcher`, `flutter_svg`
and UI libraries). `flutter_tts` speaks text on the device only. UNVERIFIED: re-check transitive plugins in the
release build (for example run the Play pre-launch report) before submitting.

| Data type (Play category) | Collected | Shared | Optional or required | Purpose | Notes |
|---|---|---|---|---|---|
| Personal info: **Email address** | Yes | No | Required | Account management; App functionality | Used to sign in and send reset or deletion mail. Resend sends those mails for us: a service provider, so not "shared" |
| Personal info: **Name** | Yes | No | Optional | Account management | Display name typed at sign-up (optional), or the name on the Google profile. Stored up to 80 characters |
| Personal info: **User IDs** | Yes | No | Required | Account management; App functionality; Fraud prevention, security | Server account id; Google account id (`sub`) when Google is used |
| Personal info: password | Yes | No | Required for email accounts | Account management | Stored only as an Argon2id hash. Play has no separate "password" type. TODO owner: where to declare it. UNVERIFIED: the Data safety page was searched for "password" and "hash" and names no data type for it; the nearest types are User IDs and Personal info "Other info" |
| App activity: **App interactions** | Yes | No | Required (for sync) | App functionality | Study list, ratings, lesson progress, quiz results, saved and liked feed cards, onboarding picks. Settings (theme, text size, voice) can be declared here too. Play's "Other actions" covers in-app actions not listed elsewhere (its examples include likes); "App interactions" covers visits and taps. Declaring both is reasonable. TODO owner |
| Messages: **Other in-app messages** | Yes | See next row | Optional (chat is opt-in) | App functionality | Chat questions and answers, kept 5 days. Play lists chat content under "Other in-app messages"; "Other user-generated content" is only for content not listed elsewhere |
| Chat text sent to AI providers | Yes | **Yes, proposed** | Optional | App functionality | OpenRouter and Google Gemini receive the question, the lesson text and the last few turns (no email or id). See "AI provider terms" below: the free Gemini tier uses content for Google's own products, so the service-provider exemption does not fit it. TODO owner decision |
| Location (any) | No | No | n/a | n/a | Not requested |
| Financial info | No | No | n/a | n/a | No payments or ads |
| Health and fitness | No | No | n/a | n/a | |
| Contacts | No | No | n/a | n/a | |
| Photos and videos; Audio files; Files and docs | No | No | n/a | n/a | |
| Calendar | No | No | n/a | n/a | |
| Web browsing history | No | No | n/a | n/a | The app opens privacy and deletion links in the browser; it does not read history |
| App info and performance: crash logs, diagnostics | No | No | n/a | n/a | No SDK in the app. The server logs errors and timings only (no email, no chat text) |
| Device or other IDs | No | No | n/a | n/a | The install id is random, local only and never sent. No advertising id. IP addresses: Play says to declare them according to how they are used (for example as location when used to find location). The server uses the client IP for rate limits and sign-in lockout, not location. Render keeps logs 7 days on Hobby (https://render.com/docs/logging) and keeps device/IP data as long as it needs it (https://render.com/privacy). TODO owner: whether to declare a type for this; UNVERIFIED which type, the Play page names none |
| Search history in the app | No | No | n/a | n/a | No search is sent to the server |

## Section 3: Per-type questions the form will ask

- **Is this data processed ephemerally?** No for all rows above (it is stored). Chat sent to AI providers is
  stored by us for 5 days; for provider retention see "AI provider terms".
- **Is this data required or optional?** As in the table.
- **Why is this data collected? / shared?** As in the table. None of it is used for advertising, marketing,
  analytics or developer communications. Do **not** tick Advertising or marketing, Analytics, or Personalization.
  (Match percentages are computed on the phone.)

## Section 4: Security practices and deletion (the form's extra questions)

| Question | Answer |
|---|---|
| Data encrypted in transit | Yes |
| Users can request data deletion | Yes: in the app and at `https://maximus-api.onrender.com/account/delete` (TODO final URL, see `ACCOUNT_DELETION.md`) |
| Committed to the Play Families Policy | No (the app is not designed for children; owner confirms, see PRIVACY_POLICY "Children") |
| Independent security review (MASA badge) | No, unless the owner buys one. The planned security audits are not that |

## AI provider and host terms (read 2026-12-10)

| Provider | What its pages say | Source |
|---|---|---|
| OpenRouter | Does not store prompts or responses unless you opt in (CSAM screening excepted); keeps request metadata. Each model provider has its own retention and training policy; account settings and per-request zero-data-retention can restrict routing | https://openrouter.ai/docs/guides/privacy/data-collection, https://openrouter.ai/docs/guides/privacy/provider-logging, https://openrouter.ai/privacy |
| OpenRouter model | The configured `meta-llama/llama-3.3-70b-instruct:free` had **no endpoints** and was absent from the model list on 2026-12-10, so no provider's data policy could be read. TODO owner: choose a model, then read its policy | https://openrouter.ai/api/v1/models |
| Gemini, free tier | Content and responses are used to provide, improve and develop Google products; human reviewers may read them; "Do not submit sensitive, confidential, or personal information to the Unpaid Services" | https://ai.google.dev/gemini-api/terms (redirects to aistudio.google.com; effective 2026-03-23) |
| Gemini, abuse monitoring | Prompts, context and output kept 55 days; the page does not say which tier | https://ai.google.dev/gemini-api/docs/usage-policies |
| Resend | Processor under its DPA. Email and log data kept 30 days (Free plan); backups 7 days; remaining data deleted within 90 days of account termination | https://resend.com/security, https://resend.com/legal/dpa |
| Render | Processor for customer data under its DPA | https://render.com/dpa |
| Neon | Terms apply the Databricks DPA; neon.com/privacy-policy redirects to the Databricks notice, which excludes customer-uploaded data | https://neon.com/platform-terms, https://www.databricks.com/legal/privacynotice |

**Gemini terms the owner must resolve before launch** (TODO owner, same terms page):

- You must be 18 or older to use the API, and it must not be used in an app directed towards, or likely to be accessed
  by, people under 18.
- Only **Paid Services** may be used when the app is available to users in the European Economic Area, Switzerland or
  the United Kingdom.
- Options: paid Gemini, remove the Gemini fallback, or restrict audience and countries to fit. Also update
  `PRIVACY_POLICY.md` to match.

## Open questions

1. TODO owner: AI providers as "shared" (proposed), or rely on the user-consent exemption with a prominent in-app disclosure (https://support.google.com/googleplay/android-developer/answer/10144311).
2. UNVERIFIED: category for the password (see its row).
3. TODO owner: whether to declare anything for IP addresses (see "Device or other IDs").
4. Backups keep data up to 28 days after deletion. Play allows retention for legitimate reasons if users are clearly told, for example in the privacy policy (https://support.google.com/googleplay/android-developer/answer/13327111); `PRIVACY_POLICY.md` discloses it. UNVERIFIED: the page does not mention backups by name.
5. Re-fill this form whenever the code changes what is collected (for example if analytics or crash reporting is added).
