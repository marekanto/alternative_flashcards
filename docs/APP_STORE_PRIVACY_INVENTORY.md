# AltCards — source inventory and App Store privacy disclosure worksheet

**Audit date:** 2026-12-05  
**Source baseline:** main after PR #153 (profile-read code/migration) and PR #151 (report-led UGC publication code/migration), including root index.html, Capacitor 8.6.3, Supabase JS 2.120.0 and read-only production metadata; reviewed 5 December 2026. The PR #151 and #153 database migrations have not been applied to production.  
**Status:** evidence worksheet, not a completed App Store Connect submission or legal assessment.

## 1. Executive summary

AltCards processes account data, learning records, profile nicknames, XP/leaderboard information, voluntarily shared public decks and moderation data. It also makes user-triggered requests to Web3Forms, Wikimedia Commons and PONS. The legacy host-provided AI suggestion UI and bridge have been removed from the shared app source because AI features are deferred until after the initial mobile release. The current source contains no AI model client, AI SDK or request path that sends flashcard content to an AI provider.

The production Supabase project's database region is eu-north-1. RLS is enabled on the main user-data and moderation tables. Production still has broad SELECT access to `profiles` (anon/authenticated can read profile IDs, nicknames and created_at). PR #153 has merged a least-privilege migration and narrowed the app's startup query to `id,nickname`, but the migration has **not** been applied to production. Treat the live exposure as unresolved until the production migration is separately approved, applied and verified.

No analytics or advertising SDK is declared in package.json. That alone is not enough to sign off tracking or App Store disclosures: audit the final IPA, all included SDKs, provider configurations and privacy manifests.

## 2. Observed data-flow inventory

| Data / operation | Source evidence and destination | Purpose / visibility | Confidence and follow-up |
|---|---|---|---|
| Account email | Supabase Auth email/password signup, sign-in and session | Account access and authentication; not part of public profile table | Source use observed. Confirm Auth settings, confirmation/reset, region, logs, providers and retention. |
| Account identifier | Supabase Auth UUID used across profiles, app_states, xp_logs, shared_decks and moderation tables | Links account to account, state, XP and content | Observed. Linked to the user. |
| Profile nickname and created_at | public.profiles(id, nickname, created_at) | Nickname displayed in library/leaderboard | Production still has an unconditional SELECT policy and broad anon/authenticated table SELECT grants, so profile ID, nickname and creation date remain publicly readable. PR #153 narrows the app startup query and adds a migration limiting reads to own profile plus visible approved-deck authors and columns `id,nickname`; production DDL remains pending separate owner approval and verification. |
| Learning records | localStorage key altcards-v1; authenticated sync to public.app_states.state JSONB | Deck/card management, SRS, progress, preferences, offline use and sync | Source/table confirmed; app_states RLS owner policies present. Confirm backup/log/retention provider detail. |
| XP records | public.xp_logs (user_id, amount, date, created_at), read/insert via client and leaderboard RPC | Progress and leaderboard totals | RLS enabled with owner read/insert policies. Leaderboard RPC returns display data; inspect exact output and policy before final label. |
| Private decks/cards | stored locally; synchronized within app_states | Personal learning workspace | Contents may include any free-form text entered by user. Linked to account after sync. |
| Shared deck submission | public.shared_decks: author_id, name, lang, cards JSONB, status, timestamps; public copies via deck_copies | Voluntary public sharing and copying | The selected model is explicit versioned Community Rules acceptance plus a limited deterministic server-side filter; passing new/materially edited decks publish immediately without human pre-approval. PR #151 merged this code and migration, but migration `202612050004` is not deployed to production yet. Existing 50 approved decks must be preserved. |
| Moderation reports | public.ugc_deck_reports: target deck, reporter ID, reason, details, status, resolution notes, reviewer/time | Safety, policy enforcement, handling reports | Private table, direct client privileges revoked; moderator RPCs. Retention not yet selected. Reporter ID becomes NULL on account deletion; report/details remain. |
| User blocks | public.ugc_user_blocks: blocker ID, blocked user ID, created_at | Reciprocal hiding of public content | Private table; direct account deletion cascades blocks. |
| Author suspension | public.ugc_author_suspensions: target user, reason, suspended/lifted by/at/reason | Moderation enforcement | Private table; target account deletion cascades suspension. Moderator references may be set NULL. |
| Moderation audit | public.ugc_moderation_actions: actor, action, target deck/user/report, reason, metadata, created_at | Audit and accountability | Private table; history retained; actor/target/report IDs become NULL when related user/report is deleted. Retention period unresolved. |
| Feedback message and email | submitFbx sends message + Sync.user.email (or literal “Anonim” if signed out) to api.web3forms.com/submit | Voluntary feedback and support contact | Direct source evidence. Confirm Web3Forms role, recipient, domain restrictions, retention, location, transfers, subprocessors and abuse controls. Do not expose the embedded access key in docs or UI. |
| Image-search text | User-triggered Commons API search sends front text; then back text fallback; then first word of front in a later fallback | Find an image for a flashcard; thumbnail URL may be saved into card state | Direct source evidence. Confirm Wikimedia logging/retention/transfers. User text may be personal if they put personal data in a card. |
| PONS query | Card front text placed in URL query only when user opens PONS link | External dictionary lookup | User-initiated external navigation, not an API call made by AltCards. Distinguish from app's direct storage/processor relationships. |
| AI/model processing | No AI suggestion UI, host bridge, model client or AI SDK remains in the current shared app source/package | No first-party AI/model provider request is made by the current app source | Source-level verification; repeat dependency and final IPA/APK inventory before release. Do not reintroduce AI functionality before a separate product/privacy review. |
| Network/request metadata | Standard requests to Supabase and third parties | Service delivery, security and operations | Provider-side IP, user-agent, log and cookie processing not confirmed; obtain provider docs/settings before describing. |

## 3. Production database access findings

Read-only review of production metadata on 2026-12-05:
- Project: alternativeflashcardsDB; database region eu-north-1; Postgres 17.11.
- RLS is enabled on app_states, profiles, xp_logs, shared_decks, deck_copies and the UGC moderation tables.
- app_states has owner-scoped select/insert/update/delete policies.
- xp_logs has owner-scoped read/insert policies.
- deck_copies has owner-scoped policies, plus restrictive guard that only permits eligible copies of approved decks visible to the current viewer.
- shared_decks has legacy permissive public SELECT, narrowed by restrictive moderation visibility guard. Public viewers may read approved decks; pending/rejected/removed, suspended or reciprocally blocked authors' decks are hidden, while authors can read their own status.
- UGC reports, blocks, suspensions, moderators and audit tables have RLS enabled, no direct client policies and direct client privileges revoked; clients use controlled RPCs.
- Production `profiles` still has a public SELECT policy with USING(true), and anon/authenticated have table SELECT privilege. This exposes profile IDs, nicknames and created_at. PR #153 merged a transaction/preflight-guarded least-privilege migration and narrowed the app startup query; the production migration has not been applied. Do not mark the exposure remediated until the owner separately approves deployment and post-deploy verification passes.
- Production account deletion function and foreign-key behavior were inspected, but a disposable-account end-to-end deletion test has not yet been completed. That belongs to #134.

### Account deletion: observed database consequences

