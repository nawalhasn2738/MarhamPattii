# UI/UX blueprint

Status: design only, 3 December 2026, local main. No frontend, API, database, environment or dependency implementation is authorized by these documents. Existing application and uncommitted work are preserved. Proposed designs are not evidence of working integrations or clinical approval.

Deliverables: [69-screen inventory](screen-inventory.md), [navigation and four journeys](navigation-and-user-flows.md), [design system](design-system.md), [complete API mapping and gaps](ui-api-mapping.md).

## 1. Evidence and design authority

Reviewed the completed [requirements](product-requirements.md), [architecture](system-architecture.md), [module responsibilities](module-responsibilities.md), [user workflows](user-workflows.md), [roles](roles-and-permissions.md), [technical decisions](technical-decisions.md), [dependencies](implementation-dependencies.md), [database dictionary](database-design.md), [ERD](database-erd.md), [RLS matrix](rls-access-matrix.md), [Storage](storage-design.md), [migration plan](database-migration-plan.md), [API contracts](api-contracts.md), [error catalogue](api-error-catalog.md), [API security](api-security-rules.md) and [Realtime contracts](api-realtime-contracts.md). The proposed 41 tables / 433 columns / 83 FKs remain authoritative database input; canonical requests is retained. The proposal PDF was not available in the preceding planning tasks; final scope still requires reconciliation.

Inspected all nine existing page files: [portal entry](../../frontend/src/app/page.tsx), [home](../../frontend/src/app/home/page.tsx), [record](../../frontend/src/app/record/page.tsx), [processing](../../frontend/src/app/processing/page.tsx), [confirmation](../../frontend/src/app/confirm/page.tsx), [sent/tracking](../../frontend/src/app/sent/page.tsx), [own requests](../../frontend/src/app/my-requests/page.tsx), [provider list](../../frontend/src/app/requests/page.tsx), [provider detail](../../frontend/src/app/requests/[id]/page.tsx). Also inspected [layout](../../frontend/src/app/layout.tsx), [CSS](../../frontend/src/app/globals.css), [components](../../frontend/src/components), [recording hook](../../frontend/src/hooks/useAudioRecorder.ts), [request context](../../frontend/src/context/RequestContext.tsx), [recorder context](../../frontend/src/context/RecorderContext.tsx), [client API](../../frontend/src/lib/api.ts), [session](../../frontend/src/lib/session.ts), [Supabase browser helper](../../frontend/src/lib/supabaseBrowser.ts), [audio validation](../../frontend/src/lib/audio.ts), [language options](../../frontend/src/lib/languages.ts) and [status rules](../../frontend/src/lib/requestStatus.ts). These are static source observations; no browser/runtime or hosted service verification occurred.

| Existing evidence | Reuse in later implementation | Planned redesign / limitation |
| --- | --- | --- |
| PatientShell uses sticky brand header, safe-area padding, en/ur direction and a 420px maximum phone column | Brand, safe areas, language direction, compact title/content/actions hierarchy | Expand to responsive app/workspace layouts. Current role switch is not the target capability model |
| globals.css has teal/apricot/ice palette, Figtree and Noto Nastaliq Urdu, rounded cards, reduced waveform/pulse motion | Familiar identity and existing styling approach; no new UI framework needed | Some small badge foreground pairs fail proposed normal-text contrast; dark media query changes background without a full dark palette; no dark-mode claim |
| Root metadata describes Balti voice bridge and html lang is fixed en; languages include bft | Existing locale plumbing as a starting point | Target metadata/content, en/ur document language and mixed-direction handling need explicit future change; preserve legacy Balti routes until approved cutover |
| Provider password form exists in /; patient portal is a browser role selection, not account registration | Supabase SDK session verification and form patterns | No target signup/recovery/profile/admin UI exists; no self-assigned responder capability from a portal card |
| ActionButton, LanguageOption, MicButton, ConfirmationCard, ProcessingSteps, RecordingTimer | Adapt existing primitives and states | Input errors, state announcements and current purpose-specific copy need extension |
| AudioPlayer has play/pause, duration and visual track; recording hook distinguishes denied/unsupported/short/silent/errors and releases tracks | Reuse browser recording, validation and playback foundation | Playback rejected-promise/error/seek/expired-link UX needs design implementation; animated Waveform is decorative, not measured sound level |
| Existing recorder bounds 2..60 seconds and audio byte/type validation 400 bytes..4 MiB | Starting constraints, subject to authoritative target/provider validation | Do not silently reuse Balti provider/model for Urdu/English or infer accuracy |
| Request list/detail uses status, can_manage, blocked controls and API-confirmed updates; own tracking has refresh/cancel | Status cards, confirmations, server-backed lifecycle patterns | Current provider detail loads dashboard list; broad reads/audio signing must not become community invitation access |
| Explicit demo-audio cards appear in current home/processing; server fallback can manufacture sample transcript | Keep demonstration separate if deliberately retained | Never present demo as real first-aid input or recovery from real STT failure; release blocker remains |
| RequestContext/session persist legacy visit/request credentials through sessionStorage and audio persistence; Supabase SDK persists its own auth session | Keep legacy scoped recovery behavior intact until approved migration | Target unsent sensitive drafts remain in memory; do not reuse legacy browser visit storage for new precise locations, chat history, evidence or full request caches. SDK auth storage is a distinct existing identity mechanism, not a content cache |
| Existing CSS adjusts small widths/heights/landscape and reduced animation | Preserve useful adaptation patterns | Desktop, keyboard, screen reader, RTL and device workflows require later usability verification |

