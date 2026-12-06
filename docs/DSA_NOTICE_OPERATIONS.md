# AltCards — formal DSA notice operations

**Status:** implementation and operations draft. The live form-to-mailbox delivery path was verified on 6 December 2026. Do not claim overall DSA readiness until the manual notice workflow, applicable legal/controller decisions and remaining release gates below are completed.

## Owner verification — 6 December 2026

The owner submitted a test through the deployed public formal notice page and confirmed receipt at the configured privacy/support mailbox. This confirms the live GitHub Pages → Web3Forms Free → owner-mailbox delivery path for the **formal DSA form**.

- Public page: https://marekanto.github.io/alternative_flashcards/dsa-notice.html
- Implementation: merged PR #155 (c1b187611dc07fac594da81ec10ae8234758640e).
- GitHub Pages deployment: run 47576698155 succeeded.
- Owner-confirmed result: test message received at the configured mailbox on 6 December 2026.

This test does **not** establish that a notifier acknowledgement, a reasoned decision/redress message, or an uploader statement of reasons has been sent and tested. It also does not resolve DSA service classification, exemptions, legal basis, retention or recordkeeping. The old implementation gap concerning the **existence and technical delivery** of an electronic notice route is resolved; operational and legal gates remain open.

## Electronic notice channel

- Public page: dsa-notice.html (linked from the app's feedback/contact dialog and copied into the Capacitor web build).
- Delivery: existing Web3Forms Free access key and monitored publisher mailbox. No paid autoresponder or new provider is added.
- The form requests the exact electronic location, a sufficiently substantiated explanation of alleged illegality, notifier name and email unless the narrow Article 16(2)(b) exception is claimed, and a good-faith accuracy/completeness statement.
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
- [ ] Determine whether AltCards is a hosting service / online platform for the relevant feature and whether any applicable micro/small-enterprise exemption applies. Article 16 sits in the hosting-services section; do not assume the online-platform exemption removes Article 16.
- [ ] Determine whether Article 20 internal complaint-handling and Article 21 out-of-court settlement requirements apply to AltCards. Keep #133 open until this has been assessed and implemented if required.
- [ ] Verify that public privacy/community pages disclose this channel and the actual processing, recipient, contact and retention facts before publication.

## Official reference

- Regulation (EU) 2022/2065 (Digital Services Act), Articles 16–17 and 19–21: https://eur-lex.europa.eu/legal-content/EN/TXT/HTML/?uri=CELEX:32022R2065
- Directive 2011/93/EU, Articles 3–7: https://eur-lex.europa.eu/legal-content/EN/TXT/?uri=CELEX:32011L0093
- Web3Forms autoresponder documentation (Pro feature): https://docs.web3forms.com/getting-started/pro-features/autoresponder