Current public.delete_user_account() deletes the caller's app_states row and then the auth.users row for auth.uid(). The foreign keys inspected show:
- CASCADE: profiles, app_states, xp_logs, bonus_grants, shared_decks where author_id is the deleted user, deck_copies where user_id or source deck is deleted, ugc_user_blocks (either side), ugc_author_suspensions (target), ugc_moderators (moderator account).
- SET NULL: shared_decks.moderated_by, ugc_deck_reports.reporter_id/reviewed_by, ugc_moderation_actions.actor_id/target_user_id/report_id, moderation grant/reviewer references.
- Shared source deck deletion cascades the deck_copies relationship, but copies already stored in another user's app_states are not directly removed by those foreign keys.
- All of the above is schema-level evidence, not proof of completed end-to-end behavior. Test in #134 with a disposable user only. Never delete the owner account as a test.

## 4. App Store Connect privacy-label worksheet

These are candidate categories for review, not final labels. Apple requires developers to disclose data collected by the app and third-party partners unless a defined exception applies. Even data used only for app functionality may need to be declared. Determine whether each recipient retains data beyond the real-time request needed to service it.

| Candidate Apple category | Data in AltCards | Likely linked to user? | Purpose candidate | Notes / not yet final |
|---|---|---:|---|---|
| Contact Info — Email Address | Supabase Auth email; feedback email field | Yes | App Functionality; Customer Support | Confirm provider retention and whether optional feedback meets every Apple optional-disclosure criterion before excluding anything. |
| Identifiers — User ID | Supabase Auth UUID, profile/app-state/XP/content references | Yes | App Functionality; Security | Internal account identifier; profile API currently public-reads it alongside nickname/created_at. |
| User Content — Other User Content | Deck names, flashcard fronts/backs/context, image URLs, report text, feedback text | Usually yes | App Functionality; User safety/moderation; Customer Support | Publicly shared decks intentionally become public after approval. Private decks remain in the account's learning state. |
| User Content — Other User Content / Customer Support | Report category/details and feedback text | Yes when reporter/account is known | App Functionality; Customer Support | Reports are private to moderators. Feedback is sent to Web3Forms. Verify exact category mapping in App Store Connect. |
| Usage Data — Product Interaction | Study progress, learning history, settings, XP events and leaderboard values | Yes | App Functionality; Product Personalization | Stored locally and synced to app_states; XP in xp_logs. Do not label Analytics merely because the app records study progress. |
| Diagnostics — Other Diagnostic Data | Provider/network logs, crash reports, SDK diagnostics | Unknown | App Functionality / Security | No first-party diagnostics SDK identified in package.json; provider/OS SDK collection not verified. Do not claim none without final build inventory. |
| Location | No location feature or location permission found in reviewed app source/config | Not observed | — | Recheck final IPA/APK permissions and SDKs. |
| Financial Info / Purchases | No purchase/subscription integration in reviewed source/package | Not observed | — | Recheck store billing configuration before submission. |
| Tracking / advertising | No analytics/ad SDK declared in package.json | Not observed in inspected dependency manifest | — | Must verify native archives, remote-hosted JS and each provider. Do not infer this from package.json alone. |

Apple's App Privacy definition of “collect” depends on sending data off-device and the app/provider being able to access it longer than needed to service the request in real time. For each optional external request, confirm provider logs and retention. Do not assume search terms are excluded just because the user triggers the request.

## 5. SDK, privacy manifest and build inventory

Source package manifest currently declares:
- @capacitor/core 8.6.3
- @capacitor/android 8.6.3
- @capacitor/ios 8.6.3
- @capacitor/cli 8.6.3
- @supabase/supabase-js 2.120.0
- esbuild 0.28.2

No analytics, advertising or AI SDK is declared in package.json. The legacy host-based AI suggestion UI and bridge were removed from root index.html; the current application source has no AI model request path. Recheck the final signed iOS archive and Android release artifact for any additional SDKs or host-injected code.

Apple's third-party SDK requirements explicitly list Capacitor as an SDK that requires a privacy manifest and signature when included in submitted apps. No app-level PrivacyInfo.xcprivacy was found by repository search. This is not conclusive proof that the final app bundle lacks a manifest, because an SDK/package can carry its own. Before submission:
1. Inspect the final Xcode archive and App Store Connect privacy report.
2. Confirm Capacitor's manifest and required signature are present and valid.
3. Review all SDK privacy manifests and required-reason API declarations.
4. Create an app-level manifest only after reviewing actual APIs and data collection; never invent Required Reason API declarations.
5. Re-run the report after dependency or native build changes.

## 6. Apple policy assessment

- **Guideline 1.2 — User-Generated Content:** AltCards' selected report-led model uses explicit versioned Community Rules acceptance, a limited deterministic server-side pre-post filter, user reports, reciprocal blocks and moderator post-publication removal/suspension. Apple does not require human pre-approval of every deck. PR #151 merged the application and migration changes, but the instant-publish migration is not yet deployed to production; verify it before claiming the production workflow is active. The owner personally monitors the approved contact mailbox and has selected an internal target of no more than 14 calendar days to acknowledge formal notices and communicate a reasoned decision/redress; the formal Article 16 notice channel is implemented and its live GitHub Pages → Web3Forms → mailbox delivery was owner-tested on 6 December 2026. Manual acknowledgement, reasoned decision/redress and uploader statement-of-reasons execution remain to be operationally tested.
- **Guideline 1.2.1 — Creator Content:** treat this as a material classification risk, not as safely inapplicable. AltCards users author and share flashcard decks that become content inside the app's structured learning experience. The exact classification should be raised in App Review notes / confirmed with Apple rather than asserted as exempt. Conservative release rule: all public deck content must remain within the app's final declared age rating, as required by the Community Rules. The limited server-side filter is not a comprehensive age/content classifier and cannot guarantee that above-rating material is blocked. If the final product permits above-rating content, assess Apple's content-identification and age-restriction requirements before enabling it; do not collect date of birth or implement an age gate without a separate necessity/privacy decision.
- **Guideline 5.1.1 — Privacy Policies:** the store metadata and app need an accessible policy explaining collection, uses, third parties, retention/deletion and how users can request deletion/revoke consent where applicable. Add public URLs only after owner/provider facts are verified.
- **App Store age-rating questionnaire (current Apple reference, 5 Dec 2026):** explicitly declare the `User-Generated Content` capability because the app contains a public shared-deck library. This capability alone does not force a 13+ rating: Apple's current rating table for iOS 26+ lists UGC among capabilities that can appear in a 4+ app, provided the actual content is suitable and has no objectionable material. The calculated rating still depends on the questionnaire's complete content descriptors and regional rules; do not assign a rating by assumption. AltCards does not provide direct messaging/chat, real-world shared location, or dating/relationship features; confirm these answers against the final binary. Since 19 Nov 2026 the questionnaire includes `Shared Location` and `Dating and Relationships`; Apple requires all apps to complete those declarations by 12 Jan 2027. On current product scope the expected answers are No. For devices on iOS 26 and later, global categories include 4+, 9+, 13+, 16+ and 18+; earlier OS versions may display the earlier rating scale, so use App Store Connect's generated regional result. Sources: https://developer.apple.com/help/app-store-connect/reference/app-information/age-ratings-values-and-definitions/ and https://developer.apple.com/help/app-store-connect/release-notes/

## 7. Open verification and owner decisions