### Screen scope and status

The screen inventory defines 69 proposed frontend routes: A identity/global 11, B first aid 5, C help/responder 17, D hospitals 2, E safety 4, F blogs 8, G management 22. Wizard steps and auth callback are counted; dialogs, tabs, map/list modes and error states are not additional screens. A screen can be fully specified while blocked by missing API/policy/provider evidence; blocked actions are explicitly disabled in the design. No read projection is invented to make a screen appear implementable.

## 2. Experience hierarchy and core layouts

The first visible safety layer is reviewed emergency access, outside the message feed. A red-flag response expands a labeled emergency block above the answer/composer; it never waits for generation, map loading, sign-in or dispatch. Only verified jurisdiction contacts become phone actions. Show unknown coverage honestly. The interface never claims that an alert detected every emergency, a phone handoff called successfully or a responder will arrive.

Use calm teal navigation and white/ice reading surfaces. Reserve dark red with a pale red surface for emergency/stop/destructive states; use text and icons with it. The main routine task has one primary action. Secondary community help is clearly supplemental, separate from emergency-service contact and chat submission.

Five reusable layout families:

1. Public reading: header, emergency access, narrow purpose/title, list or article, supporting footer.
2. Auth/form: global header, single form with visible labels, error summary, one primary action, safe back route.
3. Conversation: emergency region, title/session state, readable message column, inline citations, composer and optional voice controls.
4. Request/workspace: status/connection header, owned summaries or authorized detail, timeline, permitted actions; no maps of all users.
5. Management: scoped sidebar/header, queue filters, selected target/evidence, independently authorized decision panel; mobile stacks evidence above controls.

Desktop content maximum 1200px, reading measure about 68 characters, form maximum 560px. Chat may have an optional saved-session rail; responder and management screens use a 240px navigation rail at wide widths. At narrow widths keep a single semantic content order. Do not show placeholder live hospital maps, fake invitation cards or dummy operational totals as production content.

### Important text wireframes

These describe ordered regions, not React/HTML/CSS implementation. Bracketed clinical wording is an approval placeholder, not treatment advice.

Landing / dashboard:

~~~text
Brand     English / Urdu     Emergency help     Sign in / Profile
[Reviewed emergency access; verified regional call only if applicable]
How can we help?
[Ask first-aid question]  [Request supplementary community help]
[Find a hospital] [Pre-work safety] [Community stories]
Signed-in only: [My current requests] [Allowed responder/manage shortcut]
Community limits, privacy and language support / supporting footer
~~~

First-aid conversation:

~~~text
Brand / First aid                                  Emergency help
[Expanded reviewed emergency instruction when flagged]
[Applicable call action] [Text alternatives] [Optional additional help]
Session: Not saved / Saved until actual expiry / Save outcome unknown
User: corrected question
Assistant: Grounded / Emergency / Clarification / Safe fallback label
Readable approved text
[Source title · publisher · edition · section] [Read permitted source]
[Listen] [Stop] [Audio unavailable; text remains]
[Question textarea] [Record voice] [Send]
[Explicit save-history choice before starting a saved session]
~~~

Requester tracking:

~~~text
My request · server status · Last checked time / Offline last known
[Emergency access and supplementary-help reminder]
Current stage; actual dispatch progress/deadline; no arrival countdown
Own description/category / own exact point only through authorized read
[Show my location] [Play my attached audio] (separate authorized reads)
Persisted timeline; missing historical timestamp shown Unknown
[Edit pending request] [Cancel if allowed] [Report] [Refresh]
No responder-only progress controls, live responder map or invented contact
~~~

Invitation versus committed assignment:

~~~text
Before accept: own invitation expiry, coarse area, category, distance band
[Accept] [Decline]   No exact point, transcript, audio or requester identity
Accepting... / Unknown outcome: checking own invitation
Only after committed winner and a new authorized read:
Assigned request status; necessary private detail; exact point on demand
[On the way when supported] [Clarification status] [Complete] [Cancel]
Terminal: private detail removed; own minimized receipt, back to invitations
~~~

Checklist and hospital layouts:

~~~text
Checklist title / pinned edition / locale / source / reviewed scope
[Hazards, professional-only requirements and stop conditions]
[Structured clarification fields] [Unknown is not safe]
[ ] Approved item text     item warning, if any
Checked n of N · Local progress, not saved
[Review progress] -> Not safety certification / professional escalation
---
Hospital search: [Use location] [Manual coordinates / configured pin]
[Radius / supported filters] [Search] [List | configured map]
Name · straight-line distance · actual source/verification fields
[Details] -> [Directions; external data-sharing explanation]
No live beds, opening or ETA assertion without supporting data
~~~

Contribution/review layout:

~~~text
Own post: Visibility [active/flagged/archived] | This revision [draft/...]
Approved public revision stays separate from the new private revision
[Title] [Body] [Ready cover if configured] [Save draft] [Preview] [Submit]
---
Scoped review: kind/resource/current state / independent reviewer check
Authorized target + necessary evidence / current source and rights
[Decision] [Required reason] [Actual validity/review date where required]
[Confirm decision]   Visibility action separate, never self-approval
Unavailable read/assignment context -> blocked form; no inferred evidence
~~~

## 3. Interaction and recovery contract

Initial means a fresh authorized read or clearly unsent in-memory input. Busy means an operation is pending, not successful. Never replace confirmed state with optimistic server status. Local draft typing/checkmarks can update immediately because they are labeled unsaved and do not claim a server result.

