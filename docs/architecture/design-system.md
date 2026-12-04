# Design system

Status: proposed design tokens and component contracts only, 3 December 2026. No CSS, React, font, icon, framework or dependency is installed or changed. Keep the existing Tailwind/CSS and lucide-react foundation. See [blueprint](ui-ux-blueprint.md) and [screens](screen-inventory.md).

## 1. Identity, colors and contrast

Retain the current teal, ice, apricot, dark ink, rounded cards and English/Urdu typography. Routine pages should be calm and readable; emergency/stop information uses a reserved red region with a title and icon, not a red application background. Avoid authority symbols that imply clinical certification; use the existing wordmark and simple icons, not a newly invented medical accreditation mark.

| Token / use | Proposed value | Relationship to current CSS |
| --- | --- | --- |
| Brand / primary action | #0e4f5c | Existing teal; white action label |
| Brand pressed | #123d45 | Existing darker teal from current role-card gradient; validate all paired labels |
| Secondary support surface | #e6f2f3 | Existing ice; teal text; never white text |
| Accent / illustration / active step fill | #f2a33a | Existing apricot; dark ink text; never white small text |
| Canvas | #f3f7f8 | Existing bg light |
| Reading background | #f7fbfb | Existing screen |
| Card / input surface | #ffffff | Existing card |
| Main text | #14262b | Existing ink |
| Secondary text / functional input boundary | #5b7078 | Existing mute; can provide strong input edge instead of pale decorative line |
| Decorative separator | #d5e2e5 | Existing line; not sufficient as only required input/focus boundary |
| Success text | #176b46 on #e5f5ee | Darkened from existing #1f8a5b for normal badge text |
| Warning text | #8a5008 on #fef4e2 | Darkened from existing #a8620a for small normal text |
| Emergency / danger text | #8f302b on #fde9e7 | Darkened from existing #c2453d for small normal text |
| Danger action | #8f302b with #ffffff label | Separate destructive action from primary teal; explicit verb/reason |
| Focus | #0e4f5c outline on light + white offset gap | Three-pixel visible outline; on dark surfaces use white inner gap plus contrasting outer ring |

Measured using sRGB relative luminance on the specified solid pairs, rounded to two decimals (rounding is display only, not a pass decision):

| Foreground / background | Contrast ratio | Proposed use |
| --- | ---: | --- |
| #ffffff / #0e4f5c | 9.16:1 | Primary action text |
| #14262b / #f7fbfb | 15.01:1 | Reading text |
| #5b7078 / #ffffff | 5.21:1 | Secondary text and input outline |
| #5b7078 / #f7fbfb | 4.99:1 | Supporting text |
| #14262b / #f2a33a | 7.51:1 | Accent text |
| #176b46 / #e5f5ee | 5.77:1 | Success badge text |
| #8a5008 / #fef4e2 | 5.96:1 | Warning badge text |
| #8f302b / #fde9e7 | 6.85:1 | Emergency badge text |
| #ffffff / #8f302b | 8.00:1 | Danger action text |

Current combinations #1f8a5b/#e5f5ee (3.84:1), #a8620a/#fef4e2 (4.36:1) and #c2453d/#fde9e7 (4.27:1) miss the proposed normal-text minimum. Current #d5e2e5 on white is 1.33:1 and remains decorative only. This is a design finding, not a stylesheet fix or full page accessibility evaluation. Validate proposed warning/danger pairs, focus, hover, disabled and mixed surfaces during implementation; do not assume inherited opacity or a gradient retains contrast.

