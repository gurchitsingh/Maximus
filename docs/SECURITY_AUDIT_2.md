# Security audit 2: backend, Android app and CI (2026-12-10)

Scope: `audit/cloudflare` at `3293f61` (backend, app, `.github/`, `render.yaml`, `tools/`). This is a second pass after the fixes from the first audit (docs/SECURITY_AUDIT.md, D57 to D60). It does not repeat anything that audit reported, or anything that D45, D48 or D57 to D60 fixed or accepted. A defect in one of those fixes counts as new, and the finding names the prior ID.

Method: the installed `security-audit` skill, run with its `quick` profile. Six hunters each covered one area: auth, data and chat, web and limits, Android app, supply chain and CI, and chained issues. Then one coverage critic ran, and every candidate went to one fresh verifier that had not hunted it. The run's files (coverage ledger, `findings.json`, prompts) live outside the repo, in `~/security-audit-skill/maximus-code/run-1/`, and both of the skill's validators pass on them. **No target code was executed.** This host has no OS-level sandbox: it is Windows and Docker is not running. So every finding below rests on a complete source trace that was checked twice, but none was reproduced. Each finding names the test that would confirm it. No deployed service was contacted.

Severity has the same meaning as in the first audit. **High** fully defeats a control with real consequences. **Medium** is a real boundary violation with limited reach or uncommon preconditions. **Low** is a weak control, or an availability or integrity problem with narrow reach. "Unverified" means the outcome depends on something outside the repo, and the finding names it.

No secret was found in tracked files.

## Summary

| ID | Severity | Area | Title | Status |
|---|---|---|---|---|
| M5 | Medium | Auth / email | Anyone can use up the global 80-mail daily budget, which blocks every user's reset and deletion mails for 24 hours (M3 fix incomplete) | Fixed |
| M6 | Medium (unverified) | Transport / limits | Per-IP limits key on the full IPv6 address, so one client with a /64 gets a fresh quota per address (gap in the H1 and M1 fixes) | Fixed |
| L13 | Low | Auth | A revoked refresh token can be replayed for up to 60 days to sign the real owner out of every session, even after a Google link or password reset | Fixed |
| L14 | Low | Auth | `DELETE /v1/me` checks the password without the sign-in failure limits (about 3600 guesses an hour instead of 50) | Fixed |
| L15 | Low | Chat / limits | Deleting an account erases that day's `chat_usage` rows, so the global daily chat cap stops limiting provider calls | Fixed |
| L16 | Low | Availability | `GET /v1/on-this-day` holds a DB connection during the Wikipedia call and never caches failures; impossible dates such as `02-30` are accepted (L4 variant) | Fixed |
| L17 | Low | Account transfer | Sync records and chat planted by a pre-registrant (D48) stay in the account after the real owner takes it over | Open (owner decision). Plan: in the Google-link branch that clears a password, delete the account's `user_records`, `user_chat_messages` and `chat_usage` and set `purged_seq = sync_seq` in the same transaction (D61) |
| L18 | Low | Android | A refresh that finishes after sign-out writes a live refresh token back, so the app opens signed in again | Open. Plan: server signout revokes the presented token's whole `family_id`; the app adds a session generation that `clear()` bumps and `_refresh`/`refreshUser` check before saving (D61) |

Counts: Critical 0, High 0, Medium 2, Low 6. IDs continue from the first audit.

---

## M5. Anyone can use up the global 80-mail daily budget, which blocks every user's reset and deletion mails for 24 hours

