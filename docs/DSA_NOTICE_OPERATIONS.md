# AltCards — formal DSA notice operations

**Status:** implementation and operations draft. The live form-to-mailbox delivery path was verified on 6 December 2026. Do not claim overall DSA readiness until the manual notice workflow, applicable legal/controller decisions and remaining release gates below are completed.

## Owner verification — 6 December 2026

The owner submitted a test through the deployed public formal notice page and confirmed receipt at the configured privacy/support mailbox. This confirms the live GitHub Pages → Web3Forms Free → owner-mailbox delivery path for the **formal DSA form**.

- Public page: https://marekanto.github.io/alternative_flashcards/dsa-notice.html
- Implementation: merged PR #155 (c1b187611dc07fac594da81ec10ae8234758640e).
- GitHub Pages deployment: run 47576698155 succeeded.
- Owner-confirmed result: test message received at the configured mailbox on 6 December 2026.

This test does **not** establish that a notifier acknowledgement, a reasoned decision/redress message, or an uploader statement of reasons has been sent and tested. It also does not resolve DSA service classification, exemptions, legal basis, retention or recordkeeping. The old implementation gap concerning the **existence and technical delivery** of an electronic notice route is resolved; operational and legal gates remain open.

## Owner-confirmed micro-enterprise status — 6 December 2026

The owner confirms that the Polish sole proprietorship meets the EU micro-enterprise criteria relevant to DSA Article 19: fewer than 10 staff and the applicable EUR 2 million annual turnover / balance-sheet threshold. No exact financial figures are recorded in the repository. This is an owner-confirmed fact for the internal assessment, not an external legal certification. The SME calculation must include partner/linked enterprises where the rules require aggregation; reassess if that structure or the business size changes.

### DSA effect of this status

- **Article 15:** the annual intermediary-service transparency report in Article 15(1) does not apply to a qualifying micro/small provider that is not a VLOP (Article 15(2)).
- **Articles 20–23:** if the public shared-deck feature is an online platform, Article 19(1) excludes Section 3 obligations for a qualifying micro-enterprise, subject to the VLOP exception. If the feature is not an online platform, those online-platform-only duties do not apply on that basis either. On the currently confirmed facts, Articles 20 and 21 are not release gates.
- **Article 24(3):** remains applicable because Article 19(1) expressly preserves it. If AltCards is an online platform, provide updated average monthly active-recipient information to the Digital Services Coordinator / Commission upon request. Article 24(2)'s periodic public publication obligation is not retained by the Article 19 exception.
- **Articles 16–17:** remain applicable to a provider of hosting services, including a micro-enterprise: an accessible electronic notice-and-action mechanism and statements of reasons for relevant content restrictions. Article 18 also remains relevant where the provider becomes aware of a qualifying suspected criminal offence involving a threat to life or safety.
- **General intermediary-service requirements:** Article 19 does not remove Sections 1 and 2 as a whole; applicable duties such as points of contact and terms-and-conditions transparency must still be considered.

### Provisional service classification

AltCards stores creator-provided decks and makes them available to users of the public catalogue. This points toward a hosting service and may satisfy the Article 3(i) online-platform definition because the information is disseminated to a potentially unlimited number of third parties. The statutory exception for a minor and purely ancillary feature must be assessed against the actual product design. Keep the final classification documented as a controller/legal assessment rather than claiming certainty solely from the product description.

## General DSA obligations not removed by micro-enterprise status

Article 19 is not a blanket exemption. The following general requirements remain relevant if AltCards is an intermediary service:

- **Article 11 — authority contact point:** designate one electronic point of contact for Member State authorities, the Commission and the Board. Publish information making it easy to identify and contact; keep it current and state the languages accepted. For a provider established in Poland, include Polish and at least one widely understood language. Use the publisher-controlled contact channel, not only an automated form acknowledgement.
- **Article 12 — recipient contact point:** designate one point through which users can communicate directly and rapidly, electronically and in a user-friendly manner. Give users a real means of communication that is not solely automated. The existing in-app feedback form may be one route, but the public contact page should also expose the approved direct email/contact details and explain that the publisher personally monitors it.
- **Article 14 — terms and conditions:** publish clear, plain, user-friendly and machine-readable terms that explain restrictions on user-provided information and the applicable content-moderation policies, procedures, measures and tools, including the limited deterministic pre-post filter and human post-publication review/takedown. Explain how significant changes are communicated. The trilingual Community Rules draft documents the UGC restrictions and controls; before launch, decide whether it is part of the service Terms or clearly incorporated by reference, and link it visibly from the app and public site.
- **Article 13 — legal representative:** this requirement concerns providers that have no establishment in the Union but offer services in the Union. It does not appear applicable to the owner's Poland-established sole proprietorship on the current facts; reassess if the provider/entity structure changes.
- **Article 14(3):** if AltCards is primarily directed at minors or predominantly used by them, the conditions and restrictions must be explained in a way minors can understand. The final target audience/age assessment remains part of the release review.

These points are distinct from the formal Article 16 notice channel and from the user's in-app “Report deck” mechanism. Micro-enterprise status does not remove Articles 11, 12 or 14.

## Electronic notice channel

