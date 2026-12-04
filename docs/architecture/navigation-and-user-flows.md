# Navigation and user flows

Status: proposed routes and journeys only, 3 December 2026. [Screen inventory](screen-inventory.md) defines all 69 screens; [API mapping](ui-api-mapping.md) specifies real contract dependencies and blocked actions. These diagrams do not establish implemented providers or state migrations.

## 1. Global structure and role-aware navigation

Public desktop header: Brand, First aid, Hospitals, Safety, Blogs, Emergency help, language, Sign in. Authenticated header additionally exposes Help, own profile menu and only granted workspaces. Mobile uses First aid, Help, Hospitals, Safety, More; More contains Blogs and account/workspace links. Public Help entry explains authentication then returns to the safe compose path. No private data or unsent draft is encoded into return URLs. Current section is visually and semantically marked.

Profile menu: Profile, My requests, My contributions, Bookmarks, Updates/settings, responder workspace if current grants permit, management workspace if current scoped capabilities permit, Sign out. Choosing a workspace is navigation only; it never changes roles or logs out a user merely to switch tasks. Logout clears private state and follows actual Supabase session semantics, not instant JWT revocation.

| Actor | Navigation / initial destination | Hidden or forbidden |
| --- | --- | --- |
| Public visitor | Landing, first aid/voice, emergency, hospitals, published checklists/blogs; sign in/create account | Private help, saved chats, reports/bookmarks, author drafts, responder/management workspaces |
| Ordinary authenticated requester | Dashboard; own help; account; optional saved chats; public modules | Accept/progress/complete actions, other users' requests, responder invite lists, admin links |
| Ordinary contributor | Same user account plus own contributions, new draft, bookmarks/report controls | Publish/approve controls, another author's private revision, clinical-source editor |
| Applied but unapproved responder | Own application/evidence/status/settings where allowed | Eligible invitation/assignment actions or a verified badge inferred from application |
| Current eligible community responder | Responder dashboard, own invitations, own active assignments, verification/availability | Exact requester detail before acceptance, other responders' assignments, live responder map |
| Verified/trained responder | Same navigation; current category eligibility derived from approved training and grant | Diagnosis/prescribing or all-category entitlement; verification alone is not clinical reviewer role |
| Scoped moderator | Assigned review/report queues, supported target action history | User role grants, operations by default, exact requester location/audio, unrelated evidence |
| Administrator | Controlled users/grants, configured operations and approved administration capabilities | Clinical publication/evidence or routine incident browsing without additional actual capability |
| Knowledge editor / qualified reviewer / verifier / curator overlays | Only own edition preparation, assigned independent clinical review, assigned evidence review or sourced hospital maintenance as specifically granted | Admin status is not a substitute for the needed scoped capability; no self-review |

Navigation checks A04/A07 and current target authorization; do not infer management entitlement from display name, URL, stale local role, applicant status or a JWT-only cached role. Unauthorized deep links return 401/403 or non-enumerating 404 as the API defines, with a safe Home/Sign-in action and no private skeleton values. Permission checks run again on mutations; a visible button is not authorization.

Supporting footer: scope/community disclaimer, public module links, language, emergency access, privacy/help/terms information **only where approved static content exists**. Privacy/help/terms pages are not counted in this 69-screen feature inventory because their actual content, legal/privacy approval and routes remain unspecified; record UI-G14 before implementation. Do not ship dead or placeholder links, emergency-service endorsement or an unsupported contact-message form.

### Global navigation diagram

All IDs in diagrams are local nodes; labels reference planned screen IDs. Conditional checks represent server-confirmed permissions, not client role selection.