- **Where:** `backend/app/services/auth/mailer.py:88-91` (`deliver` drops the mail past `limits.mail_budget.check("all")`), `backend/app/services/auth/limits.py:30` (one global key, 80 per rolling 24 h), `backend/app/config.py:83-84` (5 per address, 80 in all), `backend/app/routers/web.py:94-114` (deletion form), `backend/app/routers/auth.py:111-118` (forgot-password).
- **What is wrong:** The M3 fix added a global budget, but no per-requester daily cap sits in front of it. The only per-IP limits on the two mail routes are per minute: `auth_ip` and `web_form_ip`, 10 a minute each, in separate buckets. The per-address cap (5 a day) means one requester needs only about 16 account addresses to fill the whole budget. Past the budget, `deliver` drops the mail and logs a warning, while the page still says "Check your email" and the API still answers 202. The docstring says the budget exists so that "a flood cannot use up the provider quota that real resets and deletions need". The flood now uses up the budget instead, with the same result.
- **Exploit:** Collect 16 addresses that have accounts. Sign-up's 409 confirms existing ones (accepted under L8), or you can create throwaway accounts: 5 per IP per day, about 10 with the `ensure_open`/`add` race at `auth.py:81-83`. Send 3 deletion-form requests and 2 forgot-password requests for each address. That is 80 requests, about 5 minutes from one IP. For the next 24 hours no user gets a reset or deletion mail, and the email deletion path is the Play Store one. Repeat daily. A variant: 5 anonymous requests for one address block that address from getting any link for 24 hours.
- **Confirm with:** a test next to `test_m3_global_mail_budget_drops_mail_and_warns` (`backend/tests/test_security_fixes.py:317`). Keep the real limits and rotate `X-Forwarded-For` with `trusted_proxy_hops=1`. Fill the budget from 16 accounts, then check that a 17th user's forgot-password returns 202 and sends no mail.
- **Smallest fix:** Add a per-client-IP daily cap on mail requests (for example 10 per IP per 24 h), shared by `/v1/auth/forgot-password` and `/account/delete/request`, and check it before the per-address and global limiters. Set `MAIL_DAILY_BUDGET` close to the real Resend quota, so the global drop is a last resort that alerts rather than the normal throttle.

## M6. Per-IP limits key on the full IPv6 address (unverified)

- **Where:** `backend/app/services/auth/deps.py:25-38` (`client_ip` returns `entries[-hops][:64]` or the peer string as is), used by `routers/auth.py:17` and `:80-83`, `routers/web.py:98`, `:132` and `:158`, `services/chat/service.py:75-76` and `:135`, and `main.py:64`. `backend/app/services/ratelimit.py:22-35` gives every new key an empty queue.
- **What is wrong:** The H1 fix chooses the right `X-Forwarded-For` entry, but nothing parses or groups the address. `ipaddress` is not imported anywhere in `backend/app`. An IPv6 user normally controls at least a /64 and can pick any source address in it, so every address is a new key with a full quota.
- **Exploit:** From one host with an IPv6 /64, rotate the source address on each request. This brings back what the M1 caps were meant to stop: 5 sign-ups and 40 chats per IP per day stop binding, one host can use up the 200-chat global cap, and the auth (10/min), web-form and GET (120/min) limits are lifted for that client. Global and per-address limits still hold: the mail budget, 5 mails per address, and 50 sign-in failures per email per hour.
- **Unverified:** Whether the Render service accepts IPv6 clients (an AAAA record on the host or a custom domain), and whether the client's IPv6 address is the `X-Forwarded-For` entry that `TRUSTED_PROXY_HOPS` selects. To check, the owner runs a DNS lookup for AAAA, makes one `GET /healthz` from their own IPv6-only connection, and reads the once-per-process `x-forwarded-for entries=` log line together with the request log.
- **Smallest fix:** In `client_ip`, parse the chosen entry with `ipaddress.ip_address` (fall back to the peer when it fails to parse) and unwrap `ipv4_mapped`. For other IPv6 addresses, return `str(ip_network(f"{addr}/64", strict=False))`. Add a test that two addresses in one /64 share the sign-up count.

## L13. A revoked refresh token can be replayed for up to 60 days to sign the real owner out of every session

- **Where:** `backend/app/services/auth/service.py:179-183` (every revoked row runs `revoke_all`), `:72-74` (`revoke_all` marks rows revoked and sets `tokens_valid_after`), `backend/app/services/auth/deps.py:68`, `backend/app/jobs.py:29` (rows are deleted only after `expires_at`), `backend/app/services/auth/tokens.py:14` (60-day TTL). `family_id` (`models/accounts.py:35`) is never queried.
- **What is wrong:** Reuse detection treats every presentation of any revoked, unexpired refresh token as fresh theft and revokes every session of the user. That includes tokens revoked on purpose by a Google link (D45/D60, `service.py:153`) or a password reset (`:239`). Since the M2 fix, each replay also kills the owner's access tokens at once. A password reset cannot stop it, because `revoke_all` marks rows instead of deleting them.
- **Exploit:** An attacker signs up with `victim@gmail.com` (D48) and keeps refresh token R. The victim signs in with Google, the account is linked, and R is revoked, as D45 intends. From then on, one `POST /v1/auth/refresh` with R a minute (well under 10/min per IP) signs the victim out on every device: the app clears the session on the 401 (`app/lib/data/api/auth_tokens.dart:147-151`). This continues until R expires. The same lever stays with a refresh-token thief after the victim resets the password. Nothing is read and no data is lost. The victim just cannot stay signed in. `test_auth.py:330` already replays R after a link but never checks the owner's session.
- **Smallest fix:** In `refresh()`, when the row is revoked and `row.revoked_at <= user.tokens_valid_after` (an earlier revoke-all already handled it), return `token_reused` without calling `revoke_all` again. For other reuse, revoke only rows with the same `family_id`. Extend `test_google_link_drops_the_password` to check that the owner's session survives the replay.