Target WCAG 2.2 AA; normal text at least 4.5:1, large qualifying text at least 3:1, meaningful non-text boundaries/icons at least 3:1 against adjacent colors. Contrast must be calculated for actual rendered pairs, not token names. [W3C contrast guidance](https://www.w3.org/WAI/WCAG22/Understanding/contrast-minimum.html), [non-text contrast](https://www.w3.org/WAI/WCAG22/Understanding/non-text-contrast.html). The W3C references establish the thresholds; proposed token adjustments are this project's design choices.

Do not enable an automatic dark theme from the current single background override. A complete tested dark semantic palette, readable controls, map attribution and approved source content is a later explicit design extension. Maintain usable light styling under system dark preference and test browser forced-colors separately.

## 2. Typography, spacing and structure

English: existing Figtree with Segoe UI/system sans fallback. Urdu: existing Noto Nastaliq Urdu with Noto Naskh Arabic/serif fallback; test glyph shaping and line wrapping. Use actual en/ur language metadata at the appropriate document/block level, RTL for Urdu flow and isolated LTR for phone numbers, URLs, opaque references and coordinates. Don't mirror a map, play triangle or internationally recognizable symbol; mirror directional Back/Next arrows and layout order only where directionally meaningful. Never implement RTL using CSS visual order that contradicts keyboard/reading order.

| Role | English proposal | Urdu proposal / behavior |
| --- | --- | --- |
| Page title | 28px / 1.25, 700; 24px on narrow phones | 28px / 1.9, 500; 26px narrow; wrap freely |
| Section heading | 22px / 1.35, 600 | 24px / 1.9, 500 |
| Body / input | 16px / 1.6, 400 | 18px / 2.0, 500; never clip diacritics |
| Button / label | 16px / 1.4, 600 | 18px / 1.9, 500; height grows for wrapping |
| Supporting metadata | 14px / 1.5 | 16px / 1.9; safety instructions never reduced to metadata |
| Timer / numeric status | Tabular numbers, 32px / 1.2 if prominent | Isolated numeric run; duration text separately labeled |

Do not force condensed uppercase Urdu, letterspacing on joined Urdu text or ellipsis on clinical warnings. Font fallback must remain functional if Google Fonts is blocked/offline; font hosting/privacy and download strategy require a future deployment decision, not a new installation here. Reviewed Urdu translations are required; browser translation is not approval.

Spacing proposal: 4, 8, 12, 16, 20, 24, 32, 48px. Group label+field+error within 8px; form sections 24px; unrelated primary/destructive actions at least 16px apart. Page gutters 16px narrow, 24px tablet, 32px desktop. 1px decorative lines; required control outlines use a contrasting boundary. Card/input/action radii 16/12/14px, consistent with current CSS; pills only for concise textual statuses, not long instructions.

Shadows: card 0 4px 16px rgba(14,79,92,.06), floating panel 0 10px 24px rgba(14,79,92,.12). A shadow alone does not identify an input or interactive boundary. Avoid decorative gradients behind critical text. One primary CTA per immediate task; default min-height 48px with growing height for Urdu or multi-line labels. Compact secondary controls still have at least 44x44px touch area; emergency and acceptance actions 48px or larger.

Inputs: persistent label, helper, type-appropriate keyboard/autocomplete, clear required state, error text tied by description; placeholder is an example, not the only label. Required/invalid and disabled/busy are distinct. Password manager/paste permitted; no inaccessible cognitive challenge invented. Focus doesn't submit a form or trigger permission prompts.

Icons use the installed lucide-react set where appropriate: 20px alongside labels, 24px standalone within a 44px or larger hit area, consistent 2px stroke. Use a warning triangle with Emergency/Stop text, a microphone with Record label, a map pin with location purpose, a bookmark with explicit set/remove label, and a shield/check only for the exact recorded verification scope. Decorative icons are hidden from assistive technology; meaningful icon buttons have an accessible name and visible label or discoverable text. Never use a check icon alone to imply safe treatment, successful delivery or certification. No new icon package or unrelated illustration system is proposed.

## 3. Reusable component catalogue

These are 32 proposed component contracts. Names describe responsibilities, not files to create. Adapt existing primitives where suitable; no new component library is proposed.

| ID / component | Purpose and important variants | Reuse / existing basis |
| --- | --- | --- |
| DS01 AppHeader | Brand, current context, language, emergency link; public/authenticated/management variants; no private previews | All screens; evolve PatientShell |
| DS02 DesktopNavigation | Scoped active-section links; public/app/manage; capability resolved before privileged entries | Dashboard, responder, management |
| DS03 MobileNavigation | Five main destinations with clear labels and More; responder/manage links inside scoped More; current item announced | Public/app layouts; no crowded icon-only bar |
| DS04 ProfileMenu | Own profile, contributions, updates, responder/workspace if allowed, sign out; session pending variant | Authenticated header; never role self-assignment |
| DS05 LanguageControl | English/Urdu, pressed/selected and unavailable-content states; preserve context with correct direction | All screens; LanguageOption basis |
| DS06 EmergencyBanner | Compact general access, expanded reviewed red flag, unknown coverage/offline alternatives; text+icon+call only if applicable | All public/app flows; outside chat feed |
| DS07 StatusBadge | Request lifecycle, dispatch state, revision approval, visibility, eligibility; distinct label namespaces | Cards/detail/reviews; current badge style adapted |
| DS08 FormField | Text/email/password/textarea/select/date/numeric; required/error/helper/disabled/busy | Auth/help/editor/admin; no clinical text in placeholder-only forms |
| DS09 ActionButton | Primary/secondary/destructive/link; idle/busy/disabled; explicit action label and no duplicate submit | All mutations; existing ActionButton |
| DS10 ConfirmationDialog | Cancel/complete/archive/delete/revoke with target, consequence and explicit confirm; unknown outcome not a success | Request, content, admin; focus-managed |
| DS11 LoadingSkeleton | Content-shaped loading without invented records/totals; aria-busy on container, single status message | Lists/details/queues; emergency text never hidden |
| DS12 EmptyPanel | Genuine zero results/no history/no invitations; scoped next action | Lists and searches; distinct from unavailable |
| DS13 ErrorPanel | Validation, auth, conflict, dependency, offline/unknown outcome; safe correlation ref, explicit retry | Every module; no raw provider error |
| DS14 ConnectionStatus | Live hints available / refreshing / offline last checked / polling; no false delivery status | Tracking, invitations, chat history |
| DS15 RequestCard | Own coarse summary and actual state; no exact point/audio; unknown timestamps explicit | Own help/dashboard; existing summary cards |
| DS16 DispatchInvitationCard | Own category/coarse area/distance bucket/expiry and read-only closed variant | Responder list/dashboard |
| DS17 LocationConsentPanel | Use GPS, manual coordinates, optional configured pin; accuracy/consent/withdraw variants | Help/hospital/responder; purpose explained separately |
| DS18 Timeline | Persisted request events with actual sequence/time; unknown/retention-limited state, no fabricated history | Request tracking/assignment; not client-authored |
| DS19 ChatMessage | User/assistant, grounded/emergency/clarify/fallback, pending/error, saved/not_saved/unconfirmed | Chat home/saved session; no independent medical advice |
| DS20 SourceCitation | Actual publisher/edition/section/locale, valid/current-unavailable/rights-limited; link to permitted source | Chat and source views; no generated citation |
| DS21 MessageComposer | Text, send, record, language and consent; unsent/pending/disabled; explicit send | Transient/saved conversation |
| DS22 RecorderPanel | Idle/permission/recording/processing/denied/silent/short/error, stop/cancel, elapsed time | Voice input; MicButton, RecordingTimer, hook basis |
| DS23 TranscriptReview | Actual editable transcript, locale/uncertainty and emergency signal; use-text/cancel | Voice capture; no sample fallback |
| DS24 AudioControls | Ready/loading/playing/paused/ended/expired/failed; labeled stop and accessible seek if supported | Original audio and approved TTS; AudioPlayer basis |
| DS25 HospitalCard | Real name, labeled straight-line distance, source-known details; unknown-field variant | Hospital list/map-equivalent result |
| DS26 ChecklistItem | Native checkbox, approved instruction, hazard/professional/stop/unknown-answer variants | Checklist reading/evaluation |
| DS27 ProgressSummary | n of N; incomplete/escalation/all checked; explicitly local/not saved/not certification | Safety steps/summary |
| DS28 BlogCard | Published public card versus own revision card; visibility and approval shown independently | Feed/bookmarks/contributor dashboard |
| DS29 ContentEditor | Semantic text editing and plain-text alternative; unsaved/saving/private draft/read-only pending; source-bound edition variant | Blogs and knowledge preparation |
| DS30 ModerationStatusPanel | Pending/rejected/approved/withdrawn; actual allowed reasons, unknown missing metadata | Author status and typed review |
| DS31 ScopedQueueAndDetail | Allowed filters, cursor pagination, minimal row, scoped evidence, unavailable read context; responsive cards/table | Review/report/user/operations lists; no global private feed |
| DS32 UploadStatus | Purpose/type/size/actual scan readiness; pending/quarantined/ready/deletion_pending/failed | Avatar/cover/help audio/evidence/source; no fake scan success |

Don't create separate one-off versions of the same confirmation, status, skeleton or error component for every screen. Model status namespaces explicitly so a blog's approved revision cannot become a request badge or a public visibility permission. Existing SafetyNote may evolve into ordinary disclaimer copy; it cannot replace the emergency banner. ProcessingSteps remains useful for actual measured stages; never display a provider stage completed before its response.

### Status language

Request pending = Open; accepted = Responder assigned; on_the_way = Responder marked on the way; clarification_requested = Clarification requested; completed = Assistance marked finished; cancelled = Cancelled; expired = Matching expired. on_the_way/expired remain gated target states. Requester cannot click responder progress.

Dispatch sent/queued/delivered/accepted/closed/expired must use only actual API states and timestamps; do not invent a universal delivered badge or map closed to declined. Immediate C14 success may say Invitation declined, but historical receipt cannot guarantee that reason.

Blog visibility active/flagged/archived and edition approval draft/pending_review/approved/rejected are two badges. A published post can retain its approved version while a newer draft is private. Evidence verified/approved means the recorded check only, not clinical authority. Checklist All items checked never becomes Safe, Certified or Permission to work.

## 4. Responsive and accessible behavior

Proposed breakpoints are content/layout choices, not new framework configuration:

| Viewport | Navigation and layout | Interaction rules |
| --- | --- | --- |
| 320..639px | Single column; 16px gutters; mobile primary nav; full-width forms; list-first hospitals | Keep 48px primary controls; wrap Urdu labels; no fixed-height warning; safe-area bottom padding |
| 640..1023px | 24px gutters; two-column noncritical overview cards if readable; compact navigation drawer | Reading/forms remain narrow; request/review evidence retains semantic order |
| 1024px and wider | 32px gutters; optional 240px sidebar; max 1200px workspace; chat history rail; map/list side by side if configured | Content remains usable with sidebar collapsed and at zoom-triggered narrow layout |
| Short/landscape/keyboard-open | Header reduces optional content, composer grows/scrolls with page; sticky region cannot cover focus | Keep emergency action visible/reachable; no duplicate CTA covering content; respect visual viewport and device safe areas |

Mobile nav: First aid, Help, Hospitals, Safety, More; More includes Blogs, Profile, own contributions/bookmarks/updates and granted responder/manage workspaces. Emergency access is a persistent labeled header/region, never only a More item. Desktop uses explicit section links and scoped workspaces. With a keyboard open, avoid trapping input behind a fixed bottom bar; move navigation into normal flow or use a collapsible alternative while keeping emergency access reachable.

Keyboard: skip-to-content link; semantic landmarks; logical DOM/tab order; visible focus on every interactive element; native controls where feasible. Dialog has initial focus on safe relevant control, focus trap, Escape closes when no unsafe discard/irreversible action is underway, and returns focus to trigger. Unknown write outcome must remain inspectable after closing a modal. Menus/drawers use announced expanded state and keyboard navigation; no hover-only actions.

Screen readers: heading hierarchy, explicit button names, label+error associations, status regions for completed actions, concise alert for new emergency/error. Don't reannounce elapsed seconds, entire feed or every streamed token. Queue/table cells have row labels. User updates must not steal focus or auto-scroll when the user reads an earlier message; offer Jump to latest.

Reflow/zoom: target no two-dimensional scrolling for ordinary content at 320 CSS px equivalent; allow map/table exceptions only with equivalent usable list/cards. Test 200% text scaling and 400% browser zoom, long Urdu/English strings, user font/spacing overrides, large text and landscape. Never disable zoom. Source citations and IDs wrap; safety text is never ellipsized.

Motion: reduced-motion removes waveform/pulse/slide animation, smooth scroll and nonessential transforms. Still show Recording text/timer. No flashing alert or mandatory animation/sound; no autoplay. Use progress indicators for real progress only; indefinite busy messages disclose waiting without fake percentages.

Touch: project default 44x44px minimum areas (48px primary) exceeds WCAG's 24x24px AA minimum with its allowed exceptions; don't present 44px as an AA requirement. Map pin dragging always has coordinate/text alternative. [W3C target-size guidance](https://www.w3.org/WAI/WCAG22/Understanding/target-size-minimum.html).

Focus must never be entirely hidden by author-created sticky content; aim for fully visible focus including header/emergency/composer/bottom bars. [W3C focus-not-obscured guidance](https://www.w3.org/WAI/WCAG22/Understanding/focus-not-obscured-minimum.html). These are design goals, not a claim of tested WCAG conformance.

## 5. Content, privacy and component acceptance

Use short concrete verbs: Send question, Publish request, Accept invitation, Cancel request, Mark assistance finished, Save draft, Submit for review. Distinguish Not saved, Saved, Save outcome unknown, Queued, Delivered only if confirmed, and Accepted. Never use Success for a queued notification, checked checklist, empty dataset or failed provider transcription.

Urdu and English copy needs reviewed translations and stress-context usability testing. Do not author clinical fallback text as a UI task. Keep emergency instructions applicable and source-governed; no diagnosis, prescriptions or dosages. Community contributions must not receive the vetted-source visual treatment.

No private values in page title, favicon badge, browser notification preview, link URL, accessible hidden text, analytics, client error logging or print view. Screen-reader-only content has the same authorization requirements as visible content. No automatic clipboard copying or export of request location/evidence. Public hospital coordinates are facility data, distinct from private search origin.

Later component tests must verify behavior: disabled duplicate actions, focus/error recovery, stale request conflict, sensitive data removal, keyboard/source expansion, audio failure, actual RTL wrapping, preserved public revision during private edit and truthful unknown/empty states. This design task does not run component or browser tests.