| Workflow | Initial and user action | Loading | Validation failure | API/network failure and retry | Confirmed result / navigation |
| --- | --- | --- | --- | --- | --- |
| Registration/login | Public form; user submits | Lock submit, preserve form; emergency access remains | Inline + summary; no role field | Safe auth error; explicit retry, no account enumeration | Supabase session/confirmation outcome, then profile setup or authorized destination |
| Password recovery | Validated SDK recovery flow | Exchange/update status, no token display | Invalid context routes back to recovery | Generic failure; no promise email sent or instant session revocation | Provider-confirmed result then safe login/dashboard according to flow |
| Transient chat | Empty/composer; select topic or submit text | No unchecked streaming; safe emergency text outside chat | Empty/length/locale problem retains text | Review server fallback labels; no auto-retry costly POST; offline text alternative | Actual grounded/cited, clarify, emergency or honest fallback shown in place |
| Saved chat | Fresh B05 ordinal; submit new turn | One pending append; explicit saved label withheld | Stale ordinal reload/reconcile | Unknown commit fresh history, no auto-append; emergency answer still shown with explicit not_saved/unconfirmed | Confirmed saved answer remains in session; no historical fallback-reason reconstruction |
| Voice | User taps record after explanation | Permission, recording, upload, transcribing distinct | Too short/silent/type/size labels; correction editable | Denied/unsupported/provider failure -> type instead or explicit retry; no sample substitution | User confirms actual corrected transcript into composer; it is not automatically sent |
| TTS / private playback | User requests audio of displayed approved text or authorized own media | Retrieving/synthesizing, then actual play event | Unsupported locale/proof/source -> text stays | Playback rejection, expired URL or provider failure explicit; reauthorize for new link; do not loop generation | Play/pause/stop only reflect media events; leaving/revocation stops and releases audio |
| Help creation | Local draft -> location consent -> review -> explicit publish | Freeze exact payload and operation key; prevent double tap | Return to first invalid step, no broadcast | If timeout, unknown outcome; reconcile own list or same-key receipt; no blind new-key resubmit | Persisted request then scoped detail; dispatch queued is not notified or accepted |
| Edit/cancel help | Fresh own pending/allowed state; confirmation | One operation/version; no optimistic state | Bad reason/location/state keeps form honest | 409/412 refresh and show winning state; replay only same authorized operation/key; no terminal reopening | Fresh committed state; cancel ends assignee sensitive access |
| Acceptance / decline | Fresh own coarse invitation; explicit action | Disable accept/decline together while pending | Eligibility/expiry/generation checked server-side | Competing loser 409; reload C12; unknown acceptance reconcile own invitation/assignments before retry | Committed winner then fresh detail/location; decline closes invitation only |
| Responder progress/complete | Current active assignment; explicit reason/confirmation | One transition at a time | No requester progress permission; unsupported on_the_way disabled | DB failure no success; concurrent cancel/complete shows fresh winner; terminal may deny detail read | Current own active detail or minimized terminal receipt; private data removed |
| No responder / escalation | Request pending, actual next deadline | UI countdown is advisory, never runs dispatch | No user radius/recipient override | Offline UI marks stale; worker continues persisted schedule; fresh snapshots after reconnect | Server expands bounded waves or expires pending only; no guaranteed responder |
| Hospital discovery | Permission or manual point; explicit search | Keep origin/result mismatch visible; map optional | Finite point, consent and allowed radius required | Denied -> manual point; provider outage != no results; retry search explicitly | Actual sourced distance-sorted list/detail; external directions only on user action |
| Checklist | Pin edition, answer clarifications, tick local items | Load approved content; explicit completion-check request | Unknown required answers not safe; wrong IDs rejected | Failure retains local choices as unchecked-by-server; refresh loses progress; withdrawn content blocks | Transient summary, not saved/certified; return to missing items or professional help |
| Blog draft/revision | Own editable draft or explicit new revision | Save/submit/upload separate | Field errors and failed/quarantined media block attachment | Unknown non-idempotent POST reconcile own list/version; no autosave/replay promise | Private draft or pending review; published revision changes only by real independent approval |
| Bookmark/reaction | Supported desired state; explicit action | Row/control busy; confirmed state remains | Login/visibility/optional capability gates | PUT/DELETE desired-state retry safe where contracted; missing read state labeled unknown | Confirmed relation receipt; no invented reaction totals |
| Reports/review/admin | Current scoped target + evidence and explicit reason | Decision pending; no global/private fallback | Missing scope/source/read context blocks decision | Stale/unknown POST result needs real authorized read; missing read API remains a blocker | Actual receipt/state; no broad lifecycle overrides, fake review history or clinical endorsement |

Global failures follow the [error catalogue](api-error-catalog.md): 400/422 field/contract errors; 401 SDK refresh once, no automatic write replay; 403 permission denied; 404 indistinguishable missing/outside scope; 409 state/key conflict; 410 own expired resource; 412 refresh/reconcile; 428 fetch precondition first; 429 show server retry advice; 503 explicit dependency/quota unavailability. Correlation reference is safe to show; never display raw provider/DB stack, credentials, clinical payload or exact coordinate in an error.

Read retries use bounded backoff and manual refresh. Other than contracted idempotent operations, writes are never replayed by a network reconnect, browser history navigation, visibility event or service-worker queue. No offline write queue is proposed. Emergency material already delivered with the app remains visible through dependency failure; an initial offline visit before app assets load is not guaranteed.

## 4. Lifecycle and privacy behavior

| Canonical persisted state | User label and permitted UI |
| --- | --- |
| pending_confirmation | Legacy unconfirmed draft only; current compatibility flow retains confirm/discard. New C01 wizard is local until publish, not a fictional persisted v1 draft |
| pending | Open; creator may edit/cancel; only eligible intended responder may attempt acceptance; creator sees aggregate matching, not responder positions |
| accepted | Responder assigned, not guaranteed medical/professional care or arrival; current assignee may clarify/complete/cancel and on-the-way only when supported |
| clarification_requested | Same owner retained; status shown. No messaging/reply API exists; do not invent a responder conversation or assume the requester can edit accepted location |
| on_the_way | Target new state; enable only after compatible schema/RPC/API/UI integration verification. No ETA/live tracking implied |
| completed | Assistance marked finished by assigned authorized responder; requester cannot complete; terminal sensitive assignee access ends |
| cancelled | Permitted creator/assignee cancellation committed; stops matching, no reopen |
| expired | Target pending-only final deadline result; must be persisted by worker after state extension verified; local timer never expires request |