## L14. `DELETE /v1/me` checks the password without the sign-in failure limits

- **Where:** `backend/app/routers/auth.py:132-138` (only `limits.account_writes`, 60 a minute per account; the `me` router at `:30` has no `auth_ip`), `backend/app/services/auth/service.py:245-250` (`passwords.verify`, 401 on a mismatch, nothing counted). Compare `service.signin` at `:114-128` and `limits.py:21-23`.
- **What is wrong:** D59 caps password guessing at 5 failures per 15 minutes per (email, IP) and 50 an hour per email, but only on `/signin`. `DELETE /v1/me` checks the same password with neither limiter, so it is a second, weaker password oracle.
- **Exploit:** Someone holding a victim's access token (stolen phone, or a refresh token that keeps minting new ones) sends `DELETE /v1/me` with up to 60 wrong guesses a minute, about 3600 an hour. The sign-in lock never trips. A right guess both confirms the password, which may be reused elsewhere, and deletes the account in the same request. Argon2id and the 10-character minimum mean only weak passwords fall, and refresh-token reuse detection limits how long a stolen session lasts once the victim's own app refreshes.
- **Smallest fix:** In `delete_me`, take the `Request`. Before `passwords.verify`, call `ensure_open` on each pair from `limits.signin_keys(user.email, client_ip(request))`, and on a wrong password call `add` on each, as `signin` does. Test: the 6th wrong `DELETE` from one IP returns 429.

## L15. Deleting an account erases that day's `chat_usage` rows, so the global daily chat cap stops limiting provider calls

- **Where:** `backend/app/services/chat/usage.py:64-65` (`used_today_all` is `SUM(chat_usage.count)` for the day), `backend/app/services/auth/service.py:257-262` (`delete_user` deletes `ChatUsage`; the FK at `models/chat_usage.py:20` also cascades), `backend/app/services/chat/service.py:92` (the global cap check).
- **What is wrong:** The 200-per-day global cap is the only chat limit stored in the database, and it is built from per-user rows that account deletion must erase. Deleting an account takes its replies out of the day's total. D31 chose `SUM` when the rows were keyed by install hash. Migration 0003 re-keyed them by user, and no decision accepts deletion lowering the count.
- **Exploit:** Sign up, send 20 chats, delete the account with its own password, sign up again, and repeat. The global sum stays near zero while every reply is a real provider call. What remains are the in-memory per-IP caps (40 chats and 5 email sign-ups a day). They reset when the free instance sleeps (accepted in D57), and Google sign-ups are not counted at all (`routers/auth.py:94`). With a few IPs, provider calls in a day are no longer bounded by 200. When the provider quota runs out, everyone gets `providers_down`, and there is real spend if a paid key is set.
- **Smallest fix:** Keep a separate global counter that no user owns, for example `chat_usage_global(day PRIMARY KEY, count)`. Increment it in `usage.add_one` with an atomic upsert, and read it in `used_today_all`. Test: chat N times, delete the account, and `used_today_all` still reports N.

## L16. `GET /v1/on-this-day` holds a DB connection during the Wikipedia call and never caches failures