- Public page: dsa-notice.html (linked from the app's feedback/contact dialog and copied into the Capacitor web build).
- Delivery: existing Web3Forms Free access key and monitored publisher mailbox. No paid autoresponder or new provider is added.
- The form requests the exact electronic location, a sufficiently substantiated explanation of alleged illegality, notifier name and email unless the narrow Article 16(2)(c) exception is claimed, and a good-faith accuracy/completeness statement.
- The statutory exception is presented only for information alleged to involve an offence referred to in Articles 3–7 of Directive 2011/93/EU. Selecting it hides and disables name/email fields; do not treat it as a general anonymous-report option.
- Web3Forms Free does not send an automatic receipt email. The page confirms that the provider accepted the submission, but explicitly tells the notifier that the on-screen message is not an email acknowledgement. The owner must send the separate acknowledgement manually when contact details are provided.
- No DSA compliance claim is made by this implementation alone. The service's status and any applicable exemptions must still be assessed by the controller.

## Owner workflow for every notice

1. Monitor the approved Web3Forms mailbox. Treat each formal-notice message as a distinct case and preserve the original message in the restricted mailbox thread.
2. Triage urgent notices promptly. Do not wait for the internal 14-day target where the content may involve immediate risk, child sexual abuse material, credible threats, or other clearly serious illegality. Follow any applicable emergency reporting duties; escalate to appropriate authorities where legally required.
3. Check that the exact location identifies the specific item and that the explanation is sufficiently precise and substantiated. If information is missing, request clarification without undue delay. Do not treat every disagreement or Community Rules complaint as an allegation of illegality.
4. Where an email address is supplied, send a separate electronic acknowledgement without undue delay. Record the date in the same restricted email thread. The on-screen success message is not a substitute for this acknowledgement.
5. Assess the notice diligently, objectively, non-arbitrarily and in a timely manner. Record the facts considered, the applicable legal or contractual ground, the action (or reason for no action), and the decision date. Do not rely solely on an automated filter to decide a formal notice.
6. Notify the notifier of the decision and available redress without undue delay. The internal service target selected by the owner is to acknowledge the notice and communicate a reasoned decision/redress within no more than **14 calendar days** of submission. This is not a statutory DSA deadline and never permits delaying action where a faster response is appropriate.
7. If restricting visibility, removing content, or suspending an account because the content is illegal or violates Community Rules, send the affected uploader a separate, clear and specific statement of reasons where required and their electronic contact details are known. Cover the measure and its scope/duration, relevant facts and circumstances, whether the decision followed a notice or own-initiative review, use of automated means, the precise legal or contractual ground, and available redress.
8. Keep the notice, acknowledgement, assessment, decision and communications together in the restricted mailbox thread. Do not copy notice content or personal data into public GitHub issues, pull requests, logs or source files. A formal retention period and the approved recordkeeping method remain controller decisions and must be documented before public release.

## Manual message templates

### Receipt acknowledgement

Subject: Receipt of your AltCards content notice

We acknowledge receipt of your notice submitted on [date] concerning [content location]. We will assess the information and communicate our reasoned decision and any available redress without undue delay. Our current internal target is no more than 14 calendar days for acknowledgement and decision; urgent matters are handled sooner. This is an internal target, not a statutory deadline.

### Decision — action taken

Subject: Decision on your AltCards content notice

We reviewed your notice submitted on [date] concerning [content location]. Decision: [measure / scope / duration]. Reasons: [specific facts and legal or contractual basis]. Available redress: [how to request review / applicable out-of-court or judicial options, where applicable]. This decision is based on [human review / tools used, if any].

### Decision — no action

Subject: Decision on your AltCards content notice

We reviewed your notice submitted on [date] concerning [content location]. We have decided not to restrict the content. Reasons: [specific facts and why the notice did not establish that the identified item was illegal or otherwise actionable]. Available redress: [applicable review / complaint or other options]. This decision is based on [human review / tools used, if any].

### Statement of reasons to an affected uploader

Subject: AltCards content moderation decision — [deck identifier]

Measure: [removal / disabling access / restriction of visibility / suspension]. Scope and duration: [details]. Facts and circumstances: [specific facts]. Basis: [precise legal provision or Community Rules clause and explanation]. The decision followed [a user notice / own-initiative review]. Automated means: [whether used and how]. Available redress: [clear instructions and applicable external avenues].

These are drafting aids, not final legal templates. Tailor every message to the case; never send a generic reason that omits the facts or the applicable ground.

## Open release gates

- [x] End-to-end technical delivery test from the production GitHub Pages formal DSA form to the approved mailbox; owner confirmed receipt on 6 December 2026. This is distinct from the ordinary in-app “Report deck” flow.
- [ ] Test ordinary identity/contact validation and the narrow statutory exception path without transmitting real sensitive content.
- [ ] Confirm that the owner can manually send an acknowledgement, reasoned decision/redress and uploader statement-of-reasons messages. The templates above are not evidence that these messages have been tested.
- [ ] Select and document the legal basis, recordkeeping method and retention period for notices and moderation records.
- [ ] Complete and record the final service-classification assessment (hosting service; and, if relevant, online platform under Article 3(i)), including whether public-deck dissemination is minor and purely ancillary. The owner-confirmed micro-enterprise status and its provisional DSA consequences are recorded above.
- [x] Preliminary Article 19 assessment: Articles 20–23 are excluded for a qualifying micro/small online-platform provider that is not a VLOP; they are not current release gates on the confirmed facts. Article 24(3) remains applicable upon request if AltCards is an online platform. Reassess if the enterprise loses micro/small status or is designated a VLOP.
- [ ] Publish and verify the Article 11 authority contact point, accepted languages (Polish plus a widely understood language), and the Article 12 recipient contact point with a real, non-automated communication route.
- [ ] Publish clear, machine-readable service Terms and Conditions that include or clearly incorporate the trilingual Community Rules and accurately describe the limited filter, human review, reports, blocks and takedowns under Article 14.
- [ ] Verify that public privacy/community pages disclose the formal notice channel and the actual processing, recipient, contact and retention facts before publication.

## Official reference

- Regulation (EU) 2022/2065 (Digital Services Act), Articles 3, 15–19 and 24: https://eur-lex.europa.eu/legal-content/EN/TXT/HTML/?uri=CELEX:32022R2065
- European Commission, SME definition (including partner/linked enterprise aggregation): https://single-market-economy.ec.europa.eu/smes/sme-fundamentals/sme-definition_en
- Directive 2011/93/EU, Articles 3–7: https://eur-lex.europa.eu/legal-content/EN/TXT/?uri=CELEX:32011L0093
- Web3Forms autoresponder documentation (Pro feature): https://docs.web3forms.com/getting-started/pro-features/autoresponder