Closed/expired invitations are dispatch states, separate from request lifecycle. Decline stores state=closed; only the immediate successful decline receipt can acknowledge that operation. After reload show Closed unless a supported persisted reason is available. Do not equate a closed invitation with a cancelled request or invent a declined state. A new request after a terminal result is a deliberate fresh request, never a reopen/automatic retry.

Exact incident coordinates, address, private text and audio never appear on invitation cards, list summaries, push payloads, public profile menus, URLs or analytics. Acceptance is not enough locally: use fresh authorized C02/C05/H03 before display. Creator sees own permitted private detail; active assignee only necessary data, until server access ceases. Moderators/admins receive no routine location/audio panel.

On terminal/authorization change, stop playback, release media URLs, clear private in-memory panels and invalidate owned queries. Clear private state on logout/account change; Back/history cannot reveal another account's cached page. Already copied data or unexpired issued URLs cannot be remotely erased. Never promise instant revocation of all JWTs or signed bearer media.

Realtime RT01..RT08 carries minimal hints on private own-user topics, not authoritative data. Dedupe event IDs; a fresh scoped read establishes state. Reconnect/foreground refetch appropriate C03/C11/C12/C16/C17/B03/F04/review snapshots, without resubmitting writes. No unread inbox/read-receipt persistence is inferred. On unavailable Realtime, explicit bounded polling displays connection degradation. Offline notification reachability still requires a real configured transport.

Availability withdrawal, suspension or training expiry during active assistance needs the unresolved disposition/access policy; do not silently reassign or force-complete a request. OPEN expiry does not become an accepted-case deadline. Request access expiries must be independently shown/handled as server decisions.

## 5. Compatibility, content and release gates

The [mapping gap register](ui-api-mapping.md#4-uiapi-and-data-gaps) records missing reads, unsupported UX and provider activation gates. No changes to prior API/database documents are made. Proposed UI routes do not automatically replace legacy /home, /record, /processing, /confirm, /sent, /my-requests or provider /requests routes. A future staged cutover must preserve legacy token ownership, verified provider login and private audio without granting community responder rights. No ID-only legacy-to-account ownership link is designed.

Minimum safety launch tasks remain AC installation, ladder use and household drilling. Electrical/gas appliance checklists are optional additional approved content. No task card without approved locale/version, generated hazardous procedure, certification badge or fabricated completed-history view. All clinical/emergency/Urdu wording, topic suggestions and checklist text need qualified governance; this blueprint contains no treatment instructions.

Remaining launch decisions include proposal reconciliation, jurisdiction/contact coverage, reviewer qualification/assignment, responder capability taxonomy, legacy identity mapping, retention/backups, active-case revocation, provider evaluation, media scanning, quotas, notification transport and accessibility/user testing. Actual hosted schema/RLS/Storage/Realtime, PostGIS and pgvector remain unverified. They are dependencies, not configuration achievements.

## 6. Validation and future acceptance

Documentation checks: unique screen IDs/routes, required per-screen fields, endpoint reference existence, all 110 API contracts accounted for (105 screen-facing and five worker-only), local file/anchor links, diagrams' source structure, token contrast calculations, and pre-existing file hashes. No application code, styles, API design, database schema or existing documents change.

Checked results: 69 unique screen IDs and routes; 17 per-screen design items including the name; 32 reusable component contracts; 110 exact API method/path ledger entries; all local links and anchors resolved; four flowcharts passed a restricted source-grammar/node/edge/reachability check. This is not a Mermaid renderer/parser execution or browser layout test. Static contrast calculations identify existing failing badge pairs and proposed replacements; they do not establish WCAG conformance.

Later implementation acceptance must use behavior tests and browser/device sessions, not render-only tests: concurrent acceptance with one winner; duplicate publish and unknown commit; cancel/complete race; refresh/reconnect; revoked access/back navigation; microphone permission/noise and playback failure; bilingual/RTL long content; keyboard/screen reader; 320px reflow and zoom; actual provider-empty versus provider-failure; published revision with pending edit; blocked admin reads; no precise data in events/URLs/logs. Report mocked and real Supabase/provider/browser evidence separately.

These five documents complete planning only. No runtime integration is verified and implementation does not start automatically.