Diagrams deliberately use the basic quoted-node/decision/directed-edge subset of [official Mermaid flowchart syntax](https://mermaid.js.org/syntax/flowchart.html). Validate this source subset, node references and reachability without installing a renderer; actual rendered layout remains unverified.

~~~mermaid
flowchart TD
  Landing["UA01 Public landing"]
  Emergency["UA10 Emergency access - no login"]
  Chat["UB01 First aid and voice"]
  Hospitals["UD01 Hospital list and configured map"]
  Safety["UE01 Approved safety tasks"]
  Blogs["UF01 Published blogs"]
  Login["UA02-UA06 Supabase account flows"]
  Gate{"Verified identity and current permissions?"}
  Setup["UA07 Own profile setup"]
  Dashboard["UA09 Authenticated home"]
  Help["UC01-UC08 Own help requests"]
  Profile["UA08 Profile and UA11 updates settings"]
  Author["UF03-UF08 Own contributions and bookmarks"]
  ResponderGate{"Responder capability currently granted?"}
  Applicant["UC09-UC10 Own application and evidence"]
  Responder["UC11-UC17 Own responder workspace"]
  ManageGate{"Actual scoped management capability?"}
  Manage["UG01-UG22 Allowed management sections"]
  Denied["Safe denied view without private data"]
  Landing --> Emergency
  Landing --> Chat
  Landing --> Hospitals
  Landing --> Safety
  Landing --> Blogs
  Landing --> Login
  Login --> Gate
  Gate -->|Profile needed| Setup
  Setup --> Dashboard
  Gate -->|Verified and active| Dashboard
  Gate -->|No valid identity| Denied
  Dashboard --> Help
  Dashboard --> Profile
  Dashboard --> Author
  Dashboard --> ResponderGate
  ResponderGate -->|No grant - may apply| Applicant
  ResponderGate -->|Granted| Responder
  Dashboard --> ManageGate
  ManageGate -->|Allowed scope| Manage
  ManageGate -->|No scope| Denied
  Dashboard --> Emergency
~~~

## 2. Landing to account and dashboard

1. Landing offers immediate public first aid/emergency/facility/checklist/blog access. Choosing a protected action explains sign-in without granting a patient role in browser state.
2. Sign up uses A01 Supabase adapter; registration received does not promise delivered email/session. Callback uses the supported SDK exchange/confirmation flow and approved redirects.
3. Sign in A02 adopts the user's own SDK session; A04/A07 load identity/permissions. A05/A06 profile setup if needed, then safe original authorized destination or dashboard.
4. Forgot/reset password use existing Supabase SDK recovery/update operations with allowlisted redirects; no invented API route or credential table.
5. After logout, account change or authorization failure, purge private UI memory and invalidate active detail reads; global public emergency access remains available.
6. Expired callbacks/recovery context have an explicit restart route. Never loop between login and callback, print tokens or store them in draft form state.

Browser Back and deep-link refresh do not reconstruct unsent sensitive chat/help/blog drafts. Warn before intentional departure from unsaved work; explain data loss after unavoidable reload. Existing legacy requester credentials are separate narrowly scoped proof and cannot be promoted into an account by knowing a request ID.

## 3. Requester help journey

No network write occurs during local describe/location/review steps except explicitly consented optional media upload. C01 is explicit publication, not an invisible consequence of chat/voice or wizard navigation.

~~~mermaid
flowchart TD
  Entry["Help entry and visible emergency option"]
  Auth{"Authenticated requester?"}
  SignIn["UA03 Sign in with safe return"]
  Describe["UC01 Description and approved category"]
  Location["UC02 Explicit private location consent"]
  Point{"Valid consented point available?"}
  Manual["Manual coordinates or configured pin"]
  Review["UC03 Review exact payload and disclosure"]
  Submit["C01 One operation key - explicit publish"]
  Outcome{"Confirmed API outcome?"}
  Unknown["Unknown write outcome - reconcile own list or same key"]
  Track["UC05 Fresh own detail and aggregate dispatch progress"]
  Pending{"Current persisted state?"}
  Edit["UC06 Edit pending only - rematch version"]
  Active["Assigned status - no requester progress action"]
  Cancel["UC07 Confirm permitted cancellation"]
  Terminal["Completed cancelled or expired - minimized history"]
  NoResponse["Persisted next deadline - emergency alternative stays"]
  Fresh["C02 C10 C16 Fresh authorized snapshots"]
  Entry --> Auth
  Auth -->|No| SignIn
  SignIn --> Describe
  Auth -->|Yes| Describe
  Describe --> Location
  Location --> Point
  Point -->|Denied or unavailable GPS| Manual
  Manual --> Point
  Point -->|Valid| Review
  Review --> Submit
  Submit --> Outcome
  Outcome -->|Network ambiguous| Unknown
  Unknown -->|Confirmed existing request| Track
  Unknown -->|Same key while retained| Submit
  Outcome -->|Committed or authorized replay| Track
  Outcome -->|Validation failure| Describe
  Track --> Pending
  Pending -->|Open| NoResponse
  Pending -->|Open edit| Edit
  Edit --> Fresh
  Pending -->|Accepted or clarification or on the way| Active
  Pending -->|Allowed cancel| Cancel
  Cancel --> Fresh
  Active --> Fresh
  NoResponse --> Fresh
  Fresh --> Track
  Pending -->|Terminal| Terminal
~~~

Dispatch is a server worker activity. Creator views actual wave/deadline/notified aggregates from C16, not individual responder points, guessed eligible counts or fabricated transport delivery. No responder at a deadline triggers worker I04 only while pending. The UI does not expand radius, select responders, expire a request or promise arrival. Missing target expiry/on-the-way states remain gated.

Cancellation and completion race: whichever valid transaction commits first wins. Requester confirmation remains busy until response; conflict refetches actual state. A failed/unknown cancellation is not displayed as cancelled. Terminal request requires an explicit new request if help is needed again, never automatic reopening.

## 4. Responder invitation and acceptance journey

Application approval, capability grants, current training, availability/location consent and actual eligibility are distinct gates. GPS is user-reported, not proof of physical presence. No online browser or notification alone proves a responder is reachable or qualified.

~~~mermaid
flowchart TD
  Apply["UC09 Own application and UC10 evidence"]
  Eligibility{"Current grant training availability and fresh consent?"}
  Settings["UC16 Resolve actual eligibility blockers"]
  Dashboard["UC11 Dashboard and UC12 own invitation list"]
  Invite["UC13 Own coarse invitation only"]
  Choice{"Explicit action?"}
  Decline["C14 Close own invitation"]
  Receipt["UC17 Own minimized receipt - no historical reason assumed"]
  Accept["C13 Atomic acceptance with current key and version"]
  Result{"Authoritative outcome?"}
  Lost["Conflict or expiry - clear accept controls"]
  Unknown["Unknown outcome - fresh own invitation and assignments"]
  Authorized["UC14 New C02 access check then C05 or H03 if needed"]
  Progress["C07 or C08 Authorized assignee progress"]
  Finish["UC15 C09 Confirm assistance finished"]
  Cancel["UC07 C06 Permitted assigned cancellation"]
  Terminal["Committed terminal transition removes private data"]
  Apply --> Eligibility
  Eligibility -->|Not eligible| Settings
  Settings --> Eligibility
  Eligibility -->|Eligible| Dashboard
  Dashboard --> Invite
  Invite --> Choice
  Choice -->|Decline| Decline
  Decline -->|Confirmed| Receipt
  Choice -->|Accept| Accept
  Accept --> Result
  Result -->|Competing loser or expired| Lost
  Lost --> Receipt
  Result -->|Network ambiguous| Unknown
  Unknown -->|Confirmed own active assignment| Authorized
  Unknown -->|No current acceptance right| Receipt
  Result -->|Committed winner| Authorized
  Authorized --> Progress
  Progress --> Authorized
  Authorized --> Finish
  Authorized --> Cancel
  Finish -->|Commit| Terminal
  Cancel -->|Commit| Terminal
  Terminal --> Receipt
~~~

Two responders can press Accept simultaneously. Both screens wait; the database decides exactly one winner. Loser sees This invitation is no longer available (or precise own-scope conflict text), never the other responder's identity or private requester details. Same-key replay may acknowledge an applied operation, but a fresh current-state read still gates access. New-key duplicate acceptance conflicts.

Decline does not cancel the incident. Immediate confirmed decline can acknowledge the user's action; refreshed closed receipt cannot fabricate a persistent declined reason. Completed/cancelled assignee may have only a minimal dispatch receipt; do not fall back to C02, location or audio if rights ended.

No UI flow silently reassigns an active case after revocation, location consent withdrawal or training expiry. Resolve the active-case disposition policy before enabling affected operations. No free-text clarification conversation, responder ETA or turn-by-turn request directions is implied by this journey.

## 5. First-aid and voice journey

First aid is available without account, precise location or saved history. Emergency access remains outside chat and requires no microphone permission.

~~~mermaid
flowchart TD
  Entry["UB01 First aid - visible emergency access"]
  Mode{"Text or explicit voice input?"}
  Voice["UB05 Consented recording and real B07 transcription"]
  VoiceResult{"Actual audio processing result?"}
  Correct["Editable transcript - emergency signal shown immediately"]
  Text["User reviews question and selected locale"]
  Save{"Explicit authenticated save session?"}
  Saved["B02 Then UB02 using B04 with fresh ordinal"]
  Transient["B01 Transient question and bounded context"]
  Safety["Reviewed server red flags before generated guidance"]
  Response{"Actual response mode?"}
  Emergency["Prominent reviewed emergency instruction - optional call"]
  Grounded["Approved grounded answer with actual citations"]
  Clarify["Minimal clarification without hiding emergency access"]
  Fallback["Safe reviewed low evidence unsafe unsupported or outage response"]
  Persistence["Show truthful saved not saved or unknown outcome"]
  Source["UB04 Permitted source edition and section"]
  Audio{"User requests approved audio?"}
  TTS["B08 Same displayed text and bound proof"]
  AudioFailure["Explicit audio failure - text remains usable"]
  Entry --> Mode
  Mode -->|Voice| Voice
  Mode -->|Text| Text
  Voice --> VoiceResult
  VoiceResult -->|Denied or failed| Text
  VoiceResult -->|Real transcript| Correct
  Correct -->|Explicit use text - no send yet| Text
  Text --> Save
  Save -->|Yes and valid account| Saved
  Save -->|No| Transient
  Saved --> Safety
  Transient --> Safety
  Safety --> Response
  Response -->|Emergency| Emergency
  Response -->|Grounded| Grounded
  Response -->|Clarify| Clarify
  Response -->|Fallback| Fallback
  Emergency --> Persistence
  Grounded --> Persistence
  Clarify --> Persistence
  Fallback --> Persistence
  Grounded --> Source
  Persistence --> Audio
  Audio -->|Explicit play| TTS
  TTS -->|Failed or unsupported locale| AudioFailure
~~~

The safety node is server processing inside B01/B04, not a new client API or a clinical diagnosis detector. A missing safety policy or inability to return even a reviewed fallback is an explicit error; bundled reviewed general emergency access stays available. No percentage clinical confidence is shown unless a future evaluated contract genuinely supports it.

Selecting a suggested topic fills the question; it does not submit or generate hidden instructions. Save-history is explicit before new saved session creation. No retroactive import endpoint is assumed for earlier transient conversation. Saved emergency answer may be shown even if history write failed, with truthful save outcome; ordinary failed saved writes use the error protocol. Fresh history contains only actually stored fields, not invented historical fallback reason.

TTS requires a valid grant/current source/policy check and speaks the approved displayed answer only. No automatic playback, diagnosis/dosage advice, silent locale substitution or generic untrusted text-to-speech engine is exposed. Failed TTS leaves readable text. STT failure offers text or actual retry; no fixed sample fallback.

## 6. Remaining module journeys

| Journey | Screen and action sequence | Failure / exit / completion |
| --- | --- | --- |
| Hospital | UD01 consented origin/manual point -> D01 sourced list/map -> UD02 actual detail -> D03 explicit external directions | Permission denied uses manual point; provider failure distinct from empty; map unavailable leaves list; disclose origin sharing; no guaranteed live facility status |
| Pre-work safety | UE01 approved task -> UE02 valid locale/edition -> UE03 hazards/clarifications/items -> E05 -> UE04 transient summary | Unknown answers/stop conditions block safety inference; unsupported task/expired content -> professional alternative; refresh loses local progress; never certification/history |
| Community author | UF03 own list -> UF04 create -> UF05 own draft edit -> UF06 private preview -> F08 submit -> scoped moderator UG05 | Save before submit; pending/rejected private; corrected edition creates new draft; public approved version separate; unknown write needs read reconciliation |
| Reader | UF01 public search -> UF02 published body -> signed-in bookmark/report; UF07 own bookmarks; UF08 private report | Withdrawn body no cached private fallback; optional reaction gated; relation read-state gap explicit; no own report-history screen invented |
| Moderation | UG04 scoped kind queue -> UG05 authorized target/evidence -> independent reasoned decision -> fresh queue | Missing assignment/context blocks action; no self-approval; clinical capability distinct; publication/visibility separate |
| Abuse reports | UG06 minimal queue -> atomic claim -> UG07 adequate current case evidence -> authorized decision -> UG08 supported target history | Full report-read API absent: case decision blocked if evidence unavailable; not resolved through broad request data |
| Operations/admin | UG01 allowed tiles -> UG02/UG03 users/grants or UG09 aggregates or UG10..UG22 typed configuration | Missing target read/discovery APIs block safe hydration/redrive; no worker endpoint exposed to browser; safety-policy approval remains blocked |

## 7. Supporting navigation, refresh and browser verification

Safe deep links contain opaque permitted resource IDs only; coordinates, raw text, private signed URLs, credentials and unsent drafts never become path/query/fragment values. A public source section anchor is allowed. Cross-account Back/reload reauthorizes. A 404 does not leak whether another user's request/draft exists. Private titles stay generic in browser history.

Fresh navigation fetches authoritative state; private resource snapshots are not persistent browser caches. Public approved content may be cached only under the existing freshness/visibility contract. On reconnect, read current state and rejoin only permitted private topics. Notifications are minimal hints; no broad table subscription, medical preview or automatic action.

Future manual browser verification must cover at least:

1. New public session: emergency access without login/location; unknown jurisdiction does not show unverified phone; English/Urdu and keyboard work.
2. Registration/confirmation/login/recovery with allowlisted callback; expired callback shows restart; no token left in URL/logs; profile permits no role grant.
3. Requester in browser A creates one request; double tap and network ambiguity reconcile once; refresh restores actual persisted request without unsent draft claim.
4. Eligible responders B and C open their own invitation: neither sees exact location/audio. Simultaneous acceptance produces one winner; loser cannot obtain private detail by direct URL/API.
5. Winner opens fresh detail; requester has no responder completion control. Cancel versus complete race shows one true result; terminal assignee detail/audio panels clear; refresh returns minimized receipt.
6. Deny GPS/microphone and fail media playback; use manual point/text; no sample transcript, fake map or success badge. Confirm Urdu/English actual provider behavior separately.
7. Drop network/Realtime while pending; status labeled stale; reconnect reads persisted state without another submission/acceptance. Expired invitation cannot be accepted after refresh.
8. Pin checklist version; unknown clarification is not safe; summary explicitly not saved/not certification; reload does not resurrect nonexistent history.
9. Author edits a published post into a new draft: public session still sees only approved revision; submission/approval requires distinct scoped moderator; unrelated user cannot fetch private preview.
10. Ordinary account visits /manage paths: no private flash/control; revoked reviewer loses evidence access. Missing report/policy/contact reads keep decisions disabled.
11. 320px/zoom/landscape/soft keyboard and RTL long text: emergency, focused fields, dialogs, citations and action labels remain usable; screen-reader updates not repeated each second.

These are future verification instructions, not executed browser tests. No live providers/hosted database were connected by this planning task.