### Required before publication
- [x] Owner confirmed the controller's Polish sole-proprietorship identity and supplied/approved the business address and privacy contact privately. Insert those values into the final public policy immediately before publication; they are intentionally omitted from this internal repository draft.
- [ ] Verify that the contact channel is actively monitored and has a named operational response owner before public release.
- [x] Preliminary mandatory-DPO screening documented in Section 11: on the currently inspected small scale and processing model, a mandatory appointment does not appear to be triggered by GDPR Article 37(1). This is a preliminary screen, not a binding legal opinion; reassess if scale, monitoring or special-category/criminal-offence processing changes. The controller's separate choice to appoint a DPO voluntarily remains open; do not publish a DPO contact unless one is actually appointed.
- [ ] Controller must approve and record the final Article 6 basis for each distinct purpose in the Section 11 worksheet. The candidate-basis analysis is drafted; where Article 6(1)(f) is selected, complete and retain the three-part legitimate-interest assessment before relying on it.
- [x] Supabase hosted Auth Dashboard review (owner-confirmed, read-only, 5 Dec 2026): Custom SMTP OFF; Confirm email OFF; Reset Password template is the default; Auth Audit Log writes to Postgres OFF; Site URL is `http://localhost:3000`; Redirect URLs are empty. No setting was changed. The actual password-recovery and native/browser return flows remain unimplemented and are tracked in #134. The built-in mailer is unsuitable for production email flows: Supabase currently restricts it to pre-authorized team addresses, a project-wide limit of 2 emails/hour and best-effort delivery without an SLA. Confirm email OFF means signup does not verify control of the supplied address. Do not enable confirmation or alter redirect URLs until #134 has a working delivery path and tested callback routes. Supabase DPA applicability to the owner's account/terms and the decision about subprocessor-update notices remain open.
- [x] Web3Forms Free plan, configured recipient (kept private in this repository), three-year retention setting, no optional integrations visible in the reviewed panel, and successful live GitHub Pages feedback delivery are recorded in Section 9. The explicit `Restrict to Domain` allowlist is Pro-only; it is not an outstanding Free-plan configuration item.
- [ ] Verify whether the current Web3Forms DPA was presented/accepted for this account and confirm the practical deletion/export workflow. The authorised subprocessor list and international-transfer terms are documented conservatively; the owner deferred written provider clarification about exact per-customer data routes.
- [x] Reviewed the current Wikimedia Privacy Policy/Data Retention Guidelines and PONS privacy declaration; endpoint-specific query logging/retention findings are recorded below.
- [ ] Obtain direct confirmation of API/dictionary query retention and relevant transfers from Wikimedia/PONS if they can provide it; do not infer endpoint behavior from general website or search-box rules.
- [x] Removed the legacy optional AI suggestion UI and host bridge from root index.html. No AI SDK, model client, native handler or source request path remains; AI features stay deferred until after the mobile release.
- [ ] Final archive review: Capacitor privacy manifest/signature, all bundled SDKs, required-reason APIs and Xcode report.
- [x] PR #153 merged (`d98e71d`): app startup now selects only `id,nickname`; a preflighted transactional migration limits direct profile reads to the user's own profile and authors with currently visible approved decks. **Production deployment is still pending**; keep this release gate open until the owner approves the live migration, the post-deploy privilege/policy checks pass, and author/leaderboard/profile behavior is verified.
- [x] Owner approved the Section 13 12/24-month moderation/notice retention schedule on 6 Dec 2026 as the implementation basis. Quarterly manual SQL preview/cleanup scripts are prepared; legal-hold IDs are excluded, and the apply script defaults to ROLLBACK. No production cleanup or pg_cron job has been run. Verify actual operation and provider-side deletion/export before publishing retention claims.
- [ ] Test account deletion with disposable user in #134; do not use owner's primary account.
- [x] Documented the Guideline 1.2.1 Creator Content risk and conservative rule that public decks must stay within the final app age rating (Section 12 / PR #145).
- [ ] Complete the final App Store Connect age-rating questionnaire and reflect Apple's generated rating; raise the 1.2.1 classification question in App Review notes rather than asserting the app is exempt.
- [x] Assign moderation queue monitoring and select an operational response target: the owner personally monitors the approved mailbox and has selected an internal maximum of 14 calendar days for acknowledgement and a reasoned decision/redress on formal DSA notices. The separate formal notice channel is implemented and its live form-to-mailbox delivery was owner-tested on 6 December 2026. Publish the approved direct contact route before release; the manual acknowledgement/decision/uploader-reasons workflow and the general DSA contact/Terms requirements remain to be operationally completed.
- [ ] Publish localized privacy policy and community rules; add accessible in-app links only after URLs/contact are live.
- [ ] Complete App Store Connect and Google Play privacy/data safety declarations based on final production build and provider confirmations.
- [x] Implemented in source: a standalone public DSA notice page (`dsa-notice.html`), linked from the app feedback/contact dialog and copied into the Capacitor build. It collects exact content location, a sufficiently substantiated explanation, notifier name/email subject to the narrow Article 16(2)(c) exception, and a good-faith statement. It reuses Web3Forms Free and clearly discloses that the on-screen success state is not an email receipt.
- [x] Production delivery test of the separate formal DSA form completed on 6 December 2026: owner submitted a non-sensitive test through GitHub Pages and confirmed arrival in the approved mailbox. This is separate from the generic in-app deck report and does not itself constitute an email acknowledgement to the notifier.
- [ ] Operationally test the manual receipt acknowledgement, reasoned decision/redress communication and (where applicable) Article 17 statement of reasons to an affected uploader. The internal 14-calendar-day target is not a statutory DSA deadline; act without undue delay and triage urgent notices sooner. The generic in-app deck report is not sufficient by itself.

### Evidence references
- Source: root index.html, package.json, package-lock.json, capacitor.config.json, src/supabase-global.js, scripts/build-mobile.mjs and native Android/iOS source/config.
- Backend: production project metadata, table/column metadata, RLS policies, grants, delete_user_account function and foreign-key deletion rules queried read-only on 2026-12-05.
- Official Apple references are linked below. Recheck at submission time because App Store requirements change.

## 8. Official references

- Apple App Review Guidelines: https://developer.apple.com/app-store/review/guidelines/
- Apple App Privacy Details: https://developer.apple.com/app-store/app-privacy-details/
- Apple third-party SDK requirements: https://developer.apple.com/support/third-party-SDK-requirements/
- Apple privacy manifest documentation: https://developer.apple.com/documentation/bundleresources/privacy-manifest-files
- GDPR consolidated text / Article 13: https://eur-lex.europa.eu/legal-content/EN/ALL/?uri=celex:32016R0679

## 9. Provider-document verification (2026-12-05)

### Supabase — live account, location, transfers, logs and backups (verified 2026-12-05)
- Live Supabase organization metadata confirms the organization plan is **Free**. The production project `alternativeflashcardsDB` is ACTIVE_HEALTHY, uses PostgreSQL 17.11 and has project region `eu-north-1`. No Storage buckets or objects were present in the production project when checked.
- Supabase's Data Residency FAQ (version 1, 6 October 2026) states that the selected AWS region hosts the PostgreSQL database, Auth service and Storage objects. The current DPA makes the explicit regional commitment for the primary database and its backups. The same FAQ/DPA state that project/account metadata, system or usage logs, telemetry and support records may be processed outside the selected project region; support staff are geographically distributed. Do not describe `eu-north-1` as a guarantee that every Supabase operation or log remains in that region.
- The FAQ identifies Supabase Pte. Ltd. (Singapore) as the primary processor under its agreements and Supabase, Inc. (United States) as providing technical support/operational services when necessary. Supabase states that transfers to Singapore and the US rely on Standard Contractual Clauses incorporated into its DPA. Consult the current [Supabase subprocessor list](https://supabase.com/legal/customer-resources/subprocessor-list) (latest linked version was updated 12 October 2026); it lists providers and processing locations, including multiple US-based suppliers. Do not imply that every listed supplier necessarily receives every AltCards data category.
- The current DPA states that, following deletion of a Supabase project or the customer's Supabase account, Covered Data is deleted within 30 days; copies in backups and system logs may remain under the standard retention schedule for up to 365 days (or longer where legally required). This is a provider-level project/customer-account deletion rule, **not** the handling of an individual AltCards user's account deletion; the latter is governed by AltCards' own deletion function and schema.
- The Free plan includes **no automatic database backups and no PITR**. Customer-accessible API/database logs are retained for 1 day and Auth Audit Logs for 24 hours; Platform Audit Logs are not included. These are the plan's documented availability/retention windows in the customer dashboard, not proof that every internal provider log is erased after that interval.
- Supabase Auth documentation states that authentication events (including signups, logins, password changes/resets, verification and token events) are automatically captured. By default, Auth Audit Logs are stored both in the project's `auth.audit_log_entries` Postgres table and in external log storage; the owner confirmed that **Write audit logs to the database is OFF** on 5 December 2026. This disables Postgres writes only; it does not turn off external Auth Audit Logs. Read-only SQL also found 0 persisted rows in `auth.audit_log_entries`, but the Dashboard setting—not the row count—is the evidence for the OFF state. Free-plan customer-visible Auth Audit Logs remain available for 24 hours; this dashboard window should not be described as proof that all provider-internal logs are deleted after 24 hours.
- Owner-confirmed hosted Auth settings (5 Dec 2026): **Custom SMTP OFF** (owner reports the default Supabase mailer is in use); **Confirm email OFF**; **Reset Password email template is default**; **Site URL = `http://localhost:3000`**; **Redirect URLs = empty**. No production settings were changed. With Confirm email OFF, new signups do not prove control of the submitted email address; Supabase marks it as confirmed. The built-in mailer currently sends only to pre-authorized organization team addresses, is limited to 2 emails/hour per project and has best-effort delivery/no SLA. Therefore password-recovery emails cannot be relied on for ordinary end-user addresses in the current configuration. Keep email confirmation and production redirect changes gated on a tested delivery path and the browser/iOS/Android recovery implementation in #134.
- The owner created a manual logical export on 5 December 2026 because the Free plan has no automatic backups. The export includes sensitive Auth/session material; it must remain private, encrypted and outside GitHub. Its own retention and secure-deletion schedule should be set by the owner.

Official references:
- DPA: https://supabase.com/legal/customer-resources/data-processing-addendum
- Data Residency and Transfers FAQ (version 1, 6 October 2026): https://supabase.com/legal/privacy-resources/data-residency-and-transfers-faq
- Subprocessor List: https://supabase.com/legal/customer-resources/subprocessor-list
- Pricing (Free-plan backups, Auth audit logs and API/database log windows): https://supabase.com/pricing
- Auth Audit Logs: https://supabase.com/docs/guides/auth/audit-logs
- Custom SMTP restrictions and built-in mailer behavior: https://supabase.com/docs/guides/auth/auth-smtp
- Auth email rate limits: https://supabase.com/docs/guides/auth/rate-limits
- Email confirmation and hosted Auth testing behavior: https://supabase.com/docs/guides/auth/testing-auth-flows
- Database Backups: https://supabase.com/docs/guides/platform/backups

### Web3Forms — account facts and current contract documents (reviewed 2026-12-05)
Owner-confirmed account/form facts:
- Account plan: **Free**; current published pricing lists 250 monthly submissions and one recipient for Free.
- AltCards form's configured retention: **3 years**. The Free dashboard's **30-day submission history** is a separate visibility limit, not the underlying retention. The current published DPA describes a physical three-year time-to-live for submission data.
- The configured recipient matches the owner's already-approved privacy/support mailbox. The exact address is intentionally omitted from this public repository draft until the final policy is ready for publication.
- The owner sees **no optional integrations/plugins enabled** in the reviewed form panel. This only rules out those owner-enabled features in that panel; it does not rule out Web3Forms' own authorised sub-processors or provider-side spam/security processing.

Current public legal documents (both updated 13 July 2026):
- Web3Forms Terms say that, where a customer processes third-party personal data through the service, the DPA is incorporated into the Terms by reference and applies automatically. The DPA describes electronic acceptance (including continuing to use the service after it has been presented) and states that Web3Creative acts as processor and the customer as controller for form-submission personal data. Verify that the current DPA was presented/accepted for the actual AltCards account; do not describe an unsigned, unpresented document as definitively accepted without checking the account history.
- The DPA lists authorised sub-processors: AWS (cloud/queue/database/storage/email delivery), Cloudflare (CDN/DNS/edge security/WAF), Hetzner (application infrastructure, EU locations listed as Germany/Finland), CleanTalk and Automattic/Akismet (spam filtering; submitter IP and email), SparrowDesk (support helpdesk), Microsoft Clarity (product analytics/session replay, potentially on-screen interaction data), and Web3Creative's self-hosted Web3Analytics/Umami. The list is an authorised provider list; it does not prove that every party receives every AltCards submission field. The owner-enabled Google Sheets/Telegram/Discord/Slack integrations are not visible as enabled on the AltCards form.
- The DPA's authorised subprocessor list includes Microsoft Clarity, SparrowDesk and Web3Analytics/Umami, but the public document does not establish which of them, if any, receive AltCards submission data or see the AltCards page/form. **Owner decision (5 Dec 2026): defer written clarification from Web3Forms.** For the internal draft, name the providers as authorised subprocessors where appropriate, but do not claim that every listed party receives AltCards submission data or specific fields. Revisit only if needed before publication.
- Web3Forms says it operates from India; the DPA permits processing/transfers to jurisdictions outside the customer's own and incorporates EU SCCs for applicable EEA transfers. Its privacy policy also lists multi-region AWS/Cloudflare/Hetzner infrastructure and possible global/US spam screening.
- The DPA states breach notification to the customer within 72 hours after awareness, and deletion/return of customer data within 90 days after termination/expiry, subject to routine backup cycles. This is not the normal form retention period; the current form's configured submission TTL is three years.
- Production feedback smoke test (owner-confirmed, 5 Dec 2026): the owner submitted a test message through the live AltCards GitHub Pages app and received it at the configured recipient. This verifies the active form → Web3Forms → recipient delivery path from `marekanto.github.io` on the current Free plan. Web3Forms documents its explicit `Restrict to Domain` allowlist as a Pro-only feature; it is not enabled/available on the current Free plan, and no upgrade is needed for the tested flow. This successful delivery test is not a full abuse/security assessment and does not establish hidden provider-side filtering settings.
- Still unverified for the actual account: whether the current DPA was presented/accepted, the practical deletion/export workflow, and any account-specific deviation from the public DPA. The successful production smoke test confirms that the current GitHub Pages host submits successfully to the configured recipient; it does not constitute a complete abuse/security assessment.

References:
- Terms (DPA incorporated by reference): https://web3forms.com/terms
- DPA (Version 1.0, 13 July 2026): https://web3forms.com/dpa
- Privacy Policy (13 July 2026): https://web3forms.com/privacy
- Pricing (Free limits and history/retention distinction): https://web3forms.com/pricing
- Older FAQ with contradictory legacy statements: https://docs.web3forms.com/getting-started/faq

### Wikimedia Commons
Wikimedia's current Privacy Policy says most Personal Information is deleted, aggregated or de-identified after 90 days, subject to exceptions. Its Data Retention Guidelines specifically assign up to 90 days to automatically collected visitor IP addresses and identifying user-agent data, and to logs of terms entered into the Wikimedia site's search box or prefilled search-engine links followed by navigation. AltCards sends its image-search term directly in an API request; the public guidance does not expressly classify that API query string under the site-search-box entry. Therefore, do not state that AltCards' exact API query is retained for 90 days. The query text is still transmitted to Wikimedia, and provider-specific API logging/retention remains unconfirmed.

References:
- https://foundation.wikimedia.org/wiki/Policy:Privacy_policy/en
- https://foundation.wikimedia.org/wiki/Legal:Wikimedia_Foundation_Data_Retention_Guidelines/en

### PONS
PONS' current privacy declaration lists general website request information including IP address, access date/time, browser version/type, operating system, referrer and accessed page. It also describes general deletion rules and different retention provisions for particular services, but those provisions do not identify the exact treatment or retention of the dictionary search query opened by AltCards. Do not apply PONS Translate or unrelated form/service retention terms to this dictionary URL. Endpoint-specific handling of the query string remains unverified.

Reference: https://en.pons.com/p/privacy-policy

## 10. GDPR Article 13 transparency checklist

Before publication, explicitly disclose (or determine that an item is not applicable):
- Whether providing email/password and nickname is a statutory or contractual requirement or a requirement to use a feature, and the consequences of not providing each. Core offline study may remain available without account sync; verify the exact current product flow.
- The fact that the app calculates spaced-repetition intervals/review due dates automatically, and whether any other profiling or automated decision-making with legal or similarly significant effects exists. The audited SRS algorithm assists study scheduling only; the current shared app source contains no AI suggestion or model-provider request path.
- Controller/representative identity, DPO contact if applicable, purposes and legal bases, legitimate interests, recipients, third-country transfers and safeguards, retention criteria, rights, complaint route, and data origin where not collected directly.

GDPR Article 13 source: https://eur-lex.europa.eu/legal-content/EN/ALL/?uri=celex:32016R0679.



## 11. Preliminary controller decision worksheet — not approved legal conclusions

This is a fact-based worksheet to help the controller make and document decisions. It is not legal advice and does not select a final Article 6 basis. The controller must decide the basis before processing and disclose it to users. The EDPB's Guidelines 1/2024, Version 2.0 (adopted 10 November 2026), explain that Article 6(1)(f) requires three cumulative tests: a lawful, clearly articulated and present interest; necessity (including whether a less intrusive means would work); and balancing against the data subject's interests, rights and freedoms. A legitimate-interest assessment must be documented before relying on that basis.

| Processing purpose / observed operation | Candidate to assess (not final) | Controller decision still required |
|---|---|---|
| Account registration, login and account-related email; authenticated cloud sync and restore requested by the user | Art. 6(1)(b) may fit only for processing objectively necessary to provide the account/sync service requested. | Identify the exact minimum fields needed. Explain that offline learning may be available without account sync, if this remains true in the final product. |
| Saving learning progress, settings and XP for account features | Art. 6(1)(b) may fit where necessary to provide the requested logged-in learning service. | Separate essential sync/progress from optional ranking or social features. Do not call ordinary study progress “analytics” unless it is actually used for analytics. |
| User-requested publication and copying of public decks | Art. 6(1)(b) may fit the hosting/sharing feature requested by the author and provision of the library to viewers; separate content licensing/terms from the GDPR basis. | Make the public nature and fields visible before submission; define what is public, for how long, and how deletion/rejection works. Clicking “publish” is not automatically GDPR consent for every associated purpose. |
| Limited automatic submission filtering, user reports, reciprocal blocks, post-publication takedown, publishing suspensions and moderation audit | Art. 6(1)(f) is a candidate for the controller's safety/enforcement interest and voluntary community-rule enforcement, subject to a written LIA. Processing specifically necessary to receive and handle a statutory notice may need a separate Art. 6(1)(c) assessment if a DSA obligation applies to AltCards. | Separate routine account safety from statutory notice handling; describe the deterministic filter as limited, not comprehensive; assess necessity and alternatives, user expectations and false positives; choose retention; define human review, timely response and notice/appeal procedures. Do not use one basis for every distinct operation. |
| Displaying nickname / XP leaderboard | Art. 6(1)(b) may be considered only if the public display is a clearly requested/defined feature; Art. 6(1)(f) would require a separate balancing analysis. | Decide whether leaderboard participation/public nickname display is optional or default, and provide appropriate user control. The broad profile-read exposure remains a release blocker in #141. |
| Voluntary support/feedback message sent to Web3Forms | Art. 6(1)(b) may fit handling a specific user-requested support request; Art. 6(1)(f) may be considered for general feedback, subject to necessity and balancing. | Distinguish support requests from unsolicited product feedback; state whether providing an email is optional and how to reply. Verify provider role/terms, allowed domains and spam processing. |
| User-triggered Wikimedia Commons image search and PONS external dictionary link | A feature-delivery basis may be considered for the app's own processing when the user explicitly invokes the feature; subsequent recipient processing must be assessed separately under the recipient's own terms/roles. | Minimize query text, warn users not to include personal/sensitive data, and do not describe the click itself as GDPR consent without a valid consent mechanism and explanation. For PONS, distinguish opening an external URL from an app-to-provider API transfer. |
| Provider/security/network logs and account abuse signals | Candidate Art. 6(1)(f) for the controller's own security purposes, if AltCards actually determines those purposes; Supabase may separately process some service metadata for its own platform operations as controller. | Map which logs are actually available to AltCards, distinguish controller vs processor purposes/roles, document the actual interest and retention rather than borrowing provider retention statements. |

### 11.1 Draft legitimate-interest assessment — report-led UGC moderation (NOT APPROVED)

**Status:** working draft for the controller; not a legal conclusion and not permission to rely on Article 6(1)(f) yet. Scope is limited to AltCards' report-led public-deck safety model: a narrow deterministic filter at submission/edit, user reports, reciprocal blocks, post-publication hiding/removal, publishing suspensions/restoration and restricted moderation audit history. Human pre-publication approval is not part of the selected product model. This LIA does not cover public profile disclosure, leaderboard publication, Supabase's own platform logs, or processing strictly required to discharge a statutory notice duty.

#### A. Processing operation and data

- **Data subjects:** public-deck authors, users submitting reports, users whose decks/accounts are reported or blocked, and moderators acting on the queue. Some users may be minors; the final age-rating and audience profile still need to be established.
- **Data involved:** account UUIDs for authors/reporters/moderators/blocked or suspended users; submitted deck name, language and card payload; moderation status and decision reason; report category and optional details; block/suspension state and reason; moderator action, timestamp and limited audit metadata.
- **Access and visibility:** decks become public immediately after passing a limited server-side rules-based filter; no human pre-approval queue is used. Ordinary users can browse/copy published decks only. Reports and moderator action records are private and accessed through server-controlled RPCs/RLS. Moderators can hide/remove a reported deck and suspend publishing access. The public author display is a separate transparency feature and is not justified by this LIA.
- **Current/selected controls:** a limited deterministic filter runs server-side on deck submission and material edits; decks that pass publish immediately. Users can report decks and block creators; authorised moderators can handle reports, remove content, suspend/restore authors and view restricted audit history. RLS/RPC controls protect reports and audit records. The filter is not comprehensive and is not AI. No external moderation provider, profiling, advertising or analytics is part of this design.

#### B. Specific legitimate interest pursued — provisional

The proposed interests are:
1. protect users and the integrity of a public learning library by preventing or removing unlawful, harmful, infringing or rule-breaking shared decks;
2. process user reports and enforce published community rules consistently;
3. prevent repeat abuse of the public-sharing feature through reciprocal blocks and proportionate publishing suspensions; and
4. maintain a restricted audit trail so moderation decisions can be reviewed and misuse by moderators can be detected.

These interests are connected to an existing, deliberately enabled public UGC feature and the owner's selected report-led model without human pre-approval. They are not framed as a generic interest in “improving the service” or monetising user data. The controller must confirm which of these interests it actually pursues and record a specific, present and effective interest for each operation before relying on Article 6(1)(f). A statutory notice-handling obligation, if applicable, must be assessed separately rather than folded into this voluntary safety interest.

#### C. Necessity and less intrusive alternatives — provisional

- The limited automatic filter processes the deck name, language and card payload at submission and material edit to check a small set of explicit unsafe patterns and active markup. It is not a general-purpose content classifier and does not ensure that all unlawful or harmful content is blocked. The deck is public immediately if it passes.
- A user report needs a target deck, a reason category and a link to the reporting account to manage duplicate/abusive reports and allow restricted follow-up. Optional free text should remain optional, be limited to what is needed to understand the alleged violation, and warn users not to include sensitive personal data or unrelated third-party details. A separate formal illegal-content notice may require additional data and process under DSA Article 16; the current generic report form does not fully implement those requirements.
- Reciprocal blocks require the two account identifiers and current block state. A suspension requires the affected author identifier, a reason and the active/restored status. Moderator audit entries need the acting moderator, action and target record to support accountability.
- Less intrusive safeguards already selected include a narrow deterministic rules filter rather than an external AI classifier, no date-of-birth or identity-document collection, private reports, moderator-only access, personal reciprocal blocks, post-publication removal and no public report list.
- **Open necessity check:** the controller should confirm that every stored report field and audit metadata field is needed, and decide whether optional report details or audit metadata can be reduced. Disabling public sharing altogether would remove the risk but would also remove the deliberately retained public-library feature; it is not the selected product model.

#### D. Balancing users' interests, rights and reasonable expectations — not yet completed

Factors supporting the proposed basis:
- users explicitly choose to share a deck after being told that it becomes public immediately and accept a versioned set of community rules;
- a limited server-side rules filter blocks a narrow set of obvious unsafe patterns before public display;
- reports, block relationships, suspension details and moderator notes are not public;
- users can report decks and block creators, and authorised moderators can remove published content and suspend repeated abusers;
- the app does not use this information for advertising, ranking individual risk scores or unrelated analytics.

Factors weighing against the proposed basis:
- reports may contain allegations or details about another person who did not submit the report;
- a limited filter may falsely block educational or quoted terms, or fail to detect harmful content that does not match its small rule set;
- users may be children or otherwise less able to anticipate how free-text report details and moderation records are retained;
- the current schema can retain report details after reporter-account deletion and moderation audit entries after actor/target identifiers are detached. Retention periods and review triggers have not yet been chosen;
- the production `profiles` table currently permits broader reads than the public library needs. This separate privacy issue is tracked in #141 and must be fixed before public release; this LIA does not justify broad profile enumeration.

#### E. Safeguards and actions needed before approval

1. Keep reports, blocks, suspension reasons and moderation notes private to authorised moderators; do not make report details visible to deck authors or the public.
2. Keep the limited server-side filter before publication, and do not imply that it catches every violation.
3. Provide a practical way for an author to contact the publisher if the automatic filter falsely blocks a deck or a moderator removes content in error; a human review must remain available for contested enforcement decisions.
4. Set a retention period or review schedule for report details and audit records, including the treatment of free-text fields after account deletion. Apply data minimisation and delete or anonymise records when they are no longer needed, subject to a documented reason to retain a restricted audit record.
5. The owner is assigned to monitor the support/report mailbox; the selected internal target is no more than 14 calendar days for acknowledgement and decision/redress. Publish the contact route and document escalation/urgent triage before publication.
6. Complete #141 profile-read minimisation and verify that moderator access is still properly restricted.
7. Reassess the balance if the audience/age rating, content model, public visibility or moderation automation changes.

#### F. Provisional outcome

**Not approved yet.** The safety interest is plausible and the current architecture includes meaningful privacy safeguards. However, the controller has not yet recorded the final specific interest, field-by-field necessity, retention schedule, response/appeal route or balancing conclusion. The controller should not describe Article 6(1)(f) as the final legal basis for moderation until all three cumulative conditions are documented as met and the controller signs off this assessment.

#### G. Controller decisions required

- Confirm the specific safety/enforcement interests in Section B, or amend them to match the actual purpose.
- Confirm that the limited filter's scope is proportionate, that the false-positive/appeal route is operational, and whether optional report details and audit metadata are necessary.
- Choose retention/review periods for report details and moderation audit entries.
- Define how an author can request a human review of a filter block or removal, and document urgent triage/escalation. The owner monitors the channel; the internal target is no more than 14 calendar days for acknowledgement and decision/redress.
- Approve or reject the balancing conclusion after the above safeguards and #141 are completed.

This draft follows the EDPB's three-part assessment: a legitimate, specific and present interest; strict necessity/less intrusive alternatives; and a balancing test that accounts for data-subject expectations, impact and mitigating safeguards. The controller remains responsible for the final assessment and evidence.

Sources:
- EDPB Guidelines 1/2024 on Article 6(1)(f), **Version 2.0, adopted 10 November 2026**: https://www.edpb.europa.eu/documents/guideline/guidelines-12024-on-processing-of-personal-data-based-on-article-61f-gdpr_en
- EDPB Guidelines 2/2019 on Article 6(1)(b), online services: https://www.edpb.europa.eu/documents/guideline/guidelines-22019-on-the-processing-of-personal-data-under-article-61b-gdpr-in_en
- GDPR Article 6: https://eur-lex.europa.eu/eli/reg/2016/679/oj/eng/

### Preliminary DPO screening (owner decision required)
On the currently inspected design and scale (8 Auth user records at the 5 December 2026 review), AltCards does not appear to be a public authority, to conduct large-scale processing of Article 9/10 data as a core activity, or to carry out large-scale regular and systematic monitoring of individuals as a core activity. On those limited facts, a mandatory DPO appointment does **not appear** to be triggered by GDPR Article 37(1). This is a preliminary screening, not a binding legal conclusion: re-evaluate if usage grows substantially, new tracking/profiling is added, or sensitive/criminal-offence data processing becomes a core activity. The app should not intentionally solicit sensitive data in free-text flashcards or reports. Decide and record whether to appoint a DPO voluntarily; do not publish a DPO contact unless one is actually appointed.

Sources:
- EDPB Guidelines 1/2024 on Article 6(1)(f), Version 2.0, adopted 10 November 2026: https://www.edpb.europa.eu/documents/guideline/guidelines-12024-on-processing-of-personal-data-based-on-article-61f-gdpr_en
- EDPB Version 2.0 executive summary: https://www.edpb.europa.eu/system/files/2026-11/edpb_guidelines_202401_legitimateinterest_v2_en.pdf
- European Commission, data-protection obligations / DPO criteria: https://commission.europa.eu/law/law-topic/data-protection/information-business-and-organisations/obligations_en
- GDPR Articles 6 and 37: https://eur-lex.europa.eu/eli/reg/2016/679


### Updated 1.2.1 risk note (2026-12-05)

Apple's current wording describes Creator Content as content from a specific community of creators, supported by tools/programs to author, share and monetize user-generated experiences; creator content adds material to structured app functionality. AltCards users author and share decks that become learning content within the app, so there is a credible overlap. The app does not offer a creator monetization program, but the guideline does not explicitly establish monetization as a universal prerequisite for the classification. Treat applicability as unresolved and disclose the model in App Review notes for Apple's assessment. The conservative product rule remains to permit public content only within the final app age rating. Under that rule no above-rating material is intentionally supported; if this changes, the identification/age-restriction requirements in 1.2.1(a) need a separate design and review. Source: https://developer.apple.com/app-store/review/guidelines/ (current guideline, consulted 5 December 2026).


### Age-rating questionnaire update (2026-12-05)

Apple's current App Store Connect reference explicitly lists User-Generated Content as a capability in the age-rating questionnaire and shows it among content capabilities compatible with a 4+ rating when no objectionable content is present. Therefore do not infer a 13+ minimum solely from the existence of UGC. The actual generated rating is determined from the full content descriptors, app features and region. AltCards must answer User-Generated Content truthfully; assess `Social Media` separately against Apple's definition (feed/discovery and visible spread/amplification), rather than automatically checking it solely because a shared library exists. The new `Shared Location` and `Dating and Relationships` questionnaire declarations introduced in November 2026 are expected to be No for the current AltCards feature set; they must nevertheless be completed by the Apple deadline of 12 January 2027. Source: https://developer.apple.com/help/app-store-connect/reference/app-information/age-ratings-values-and-definitions/ and https://developer.apple.com/help/app-store-connect/release-notes/.


### 11.2 DSA notice-and-action and store UGC requirements — updated 2026-12-06

AltCards' public shared-deck library is a hosting feature for user-provided content. The exact DSA classification (hosting service versus online platform for the relevant feature) and the applicability of the micro/small-enterprise exemption in Article 19 require confirmation against the actual legal entity, size and service design. Do not assume that being a sole proprietorship automatically removes all DSA duties.

- **No general monitoring obligation:** DSA Article 8 prohibits imposing a general obligation to monitor information or actively seek facts indicating illegal activity. This is compatible with a narrow, deterministic technical filter and a user-notice process; it does not require the publisher to proactively inspect every deck by hand.
- **Hosting-service notice channel:** Article 16 requires an easy-to-access electronic mechanism for notifying specific allegedly illegal content. The notice must allow a sufficiently precise and substantiated explanation of why the material is alleged to be illegal, the exact electronic location (for AltCards: deck identifier and a working location/reference), the notifier's name and email except in the specified criminal-content exception, and a good-faith statement. The provider must acknowledge receipt without undue delay where an email contact is supplied and communicate its decision and available redress without undue delay.
- **Formal notice route — technical delivery verified:** the previous gap described here is superseded by merged PR #155. The separate public `dsa-notice.html` form collects the Article 16 notice fields and is linked from the app. Its live GitHub Pages → Web3Forms → owner-mailbox delivery was confirmed by the owner on 6 December 2026. The ordinary in-app “Report deck” RPC remains a separate community-report mechanism and must not be described as the formal DSA form. Still to be tested operationally: manual acknowledgement to the notifier, a reasoned decision and redress communication, and (where required) a statement of reasons to an affected uploader. The internal 14-calendar-day target is not a statutory deadline; action is still required without undue delay and urgent matters need faster triage.
- **No automatic receipt email on the current Web3Forms plan:** the owner uses the Free plan. Web3Forms' published documentation lists its autoresponder/automatic confirmation email as a Pro feature, not a Free feature. The current integration can send a notice to the configured mailbox and set the notifier email as Reply-To, but this alone does not automatically acknowledge receipt to the notifier. A no-new-cost implementation therefore needs a monitored manual acknowledgement/decision process, unless the owner separately approves another route. Do not upgrade or add a provider without explicit approval. Sources: https://docs.web3forms.com/getting-started/pro-features/autoresponder and https://web3forms.com/pricing.
- **Micro-enterprise status — owner confirmed:** on 6 December 2026 the owner confirmed that the Polish sole proprietorship meets the EU micro-enterprise criteria relevant to Article 19. Article 15(1) annual transparency reporting is not applicable under Article 15(2) while the provider remains a qualifying micro/small enterprise and is not a VLOP. Article 19(1) excludes Section 3 online-platform obligations (including Articles 20–23), except Article 24(3), if the service is an online platform and the provider qualifies; Article 24(3) information must still be provided to the Digital Services Coordinator / Commission upon request. Articles 16–17 remain applicable to hosting services, and Article 18 remains relevant for qualifying suspicions of serious criminal offences. The final hosting-service / online-platform classification and any partner/linked-enterprise aggregation should be recorded; no blanket DSA exemption is claimed.
- **Apple App Store Guideline 1.2:** requires a method to filter objectionable material before posting, in-app reporting with timely response, blocking abusive users, and published contact information. It does not state that a human moderator must individually approve every deck. AltCards' limited server-side filter, report/block functions and post-publication removal are the selected alternative; adequacy remains subject to real testing and App Review.
- **Google Play UGC policy:** expects users to accept terms/policies before uploading, clear rules prohibiting objectionable content, ongoing moderation appropriate to the content and tools to report and block. The versioned server-side Community Rules acceptance, deterministic screening, reports/blocks and moderator removal/suspension are intended to address these requirements; store acceptance is not guaranteed by a code test.

Sources (official):
- DSA Regulation (EU) 2022/2065, Articles 8, 16, 17 and 19: https://eur-lex.europa.eu/eli/reg/2022/2065/oj/eng/
- Apple App Store Review Guidelines, section 1.2: https://developer.apple.com/app-store/review/guidelines/
- Google Play Developer Program Policy, User Generated Content: https://support.google.com/googleplay/android-developer/answer/18265346?hl=en


## 12. DSA scope update — owner-confirmed micro-enterprise status (2026-12-06)

This update supersedes the preliminary size/classification wording in Section 11.2 where it conflicts with the following confirmed facts and assessment. The owner confirms that the Polish sole proprietorship meets the EU micro-enterprise criteria relevant to DSA Article 19 (fewer than 10 staff and the applicable EUR 2 million annual turnover / balance-sheet threshold). No exact financial figures are stored in the repository. The SME calculation must include partner/linked enterprises where the rules require aggregation; reassess if that structure or the business size changes.

### DSA consequences

- **Article 15(1) annual transparency reporting:** does not apply to a qualifying micro/small intermediary-service provider that is not a VLOP, under Article 15(2).
- **Articles 20–23 (online-platform obligations):** Article 19(1) excludes Section 3 for a qualifying micro/small online-platform provider, subject to VLOP designation, except Article 24(3). On the currently confirmed facts, Articles 20 and 21 are not release gates. If AltCards is not an online platform, Section 3 online-platform obligations do not apply on that basis either.
- **Article 24(3):** expressly remains applicable under Article 19(1): if AltCards is an online platform, it must provide updated average monthly active-recipient information to the Digital Services Coordinator / Commission upon request. The periodic public publication in Article 24(2) is not retained by the Article 19 exception.
- **Articles 16–17:** remain applicable to hosting services, including micro-enterprise providers. The formal electronic notice path is now implemented and its live GitHub Pages → Web3Forms → mailbox delivery was owner-tested on 6 December 2026. Manual acknowledgement, reasoned decision/redress and uploader statement-of-reasons execution still require operational testing.
- **Article 18:** remains relevant if the provider becomes aware of information giving rise to suspicion of a criminal offence involving a threat to the life or safety of a person.
- **Other general intermediary/hosting duties:** Article 19 does not remove Sections 1 and 2 wholesale; assess applicable contact-point and terms-and-conditions requirements separately.

### Provisional service classification

The public shared-deck catalogue stores creator-provided information and makes it available to a potentially unlimited number of users. This indicates hosting-service status and may meet the Article 3(i) online-platform definition. The exception for dissemination that is a minor and purely ancillary feature must be assessed against AltCards' actual functionality and user journey. Record a reasoned controller/legal classification; do not claim certainty solely from the product description.

Official sources:
- DSA Regulation (EU) 2022/2065, Articles 3, 15–19 and 24: https://eur-lex.europa.eu/eli/reg/2022/2065/oj/eng/
- European Commission, SME definition and partner/linked enterprise aggregation: https://single-market-economy.ec.europa.eu/smes/sme-fundamentals/sme-definition_en


## 13. Owner-approved retention schedule — implementation basis (2026-12-06)

**Owner decision:** approved on 6 December 2026 as the implementation basis for AltCards moderation/notice retention. This is not a legal opinion, does not close the Article 6/LIA questions, and is not yet a public privacy-policy commitment. The SQL runbook and scripts are prepared on a feature branch; **no cleanup has been executed in production**.

GDPR Article 5(1)(e) requires identifiable data to be kept no longer than necessary for the purpose; it does not prescribe one universal number of months for AltCards moderation records. The controller's distinct legal bases, moderation-safety purpose and balancing analysis remain open in #133. Reassess the schedule if product scale, dispute patterns, legal requirements or provider terms change.

| Data category | Approved period | Trigger and cleanup behavior |
|---|---|---|
| In-app UGC report — free-text details and resolution_notes | Keep while open/in review and for 12 months after final resolution/dismissal | After 12 months from reviewed_at for a resolved/dismissed row, redact both free-text fields to NULL. Never redact open/in-review reports or rows without reviewed_at. |
| In-app UGC report — remaining case metadata | Up to 24 months after final resolution/dismissal | At 24 months from reviewed_at, delete the report row. The report_id FK on moderation actions is ON DELETE SET NULL. A missing reviewed_at is flagged for manual review and is not cleaned automatically. |
| Moderation audit actions (ugc_moderation_actions) | Keep action metadata up to 24 months from created_at | After 12 months, redact free-text reason and reset metadata to an empty JSON object. At 24 months, delete the action row. Preserve actions linked to open/in-review reports or active suspensions; manual holds may protect individual records. |
| Author suspension | While active, then up to 24 months after lifted_at | Never redact/delete an active suspension. After 12 months from lifted_at, redact reason and lifted_reason. Delete the lifted row after 24 months, unless an unresolved report or manual hold requires preservation. |
| Deck moderation note (shared_decks.moderation_reason) | Up to 12 months from moderated_at | Redact the note after 12 months when no report for that deck is open/in review. Do not delete the deck or change its author, cards, moderation_status or publication visibility. |
| User block | Only while the block is active | Delete on user-initiated unblock or account deletion; this already matches current cascade/unblock behavior. Do not keep a separate historical block log. |
| Community Rules acceptance | While the account is active | The future ugc_community_acceptances row contains policy version and accepted_at and cascades on account deletion. The table is not yet deployed in production because migration 202612050004 remains pending; do not claim this data is currently collected in production. |
| Formal DSA notices and publisher decision/acknowledgement thread | Internal mailbox review/deletion target: 24 months after final decision | Keep the restricted email thread only as long as needed for accountability, dispute handling and evidence. This is a separate manual mailbox process, not part of the SQL scripts. |
| Web3Forms copy (formal notices and ordinary feedback) | May remain up to 3 years under the currently recorded DPA/setting | The provider-side copy may outlive the internal mailbox copy. Individual-submission deletion/export controls and account-specific DPA presentation/acceptance still need verification. Do not claim a shorter total retention without a tested provider-side deletion path. |

### Operational method selected

- **Quarterly manual cleanup** is selected for the first implementation. Review open/in-review reports and live suspensions at least monthly; run the retention preview and, where needed, the rollback-first cleanup script quarterly.
- Production PostgreSQL 17.11 does not have pg_cron installed and the cron schema is absent. This work does not enable an extension or create a recurring job. Reconsider automation separately only if volume makes quarterly manual operation unsuitable.
- Open/in-review reports, active suspensions and their linked moderation actions are excluded automatically. Individual legal holds, appeals or active disputes can be excluded through a temporary record-ID hold list; keep the legal basis/reason for each hold in a separate restricted case register, not in free-text SQL or public docs.
- The report free-text fields, audit reason/metadata, suspension reasons and shared-deck moderation note are redacted before their remaining metadata expires. Avoid preserving personal or sensitive details merely because the schema allows it.
- Run the preview first. Then take and verify the owner-reviewed logical backup, run the cleanup script in its default ROLLBACK mode, inspect affected-row counts, and only then use a SQL Editor scratch copy with COMMIT for an approved execution. Record UTC date, backup reference, counts and exceptions in the private operations log.
- The preview/cleanup scripts do not delete shared decks, cards, deck copies, accounts, profiles, active user blocks, community-acceptance rows or mailbox/email records; they do not change moderation_status or publication visibility.
- This schedule is the implementation basis, not proof of actual retention execution. Align the public privacy notice only after the cleanup process and provider-side retention have been verified and the remaining legal/controller decisions are complete.

### Production baseline — read-only, 6 December 2026

The current production snapshot contained 50 approved shared decks, 1 resolved report, 52 moderation actions, 0 blocks and 0 suspensions. One closed report had a reviewed_at timestamp; there were **zero** records currently eligible for the approved redaction/deletion thresholds. No report text or user identifiers were retrieved for this check. Do not bulk-reset the 50 approved decks.

### Implementation files

- supabase/retention/ugc_retention_preview.sql — counts-only read-only preview.
- supabase/retention/ugc_retention_apply.sql — transactional cleanup with final ROLLBACK by default and record-level hold support.
- docs/UGC_RETENTION_RUNBOOK.md — quarterly operating procedure and safeguards.

These scripts are not migrations and do not change the production schema. Their behavior is covered by tests/sql/ugc_retention_contract.test.js. No production redaction, deletion, schema change, pg_cron installation or recurring job has been performed.

Sources:
- GDPR Article 5(1)(e) and Article 6: https://eur-lex.europa.eu/eli/reg/2016/679/oj/eng/
- Supabase Cron overview and current scheduling procedure: https://supabase.com/docs/guides/cron and https://supabase.com/docs/guides/cron/quickstart
- Web3Forms DPA, section 8 (submission TTL and service termination return/deletion): https://web3forms.com/dpa
