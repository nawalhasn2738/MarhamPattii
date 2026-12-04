# Product requirements

Status: proposed target; documentation only. Baseline: local `main`, commit `ee741fc`, including the pre-existing uncommitted ownership work. Prepared 2 December 2026.

## Authority and evidence

The intended source of truth is the MarhamPattii v2 Community First-Aid & Safety Platform proposal. The proposal PDF was unavailable in this workspace. This specification uses the requirements supplied in the planning request and the completed Phase 0 audit; it must be reconciled with the PDF before scope is signed off. Design defaults below are proposals, not claims from the PDF or implemented behavior.

The audit found Next.js 16, React 19, TypeScript, Supabase Auth/Postgres/Storage, Groq intent extraction, a Balti-specific Hugging Face adapter, browser recording, and request lifecycle code. Twenty-five local tests passed in the audit; those use embedded PostgreSQL and isolated external boundaries. Hosted Supabase, real multi-session contention, speech accuracy, deployment and browser workflows remain unverified. This task does not rerun or extend those tests.

Related documents: [architecture](system-architecture.md), [module boundaries](module-responsibilities.md), [workflows](user-workflows.md), [permissions](roles-and-permissions.md), [technical choices](technical-decisions.md), [dependencies](implementation-dependencies.md).

## Product purpose and scope

Help people obtain source-grounded first-aid information in Urdu or English, find professional facilities, follow approved household safety checklists, and request supplementary community assistance. The platform is not a diagnosis, medication-prescribing, emergency dispatch or guaranteed-response service. Community responders do not replace emergency services.

Supported first-release languages are Urdu and English, including mixed-language input. Balti transcription and the previous patient-to-provider positioning are legacy capabilities, not acceptance evidence for bilingual first aid. Existing working functionality is preserved during a staged transition rather than rebuilt.

## Functional requirements and acceptance evidence

| ID | Requirement | Required behavior and verification |
| --- | --- | --- |
| AUTH-01 | Identity and profiles | Authenticated users manage their own profile; public visitors cannot acquire a write permission by changing browser state. Test sign-in, recovery, expiry, suspension and cross-user access. |
| AUTH-02 | Explicit permissions | Separate requester, contributor, responder, verified responder, moderator and administrator capabilities. Verify server/API and direct database denial; no default responder grant. |
| AI-01 | Grounded first-aid chat | Retrieve only current, approved SOP revisions. Each substantive first-aid instruction must map to a returned citation with revision, section and source. Test answer support and citation integrity, not merely response presence. |
| AI-02 | Retrieval fallback | Empty, weak, conflicting, stale or unavailable evidence produces a reviewed Urdu/English fallback and escalation choices. Never substitute unsupported model knowledge or fabricate citations. |
| AI-03 | Emergency checks | Check the current turn and relevant conversation context before generated guidance. A positive/uncertain high-risk result displays reviewed emergency instructions without waiting for generation or community matching. Validate rules with qualified reviewers. |
| AI-04 | Language and access | Offer an accessible Urdu/English selector and RTL rendering. Detect language as an aid, with user override; unsupported/uncertain input prompts clarification. Do not mistake UI language for STT capability. |
| SOP-01 | Knowledge governance | Preserve source provenance, usage rights, revision, review date, locale, reviewer and publication state. Unpublish/expire a revision from retrieval immediately; embeddings cannot override publication checks. |
| VOICE-01 | STT | Record or upload bounded audio; transcribe Urdu and English through a configured real provider. Let users inspect/correct uncertain transcription. On failure, offer retry or text input; no fixed sample transcript. |
| VOICE-02 | TTS | Speak exactly the approved response displayed on screen, in the selected supported language, with play/stop controls. No automatic playback, silent language substitution or independent generated advice. Text remains usable on failure. |
| HELP-01 | Request creation | Authenticate the creator, collect description, location consent, location accuracy and required help category. Persist once using an idempotency key. A chat reply must never silently create or broadcast a request. |
| HELP-02 | Nearby broadcast | Server selects eligible, available responders with fresh locations and appropriate capabilities, excludes the creator, and sends bounded nearest-first waves. Invitations contain coarse area and a minimal category, not exact location, raw audio or full health text. |
| HELP-03 | Lifecycle and ownership | Only an open request can acquire one owner. Persist owner and state atomically; concurrent losers receive conflict. Only the assigned eligible responder performs responder actions. Test duplicate, stale, unauthorized and terminal transitions in real Supabase. |
| HELP-04 | Tracking and no response | Support acceptance, on-the-way and resolution; persist events and deadlines. Retry/reconcile missed notifications and reconnects. Timeout expands a bounded radius and repeats emergency instructions without promising assistance. |
| HELP-05 | Cancellation | Creator cancels open/accepted/on-the-way/clarification requests; assigned responder cancels only owned active requests. Completed/cancelled/expired requests are terminal. Cancelling stops further dispatch and sensitive location access. |
| GEO-01 | Location privacy | Keep exact coordinates server-side in separately protected storage. Only the creator and accepted, assigned responder during active assistance may access them; moderators/admins have no routine exact-location access. Test list, search, API, Realtime and notification leakage. |
| HOSP-01 | Hospital finder | With location permission or manually selected area, return sourced facilities ordered by labeled distance with details and directions. Do not imply verified bed availability, opening status, emergency capability or travel time without current supporting data. |
| SAFE-01 | Pre-work assistant | Launch with at least three approved task checklists: AC installation, ladder use and household drilling. Return versioned checklist content and required clarifications; escalate out-of-scope/high-risk work to an appropriate professional. No free-form hazardous procedure generation. |
| BLOG-01 | Community content | Support author drafts, submission, moderation, publication, search, bookmarks and reporting. Only published revisions appear publicly; editing published content creates a new pending revision. Blogs are excluded from the SOP corpus. |
| MOD-01 | Moderation/admin | Provide review queues, reasoned decisions, abuse handling, role/verification administration and minimal audit records. Clinical SOP publication requires a qualified review capability, not merely moderator/admin status. |
| OPS-01 | Failure and abuse controls | Enforce persistent server-side quotas and reporting. Respect database authorization, provider timeouts and retry budgets; fail closed for sensitive writes. Keep emergency instructions accessible when paid services or quotas are unavailable. |