- **Where:** `backend/app/routers/v1.py:19` (`DATE_RE` accepts `02-30`, `02-31`, `04-31`, `06-31`, `09-31`, `11-31`), `backend/app/services/otd.py:49-54` (`db.get` and a full `served_titles` load, then `fetch_wikipedia` with an 8 s timeout and no commit before it), `:55-72` (a failed or empty fetch is never stored), `backend/app/db.py:60` (pool 5, `max_overflow=0`). The L4 fix exists only in `chat/service.py:105-107`.
- **What is wrong:** This is the L4 pattern on an anonymous route. A pooled connection stays checked out across a blocking outbound call, and a date that never caches, such as an impossible one or any date during a Wikipedia outage, repeats the full content load and the outbound call on every request.
- **Exploit:** Send concurrent `GET /v1/on-this-day?date=02-30` requests, within the 120 GETs per minute per IP. A handful in flight hold all 5 connections for up to 8 s each, so sign-in, sync and chat wait for the 30 s pool timeout and fail. The attacker's volume also turns into Wikipedia requests sent under the app's User-Agent. The effect stops when the requests stop.
- **Unverified:** How Wikipedia's `onthisday/selected` endpoint answers `02/30`, and how slowly. This decides how much concurrency is needed, not whether the connection is held.
- **Smallest fix:** Call `db.commit()` before `fetch_wikipedia`, as chat does. Reject impossible dates with 422 (`datetime.strptime(f"2000-{date}", "%Y-%m-%d")`). Optionally, remember a failed fetch per date for a few minutes.

## L17. Sync records and chat planted by a pre-registrant (D48) stay in the account after the real owner takes it over

- **Where:** `backend/app/services/auth/service.py:152-155` (the Google link clears the password, revokes sessions and sets `google_sub`, but touches no data), `:232-240` (reset keeps the data too), `backend/app/services/sync.py:166-173` (last writer wins) and `:196` (`updated_at` clamped only to now + 5 min), `app/lib/data/sync/sync_dao.dart:146-150` and `:214-215` (a superseded tombstone deletes the local row), `backend/app/services/chat/history.py:23`.
- **What is wrong:** D45 treats the pre-registered password as untrusted and removes it, but keeps every record and chat turn the pre-registrant wrote under that account.
- **Exploit:** An attacker registers `victim@gmail.com` before the victim does (D60 limits this to Gmail and Workspace addresses). The attacker pushes tombstones and rows for public title slugs and lesson ids, sets settings, and stores chat. Later the victim signs in with Google from a phone that already has study data. On the first sync the phone's older rows lose to the planted ones, and the planted tombstones delete the victim's study list, ratings and progress on the phone. The planted settings are applied, and the planted chat turns (last 5 days) appear as the victim's own history and are replayed to the model. The injection pre-filter at `prompt.py:121` drops obvious injection text. This is integrity only: the attacker reads nothing after the link. Quiz results have random ids and cannot be targeted.
- **Smallest fix:** On the link branch that removes an unverified password, in the same transaction, delete the account's `user_records`, `user_chat_messages` and `chat_usage` rows, and set `purged_seq = sync_seq` so other devices reset. **Owner decision:** this also wipes the data of a genuine email user who later uses Google (the D45 "gave up" case).

## L18. A refresh that finishes after sign-out writes a live refresh token back

- **Where:** `app/lib/data/api/auth_tokens.dart:136-146` (`_refresh` calls `save(grant)` after its await without checking anything), `:119-122` (`clear()` ignores `_inflight`), `app/lib/features/auth/auth_controller.dart:121-131` (`signOut` revokes the token currently in storage and does not wait for an in-flight refresh), `:108` (`refreshUser` calls `saveUser` after its await), `backend/app/services/auth/service.py:194-198` (signout revokes only the exact token, not its family).
- **What is wrong:** A refresh started before sign-out is not tied to the session it began in. If the server rotates T1 to T2 before the signout arrives, signout with T1 does nothing and T2 stays valid for 60 days. When the refresh response lands after `clear()`, T2 and the user's id, email and name are written back to secure storage.
- **Exploit:** This is a race, not an attack. The user opens Settings with an expired access token, which starts a refresh, and taps Sign out at once on a slow network or a cold Render start (`receiveTimeout` is 20 s). The screen says signed out, but the next launch restores the session. Sync pulls the account's data back and chat works. Someone who signed out before handing over the phone is still signed in.
- **Smallest fix:** Add a session generation counter to `AuthTokens`. `clear()` increments it and drops `_inflight`, and `_refresh` and `refreshUser` discard their result when the generation changed (best effort: sign out the new token). On the server, make signout revoke every token with the presented token's `family_id`.

---

## Looked at and not a finding

Two candidates were rejected by their verifier and are kept as hardening:

