# User workflows

Status: target user and server behavior. Existing pages/lifecycle are reused incrementally; proposed states, jobs and integrations are not yet implemented. All operations follow [permissions](roles-and-permissions.md) and [retention](product-requirements.md#proposed-retention-policy).

## A. First-aid chatbot

1. Show Urdu/English selection, accessible text input and optional microphone consent. Language detection may suggest a choice, but the user can override it.
2. For voice, bound upload size/duration and call the configured real STT provider. Empty, uncertain or failed transcription offers correction, retry or text input, never a sample transcript. An evident emergency in available transcription still triggers emergency UI without waiting for the user to confirm a polished transcript.
3. Apply public/user quotas and normalize the bounded question and relevant conversation context. Perform reviewed Urdu/English/code-switching red-flag checks before LLM guidance. Ask a minimal clarifying question when uncertainty is not itself an escalation trigger.
4. If flagged, take workflow B immediately. Do not make retrieval or LLM availability a prerequisite for emergency instructions.
5. Retrieve current approved SOP revisions using locale-aware lexical/vector search. Validate publication, expiry, jurisdiction, source rights and applicability, not only a similarity score.
6. If evidence is absent, weak, conflicting or unavailable, return a reviewed safe fallback with escalation/clarification options. Do not fill gaps using general model knowledge.
7. Generate a constrained answer from the selected evidence. Treat user and source text as data; reject invented citations, diagnosis, prescriptions and unsupported instructions. Recheck source publication and grounding before delivery; failure returns fallback.
8. Display answer and citations identifying source, revision/section, locale and available source link. Do not expose private uploaded documents through public citations.
9. If the user requests audio, speak only the approved displayed answer in the requested supported language. TTS failure preserves text; play/stop is explicit. User may independently choose to create a help request, with its own confirmation and consent.

No negative red-flag result is a clinical clearance. New turns and changed symptoms rerun the safety check; an earlier response is not reused as proof of safety.

## B. Emergency escalation

1. Red-flag rules, relevant context or a high-risk uncertainty result select the reviewed emergency response mode before generated guidance.
2. Prominently show Rescue 1122 instructions where confirmed applicable, or the maintained local emergency contact for the selected jurisdiction. Offer a user-initiated telephone action and manual alternatives; do not auto-call or imply dispatch. Location permission is not required to see emergency instructions.
3. Keep the alert visible if AI, maps, audio or network operations fail. Only reviewed, applicable immediate instructions may accompany the alert; this plan does not author clinical instructions.
4. Offer supplementary community assistance as an optional separate action. Explain that no responder or arrival time is guaranteed and that contacting emergency services must not wait for community matching.
5. If chosen, authenticate/confirm the requester and use workflow C. Do not send raw chat history, exact location or health details to all nearby responders.

Launch jurisdiction/contact coverage must be verified from official sources. The [Punjab Rescue 1122 service](https://www.rescue.gov.pk/Profile.aspx) is an official reference, not evidence of a working platform dispatch integration or universal coverage.

## C. Community help request

1. Verify requester identity. Collect a minimal description, help category, consented point/accuracy or manually chosen location, and sharing explanation. Show emergency instructions where indicated.
2. Show a confirmation summary. On explicit submission, enforce quotas and an idempotency key. Persist OPEN (`pending`), private location, initial transition and dispatch outbox/deadline in one transaction. A retry returns the original request, not a duplicate.
3. Server searches within the current radius. Candidates must have explicit responder approval, appropriate current capability/training, availability, fresh consented location and no suspension; exclude the creator. Do not send raw responder points to the requester.
4. Order candidates by server-computed proximity and a deterministic tie-breaker. Notify a bounded nearest-first wave with a coarse area, help category and expiry. Persist invitation identity, delivery state and request version. Delivery is not acceptance.
5. An authenticated responder accepts a current invitation. Inside a transaction, recheck eligibility, ownership, OPEN status, invitation/version and deadline; lock/update the request and assign exactly one responder. Duplicates/concurrent losers get a clear 409 conflict; no exact details are returned to them.
6. Commit the status event and stop other invitation waves. Only the assignee's subsequent authorized detail read reveals necessary exact location and private request information. Other responders receive a minimal closure/invalidation notice.
7. Assigned responder marks on-the-way or requests clarification. Requester sees persisted status and can reply through a scoped channel if implemented; clarification is not an ownership release. Exact location cannot silently change underneath an assignee.
8. Assigned responder records completion/resolution through an authorized transition. Requester can acknowledge, rate/report or dispute according to the approved policy; cannot impersonate a responder-only completion action. Any final dispute/review rules remain a product decision.
9. Terminal commit ends dispatch and assignee sensitive access, starts retention deadlines, and leaves a minimized history. Reconnect/refresh reads authoritative state; Realtime is only a hint.

If delivery fails, a durable outbox retry records the failure without falsely claiming notification. If the app disconnects, deadlines continue on the server. A suspension, location-consent withdrawal or expired capability re-evaluates eligibility; an already assigned case needs an explicit safe cancellation/escalation procedure, never silent reassignment.

## Request state rules

Uppercase terms are product labels; existing lowercase values are preserved. Additional persisted values require a later deliberate migration and compatibility tests.

| Source | Target/action | Authorized actor and condition |
| --- | --- | --- |
| `pending_confirmation` | OPEN / `pending` | Creator confirmation; preserve legacy signed draft confirmation during transition |
| `pending_confirmation` | Discard draft | Creator/valid legacy draft credential, atomically; cleanup only audio belonging to a successfully discarded draft |
| OPEN / `pending` | `accepted` | Exactly one eligible invited responder, never creator; assign owner atomically |
| `accepted` | `on_the_way` (new) | Current eligible assignee |
| `accepted` | `clarification_requested` | Current eligible assignee; retain ownership |
| `clarification_requested` | `on_the_way` (new) | Current eligible assignee after clarification |
| `accepted`, `on_the_way`, `clarification_requested` | `completed` | Current eligible assignee; record outcome, no diagnosis assertion |
| OPEN, `accepted`, `on_the_way`, `clarification_requested` | `cancelled` | Creator; assignee may cancel its own assigned active request, never an unrelated OPEN request |
| OPEN | `expired` (new) | Authorized scheduled process after final dispatch deadline and current-version check |
| `completed`, `cancelled`, `expired` | Any active state | Denied; explicit new request if assistance is needed again |

Request version and idempotency protect stale progress, cancellation versus completion, duplicate submissions and repeated job delivery. Terminal competition has one winning transition; subsequent conflicting actions fail rather than overwrite it. Moderator actions use report/suspension workflows, not arbitrary request state edits.

## D. No responder available

1. Emergency guidance is already visible where relevant; never postpone it until timeout.
2. Persist the current wave deadline and eligible candidates. Proposed pilot defaults: 2 km, 5 km, then 10 km radii, at 90-second wave deadlines, ending within 10 minutes of publication. These are configurable product hypotheses, not response guarantees; validate regional density/accuracy before launch.
3. A scheduled worker checks the still-OPEN request/version and absence of acceptance before expanding. Only newly eligible/unnotified candidates receive the next nearest-first wave; previously notified recipients do not get duplicates.
4. Notify the requester that community help is not confirmed and repeat the emergency/local professional option. Allow cancellation; do not automatically broaden public disclosure or exceed consented limits.
5. At the bounded final deadline, atomically expire the OPEN request, stop jobs/invitations and start location retention. A late acceptance conflicts. Failed workers resume from durable state; closed requests cannot be reactivated by retries.

Radius, wave size, expiry and notification channels require product approval. Presence or an open browser tab is not evidence that a responder has been notified.

## E. Hospital finder

1. Explain purpose and request location permission; accept a manual area/pin when denied, inaccurate or unavailable. Do not infer an exact home location.
2. Query the selected sourced facility catalogue/provider through a bounded adapter. Validate coordinates and required attributes; record source/verification metadata.
3. Sort by labeled straight-line distance unless a real routing provider supplies travel distance. Indicate approximate/manual-origin accuracy; never invent travel time.
4. Show list/map, known details and source freshness. Empty coverage or provider outage has an explicit state, with manual search/emergency options rather than fake facilities.
5. On user selection, open supported directions. Explain that an external maps service receives the selected origin/destination; send no request transcript, token or unrelated health information. Missing routing support is explicit.

## F. Pre-work safety

1. User describes/selects AC installation, ladder use or household drilling and language. Unsupported tasks do not trigger generated procedural advice.
2. Retrieve an applicable approved checklist revision and source; run reviewed task-specific risk/escalation rules.
3. Ask only the structured clarifications required by that checklist. Unknown answers cannot silently count as safe conditions.
4. Display the approved checklist, prerequisites and stop/escalation conditions with optional progress tracking. Do not claim that ticking boxes certifies safety.
5. Where the task requires a qualified professional, present that escalation rather than substitute model-authored technical steps. An injury/emergency switches to workflow B. Missing/expired content produces an unavailable/professional-help state.

## G. Community blogs

1. Authenticated contributor creates a private own draft; validate/sanitize content and media, with quotas.
2. Author submits a specific revision for review. Author cannot set publication state directly.
3. Authorized moderator reviews the queued revision, checks reports/safety policy and approves or rejects with a reason; own submissions require another reviewer.
4. Approval publishes the approved revision only. Rejection returns it to author revision flow. No pending/rejected/private revision appears in public search, feeds or Realtime payloads.
5. Later edits create a new draft revision; retain the last approved version until review, unless content is hidden for safety. Cache/search invalidation follows publication/withdrawal events.
6. Authenticated readers bookmark and report a published revision. Moderator triages, hides/removes or dismisses with a reason and an audit event; reporter identity is not public.
7. Clinical claims in a blog do not make it an SOP. Clinical corpus inclusion requires the separate knowledge-review workflow and usage rights.

## Required failure and recovery tests

Across all workflows test invalid/missing input, unauthenticated and unrelated users, revoked roles, empty results, denied location/microphone permissions, wrong locale, provider timeouts, duplicate submissions, stale versions, concurrent accept/cancel/complete operations, reconnect/reload, and deletion-job delay. Real Supabase contention and real bilingual speech/browser results must be reported separately from isolated tests. No future workflow is complete because a page renders or a provider supports a language in documentation.