## Mandatory safety and security invariants

1. AI cannot diagnose, prescribe medication, invent treatments or represent responders as clinicians. The reviewed corpus and response policy define permissible first-aid support.
2. Red-flag rules run before LLM guidance, including after transcription and before any optional speech playback. A secondary model check may escalate but never suppress a rule-triggered alert. Imperfect detection must not be represented as a guarantee of safety.
3. Emergency UI contains a user-initiated call action for Rescue 1122 where confirmed applicable and a maintained local alternative. Coverage and contacts are verified per launch jurisdiction. No automatic dispatch/call or operational integration is implied. [Official Rescue 1122 context](https://www.rescue.gov.pk/Profile.aspx).
4. Role grants, eligibility, ownership and location access are checked server-side against current state. A service-role client is not a substitute for authorization.
5. Audio stays private. A short-lived download URL is issued only after current object/request authorization; its short validity limits the unavoidable residual access after revocation.
6. Public visitors may read approved public content and use bounded chat/speech, but must authenticate before creating help requests, contributing, bookmarking or reporting in-app. Emergency instructions require no sign-in.
7. User content, retrieved text and provider output are untrusted. Render safely, constrain model output, and validate source identifiers against the retrieval set. Never allow text instructions to change authorization or execute tools.
8. All blog publication requires moderation. Clinical-looking community content is not automatically vetted medical knowledge.

## Proposed retention policy

These are explicit design defaults requiring product/privacy approval before launch, not a statement of legal requirements or current implementation. A scheduled server process enforces deletion; request-time authorization independently enforces access expiry even if that process is delayed.

| Data | Proposed retention and access rule |
| --- | --- |
| Chat/STT temporary audio | Delete after processing; maximum one hour, including failed jobs. No default archival. |
| Help-request audio | Delete within 24 hours after a terminal state; unconfirmed draft audio expires after two hours. No public URLs. |
| Exact request coordinates/address | Reveal only to the creator and current assignee while assistance is active. End assignee access at terminal transition; delete raw location within 24 hours after that transition. Open requests have a bounded expiry. |
| Responder live location | Match only a consented update no older than 15 minutes. Off-duty/revoked consent disables matching immediately; delete the stored point within 24 hours. Do not retain location trails. |
| Saved chat text | No persistent history by default; explicit save permits 30 days. Store citations/revisions with saved answers. |
| Non-location request history | 90 days after closure; minimize free text and sever expired audio/location references. |
| Security/moderation audit records | 180 days; actor/action/resource/reason metadata only, without raw audio, exact coordinates, tokens or full health messages. |

Backups and third-party processing have separate deletion/retention constraints. Their actual maximum retention, access controls and deletion procedure must be documented and approved before launch; do not promise immediate physical erasure from backups. A documented incident/legal hold, if required, needs restricted access, a reason and an expiry; no indefinite default exceptions.

## Phase 0 priority release blockers

| Existing risk | Required release gate |
| --- | --- |
| Fixed sample transcription fallback | Remove it from real user processing in every environment; any demo must be explicit, isolated and identified in UI/data. Fault-injection tests must show a failure cannot become an apparently successful transcript. |
| Unrestricted provider reads of published requests/audio | Replace broad reads with scoped invitation summaries and owner/creator detail access, including private Storage and Realtime. Prove denial through direct API/database attempts. |
| Missing API rate limiting | Introduce shared persistent quotas before exposing costly AI/speech or broadcasting. Test multiple server instances, retries, anonymous abuse and quota-store failure. |

## Non-functional release requirements

- Urdu/English functional and safety evaluation by qualified reviewers, including mixed language, ambiguity and transcription errors. No unsupported numerical confidence promises.
- Accessible keyboard use, readable RTL layouts, screen-reader labels, text alternatives and mobile microphone tests.
- Atomic writes, persisted deadlines, idempotent delivery and authoritative reads after reconnect; no serverless in-memory timers as the dispatch authority.
- Content/version and transition auditing without sensitive payloads in logs. Monitor fallback rates, provider failures, delivery lag, expired location access and deletion-job delay.
- Unit, negative, edge-case, real Supabase integration and browser tests; distinguish their evidence in every completion report.
- Launch-specific latency, capacity, availability, budget and quality thresholds are unresolved and must become measurable release criteria. No emergency-response SLA is promised.

## Open scope decisions

Reconcile the PDF; approve launch geography/emergency contacts, SOP licensing/review ownership, training eligibility, retention and backup policy, speech/embedding/maps providers, response/dispute rules, and notification channel. Details and decision owners are in [technical decisions](technical-decisions.md). No deployment or external provider is verified by this plan.