- **Unpinned pip in secret-bearing jobs.** `.github/workflows/purge.yml:19-20` sets `DATABASE_URL` at job level, and `:36` runs `pip install -r backend/requirements.txt` (only `>=` ranges, no hashes) every day. The Render build does the same with every runtime secret (`render.yaml:18`). No lower-trust principal of this system can influence what gets resolved: the only path is an upstream PyPI compromise, and the first audit accepted the ranges. Still worth doing: a small hash-locked purge requirements file (`sqlalchemy`, `psycopg[binary]`, `pydantic-settings`) installed with `--require-hashes --only-binary :all:`, plus a `pip` entry in `.github/dependabot.yml`.
- **Backups versus the privacy promise.** `backend/tools/backup.ps1:14-15` and `:47` keep full dumps for 28 days inside the checkout, while `backend/app/templates/privacy.html:45` says "We keep no copy." Only the trusted operator is involved, and `backend/DEPLOY.md:137-138` already asks for the policy to say so. This is a wording task on a draft policy. Also: move the default `OutDir` out of the repo (the checkout is in a OneDrive-synced folder), and re-apply deletions after any restore.

## Hardening notes (not findings)

- `RateLimiter.ensure_open` and `add` are separate steps, so concurrent requests can overshoot the 5 sign-ups per day (to about 10) and the 5-failure sign-in lock (`routers/auth.py:81-83`, `services/chat/service.py:76`, `:135`).
- Google sign-in creates accounts that do not count toward the per-IP sign-up cap (`routers/auth.py:94`).
- The Google link does not burn outstanding reset or delete email tokens, so an old reset link can give a linked account a password again.
- `google.py` `owns_email` trusts any `hd` claim without checking that it matches the email's domain (D60 accepts Google's behaviour).
- `GET /reset-password` and `GET /account/delete/confirm` are outside the `/v1/` GET limiter. `/v1/catalogue`, `/v1/feed` and `/v1/credits` run a full content load on every request (`services/store.py:65-70`).
- When the limiter table is full it sweeps 100 000 keys under a lock on the event loop, and evicting the oldest half can reset long-window counters (`services/ratelimit.py:26-33`).
- `backup.ps1:38` passes the DB URL, password included, on the `pg_dump` command line. Use `PGPASSWORD` or a pgpass file.
- `purge.yml`: bind the secret to a GitHub Environment limited to `main`, at step level. The public run log prints row counts.
- `docs/schemas/common.schema.json:111-112`: `license_url` and `source_page_url` have no `^https://` pattern (the app filters schemes anyway). `app/android/gradle/wrapper/gradle-wrapper.properties` has no `distributionSha256Sum`.
- App: `openExternal` also accepts `http://`. No `FLAG_SECURE`, so the recents thumbnail shows chat and email. `ChatController.build` does not bump `_epoch` on an account change.
- Stale text: `services/chat/service.py:32` says 200 chats per IP, but `config.py:64` is 40. `backend/DEPLOY.md` section 8 still says the purge job skips without its secret.

## Not covered in this pass

The `quick` profile runs one hunter wave. The final critic found three gaps, recorded as deferred for the next pass:

1. **Chat provider failures are not counted** (`services/chat/providers.py` was not reviewed). A 503 after every provider fails adds nothing to the daily caps, so failed calls, which may be billed, are bounded only by the per-minute limits.
2. **Sync write cost and storage growth.** `parse_push_body` parses and validates up to 512 KB on the event loop (`routers/sync.py`). Per-user live rows, chat growth and total storage across many free accounts were not checked against the Neon free tier.
3. **"Clear my data"** (`app/lib/features/settings/clear_data.dart`) writes tombstones without stopping sync or bumping its epoch, so a pull in flight could bring rows back. The dialog's promise was not checked against what propagation deletes.

Also not checked: everything in the first audit's "Could not check" list, plus the two deployment facts above (IPv6 reachability for M6, and Wikipedia's response for impossible dates for L16).

## Suggested order

1. M5: per-IP daily mail cap in front of the budget.
2. M6: check AAAA and the forwarded address. If IPv6 reaches the app, group keys by /64.
3. L13 and L18 share a root cause: revocation is not scoped to the token family. Fix the server side (family-scoped reuse and signout), then add the app's session generation.
4. L14, L15 and L16 are small, local fixes.
5. L17 needs an owner decision on wiping a linked account's data.
6. Run the "Confirm with" tests once a sandbox (or a normal dev run of `pytest` and `flutter test`) is available, and do the three deferred units in the next pass.
