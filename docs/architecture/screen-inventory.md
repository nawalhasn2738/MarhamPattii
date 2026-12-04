# Screen inventory

Status: proposed UI/UX design only, prepared 3 December 2026 on local main. These are **69 proposed routed screens**, including wizard steps, callback and terminal receipt views. Tabs, banners, dialogs, chat states, map/list modes and shared error views are not counted again. None is implemented by this task; an existing path such as / is explicitly a future redesign, not a claim the target experience exists.

Read [blueprint](ui-ux-blueprint.md), [navigation and flows](navigation-and-user-flows.md), [design system](design-system.md) and [API mapping and blockers](ui-api-mapping.md). All referenced v1 APIs remain target designs. The 41-table database design and API contracts are unchanged. SDK-only screens and incomplete read paths are identified, not silently filled with new endpoints.

## Reading each screen contract

Each entry specifies its role, purpose, header, ordered layout, actions, inputs, validation/authorization, APIs, loading/empty/error/success states, mobile behavior and accessibility. Every entry inherits the [global interaction rules](ui-ux-blueprint.md#3-interaction-and-recovery-contract) and [responsive and accessibility rules](design-system.md#4-responsive-and-accessible-behavior). The screen-specific rules below tighten those defaults.

Global header: brand, language, always-visible emergency access, verified profile menu if authenticated. Public screens have sign-in; authenticated screens have scoped application navigation; /manage screens use the narrower management sidebar only after current permission resolution. Forms have title, Back and unsaved-change handling. Headers never contain private request text/coordinates. Reusable confirmation dialogs do not add screens. No routine administrator override of exact location/audio is designed.

Read-only screens have no mutation-success toast. Their success state is an authorized fresh representation. Input validation runs locally for timely assistance and again on the server; frontend permission hiding is not authorization. Empty is only an actual successful empty response, never a database/provider failure.

## Screen index

| ID | Screen | Proposed route | Intended actor |
| --- | --- | --- | --- |
| [UA01](screen-inventory.md#ua01-public-landing) | Public landing | `/` | Public; all signed-in roles |
| [UA02](screen-inventory.md#ua02-sign-up) | Sign up | `/sign-up` | Public visitor |
| [UA03](screen-inventory.md#ua03-sign-in) | Sign in | `/sign-in` | Public or expired own session |
| [UA04](screen-inventory.md#ua04-forgot-password) | Forgot password | `/forgot-password` | Public visitor |
| [UA05](screen-inventory.md#ua05-reset-password) | Reset password | `/reset-password` | Holder of valid Supabase recovery session |
| [UA06](screen-inventory.md#ua06-authentication-callback) | Authentication callback | `/auth/callback` | Supabase confirmation/recovery visitor |
| [UA07](screen-inventory.md#ua07-profile-setup) | Profile setup | `/profile/setup` | Authenticated owner |
| [UA08](screen-inventory.md#ua08-profile-and-account-preferences) | Profile and account preferences | `/profile` | Any authenticated owner |
| [UA09](screen-inventory.md#ua09-authenticated-home) | Authenticated home | `/dashboard` | All current authenticated users; scoped capability sections |
| [UA10](screen-inventory.md#ua10-emergency-access) | Emergency access | `/emergency` | Public and all roles |
| [UA11](screen-inventory.md#ua11-updates-and-notification-settings) | Updates and notification settings | `/updates` | Authenticated owner; responders see own invitation updates only |
| [UB01](screen-inventory.md#ub01-first-aid-chat-home-and-transient-conversation) | First-aid chat home and transient conversation | `/first-aid` | Public or authenticated; quotas apply |
| [UB02](screen-inventory.md#ub02-saved-conversation) | Saved conversation | `/first-aid/sessions/{sessionId}` | Authenticated owner of nonexpired saved session |
| [UB03](screen-inventory.md#ub03-chat-history) | Chat history | `/first-aid/history` | Authenticated owner |
| [UB04](screen-inventory.md#ub04-approved-source-edition) | Approved source edition | `/sources/{documentId}` | Public published permitted source only |
| [UB05](screen-inventory.md#ub05-voice-capture-and-transcript-review) | Voice capture and transcript review | `/first-aid/voice` | Public or authenticated with explicit audio consent |
| [UC01](screen-inventory.md#uc01-compose-community-help) | Compose community help | `/help/new` | Authenticated requester |
| [UC02](screen-inventory.md#uc02-select-private-request-location) | Select private request location | `/help/new/location` | Same authenticated requester with in-memory draft |
| [UC03](screen-inventory.md#uc03-review-and-publish-help) | Review and publish help | `/help/new/review` | Same authenticated requester |
| [UC04](screen-inventory.md#uc04-my-help-requests) | My help requests | `/help` | Authenticated requester |
| [UC05](screen-inventory.md#uc05-requester-request-tracking) | Requester request tracking | `/help/{requestId}` | Creator; responder uses UC14 instead |
| [UC06](screen-inventory.md#uc06-edit-own-open-request) | Edit own open request | `/help/{requestId}/edit` | Creator of current pending request |
| [UC07](screen-inventory.md#uc07-cancel-help-request) | Cancel help request | `/help/{requestId}/cancel` | Creator in pending/accepted/on_the_way/clarification_requested; current assignee in owned active states |
| [UC08](screen-inventory.md#uc08-report-request-related-abuse) | Report request-related abuse | `/help/{requestId}/report` | Authenticated user with target visibility |
| [UC09](screen-inventory.md#uc09-responder-application) | Responder application | `/responder/setup` | Authenticated own applicant; no responder grant assumed |
| [UC10](screen-inventory.md#uc10-responder-training-verification) | Responder training verification | `/responder/verification` | Authenticated own responder applicant |
| [UC11](screen-inventory.md#uc11-responder-dashboard) | Responder dashboard | `/responder` | Current authenticated responder; pending applicant redirected to UC09 |
| [UC12](screen-inventory.md#uc12-nearby-invitations) | Nearby invitations | `/responder/invitations` | Intended eligible authenticated responder |
| [UC13](screen-inventory.md#uc13-responder-invitation-detail) | Responder invitation detail | `/responder/invitations/{dispatchId}` | Intended eligible responder, not creator |
| [UC14](screen-inventory.md#uc14-assigned-active-request) | Assigned active request | `/responder/assignments/{requestId}` | Committed current eligible active assignee |
| [UC15](screen-inventory.md#uc15-complete-assigned-assistance) | Complete assigned assistance | `/responder/assignments/{requestId}/complete` | Current active assigned responder only |
| [UC16](screen-inventory.md#uc16-responder-availability-location-and-transport) | Responder availability, location and transport | `/responder/availability` | Current authenticated own responder |
| [UC17](screen-inventory.md#uc17-own-closed-dispatch-receipt) | Own closed dispatch receipt | `/responder/receipts/{dispatchId}` | Intended responder of own dispatch, including former assignee |
| [UD01](screen-inventory.md#ud01-hospital-search-list-and-map) | Hospital search, list and map | `/hospitals` | Public or authenticated |
| [UD02](screen-inventory.md#ud02-hospital-details-and-directions) | Hospital details and directions | `/hospitals/{hospitalId}` | Public; directions explicit user action |
| [UE01](screen-inventory.md#ue01-safety-task-categories) | Safety task categories | `/safety` | Public or authenticated |
| [UE02](screen-inventory.md#ue02-checklist-overview-and-version-choice) | Checklist overview and version choice | `/safety/{checklistId}` | Public permitted content |
| [UE03](screen-inventory.md#ue03-checklist-items-and-progress) | Checklist items and progress | `/safety/versions/{versionId}` | Public current approved version |
| [UE04](screen-inventory.md#ue04-checklist-progress-summary) | Checklist progress summary | `/safety/versions/{versionId}/summary` | Public with in-memory valid evaluation |
| [UF01](screen-inventory.md#uf01-published-community-blog-feed) | Published community blog feed | `/blogs` | Public or authenticated |
| [UF02](screen-inventory.md#uf02-published-blog-detail) | Published blog detail | `/blogs/{postId}` | Public read; authenticated bookmark/reaction/report |
| [UF03](screen-inventory.md#uf03-my-contributions) | My contributions | `/contributions` | Authenticated own author |
| [UF04](screen-inventory.md#uf04-create-community-post) | Create community post | `/contributions/new` | Authenticated ordinary contributor |
| [UF05](screen-inventory.md#uf05-edit-own-draft-or-create-revision) | Edit own draft or create revision | `/contributions/{postId}/versions/{versionId}/edit` | Own author; editable draft only |
| [UF06](screen-inventory.md#uf06-own-revision-preview-and-moderation-status) | Own revision preview and moderation status | `/contributions/{postId}/versions/{versionId}` | Own author only; reviewer separate UG05 |
| [UF07](screen-inventory.md#uf07-my-bookmarks) | My bookmarks | `/bookmarks` | Authenticated owner |
| [UF08](screen-inventory.md#uf08-report-community-post) | Report community post | `/blogs/{postId}/report` | Authenticated reporter with visible published revision |
| [UG01](screen-inventory.md#ug01-protected-management-workspace) | Protected management workspace | `/manage` | Only actual moderator/admin/editor/verifier/curator capability holders; sections independently scoped |
| [UG02](screen-inventory.md#ug02-user-management-list) | User management list | `/manage/users` | Current administrator |
| [UG03](screen-inventory.md#ug03-user-status-and-role-grants) | User status and role grants | `/manage/users/{userId}` | Current administrator; controlled independent grants |
| [UG04](screen-inventory.md#ug04-typed-review-queue) | Typed review queue | `/manage/reviews` | Assigned moderator, qualified reviewer or verifier for selected kind |
| [UG05](screen-inventory.md#ug05-typed-review-detail-and-decision) | Typed review detail and decision | `/manage/reviews/{kind}/{resourceId}` | Actual per-kind assigned reviewer/verifier; own knowledge editor preview read-only |
| [UG06](screen-inventory.md#ug06-report-queue) | Report queue | `/manage/reports` | Scoped moderator or administrator |
| [UG07](screen-inventory.md#ug07-assigned-report-case) | Assigned report case | `/manage/reports/{reportKind}/{reportId}` | Assigned scoped moderator; extra capability for effect |
| [UG08](screen-inventory.md#ug08-scoped-moderation-action-history) | Scoped moderation action history | `/manage/actions` | Scoped moderator/admin for specific target |
| [UG09](screen-inventory.md#ug09-operational-overview) | Operational overview | `/manage/operations` | Administrator with operations scope |
| [UG10](screen-inventory.md#ug10-register-knowledgesource-provenance) | Register knowledge/source provenance | `/manage/sources/new` | Knowledge editor or scoped source administrator |
| [UG11](screen-inventory.md#ug11-prepare-immutable-sop-edition) | Prepare immutable SOP edition | `/manage/sop-editions/new` | Qualified knowledge editor; no publication grant assumed |
| [UG12](screen-inventory.md#ug12-create-safety-task-identity) | Create safety task identity | `/manage/checklists/new` | Knowledge editor |
| [UG13](screen-inventory.md#ug13-prepare-checklist-edition) | Prepare checklist edition | `/manage/checklists/{checklistId}/versions/new` | Authorized knowledge editor |
| [UG14](screen-inventory.md#ug14-register-sourced-hospital) | Register sourced hospital | `/manage/hospitals/new` | Hospital curator capability |
| [UG15](screen-inventory.md#ug15-verify-facility-fields) | Verify facility fields | `/manage/hospitals/{hospitalId}/verification` | Hospital curator capability |
| [UG16](screen-inventory.md#ug16-register-launch-jurisdiction) | Register launch jurisdiction | `/manage/jurisdictions/new` | Current administrator |
| [UG17](screen-inventory.md#ug17-launch-area-enablement) | Launch-area enablement | `/manage/jurisdictions/{jurisdictionId}` | Current administrator |
| [UG18](screen-inventory.md#ug18-prepare-emergency-contact) | Prepare emergency contact | `/manage/emergency-contacts/new` | Authorized contact administrator |
| [UG19](screen-inventory.md#ug19-emergency-contact-review) | Emergency contact review | `/manage/emergency-contacts/{contactId}/review` | Authorized contact administrator with actual review evidence |
| [UG20](screen-inventory.md#ug20-propose-operational-policy-version) | Propose operational policy version | `/manage/policies/new` | Administrator; safety draft additionally qualified editor |
| [UG21](screen-inventory.md#ug21-policy-approval-and-retirement) | Policy approval and retirement | `/manage/policies/{policyId}/review` | Administrator for nonclinical policy; independent qualified safety scope if later supported |
| [UG22](screen-inventory.md#ug22-source-usage-rights-decision) | Source usage-rights decision | `/manage/sources/{sourceId}/rights` | Authorized source-rights administrator |

# A. Landing, identity and global access

## UA01 Public landing

| Item | Design contract |
| --- | --- |
| Route | `/` (proposed frontend route) |
| Purpose | Public landing: Ask first-aid question within the stated scope. |
| Intended user / role | Public; all signed-in roles |
| Header and navigation | Global header defined above; current section marked; contextual Back without secret query parameters. |
| Main layout and ordered sections | Public header; concise purpose; primary first-aid entry; help, hospitals, safety and blog cards; community limits; footer |
| Primary and secondary actions | Primary: Ask first-aid question. Secondary: Emergency help, Find hospital, Sign in, Join community |
| Inputs | English/Urdu selector; optional supported jurisdiction |
| Validation and authorization | Locale en/ur; never require account, microphone or location for emergency access |
| Required API operations | [B10](api-contracts.md#b10-get-apiv1emergency-contacts), [B11](api-contracts.md#b11-get-apiv1jurisdictions) |
| Loading state | Keep general reviewed emergency access visible while contact catalogue loads |
| Empty / unavailable state | No verified regional contacts: show coverage unknown and general local-emergency direction |
| Error and retry state | Contact failure must not blank landing or substitute unverified numbers |
| Success and destination | Navigation to selected module; signed-in Continue opens UA09 |
| Mobile behavior | Single-column form/cards with full-width primary action; no horizontal role-card row; emergency access stays above content. |
| Accessibility | Visible labels/autocomplete where appropriate, logical heading order, form-error summary and focus on first invalid field; locale switch preserves context. |
| Limits / special behavior | Existing / is portal chooser; proposed redesign requires an explicitly staged future cutover. |

## UA02 Sign up

| Item | Design contract |
| --- | --- |
| Route | `/sign-up` (proposed frontend route) |
| Purpose | Sign up: Create account within the stated scope. |
| Intended user / role | Public visitor |
| Header and navigation | Global header defined above; current section marked; contextual Back without secret query parameters. |
| Main layout and ordered sections | Narrow auth form; language and emergency access; sign-in link |
| Primary and secondary actions | Primary: Create account. Secondary: Sign in |
| Inputs | Email, password, display_name, preferred_locale |
| Validation and authorization | Required fields and provider password policy; no role selector or forced responder grant |
| Required API operations | [A01](api-contracts.md#a01-post-apiv1authsign-up) |
| Loading state | Disable duplicate submit; do not log credentials |
| Empty / unavailable state | No account/session is expected initially |
| Error and retry state | Safe field errors or generic provider failure; do not reveal account existence |
| Success and destination | Registration received; explain confirmation may be required, then sign-in/confirmation flow; never claim email delivered |
| Mobile behavior | Single-column form/cards with full-width primary action; no horizontal role-card row; emergency access stays above content. |
| Accessibility | Visible labels/autocomplete where appropriate, logical heading order, form-error summary and focus on first invalid field; locale switch preserves context. |
| Limits / special behavior | No additional capability, data field or lifecycle state is implied. Apply the linked API's exact request fields, preconditions and response projection. |

## UA03 Sign in

| Item | Design contract |
| --- | --- |
| Route | `/sign-in` (proposed frontend route) |
| Purpose | Sign in: Sign in within the stated scope. |
| Intended user / role | Public or expired own session |
| Header and navigation | Global header defined above; current section marked; contextual Back without secret query parameters. |
| Main layout and ordered sections | Auth form; preserved safe return destination; visible emergency link |
| Primary and secondary actions | Primary: Sign in. Secondary: Forgot password, Create account |
| Inputs | Email and password; show-password toggle |
| Validation and authorization | Do not alter password; allowlisted same-origin return destination only; no sensitive URL context |
| Required API operations | [A02](api-contracts.md#a02-post-apiv1authsign-in), [A04](api-contracts.md#a04-get-apiv1me), [A07](api-contracts.md#a07-get-apiv1mepermissions) |
| Loading state | Signing in; keep form mounted without exposing password elsewhere |
| Empty / unavailable state | No valid session: show form |
| Error and retry state | Generic invalid credentials; bounded explicit retry; suspension handled from authoritative checks |
| Success and destination | Adopt own SDK session; resolve current permissions/profile, then UA07 or safe authorized destination |
| Mobile behavior | Single-column form/cards with full-width primary action; no horizontal role-card row; emergency access stays above content. |
| Accessibility | Visible labels/autocomplete where appropriate, logical heading order, form-error summary and focus on first invalid field; locale switch preserves context. |
| Limits / special behavior | No additional capability, data field or lifecycle state is implied. Apply the linked API's exact request fields, preconditions and response projection. |

## UA04 Forgot password

| Item | Design contract |
| --- | --- |
| Route | `/forgot-password` (proposed frontend route) |
| Purpose | Forgot password: Send recovery request within the stated scope. |
| Intended user / role | Public visitor |
| Header and navigation | Global header defined above; current section marked; contextual Back without secret query parameters. |
| Main layout and ordered sections | Short recovery form and privacy-neutral confirmation |
| Primary and secondary actions | Primary: Send recovery request. Secondary: Return to login |
| Inputs | Email |
| Validation and authorization | Supabase SDK recovery with approved allowlisted redirect and provider anti-abuse; no new API route |
| Required API operations | Supabase Auth SDK only; no additional custom endpoint. |
| Loading state | Show request in progress; prevent repeated clicks |
| Empty / unavailable state | No session required |
| Error and retry state | Generic bounded error; no account enumeration or promise of mail delivery |
| Success and destination | Generic recovery request received; return to login |
| Mobile behavior | Single-column form/cards with full-width primary action; no horizontal role-card row; emergency access stays above content. |
| Accessibility | Visible labels/autocomplete where appropriate, logical heading order, form-error summary and focus on first invalid field; locale switch preserves context. |
| Limits / special behavior | SDK-only flow; deployment redirects/email templates/rate controls unverified. |

## UA05 Reset password

| Item | Design contract |
| --- | --- |
| Route | `/reset-password` (proposed frontend route) |
| Purpose | Reset password: Set password within the stated scope. |
| Intended user / role | Holder of valid Supabase recovery session |
| Header and navigation | Global header defined above; current section marked; contextual Back without secret query parameters. |
| Main layout and ordered sections | Recovery-context form; explanation and login fallback |
| Primary and secondary actions | Primary: Set password. Secondary: Restart recovery |
| Inputs | New password and confirmation |
| Validation and authorization | Confirm match; provider policy; valid recovery context; never use arbitrary ordinary session as recovery proof |
| Required API operations | Supabase Auth SDK only; no additional custom endpoint. |
| Loading state | Validating provider recovery context, then saving |
| Empty / unavailable state | Absent/expired context: offer UA04 without showing password form |
| Error and retry state | Invalid/reused recovery link: generic recovery failure; no automatic retries |
| Success and destination | SDK confirms password update; follow provider session semantics and return to safe login |
| Mobile behavior | Single-column form/cards with full-width primary action; no horizontal role-card row; emergency access stays above content. |
| Accessibility | Visible labels/autocomplete where appropriate, logical heading order, form-error summary and focus on first invalid field; locale switch preserves context. |
| Limits / special behavior | SDK-only updateUser recovery flow; actual exchange/recovery detection and redirects require implementation verification. |

## UA06 Authentication callback

| Item | Design contract |
| --- | --- |
| Route | `/auth/callback` (proposed frontend route) |
| Purpose | Authentication callback: Continue after confirmed exchange within the stated scope. |
| Intended user / role | Supabase confirmation/recovery visitor |
| Header and navigation | Global header defined above; current section marked; contextual Back without secret query parameters. |
| Main layout and ordered sections | Transient callback status with safe fallback; no private profile prefetch before valid identity |
| Primary and secondary actions | Primary: Continue after confirmed exchange. Secondary: Restart sign-in |
| Inputs | Provider-issued supported callback parameters, never printed |
| Validation and authorization | Validate flow/state and allowlisted redirect; exchange through SDK; scrub credential-bearing URL after processing; do not cache |
| Required API operations | [A04](api-contracts.md#a04-get-apiv1me), [A07](api-contracts.md#a07-get-apiv1mepermissions) |
| Loading state | Confirming session; no perpetual spinner |
| Empty / unavailable state | No valid callback: sign-in/recovery choices |
| Error and retry state | Expired/malformed/exchange failure displayed safely; no raw token/error dump |
| Success and destination | Confirmation routes to setup/dashboard; recovery routes UA05 only after SDK recovery context confirmed |
| Mobile behavior | Single-column form/cards with full-width primary action; no horizontal role-card row; emergency access stays above content. |
| Accessibility | Visible labels/autocomplete where appropriate, logical heading order, form-error summary and focus on first invalid field; locale switch preserves context. |
| Limits / special behavior | Target UI route, not a new custom credential endpoint. |

## UA07 Profile setup

| Item | Design contract |
| --- | --- |
| Route | `/profile/setup` (proposed frontend route) |
| Purpose | Profile setup: Save profile within the stated scope. |
| Intended user / role | Authenticated owner |
| Header and navigation | Global header defined above; current section marked; contextual Back without secret query parameters. |
| Main layout and ordered sections | Single-column identity/locale form; explain responder application separately |
| Primary and secondary actions | Primary: Save profile. Secondary: Return to dashboard if profile sufficient |
| Inputs | display_name, preferred_locale; optional purpose-scoped avatar |
| Validation and authorization | A05 ETag; A06 allowlist; consent fields only where current approved policy explicitly supported |
| Required API operations | [A04](api-contracts.md#a04-get-apiv1me), [A05](api-contracts.md#a05-get-apiv1meprofile), [A06](api-contracts.md#a06-patch-apiv1meprofile), [A07](api-contracts.md#a07-get-apiv1mepermissions), [H01](api-contracts.md#h01-post-apiv1media), [H02](api-contracts.md#h02-get-apiv1mediaassetid), [H04](api-contracts.md#h04-delete-apiv1mediaassetid) |
| Loading state | Read own profile, then saving indicator |
| Empty / unavailable state | Uninitialized profile: editable supported fields, not invented verified identity |
| Error and retry state | 412 refresh/reconcile; failed upload remains unattached and removable; no success until save |
| Success and destination | Confirmed own profile; navigate UA09 |
| Mobile behavior | Single-column form/cards with full-width primary action; no horizontal role-card row; emergency access stays above content. |
| Accessibility | Visible labels/autocomplete where appropriate, logical heading order, form-error summary and focus on first invalid field; locale switch preserves context. |
| Limits / special behavior | Avatar optional; no mandatory upload or identity evidence. |

## UA08 Profile and account preferences

| Item | Design contract |
| --- | --- |
| Route | `/profile` (proposed frontend route) |
| Purpose | Profile and account preferences: Save within the stated scope. |
| Intended user / role | Any authenticated owner |
| Header and navigation | Global header defined above; current section marked; contextual Back without secret query parameters. |
| Main layout and ordered sections | Identity form; language; session controls; own permissions summary; responder links if applicable |
| Primary and secondary actions | Primary: Save. Secondary: Sign out, manage responder/notification settings |
| Inputs | display_name, preferred_locale, optional avatar_asset_id |
| Validation and authorization | No email/password/role/verification editing through profile; If-Match; clear private memory on logout |
| Required API operations | [A04](api-contracts.md#a04-get-apiv1me), [A05](api-contracts.md#a05-get-apiv1meprofile), [A06](api-contracts.md#a06-patch-apiv1meprofile), [A07](api-contracts.md#a07-get-apiv1mepermissions), [A03](api-contracts.md#a03-post-apiv1authsign-out), [H01](api-contracts.md#h01-post-apiv1media), [H02](api-contracts.md#h02-get-apiv1mediaassetid), [H04](api-contracts.md#h04-delete-apiv1mediaassetid) |
| Loading state | Read before edit; inline save status |
| Empty / unavailable state | No avatar: initials without guessed demographics |
| Error and retry state | 401 refresh once without automatic write replay; stale form preserved only in memory for reconciliation |
| Success and destination | Profile confirmed; logout clears local private state and returns public landing |
| Mobile behavior | Single-column form/cards with full-width primary action; no horizontal role-card row; emergency access stays above content. |
| Accessibility | Visible labels/autocomplete where appropriate, logical heading order, form-error summary and focus on first invalid field; locale switch preserves context. |
| Limits / special behavior | No account erasure/export UI: approved API and retention workflow absent; report gap. |

## UA09 Authenticated home

| Item | Design contract |
| --- | --- |
| Route | `/dashboard` (proposed frontend route) |
| Purpose | Authenticated home: Ask first aid or track current own help within the stated scope. |
| Intended user / role | All current authenticated users; scoped capability sections |
| Header and navigation | Global header defined above; current section marked; contextual Back without secret query parameters. |
| Main layout and ordered sections | Calm overview; first-aid CTA; own request summaries; safety/blog links; responder or manage workspace shortcuts only with grants |
| Primary and secondary actions | Primary: Ask first aid or track current own help. Secondary: Create help, responder workspace, own contributions |
| Inputs | No required form; own-list filters only |
| Validation and authorization | Resolve A07 before exposing privileged cards; no global responder directory or admin health feed |
| Required API operations | [A04](api-contracts.md#a04-get-apiv1me), [A07](api-contracts.md#a07-get-apiv1mepermissions), [C03](api-contracts.md#c03-get-apiv1merequests), [C17](api-contracts.md#c17-get-apiv1meresponder-assignments), [F04](api-contracts.md#f04-get-apiv1meblogs) |
| Loading state | Independent skeletons per authorized section; no sensitive content flash |
| Empty / unavailable state | No own requests: explicit create entry; no assignments: link eligibility if appropriate |
| Error and retry state | Partial widget failure stays local; permission change removes that section |
| Success and destination | Authorized summary links only; request state from fresh reads |
| Mobile behavior | Single-column form/cards with full-width primary action; no horizontal role-card row; emergency access stays above content. |
| Accessibility | Visible labels/autocomplete where appropriate, logical heading order, form-error summary and focus on first invalid field; locale switch preserves context. |
| Limits / special behavior | Contributor is ordinary authenticated capability; never a privileged role granted by UI. |

## UA10 Emergency access

| Item | Design contract |
| --- | --- |
| Route | `/emergency` (proposed frontend route) |
| Purpose | Emergency access: User-initiated call where verified applicable within the stated scope. |
| Intended user / role | Public and all roles |
| Header and navigation | Global header defined above; current section marked; contextual Back without secret query parameters. |
| Main layout and ordered sections | First content block is reviewed emergency instruction and applicable call action; jurisdiction selector; text alternatives; secondary hospital/community links |
| Primary and secondary actions | Primary: User-initiated call where verified applicable. Secondary: Find hospital; supplementary community help |
| Inputs | Optional supported jurisdiction and locale; no location required |
| Validation and authorization | B10/B11 supported contact only; never infer universal Rescue 1122 coverage; no automatic call or dispatch |
| Required API operations | [B10](api-contracts.md#b10-get-apiv1emergency-contacts), [B11](api-contracts.md#b11-get-apiv1jurisdictions) |
| Loading state | Bundled reviewed general emergency text remains visible immediately; never skeletonize it |
| Empty / unavailable state | Unknown region/contact: explain limitation and local emergency contact alternative without inventing a number |
| Error and retry state | Offline/provider/quota failure retains already bundled reviewed general instruction; no offline-install guarantee |
| Success and destination | Device call handoff only; never show emergency-service dispatch confirmed |
| Mobile behavior | Single-column form/cards with full-width primary action; no horizontal role-card row; emergency access stays above content. |
| Accessibility | Visible labels/autocomplete where appropriate, logical heading order, form-error summary and focus on first invalid field; locale switch preserves context. |
| Limits / special behavior | Actual medical wording and translations require qualified approval; this plan supplies placement, not treatment instructions. |

## UA11 Updates and notification settings

| Item | Design contract |
| --- | --- |
| Route | `/updates` (proposed frontend route) |
| Purpose | Updates and notification settings: Open current authorized resource within the stated scope. |
| Intended user / role | Authenticated owner; responders see own invitation updates only |
| Header and navigation | Global header defined above; current section marked; contextual Back without secret query parameters. |
| Main layout and ordered sections | Two sections: current resource updates derived from scoped snapshots; optional transport settings |
| Primary and secondary actions | Primary: Open current authorized resource. Secondary: Enable/remove configured transport subscription |
| Inputs | Supported browser transport consent/subscription only if approved |
| Validation and authorization | No unread/read/dismiss history or badge counts: notification-inbox API/table absent; no fake durable notification list |
| Required API operations | [A16](api-contracts.md#a16-get-apiv1menotification-subscriptions), [A15](api-contracts.md#a15-post-apiv1menotification-subscriptions), [A17](api-contracts.md#a17-delete-apiv1menotification-subscriptionssubscriptionid), [C03](api-contracts.md#c03-get-apiv1merequests), [C11](api-contracts.md#c11-get-apiv1medispatches), [F04](api-contracts.md#f04-get-apiv1meblogs) |
| Loading state | Loading scoped resources; transport enable waits for actual browser/provider outcome |
| Empty / unavailable state | No current updates; optional transport not configured explicitly labeled unavailable |
| Error and retry state | 501 hides enable action with explanation; denied permission does not prevent in-app polling |
| Success and destination | Persisted subscription receipt only, not delivery promise |
| Mobile behavior | Single-column form/cards with full-width primary action; no horizontal role-card row; emergency access stays above content. |
| Accessibility | Visible labels/autocomplete where appropriate, logical heading order, form-error summary and focus on first invalid field; locale switch preserves context. |
| Limits / special behavior | No broad realtime or medical preview in browser notifications; persistent inbox gap UI-G02. |


# B. First-aid assistant and voice

## UB01 First-aid chat home and transient conversation

| Item | Design contract |
| --- | --- |
| Route | `/first-aid` (proposed frontend route) |
| Purpose | First-aid chat home and transient conversation: Send question within the stated scope. |
| Intended user / role | Public or authenticated; quotas apply |
| Header and navigation | Global header defined above; current section marked; contextual Back without secret query parameters. |
| Main layout and ordered sections | Emergency access first; scope statement; optional reviewed topic suggestions; message list; citations inline; composer; explicit save-history choice |
| Primary and secondary actions | Primary: Send question. Secondary: Record voice, play approved answer, view source, start saved session |
| Inputs | question, locale, jurisdiction_id, bounded context; opt-in save_history for authenticated new session |
| Validation and authorization | No blank/oversized input; no diagnosis/dosage support; topic selection fills composer, never silently submits; no fabricated confidence percentage |
| Required API operations | [B01](api-contracts.md#b01-post-apiv1assistantquestions), [B02](api-contracts.md#b02-post-apiv1chat-sessions), [B07](api-contracts.md#b07-post-apiv1speechtranscriptions), [B08](api-contracts.md#b08-post-apiv1speechsynthesis), [B09](api-contracts.md#b09-get-apiv1sop-documentsdocumentid), [B10](api-contracts.md#b10-get-apiv1emergency-contacts), [B11](api-contracts.md#b11-get-apiv1jurisdictions) |
| Loading state | Preparing safe answer; no token-streamed unchecked instructions; emergency block stays visible |
| Empty / unavailable state | No conversation: scope and approved topic prompts only if supplied through governed bundle; no topic API assumed |
| Error and retry state | AI/quota/outage: reviewed fallback when server returns it; otherwise explicit error and retained input; do not auto-repeat paid POST |
| Success and destination | grounded with actual citations; emergency prominent; clarify question; fallback reason clearly educational/scope/provider related; unsaved label |
| Mobile behavior | Readable message column with composer above keyboard/safe area; citations expand inline; voice route uses a large labeled stop control. |
| Accessibility | Per-message speaker/mode labels; announce completed answer once, not every token; citations keyboard links; no autoplay or forced focus/scroll away from reading. |
| Limits / special behavior | No persisted anonymous session. Save choice starts a new B02 session, not retroactive upload of transient chat. |

## UB02 Saved conversation

| Item | Design contract |
| --- | --- |
| Route | `/first-aid/sessions/{sessionId}` (proposed frontend route) |
| Purpose | Saved conversation: Send within the stated scope. |
| Intended user / role | Authenticated owner of nonexpired saved session |
| Header and navigation | Global header defined above; current section marked; contextual Back without secret query parameters. |
| Main layout and ordered sections | Same chat hierarchy; saved/expiry indicator; history with source links; composer; delete confirmation |
| Primary and secondary actions | Primary: Send. Secondary: Listen, sources, delete history, new transient conversation |
| Inputs | question, expected_last_ordinal from fresh B05; session locale |
| Validation and authorization | Append optimistic token, one pending turn; historical fallback reason not invented; expired source not rendered as currently approved |
| Required API operations | [B04](api-contracts.md#b04-post-apiv1chat-sessionssessionidmessages), [B05](api-contracts.md#b05-get-apiv1chat-sessionssessionidmessages), [B06](api-contracts.md#b06-delete-apiv1chat-sessionssessionid), [B08](api-contracts.md#b08-post-apiv1speechsynthesis), [B09](api-contracts.md#b09-get-apiv1sop-documentsdocumentid), [B10](api-contracts.md#b10-get-apiv1emergency-contacts) |
| Loading state | Load saved history before enabling append; then pending answer with safe emergency access |
| Empty / unavailable state | Own empty saved session: prompt first turn; expired is explicit, not empty |
| Error and retry state | 409 stale ordinal: reload and reconcile; ambiguous write: fresh history, no automatic retry; emergency save failure still displays reviewed answer with not_saved/unconfirmed label |
| Success and destination | Confirmed saved answer marked saved; false/null persisted marked not saved/unknown; deletion only after receipt |
| Mobile behavior | Readable message column with composer above keyboard/safe area; citations expand inline; voice route uses a large labeled stop control. |
| Accessibility | Per-message speaker/mode labels; announce completed answer once, not every token; citations keyboard links; no autoplay or forced focus/scroll away from reading. |
| Limits / special behavior | No unsaved-to-saved import endpoint; pending input/response memory cleared on account switch. |

## UB03 Chat history

| Item | Design contract |
| --- | --- |
| Route | `/first-aid/history` (proposed frontend route) |
| Purpose | Chat history: Open saved session within the stated scope. |
| Intended user / role | Authenticated owner |
| Header and navigation | Global header defined above; current section marked; contextual Back without secret query parameters. |
| Main layout and ordered sections | Saved session list ordered by supported server sort; expiry metadata; new conversation CTA |
| Primary and secondary actions | Primary: Open saved session. Secondary: New chat; delete chosen session |
| Inputs | Contract-supported cursor/limit only |
| Validation and authorization | No generated title/summary/search, because sessions DTO contains IDs/locale/times only; descriptive date+locale label |
| Required API operations | [B03](api-contracts.md#b03-get-apiv1mechat-sessions), [B06](api-contracts.md#b06-delete-apiv1chat-sessionssessionid) |
| Loading state | List skeleton with accessible progress |
| Empty / unavailable state | No saved sessions: explain history requires explicit consent |
| Error and retry state | Read outage retry; never imply deleted/expired history is empty success |
| Success and destination | Fresh own list; delete removes card only after receipt |
| Mobile behavior | Readable message column with composer above keyboard/safe area; citations expand inline; voice route uses a large labeled stop control. |
| Accessibility | Per-message speaker/mode labels; announce completed answer once, not every token; citations keyboard links; no autoplay or forced focus/scroll away from reading. |
| Limits / special behavior | Unsaved conversation cannot be recovered on refresh. |

## UB04 Approved source edition

| Item | Design contract |
| --- | --- |
| Route | `/sources/{documentId}` (proposed frontend route) |
| Purpose | Approved source edition: Read cited section within the stated scope. |
| Intended user / role | Public published permitted source only |
| Header and navigation | Global header defined above; current section marked; contextual Back without secret query parameters. |
| Main layout and ordered sections | Title/publisher, immutable edition/locale, section anchors, permitted text/reference; back to conversation |
| Primary and secondary actions | Primary: Read cited section. Secondary: Open allowed original reference |
| Inputs | documentId; optional non-sensitive section anchor |
| Validation and authorization | Published/current/rights checks via server; sanitize text/links; no admin draft fallback |
| Required API operations | [B09](api-contracts.md#b09-get-apiv1sop-documentsdocumentid), [H03](api-contracts.md#h03-post-apiv1mediaassetiddownload-link) |
| Loading state | Source text skeleton, preserve citation metadata without claiming current validity |
| Empty / unavailable state | No allowed sections: provenance only if server permits; no invented text |
| Error and retry state | Withdrawn/expired/inaccessible: source unavailable and answer freshness caution; never fetch old cached private edition |
| Success and destination | Real permitted source detail shown; external handoff explicit |
| Mobile behavior | Readable message column with composer above keyboard/safe area; citations expand inline; voice route uses a large labeled stop control. |
| Accessibility | Per-message speaker/mode labels; announce completed answer once, not every token; citations keyboard links; no autoplay or forced focus/scroll away from reading. |
| Limits / special behavior | Historical citation metadata may survive while source content is unavailable; no cached approval claim. |

## UB05 Voice capture and transcript review

| Item | Design contract |
| --- | --- |
| Route | `/first-aid/voice` (proposed frontend route) |
| Purpose | Voice capture and transcript review: Stop then transcribe, then Use corrected text within the stated scope. |
| Intended user / role | Public or authenticated with explicit audio consent |
| Header and navigation | Global header defined above; current section marked; contextual Back without secret query parameters. |
| Main layout and ordered sections | Back to originating chat; language control; record/stop; duration; playback; editable transcript; emergency signal panel; confirm text |
| Primary and secondary actions | Primary: Stop then transcribe, then Use corrected text. Secondary: Retry recording; type instead |
| Inputs | Actual bounded audio, locale, consented, jurisdiction_id; editable local transcript |
| Validation and authorization | Reuse current 2-second/60-second recorder and 400-byte..4-MiB validation as existing baseline, subject to target contract/provider constraints; actual bytes/server validation authoritative |
| Required API operations | [B07](api-contracts.md#b07-post-apiv1speechtranscriptions), [B10](api-contracts.md#b10-get-apiv1emergency-contacts) |
| Loading state | Permission pending, recording timer, upload/transcribing separate phases; no fake waveform audio-level claim |
| Empty / unavailable state | No take: record or text input; no microphone: text path |
| Error and retry state | Denied/unsupported/silent/too short/type/size/provider failure: distinct reason and explicit retry; never use sample recording as substitute |
| Success and destination | Actual transcript remains editable; confirm returns text to composer without submitting it; red flag appears immediately |
| Mobile behavior | Readable message column with composer above keyboard/safe area; citations expand inline; voice route uses a large labeled stop control. |
| Accessibility | Per-message speaker/mode labels; announce completed answer once, not every token; citations keyboard links; no autoplay or forced focus/scroll away from reading. |
| Limits / special behavior | Reload loses unsent audio/text; confirm before leaving; no recording auto-start on route load. |


# C. Requester and responder help

## UC01 Compose community help

| Item | Design contract |
| --- | --- |
| Route | `/help/new` (proposed frontend route) |
| Purpose | Compose community help: Continue to location within the stated scope. |
| Intended user / role | Authenticated requester |
| Header and navigation | Verified application header; requester or responder workspace as appropriate; Back preserves safe in-memory context. |
| Main layout and ordered sections | Emergency access; three-step progress Describe / Location / Review; privacy summary; minimal description and help category |
| Primary and secondary actions | Primary: Continue to location. Secondary: Text/voice attachment choice, discard local draft |
| Inputs | locale, category_id, jurisdiction_id, description; optional own audio asset |
| Validation and authorization | Use enabled C18 taxonomy; no selected responder, clinical urgency, assignee or client author ID; audio optional and real |
| Required API operations | [A04](api-contracts.md#a04-get-apiv1me), [A07](api-contracts.md#a07-get-apiv1mepermissions), [C18](api-contracts.md#c18-get-apiv1incident-categories), [B11](api-contracts.md#b11-get-apiv1jurisdictions), [H01](api-contracts.md#h01-post-apiv1media), [H02](api-contracts.md#h02-get-apiv1mediaassetid), [H04](api-contracts.md#h04-delete-apiv1mediaassetid) |
| Loading state | Load categories and identity before continue; upload has real readiness state |
| Empty / unavailable state | No supported categories/coverage: unavailable, never unreviewed default |
| Error and retry state | Upload failure permits text-only continuation; auth failure preserve no sensitive URL state |
| Success and destination | Valid local draft moves UC02; no persisted request/broadcast yet |
| Mobile behavior | Stack current status, emergency access, required information, then actions; no split screen on phones; destructive actions separated from acceptance/completion. |
| Accessibility | Text+icon status, announce committed transition once; no ticking countdown live region; all location functions have text controls; focus returns after dialogs. |
| Limits / special behavior | Future account-backed flow; existing /home /record /processing remain legacy until staged migration. |

## UC02 Select private request location

| Item | Design contract |
| --- | --- |
| Route | `/help/new/location` (proposed frontend route) |
| Purpose | Select private request location: Confirm location and review within the stated scope. |
| Intended user / role | Same authenticated requester with in-memory draft |
| Header and navigation | Verified application header; requester or responder workspace as appropriate; Back preserves safe in-memory context. |
| Main layout and ordered sections | Step 2; explicit sharing consent; Use current location; manual latitude/longitude and optional address; optional configured pin map; accuracy summary |
| Primary and secondary actions | Primary: Confirm location and review. Secondary: Retry GPS, manual entry, back |
| Inputs | latitude, longitude, accuracy_m, address_text, consent_version, consented |
| Validation and authorization | Finite bounds; stale/inaccurate warning and policy gates; consent explicit; manual address alone cannot become coordinates without configured resolver |
| Required API operations | [B11](api-contracts.md#b11-get-apiv1jurisdictions) |
| Loading state | Only ask GPS after tap; permission waiting cancelable; map optional |
| Empty / unavailable state | No location: explain required private point; provide manual coordinate inputs |
| Error and retry state | Denied/timeout/insecure browser: manual coordinate/pin alternative; map/geocoder unavailable explicitly; never infer GPS |
| Success and destination | In-memory consented location leads UC03; no server write yet |
| Mobile behavior | Stack current status, emergency access, required information, then actions; no split screen on phones; destructive actions separated from acceptance/completion. |
| Accessibility | Text+icon status, announce committed transition once; no ticking countdown live region; all location functions have text controls; focus returns after dialogs. |
| Limits / special behavior | No coordinates/address in route/query, analytics, localStorage, shared clipboard or general logs. |

## UC03 Review and publish help

| Item | Design contract |
| --- | --- |
| Route | `/help/new/review` (proposed frontend route) |
| Purpose | Review and publish help: Publish request within the stated scope. |
| Intended user / role | Same authenticated requester |
| Header and navigation | Verified application header; requester or responder workspace as appropriate; Back preserves safe in-memory context. |
| Main layout and ordered sections | Step 3; own description/category; private location preview; recipient disclosure; supplementary-help disclaimer; explicit confirmation |
| Primary and secondary actions | Primary: Publish request. Secondary: Edit steps; discard |
| Inputs | confirmed true only on explicit action; C01 body from validated draft |
| Validation and authorization | One operation key per unchanged payload; H02 ready audio if attached; never new key on uncertain retry; no UI success before commit |
| Required API operations | [C01](api-contracts.md#c01-post-apiv1requests), [C03](api-contracts.md#c03-get-apiv1merequests), [H02](api-contracts.md#h02-get-apiv1mediaassetid), [B10](api-contracts.md#b10-get-apiv1emergency-contacts) |
| Loading state | Publishing indicator; block repeated tap, keep operation key in memory for pending operation |
| Empty / unavailable state | Missing draft after reload: explain unsent data unavailable and return UC01 |
| Error and retry state | Ambiguous timeout: Unknown outcome; C03 reconciliation and safe same-key retry while key retained; if lost, inspect own list before explicit new operation |
| Success and destination | 201/authorized replay receipt followed by fresh UC05; display dispatch queued, not responders notified |
| Mobile behavior | Stack current status, emergency access, required information, then actions; no split screen on phones; destructive actions separated from acceptance/completion. |
| Accessibility | Text+icon status, announce committed transition once; no ticking countdown live region; all location functions have text controls; focus returns after dialogs. |
| Limits / special behavior | Do not persist sensitive draft to enable reload. Losing local idempotency key is a documented recovery limit, not guaranteed exactly-once client recovery. |

## UC04 My help requests

| Item | Design contract |
| --- | --- |
| Route | `/help` (proposed frontend route) |
| Purpose | My help requests: Track own request within the stated scope. |
| Intended user / role | Authenticated requester |
| Header and navigation | Verified application header; requester or responder workspace as appropriate; Back preserves safe in-memory context. |
| Main layout and ordered sections | Own summary list; active/terminal supported filters; create help; refresh/connection banner |
| Primary and secondary actions | Primary: Track own request. Secondary: New request |
| Inputs | C03 allowed state filters/cursor/sort |
| Validation and authorization | Only own minimized summaries; do not include location/transcript/audio on cards |
| Required API operations | [C03](api-contracts.md#c03-get-apiv1merequests) |
| Loading state | List skeleton; loading more separate from initial load |
| Empty / unavailable state | No own requests: create CTA and first-aid/emergency links |
| Error and retry state | Read failure stays error; no fake empty array; offline stale label |
| Success and destination | Authoritative own summaries navigate UC05 |
| Mobile behavior | Stack current status, emergency access, required information, then actions; no split screen on phones; destructive actions separated from acceptance/completion. |
| Accessibility | Text+icon status, announce committed transition once; no ticking countdown live region; all location functions have text controls; focus returns after dialogs. |
| Limits / special behavior | Legacy /my-requests token-owned list preserved separately; no ID-only account linking. |

## UC05 Requester request tracking

| Item | Design contract |
| --- | --- |
| Route | `/help/{requestId}` (proposed frontend route) |
| Purpose | Requester request tracking: Refresh/track within the stated scope. |
| Intended user / role | Creator; responder uses UC14 instead |
| Header and navigation | Verified application header; requester or responder workspace as appropriate; Back preserves safe in-memory context. |
| Main layout and ordered sections | Status and last checked time; aggregate dispatch progress; own scoped private detail; optional own location/audio; persisted timeline; emergency access; permitted actions |
| Primary and secondary actions | Primary: Refresh/track. Secondary: Edit while pending, cancel, report, find hospital |
| Inputs | No responder-progress inputs; optional user-requested media |
| Validation and authorization | C02 then C05/H03 only as needed; C16 counts actual outcomes; request.version authoritative; no responder names/profile/live tracking beyond DTO |
| Required API operations | [C02](api-contracts.md#c02-get-apiv1requestsrequestid), [C05](api-contracts.md#c05-get-apiv1requestsrequestidlocation), [C10](api-contracts.md#c10-get-apiv1requestsrequestidevents), [C16](api-contracts.md#c16-get-apiv1requestsrequestiddispatch-status), [H03](api-contracts.md#h03-post-apiv1mediaassetiddownload-link), [B10](api-contracts.md#b10-get-apiv1emergency-contacts) |
| Loading state | Independent status/detail/progress loading; no presigning every row |
| Empty / unavailable state | Zero eligible/notified or no events explicitly; no guaranteed arrival |
| Error and retry state | 401/403/404 clear private view; offline snapshot marked last known; realtime hint triggers scoped refresh |
| Success and destination | Persisted pending/accepted/on_the_way/clarification_requested/terminal label; completed means assistance finished, not medical outcome |
| Mobile behavior | Stack current status, emergency access, required information, then actions; no split screen on phones; destructive actions separated from acceptance/completion. |
| Accessibility | Text+icon status, announce committed transition once; no ticking countdown live region; all location functions have text controls; focus returns after dialogs. |
| Limits / special behavior | Requester response-to-clarification messaging, rating/dispute and responder contact/profile APIs are absent; show status only, no fake chat/call button. |

## UC06 Edit own open request

| Item | Design contract |
| --- | --- |
| Route | `/help/{requestId}/edit` (proposed frontend route) |
| Purpose | Edit own open request: Save changes within the stated scope. |
| Intended user / role | Creator of current pending request |
| Header and navigation | Verified application header; requester or responder workspace as appropriate; Back preserves safe in-memory context. |
| Main layout and ordered sections | Current fields; warning that changes invalidate invitations and rematch; location controls reuse UC02 |
| Primary and secondary actions | Primary: Save changes. Secondary: Keep existing request |
| Inputs | Allowlisted description/category/location changes only |
| Validation and authorization | Fresh C02 version + required If-Match/idempotency; no edit after assignment; new consent if changed; no silent exact-location move |
| Required API operations | [C02](api-contracts.md#c02-get-apiv1requestsrequestid), [C04](api-contracts.md#c04-patch-apiv1requestsrequestid), [C18](api-contracts.md#c18-get-apiv1incident-categories), [B11](api-contracts.md#b11-get-apiv1jurisdictions) |
| Loading state | Load before edit; Saving while previous server state remains labeled |
| Empty / unavailable state | No editable fields for terminal/assigned request: return detail |
| Error and retry state | 409/412 acceptance race: reload, discard unavailable edit controls, never overwrite; preserve text only in memory for choice |
| Success and destination | Confirmed new version/generation returns UC05; changed invitation results fetched fresh |
| Mobile behavior | Stack current status, emergency access, required information, then actions; no split screen on phones; destructive actions separated from acceptance/completion. |
| Accessibility | Text+icon status, announce committed transition once; no ticking countdown live region; all location functions have text controls; focus returns after dialogs. |
| Limits / special behavior | No additional capability, data field or lifecycle state is implied. Apply the linked API's exact request fields, preconditions and response projection. |

## UC07 Cancel help request

| Item | Design contract |
| --- | --- |
| Route | `/help/{requestId}/cancel` (proposed frontend route) |
| Purpose | Cancel help request: Confirm cancellation within the stated scope. |
| Intended user / role | Creator in pending/accepted/on_the_way/clarification_requested; current assignee in owned active states |
| Header and navigation | Verified application header; requester or responder workspace as appropriate; Back preserves safe in-memory context. |
| Main layout and ordered sections | Compact focused confirmation; current state; consequences and emergency alternative |
| Primary and secondary actions | Primary: Confirm cancellation. Secondary: Keep request |
| Inputs | Approved reason_code; latest version precondition |
| Validation and authorization | No cancellation of completed/cancelled/expired; assignee cannot cancel unrelated pending request; server decides actor permission |
| Required API operations | [C02](api-contracts.md#c02-get-apiv1requestsrequestid), [C06](api-contracts.md#c06-post-apiv1requestsrequestidcancel), [B10](api-contracts.md#b10-get-apiv1emergency-contacts) |
| Loading state | Submitting cancel; cancel/complete competition unresolved until response |
| Empty / unavailable state | Already terminal: no cancel form |
| Error and retry state | 409/412: fetch fresh state, show actual winner; unknown outcome: reconcile, no success toast |
| Success and destination | Committed cancelled state and fresh detail/own dispatch receipt; sensitive assignee data removed |
| Mobile behavior | Stack current status, emergency access, required information, then actions; no split screen on phones; destructive actions separated from acceptance/completion. |
| Accessibility | Text+icon status, announce committed transition once; no ticking countdown live region; all location functions have text controls; focus returns after dialogs. |
| Limits / special behavior | Terminal assignee route moves UC17; does not fetch private full request again. |

## UC08 Report request-related abuse

| Item | Design contract |
| --- | --- |
| Route | `/help/{requestId}/report` (proposed frontend route) |
| Purpose | Report request-related abuse: Submit report within the stated scope. |
| Intended user / role | Authenticated user with target visibility |
| Header and navigation | Verified application header; requester or responder workspace as appropriate; Back preserves safe in-memory context. |
| Main layout and ordered sections | Minimal target summary; reason and bounded note; privacy explanation |
| Primary and secondary actions | Primary: Submit report. Secondary: Return to authorized source |
| Inputs | target_kind=request, target_id, reason_code, optional note per C15 |
| Validation and authorization | No secret/location/full transcript in note prompt; no attachment or public reporter identity; duplicate POST no generic replay |
| Required API operations | [C15](api-contracts.md#c15-post-apiv1abuse-reports) |
| Loading state | Submitting; disable repeated tap |
| Empty / unavailable state | Inaccessible target: generic unavailable |
| Error and retry state | Timeout unknown: do not auto-repeat report or fabricate report history endpoint |
| Success and destination | Server receipt shows report reference/state without promising resolution date |
| Mobile behavior | Stack current status, emergency access, required information, then actions; no split screen on phones; destructive actions separated from acceptance/completion. |
| Accessibility | Text+icon status, announce committed transition once; no ticking countdown live region; all location functions have text controls; focus returns after dialogs. |
| Limits / special behavior | No additional capability, data field or lifecycle state is implied. Apply the linked API's exact request fields, preconditions and response projection. |

## UC09 Responder application

| Item | Design contract |
| --- | --- |
| Route | `/responder/setup` (proposed frontend route) |
| Purpose | Responder application: Apply once within the stated scope. |
| Intended user / role | Authenticated own applicant; no responder grant assumed |
| Header and navigation | Verified application header; requester or responder workspace as appropriate; Back preserves safe in-memory context. |
| Main layout and ordered sections | Role limits; application status; eligible/blocking reasons; training verification link |
| Primary and secondary actions | Primary: Apply once. Secondary: View verification/settings |
| Inputs | No self-granted capability; A08 body empty |
| Validation and authorization | Current own profile/session; duplicate application resolves through fresh A09; approval != capability grant |
| Required API operations | [A07](api-contracts.md#a07-get-apiv1mepermissions), [A08](api-contracts.md#a08-post-apiv1meresponder-profile), [A09](api-contracts.md#a09-get-apiv1meresponder-profile) |
| Loading state | Read own status before apply; no privileged UI flash |
| Empty / unavailable state | No application: explicit opt-in |
| Error and retry state | Conflict/timeout: reload A09; rejected/suspended/awaiting approval honest |
| Success and destination | Pending application shown; approved still requires actual current grant/eligibility |
| Mobile behavior | Stack current status, emergency access, required information, then actions; no split screen on phones; destructive actions separated from acceptance/completion. |
| Accessibility | Text+icon status, announce committed transition once; no ticking countdown live region; all location functions have text controls; focus returns after dialogs. |
| Limits / special behavior | No additional capability, data field or lifecycle state is implied. Apply the linked API's exact request fields, preconditions and response projection. |

## UC10 Responder training verification

| Item | Design contract |
| --- | --- |
| Route | `/responder/verification` (proposed frontend route) |
| Purpose | Responder training verification: Submit evidence within the stated scope. |
| Intended user / role | Authenticated own responder applicant |
| Header and navigation | Verified application header; requester or responder workspace as appropriate; Back preserves safe in-memory context. |
| Main layout and ordered sections | Own verification list/status/validity; purpose-bound private evidence upload; submission form |
| Primary and secondary actions | Primary: Submit evidence. Secondary: Inspect own statuses; remove unattached evidence |
| Inputs | capability code from reviewed allowed taxonomy, evidence_asset_id, credential_reference optional |
| Validation and authorization | No approve checkbox, claimed valid_until or selfreview; scanned ready asset; no invented training catalogue API |
| Required API operations | [A10](api-contracts.md#a10-post-apiv1meresponder-verifications), [A11](api-contracts.md#a11-get-apiv1meresponder-verifications), [H01](api-contracts.md#h01-post-apiv1media), [H02](api-contracts.md#h02-get-apiv1mediaassetid), [H03](api-contracts.md#h03-post-apiv1mediaassetiddownload-link), [H04](api-contracts.md#h04-delete-apiv1mediaassetid), [A09](api-contracts.md#a09-get-apiv1meresponder-profile) |
| Loading state | Upload/quarantine/scan/submit shown separately |
| Empty / unavailable state | No evidence: explain requirements only once training policy approved |
| Error and retry state | Failed scan prevents submission; unknown POST outcome: list own submissions before explicit retry |
| Success and destination | Pending evidence receipt; no verified badge until authorized approval and current eligibility |
| Mobile behavior | Stack current status, emergency access, required information, then actions; no split screen on phones; destructive actions separated from acceptance/completion. |
| Accessibility | Text+icon status, announce committed transition once; no ticking countdown live region; all location functions have text controls; focus returns after dialogs. |
| Limits / special behavior | Taxonomy/evidence policy/reviewer assignment are activation gates, not a free-text capability entitlement. |

## UC11 Responder dashboard

| Item | Design contract |
| --- | --- |
| Route | `/responder` (proposed frontend route) |
| Purpose | Responder dashboard: Open active assignment or invitation within the stated scope. |
| Intended user / role | Current authenticated responder; pending applicant redirected to UC09 |
| Header and navigation | Verified application header; requester or responder workspace as appropriate; Back preserves safe in-memory context. |
| Main layout and ordered sections | Own eligibility and availability; invitation summaries; active assignments; expiry/access warnings |
| Primary and secondary actions | Primary: Open active assignment or invitation. Secondary: Availability, verification |
| Inputs | No public responder lookup or exact location feed |
| Validation and authorization | A07/A09 before invitation/assignment reads; stale location and training block availability/acceptance truthfully |
| Required API operations | [A07](api-contracts.md#a07-get-apiv1mepermissions), [A09](api-contracts.md#a09-get-apiv1meresponder-profile), [A11](api-contracts.md#a11-get-apiv1meresponder-verifications), [C11](api-contracts.md#c11-get-apiv1medispatches), [C17](api-contracts.md#c17-get-apiv1meresponder-assignments) |
| Loading state | Independent panels after authorization |
| Empty / unavailable state | No invitations: waiting is not an error or availability promise |
| Error and retry state | Revocation/offline: remove stale accept controls; already active-case handling follows unresolved policy, no silent reassignment |
| Success and destination | Fresh own invitations and assignments, never requester private detail on dashboard |
| Mobile behavior | Stack current status, emergency access, required information, then actions; no split screen on phones; destructive actions separated from acceptance/completion. |
| Accessibility | Text+icon status, announce committed transition once; no ticking countdown live region; all location functions have text controls; focus returns after dialogs. |
| Limits / special behavior | No additional capability, data field or lifecycle state is implied. Apply the linked API's exact request fields, preconditions and response projection. |

## UC12 Nearby invitations

| Item | Design contract |
| --- | --- |
| Route | `/responder/invitations` (proposed frontend route) |
| Purpose | Nearby invitations: Open invitation within the stated scope. |
| Intended user / role | Intended eligible authenticated responder |
| Header and navigation | Verified application header; requester or responder workspace as appropriate; Back preserves safe in-memory context. |
| Main layout and ordered sections | Own coarse invitation cards with category/area/bucket/expiry and connection state |
| Primary and secondary actions | Primary: Open invitation. Secondary: Refresh/settings |
| Inputs | Supported dispatch filters/cursor |
| Validation and authorization | Coarse distance band only; no arbitrary map scans or precise requester point; countdown is advisory |
| Required API operations | [C11](api-contracts.md#c11-get-apiv1medispatches) |
| Loading state | Coarse skeletons only |
| Empty / unavailable state | No eligible invitations: settings/refresh; no fictitious cases |
| Error and retry state | Read failure distinct from none; reconnect refetch; expired cards remove acceptance |
| Success and destination | Own current invitations navigate UC13 |
| Mobile behavior | Stack current status, emergency access, required information, then actions; no split screen on phones; destructive actions separated from acceptance/completion. |
| Accessibility | Text+icon status, announce committed transition once; no ticking countdown live region; all location functions have text controls; focus returns after dialogs. |
| Limits / special behavior | No additional capability, data field or lifecycle state is implied. Apply the linked API's exact request fields, preconditions and response projection. |

## UC13 Responder invitation detail

| Item | Design contract |
| --- | --- |
| Route | `/responder/invitations/{dispatchId}` (proposed frontend route) |
| Purpose | Responder invitation detail: Accept within the stated scope. |
| Intended user / role | Intended eligible responder, not creator |
| Header and navigation | Verified application header; requester or responder workspace as appropriate; Back preserves safe in-memory context. |
| Main layout and ordered sections | Coarse category/area/distance band; expiry; acceptance duties; optional emergency disclaimer; accept/decline |
| Primary and secondary actions | Primary: Accept. Secondary: Decline; return list |
| Inputs | Latest invitation_version, generation, request version and distinct operation keys per C13/C14 |
| Validation and authorization | Recheck C12 immediately; no private request C02/C05/H03 preaccept; accepting disabled locally while operation pending, server atomicity authoritative |
| Required API operations | [C12](api-contracts.md#c12-get-apiv1dispatchesdispatchid), [C13](api-contracts.md#c13-post-apiv1dispatchesdispatchidaccept), [C14](api-contracts.md#c14-post-apiv1dispatchesdispatchiddecline) |
| Loading state | Accepting/declining; no location skeleton that implies access before winner |
| Empty / unavailable state | Closed/expired invitation: read-only own receipt UC17 |
| Error and retry state | 409 loser/expired: clear controls, refresh C12, show unavailable; 412/eligibility failures clear stale state; network unknown reconcile |
| Success and destination | Acceptance receipt only then fresh UC14 reads; decline receipt closes invitation, not request |
| Mobile behavior | Stack current status, emergency access, required information, then actions; no split screen on phones; destructive actions separated from acceptance/completion. |
| Accessibility | Text+icon status, announce committed transition once; no ticking countdown live region; all location functions have text controls; focus returns after dialogs. |
| Limits / special behavior | After reload closed means closed, not guaranteed declined; never expose winning responder identity to loser. |

## UC14 Assigned active request

| Item | Design contract |
| --- | --- |
| Route | `/responder/assignments/{requestId}` (proposed frontend route) |
| Purpose | Assigned active request: Current permitted next transition within the stated scope. |
| Intended user / role | Committed current eligible active assignee |
| Header and navigation | Verified application header; requester or responder workspace as appropriate; Back preserves safe in-memory context. |
| Main layout and ordered sections | Fresh status; authorized necessary description/location/audio on demand; persisted timeline; on-the-way/clarification/cancel/complete actions |
| Primary and secondary actions | Primary: Current permitted next transition. Secondary: Complete, cancel, report, refresh |
| Inputs | Current version/generation and allowlisted reason_code; no treatment/outcome narrative field |
| Validation and authorization | C02 authorization before C05/H03; assignee only; terminal/revoked/expired access removes private panels; on_the_way gated until RPC/state migration verified |
| Required API operations | [C02](api-contracts.md#c02-get-apiv1requestsrequestid), [C05](api-contracts.md#c05-get-apiv1requestsrequestidlocation), [C10](api-contracts.md#c10-get-apiv1requestsrequestidevents), [C07](api-contracts.md#c07-post-apiv1requestsrequestidon-the-way), [C08](api-contracts.md#c08-post-apiv1requestsrequestidclarification), [C06](api-contracts.md#c06-post-apiv1requestsrequestidcancel), [H03](api-contracts.md#h03-post-apiv1mediaassetiddownload-link), [C15](api-contracts.md#c15-post-apiv1abuse-reports) |
| Loading state | Load current assignment then private content; one mutation at a time |
| Empty / unavailable state | No active rights: own receipt/list; never full historical request fallback |
| Error and retry state | Status race: fresh scoped read; unknown mutation use original key and authorized reconciliation; access revoked stops playback and clears private memory |
| Success and destination | Confirmed state update; completion/cancellation routes own receipt UC17 |
| Mobile behavior | Stack current status, emergency access, required information, then actions; no split screen on phones; destructive actions separated from acceptance/completion. |
| Accessibility | Text+icon status, announce committed transition once; no ticking countdown live region; all location functions have text controls; focus returns after dialogs. |
| Limits / special behavior | No responder-requester free-text messaging or directions API for requests: do not repurpose hospital D03 or invent contact fields. |

## UC15 Complete assigned assistance

| Item | Design contract |
| --- | --- |
| Route | `/responder/assignments/{requestId}/complete` (proposed frontend route) |
| Purpose | Complete assigned assistance: Confirm assistance finished within the stated scope. |
| Intended user / role | Current active assigned responder only |
| Header and navigation | Verified application header; requester or responder workspace as appropriate; Back preserves safe in-memory context. |
| Main layout and ordered sections | Completion confirmation with no clinical certification; current state and consequences of ending sensitive access |
| Primary and secondary actions | Primary: Confirm assistance finished. Secondary: Return to active request |
| Inputs | reason_code=approved assistance-finished value; fresh version/preconditions |
| Validation and authorization | Only accepted/on_the_way/clarification_requested; requester never sees complete button; no clinical outcome or rating fields |
| Required API operations | [C02](api-contracts.md#c02-get-apiv1requestsrequestid), [C09](api-contracts.md#c09-post-apiv1requestsrequestidcomplete), [C12](api-contracts.md#c12-get-apiv1dispatchesdispatchid) |
| Loading state | Completing; keep action locked |
| Empty / unavailable state | Terminal/not assigned: no completion form |
| Error and retry state | 409/412 cancel race shows server state; DB/network failure never success; reconcile own dispatch if detail access ended |
| Success and destination | Committed completed receipt then UC17 with assistance-finished wording; stop audio and drop exact location |
| Mobile behavior | Stack current status, emergency access, required information, then actions; no split screen on phones; destructive actions separated from acceptance/completion. |
| Accessibility | Text+icon status, announce committed transition once; no ticking countdown live region; all location functions have text controls; focus returns after dialogs. |
| Limits / special behavior | resolved_at actual completion time; do not infer old unknown times from current date. |

## UC16 Responder availability, location and transport

| Item | Design contract |
| --- | --- |
| Route | `/responder/availability` (proposed frontend route) |
| Purpose | Responder availability, location and transport: Update availability within the stated scope. |
| Intended user / role | Current authenticated own responder |
| Header and navigation | Verified application header; requester or responder workspace as appropriate; Back preserves safe in-memory context. |
| Main layout and ordered sections | Eligibility reasons; on/off duty; available-until and capacity; location consent/refresh/withdraw; optional notification settings |
| Primary and secondary actions | Primary: Update availability. Secondary: Update/withdraw location, notification options |
| Inputs | available, available_until, max_active_requests; consented point/accuracy/observed_at/current consent_version; configured transport consent |
| Validation and authorization | No continuous tracking promise; freshness server-bounded; A12 PUT and location POST not generic replay; no client eligibility grant |
| Required API operations | [A07](api-contracts.md#a07-get-apiv1mepermissions), [A09](api-contracts.md#a09-get-apiv1meresponder-profile), [A12](api-contracts.md#a12-put-apiv1meresponder-availability), [A13](api-contracts.md#a13-put-apiv1meresponder-location), [A14](api-contracts.md#a14-delete-apiv1meresponder-location), [A15](api-contracts.md#a15-post-apiv1menotification-subscriptions), [A16](api-contracts.md#a16-get-apiv1menotification-subscriptions), [A17](api-contracts.md#a17-delete-apiv1menotification-subscriptionssubscriptionid) |
| Loading state | Separate busy states; each server outcome reflected independently |
| Empty / unavailable state | No consent/location or unsupported transport explicitly |
| Error and retry state | GPS denied: off-duty/matching unavailable; fail safe, do not mark point refreshed; withdrawal during active assignment follows approved policy gap |
| Success and destination | Confirmed availability/location matching state; withdrawal ends matching, not automatic cancellation/reassignment |
| Mobile behavior | Stack current status, emergency access, required information, then actions; no split screen on phones; destructive actions separated from acceptance/completion. |
| Accessibility | Text+icon status, announce committed transition once; no ticking countdown live region; all location functions have text controls; focus returns after dialogs. |
| Limits / special behavior | No GET availability/location snapshot contract: editable values cannot hydrate reliably after reload; display Unknown until approved read projection, UI-G03. |

## UC17 Own closed dispatch receipt

| Item | Design contract |
| --- | --- |
| Route | `/responder/receipts/{dispatchId}` (proposed frontend route) |
| Purpose | Own closed dispatch receipt: Return to responder list within the stated scope. |
| Intended user / role | Intended responder of own dispatch, including former assignee |
| Header and navigation | Verified application header; requester or responder workspace as appropriate; Back preserves safe in-memory context. |
| Main layout and ordered sections | Minimized dispatch state/ID and permitted timestamps; back to invitations; no private incident data |
| Primary and secondary actions | Primary: Return to responder list. Secondary: Refresh receipt |
| Inputs | None |
| Validation and authorization | C12 minimized terminal projection only; never C02/C05/H03 after terminal; no inferred close reason |
| Required API operations | [C12](api-contracts.md#c12-get-apiv1dispatchesdispatchid) |
| Loading state | Receipt skeleton without private placeholders |
| Empty / unavailable state | No access/not found: generic unavailable |
| Error and retry state | Offline last known receipt marked stale; never reconstruct private detail from cache |
| Success and destination | Persisted closed/expired/completed-related receipt only as actual DTO allows |
| Mobile behavior | Stack current status, emergency access, required information, then actions; no split screen on phones; destructive actions separated from acceptance/completion. |
| Accessibility | Text+icon status, announce committed transition once; no ticking countdown live region; all location functions have text controls; focus returns after dialogs. |
| Limits / special behavior | Do not claim requester cancellation/completion outcome if receipt DTO lacks it; authenticated UI needs richer safe receipt only after approved API refinement. |


# D. Hospital discovery

## UD01 Hospital search, list and map

| Item | Design contract |
| --- | --- |
| Route | `/hospitals` (proposed frontend route) |
| Purpose | Hospital search, list and map: Search or select facility within the stated scope. |
| Intended user / role | Public or authenticated |
| Header and navigation | Global header defined above; current section marked; contextual Back without secret query parameters. |
| Main layout and ordered sections | Emergency access; location permission/manual coordinate origin; supported radius/filter controls; distance-sorted list; optional map/list toggle; attribution |
| Primary and secondary actions | Primary: Search or select facility. Secondary: Switch list/map, change origin |
| Inputs | D01 origin coordinates/accuracy/consented, radius_m, locale, supported filters/sort/cursor |
| Validation and authorization | Explicit consent; no precise origin in URL; manual area text needs configured resolver, otherwise coordinate/pin only; no fabricated facilities |
| Required API operations | [D01](api-contracts.md#d01-post-apiv1hospitalssearch), [B10](api-contracts.md#b10-get-apiv1emergency-contacts), [B11](api-contracts.md#b11-get-apiv1jurisdictions) |
| Loading state | Search progress; old results labeled old origin until new result confirmed |
| Empty / unavailable state | No coverage/results: broaden permitted radius or adjust origin; emergency alternative |
| Error and retry state | Permission denied manual origin; data API failure distinct from zero results; map failure preserves list; no maps provider configured shown explicitly |
| Success and destination | Sourced results ordered distance_asc with straight-line label, source metadata and known verification |
| Mobile behavior | List default; map is an optional explicit mode with list equivalent; details/actions stack and never require gesture-only pin selection. |
| Accessibility | Facility list is complete keyboard/screen-reader alternative to map; distance kind in text; missing fields labeled; external directions disclosure readable before action. |
| Limits / special behavior | No live beds/open-now/ETA claims. Desktop map beside list; mobile list default with equivalent accessible map selection. |

## UD02 Hospital details and directions

| Item | Design contract |
| --- | --- |
| Route | `/hospitals/{hospitalId}` (proposed frontend route) |
| Purpose | Hospital details and directions: Directions within the stated scope. |
| Intended user / role | Public; directions explicit user action |
| Header and navigation | Global header defined above; current section marked; contextual Back without secret query parameters. |
| Main layout and ordered sections | Facility name/address/phones where sourced; per-field verification/source freshness; destination map optional; external directions disclosure |
| Primary and secondary actions | Primary: Directions. Secondary: Call known sourced number, back to results |
| Inputs | provider=configured; optional consented origin and share_origin; D03 default destination-only |
| Validation and authorization | No guess for missing contact/service/capacity; D02 distance null unless actual contextual search result retained and labeled |
| Required API operations | [D02](api-contracts.md#d02-get-apiv1hospitalshospitalid), [D03](api-contracts.md#d03-post-apiv1hospitalshospitaliddirections) |
| Loading state | Detail fetch; generating handoff only on click |
| Empty / unavailable state | Unknown fields say Not provided, not verified negative |
| Error and retry state | 501 directions unavailable: retain destination details; external app blocked offer safe URL manual action; no auto-redirect |
| Success and destination | D03 returns configured safe URL; user opens external service with origin-sharing choice |
| Mobile behavior | List default; map is an optional explicit mode with list equivalent; details/actions stack and never require gesture-only pin selection. |
| Accessibility | Facility list is complete keyboard/screen-reader alternative to map; distance kind in text; missing fields labeled; external directions disclosure readable before action. |
| Limits / special behavior | No origin carried in public route/query; opening directions shares disclosed data with real external service. |


# E. Pre-work safety

## UE01 Safety task categories

| Item | Design contract |
| --- | --- |
| Route | `/safety` (proposed frontend route) |
| Purpose | Safety task categories: Select task within the stated scope. |
| Intended user / role | Public or authenticated |
| Header and navigation | Global header defined above; current section marked; contextual Back without secret query parameters. |
| Main layout and ordered sections | Task cards and preventative scope; required launch tasks visible only with approved available content |
| Primary and secondary actions | Primary: Select task. Secondary: Emergency/first aid if injury |
| Inputs | locale |
| Validation and authorization | AC installation, ladder use and household drilling are minimum required launch content; electrical/gas tasks conditional, not substitute required tasks |
| Required API operations | [E01](api-contracts.md#e01-get-apiv1checklist-categories) |
| Loading state | Task skeletons without made-up checklists |
| Empty / unavailable state | No approved task: unavailable/professional alternative, no model-authored workaround |
| Error and retry state | Catalogue failure retry; no empty success fabrication |
| Success and destination | Approved task routes UE02; no completion history link |
| Mobile behavior | One reading column, large checkbox labels, warnings before items; progress text stays visible without obscuring focused items. |
| Accessibility | Fieldset/legend for clarifications, native checkbox semantics, progress as checked count; stop/professional warnings never depend on color; no certification badge. |
| Limits / special behavior | No additional capability, data field or lifecycle state is implied. Apply the linked API's exact request fields, preconditions and response projection. |

## UE02 Checklist overview and version choice

| Item | Design contract |
| --- | --- |
| Route | `/safety/{checklistId}` (proposed frontend route) |
| Purpose | Checklist overview and version choice: Start applicable edition within the stated scope. |
| Intended user / role | Public permitted content |
| Header and navigation | Global header defined above; current section marked; contextual Back without secret query parameters. |
| Main layout and ordered sections | Task title; edition/locale/source; scope and hazards; professional escalation; start CTA |
| Primary and secondary actions | Primary: Start applicable edition. Secondary: View available approved versions |
| Inputs | locale, actual published version selection |
| Validation and authorization | Current source/review validity; do not silently mix item editions/languages; missing Urdu not auto-translated clinical text |
| Required API operations | [E02](api-contracts.md#e02-get-apiv1checklistschecklistidversions), [E03](api-contracts.md#e03-get-apiv1checklist-versionsversionid) |
| Loading state | Version and overview loading |
| Empty / unavailable state | No current approved locale/version: explicit unavailable |
| Error and retry state | Withdrawn/expired source blocks start; preserve professional alternative |
| Success and destination | Pinned version opens UE03 |
| Mobile behavior | One reading column, large checkbox labels, warnings before items; progress text stays visible without obscuring focused items. |
| Accessibility | Fieldset/legend for clarifications, native checkbox semantics, progress as checked count; stop/professional warnings never depend on color; no certification badge. |
| Limits / special behavior | No generalized free-form task assistant endpoint; structured clarifications come from approved version schema. |

## UE03 Checklist items and progress

| Item | Design contract |
| --- | --- |
| Route | `/safety/versions/{versionId}` (proposed frontend route) |
| Purpose | Checklist items and progress: Review progress within the stated scope. |
| Intended user / role | Public current approved version |
| Header and navigation | Global header defined above; current section marked; contextual Back without secret query parameters. |
| Main layout and ordered sections | Pinned title/edition; hazards/PPE and stop conditions before items; structured clarification fields; item checkboxes; progress and review action |
| Primary and secondary actions | Primary: Review progress. Secondary: Reset local choices, professional escalation |
| Inputs | checked_item_ids, answers from clarification_schema |
| Validation and authorization | Unknown required answer never safe; requires_professional/stop conditions prominent; no continue-work green authorization; version revalidated |
| Required API operations | [E03](api-contracts.md#e03-get-apiv1checklist-versionsversionid), [E04](api-contracts.md#e04-get-apiv1checklist-versionsversioniditems), [E05](api-contracts.md#e05-post-apiv1checklist-versionsversionidcompletion-check) |
| Loading state | Load content; checking progress on explicit action |
| Empty / unavailable state | No valid items: unavailable, cannot report all complete |
| Error and retry state | E05 failure retains local input with Not checked; source changed requires deliberate restart with current version |
| Success and destination | Server transient result leads UE04; checkmarks remain local only and are not saved completion |
| Mobile behavior | One reading column, large checkbox labels, warnings before items; progress text stays visible without obscuring focused items. |
| Accessibility | Fieldset/legend for clarifications, native checkbox semantics, progress as checked count; stop/professional warnings never depend on color; no certification badge. |
| Limits / special behavior | Reload loses progress; warn beforehand; no localStorage/history/certificate/download assertion. |

## UE04 Checklist progress summary

| Item | Design contract |
| --- | --- |
| Route | `/safety/versions/{versionId}/summary` (proposed frontend route) |
| Purpose | Checklist progress summary: Return to unresolved items or seek qualified help within the stated scope. |
| Intended user / role | Public with in-memory valid evaluation |
| Header and navigation | Global header defined above; current section marked; contextual Back without secret query parameters. |
| Main layout and ordered sections | Completed/incomplete item count; missing/unknown answers; actual escalation result; edition/source; clear Not safety certification and Not saved |
| Primary and secondary actions | Primary: Return to unresolved items or seek qualified help. Secondary: Reset/start another task |
| Inputs | No new fields |
| Validation and authorization | Use real E05 response; never infer safe-to-work from all_items_checked; absent in-memory result after reload requires reevaluation |
| Required API operations | [E03](api-contracts.md#e03-get-apiv1checklist-versionsversionid), [E05](api-contracts.md#e05-post-apiv1checklist-versionsversionidcompletion-check) |
| Loading state | Revalidate current edition before renewed check |
| Empty / unavailable state | No evaluated state after refresh: return to checklist, not fake restored completion |
| Error and retry state | Source withdrawal or failed check blocks completion language |
| Success and destination | All items checked or incomplete as returned; persisted=false, completion_history_supported=false, safety_certification=false |
| Mobile behavior | One reading column, large checkbox labels, warnings before items; progress text stays visible without obscuring focused items. |
| Accessibility | Fieldset/legend for clarifications, native checkbox semantics, progress as checked count; stop/professional warnings never depend on color; no certification badge. |
| Limits / special behavior | No persisted completion ID, certificate or past-completions screen. |


# F. Community content

## UF01 Published community blog feed

| Item | Design contract |
| --- | --- |
| Route | `/blogs` (proposed frontend route) |
| Purpose | Published community blog feed: Read post within the stated scope. |
| Intended user / role | Public or authenticated |
| Header and navigation | Global header defined above; current section marked; contextual Back without secret query parameters. |
| Main layout and ordered sections | Published cards; search and contract-supported filters; community-not-clinical notice; author actions only when signed in |
| Primary and secondary actions | Primary: Read post. Secondary: Search, bookmarks, own contributions |
| Inputs | F05 query/locale/sort/cursor only |
| Validation and authorization | Public published projection only; no pending preview from API error fallback; no clinical trusted badge |
| Required API operations | [F05](api-contracts.md#f05-get-apiv1blogs) |
| Loading state | Search/list skeleton; debounce only safe read searches |
| Empty / unavailable state | No published matches: adjust query, not generated posts |
| Error and retry state | API error stays error; stale public content revalidated if visibility changes |
| Success and destination | Current approved visible revisions; cards open UF02 |
| Mobile behavior | Single reading/editor column; search/filter controls wrap; contribution badges and moderation notes expand without truncation. |
| Accessibility | Accessible editor with plain text alternative, sanitized semantic headings, textual draft/approval/visibility badges; report identity stays private. |
| Limits / special behavior | No additional capability, data field or lifecycle state is implied. Apply the linked API's exact request fields, preconditions and response projection. |

## UF02 Published blog detail

| Item | Design contract |
| --- | --- |
| Route | `/blogs/{postId}` (proposed frontend route) |
| Purpose | Published blog detail: Read/bookmark within the stated scope. |
| Intended user / role | Public read; authenticated bookmark/reaction/report |
| Header and navigation | Global header defined above; current section marked; contextual Back without secret query parameters. |
| Main layout and ordered sections | Public revision title/body; source attribution if actual DTO; community label; bookmark/report; optional helpful reaction; author workspace link only own |
| Primary and secondary actions | Primary: Read/bookmark. Secondary: Report; optional helpful toggle |
| Inputs | Own bookmark desired state; optional reaction helpful only if enabled |
| Validation and authorization | Sanitized content/links; publication+visibility server-checked; no unapproved edition fetch; no public reporter identity |
| Required API operations | [F06](api-contracts.md#f06-get-apiv1blogspostid), [F09](api-contracts.md#f09-put-apiv1mebookmarkspostid), [F10](api-contracts.md#f10-delete-apiv1mebookmarkspostid), [F12](api-contracts.md#f12-put-apiv1blogspostidreaction), [F13](api-contracts.md#f13-delete-apiv1blogspostidreaction), [H03](api-contracts.md#h03-post-apiv1mediaassetiddownload-link) |
| Loading state | Post then independent relation mutations; no optimistic server-success count |
| Empty / unavailable state | Missing fields omitted; unpublished hidden as generic unavailable |
| Error and retry state | 401 prompts sign-in with safe return; relation failure restores confirmed state; no generic POST retry |
| Success and destination | Bookmark/reaction reflected only on receipt; optional reaction omitted if not approved |
| Mobile behavior | Single reading/editor column; search/filter controls wrap; contribution badges and moderation notes expand without truncation. |
| Accessibility | Accessible editor with plain text alternative, sanitized semantic headings, textual draft/approval/visibility badges; report identity stays private. |
| Limits / special behavior | No reaction-count/my-reaction fields assumed; relation initial state Unknown if absent, UI-G04. |

## UF03 My contributions

| Item | Design contract |
| --- | --- |
| Route | `/contributions` (proposed frontend route) |
| Purpose | My contributions: Edit own draft/create post within the stated scope. |
| Intended user / role | Authenticated own author |
| Header and navigation | Global header defined above; current section marked; contextual Back without secret query parameters. |
| Main layout and ordered sections | Own posts grouped by visibility and revision approval separately; draft/pending/rejected badges and current public revision link |
| Primary and secondary actions | Primary: Edit own draft/create post. Secondary: Preview, inspect decision, archive |
| Inputs | F04 filters/cursor |
| Validation and authorization | Pending/rejected never linked through public route as preview; moderation reasons only if authorized DTO provides them |
| Required API operations | [F04](api-contracts.md#f04-get-apiv1meblogs), [F15](api-contracts.md#f15-post-apiv1blogspostidarchive) |
| Loading state | Own-list skeleton |
| Empty / unavailable state | No own contributions: create CTA |
| Error and retry state | Read outage not no-posts; archive unknown outcome reconciles F04, no automatic retry |
| Success and destination | Authoritative two-axis states; published post can have newer pending draft |
| Mobile behavior | Single reading/editor column; search/filter controls wrap; contribution badges and moderation notes expand without truncation. |
| Accessibility | Accessible editor with plain text alternative, sanitized semantic headings, textual draft/approval/visibility badges; report identity stays private. |
| Limits / special behavior | Published removal is archive visibility action, not deletion of all retained revisions. |

## UF04 Create community post

| Item | Design contract |
| --- | --- |
| Route | `/contributions/new` (proposed frontend route) |
| Purpose | Create community post: Save draft within the stated scope. |
| Intended user / role | Authenticated ordinary contributor |
| Header and navigation | Global header defined above; current section marked; contextual Back without secret query parameters. |
| Main layout and ordered sections | Title, locale and safe text editor; optional cover upload; community-content limits; explicit Save draft |
| Primary and secondary actions | Primary: Save draft. Secondary: Cancel |
| Inputs | F01 allowlisted title/body/locale and optional own ready cover asset |
| Validation and authorization | Bound lengths; no publication/author/approval input; no auto-save promise; sanitize server-side; media purpose checks |
| Required API operations | [F01](api-contracts.md#f01-post-apiv1blogs), [H01](api-contracts.md#h01-post-apiv1media), [H02](api-contracts.md#h02-get-apiv1mediaassetid), [H04](api-contracts.md#h04-delete-apiv1mediaassetid) |
| Loading state | Saving draft/upload; local input retained in memory |
| Empty / unavailable state | Blank draft starts unsaved |
| Error and retry state | Timeout ambiguous: inspect F04 before explicitly creating again; generic idempotency unavailable |
| Success and destination | Persisted private draft navigates UF05; no published success label |
| Mobile behavior | Single reading/editor column; search/filter controls wrap; contribution badges and moderation notes expand without truncation. |
| Accessibility | Accessible editor with plain text alternative, sanitized semantic headings, textual draft/approval/visibility badges; report identity stays private. |
| Limits / special behavior | Refresh loses unsaved input; deliberate exit confirmation, no sensitive content autosaved to browser. |

## UF05 Edit own draft or create revision

| Item | Design contract |
| --- | --- |
| Route | `/contributions/{postId}/versions/{versionId}/edit` (proposed frontend route) |
| Purpose | Edit own draft or create revision: Save draft within the stated scope. |
| Intended user / role | Own author; editable draft only |
| Header and navigation | Global header defined above; current section marked; contextual Back without secret query parameters. |
| Main layout and ordered sections | Two badges: post visibility and this revision approval; editor; approved public version link where available |
| Primary and secondary actions | Primary: Save draft. Secondary: Preview, submit, discard unsubmitted revision, archive post |
| Inputs | F03 title/body and allowed fields; F02 starts new revision from explicit user input |
| Validation and authorization | If-Match; pending/approved editions read-only; correcting creates new F02 draft, not PATCH published text |
| Required API operations | [F07](api-contracts.md#f07-get-apiv1blogspostidversionsversionid), [F03](api-contracts.md#f03-patch-apiv1blogspostidversionsversionid), [F02](api-contracts.md#f02-post-apiv1blogspostidversions), [F08](api-contracts.md#f08-post-apiv1blogspostidversionsversionidsubmit), [F15](api-contracts.md#f15-post-apiv1blogspostidarchive), [F16](api-contracts.md#f16-delete-apiv1blogspostidversionsversionid), [H01](api-contracts.md#h01-post-apiv1media), [H02](api-contracts.md#h02-get-apiv1mediaassetid), [H04](api-contracts.md#h04-delete-apiv1mediaassetid) |
| Loading state | Load authorized revision before controls; saving and submitting distinct |
| Empty / unavailable state | Not draft: read-only status with explicit new-revision path |
| Error and retry state | 412 refresh/reconcile; submission timeout use F04/F07, no blind duplicate; failed asset scan blocks attachment |
| Success and destination | Saved draft remains private; submit receipt shows pending_review, not published |
| Mobile behavior | Single reading/editor column; search/filter controls wrap; contribution badges and moderation notes expand without truncation. |
| Accessibility | Accessible editor with plain text alternative, sanitized semantic headings, textual draft/approval/visibility badges; report identity stays private. |
| Limits / special behavior | No duplicate unpublished content in public search; rejection explanation only from real authorized review data. |

## UF06 Own revision preview and moderation status

| Item | Design contract |
| --- | --- |
| Route | `/contributions/{postId}/versions/{versionId}` (proposed frontend route) |
| Purpose | Own revision preview and moderation status: Submit draft or return to editor within the stated scope. |
| Intended user / role | Own author only; reviewer separate UG05 |
| Header and navigation | Global header defined above; current section marked; contextual Back without secret query parameters. |
| Main layout and ordered sections | Private preview watermark; version/approval and post visibility; actions based on actual state; public version link separate |
| Primary and secondary actions | Primary: Submit draft or return to editor. Secondary: Create corrected revision, archive |
| Inputs | Explicit submit; no author approval |
| Validation and authorization | F07 own-only; no shareable public preview link; no invented rejection note if DTO absent |
| Required API operations | [F07](api-contracts.md#f07-get-apiv1blogspostidversionsversionid), [F04](api-contracts.md#f04-get-apiv1meblogs), [F08](api-contracts.md#f08-post-apiv1blogspostidversionsversionidsubmit), [F02](api-contracts.md#f02-post-apiv1blogspostidversions), [F15](api-contracts.md#f15-post-apiv1blogspostidarchive) |
| Loading state | Private preview skeleton with no public caching |
| Empty / unavailable state | Absent/inaccessible edition generic unavailable |
| Error and retry state | Source-state/permissions changed clears draft data; submit failure stays draft until fresh confirmation |
| Success and destination | pending_review/rejected/approved as current server state; RT08 merely refreshes |
| Mobile behavior | Single reading/editor column; search/filter controls wrap; contribution badges and moderation notes expand without truncation. |
| Accessibility | Accessible editor with plain text alternative, sanitized semantic headings, textual draft/approval/visibility badges; report identity stays private. |
| Limits / special behavior | No public draft route; author and reviewer screens use distinct projections. |

## UF07 My bookmarks

| Item | Design contract |
| --- | --- |
| Route | `/bookmarks` (proposed frontend route) |
| Purpose | My bookmarks: Open visible post within the stated scope. |
| Intended user / role | Authenticated owner |
| Header and navigation | Global header defined above; current section marked; contextual Back without secret query parameters. |
| Main layout and ordered sections | Own visible post previews; remove action; no private withdrawn content snapshots |
| Primary and secondary actions | Primary: Open visible post. Secondary: Remove bookmark |
| Inputs | cursor/limit |
| Validation and authorization | F11 current public visibility; no saved full article or history of suppressed private versions |
| Required API operations | [F11](api-contracts.md#f11-get-apiv1mebookmarks), [F10](api-contracts.md#f10-delete-apiv1mebookmarkspostid) |
| Loading state | List skeleton; removal busy per row |
| Empty / unavailable state | No visible bookmarks: browse feed |
| Error and retry state | Unavailable post handled without exposing old body; read error not empty |
| Success and destination | Confirmed removal updates own list; desired-state delete safe |
| Mobile behavior | Single reading/editor column; search/filter controls wrap; contribution badges and moderation notes expand without truncation. |
| Accessibility | Accessible editor with plain text alternative, sanitized semantic headings, textual draft/approval/visibility badges; report identity stays private. |
| Limits / special behavior | No additional capability, data field or lifecycle state is implied. Apply the linked API's exact request fields, preconditions and response projection. |

## UF08 Report community post

| Item | Design contract |
| --- | --- |
| Route | `/blogs/{postId}/report` (proposed frontend route) |
| Purpose | Report community post: Submit report within the stated scope. |
| Intended user / role | Authenticated reporter with visible published revision |
| Header and navigation | Global header defined above; current section marked; contextual Back without secret query parameters. |
| Main layout and ordered sections | Published target reference; reason and bounded note; private report explanation |
| Primary and secondary actions | Primary: Submit report. Secondary: Return to post |
| Inputs | F14 version_id, reason_code, note per contract |
| Validation and authorization | Report exact viewed approved revision; no attachments/unrelated health/location details; duplicate POST not automatically replayed |
| Required API operations | [F06](api-contracts.md#f06-get-apiv1blogspostid), [F14](api-contracts.md#f14-post-apiv1blogspostidreports) |
| Loading state | Submitting; lock repeat |
| Empty / unavailable state | Withdrawn/inaccessible target: generic unavailable |
| Error and retry state | Unknown outcome: no automatic resubmit or fabricated own-report status/history |
| Success and destination | Receipt reference and open state only; no promised moderation deadline |
| Mobile behavior | Single reading/editor column; search/filter controls wrap; contribution badges and moderation notes expand without truncation. |
| Accessibility | Accessible editor with plain text alternative, sanitized semantic headings, textual draft/approval/visibility badges; report identity stays private. |
| Limits / special behavior | No additional capability, data field or lifecycle state is implied. Apply the linked API's exact request fields, preconditions and response projection. |


# G. Scoped administration and moderation

## UG01 Protected management workspace

| Item | Design contract |
| --- | --- |
| Route | `/manage` (proposed frontend route) |
| Purpose | Protected management workspace: Open allowed queue/workspace within the stated scope. |
| Intended user / role | Only actual moderator/admin/editor/verifier/curator capability holders; sections independently scoped |
| Header and navigation | Protected management header/sidebar; allowed section only; Back to workspace and public app. |
| Main layout and ordered sections | Capability-scoped tiles for review, reports, users, knowledge, operations; no private request feed |
| Primary and secondary actions | Primary: Open allowed queue/workspace. Secondary: Profile/public app |
| Inputs | No form |
| Validation and authorization | A07 before navigation; admin alone no clinical/evidence privilege; current checks on every destination |
| Required API operations | [A07](api-contracts.md#a07-get-apiv1mepermissions), [G05](api-contracts.md#g05-get-apiv1moderationreview-queue), [G09](api-contracts.md#g09-get-apiv1moderationreports), [G13](api-contracts.md#g13-get-apiv1adminoperations) |
| Loading state | Permission check then independent allowed widgets |
| Empty / unavailable state | No assigned tasks or no allowed workspace explicit |
| Error and retry state | 403 generic access denied; remove links on revocation; no private data flash |
| Success and destination | Only allowed tiles and minimized aggregates; ordinary user has no manage entry |
| Mobile behavior | Queue rows become labeled cards; review content above decisions; no mandatory two-column evidence comparison or horizontal-only actions. |
| Accessibility | Table headers/card labels, explicit target/action/reason, focus-managed confirmations; read-only evidence cannot be downloaded merely due to admin role. |
| Limits / special behavior | No additional capability, data field or lifecycle state is implied. Apply the linked API's exact request fields, preconditions and response projection. |

## UG02 User management list

| Item | Design contract |
| --- | --- |
| Route | `/manage/users` (proposed frontend route) |
| Purpose | User management list: Open user controls within the stated scope. |
| Intended user / role | Current administrator |
| Header and navigation | Protected management header/sidebar; allowed section only; Back to workspace and public app. |
| Main layout and ordered sections | Minimized user list; supported account/capability filters; paginate; select user |
| Primary and secondary actions | Primary: Open user controls. Secondary: Filter |
| Inputs | account_status, capability, cursor/limit, fixed sort |
| Validation and authorization | No email/phone/health search, arbitrary queries or bulk export; only G01 DTO |
| Required API operations | [G01](api-contracts.md#g01-get-apiv1adminusers) |
| Loading state | List skeleton after admin check |
| Empty / unavailable state | No matching users |
| Error and retry state | 403 deny; read failure not empty |
| Success and destination | Minimized rows link UG03 |
| Mobile behavior | Queue rows become labeled cards; review content above decisions; no mandatory two-column evidence comparison or horizontal-only actions. |
| Accessibility | Table headers/card labels, explicit target/action/reason, focus-managed confirmations; read-only evidence cannot be downloaded merely due to admin role. |
| Limits / special behavior | No additional capability, data field or lifecycle state is implied. Apply the linked API's exact request fields, preconditions and response projection. |

## UG03 User status and role grants

| Item | Design contract |
| --- | --- |
| Route | `/manage/users/{userId}` (proposed frontend route) |
| Purpose | User status and role grants: Apply authorized status/grant change within the stated scope. |
| Intended user / role | Current administrator; controlled independent grants |
| Header and navigation | Protected management header/sidebar; allowed section only; Back to workspace and public app. |
| Main layout and ordered sections | Known minimized user summary from G01 if retained; paginated grants; scoped grant form; suspension/revoke confirmation |
| Primary and secondary actions | Primary: Apply authorized status/grant change. Secondary: Revoke selected grant |
| Inputs | G02 account_status/reason_code; G03 capability/scope_code/expires_at; G04 grantId |
| Validation and authorization | Self-lockout/independence rules; never self-grant clinical capability; read actual grants G31; no new user-detail API invented |
| Required API operations | [G01](api-contracts.md#g01-get-apiv1adminusers), [G31](api-contracts.md#g31-get-apiv1adminusersuseridrole-grants), [G02](api-contracts.md#g02-patch-apiv1adminusersuserid), [G03](api-contracts.md#g03-post-apiv1adminusersuseridrole-grants), [G04](api-contracts.md#g04-delete-apiv1adminusersuseridrole-grantsgrantid) |
| Loading state | Load grants; destructive actions busy and confirmed separately |
| Empty / unavailable state | No grants is valid; missing target summary not fabricated |
| Error and retry state | Missing targeted user-read/version precondition after refresh: mutation disabled until real authoritative context, UI-G05; conflicts refresh |
| Success and destination | Server-confirmed grant/status shown, not browser role switch |
| Mobile behavior | Queue rows become labeled cards; review content above decisions; no mandatory two-column evidence comparison or horizontal-only actions. |
| Accessibility | Table headers/card labels, explicit target/action/reason, focus-managed confirmations; read-only evidence cannot be downloaded merely due to admin role. |
| Limits / special behavior | G01 no userId query; safely finding row by walking pages is not a dedicated efficient detail contract. |

## UG04 Typed review queue

| Item | Design contract |
| --- | --- |
| Route | `/manage/reviews` (proposed frontend route) |
| Purpose | Typed review queue: Open assigned review within the stated scope. |
| Intended user / role | Assigned moderator, qualified reviewer or verifier for selected kind |
| Header and navigation | Protected management header/sidebar; allowed section only; Back to workspace and public app. |
| Main layout and ordered sections | Review-kind tabs only allowed; actual queue time with basis; minimal pending items |
| Primary and secondary actions | Primary: Open assigned review. Secondary: Filter kind |
| Inputs | kind, cursor/limit, fixed queue sort |
| Validation and authorization | No global evidence browse; kinds blog_version/sop_document/checklist_version/responder_profile/responder_verification; created_at fallback labeled honestly |
| Required API operations | [G05](api-contracts.md#g05-get-apiv1moderationreview-queue), [A07](api-contracts.md#a07-get-apiv1mepermissions) |
| Loading state | Queue skeleton without private payload |
| Empty / unavailable state | No tasks within authorized scope |
| Error and retry state | Missing assignment mechanism fails closed; no show-all fallback |
| Success and destination | Authorized kind/resource opens UG05 |
| Mobile behavior | Queue rows become labeled cards; review content above decisions; no mandatory two-column evidence comparison or horizontal-only actions. |
| Accessibility | Table headers/card labels, explicit target/action/reason, focus-managed confirmations; read-only evidence cannot be downloaded merely due to admin role. |
| Limits / special behavior | Application approval and training evidence approval are distinct review kinds. |

## UG05 Typed review detail and decision

| Item | Design contract |
| --- | --- |
| Route | `/manage/reviews/{kind}/{resourceId}` (proposed frontend route) |
| Purpose | Typed review detail and decision: Approve/reject where independently authorized within the stated scope. |
| Intended user / role | Actual per-kind assigned reviewer/verifier; own knowledge editor preview read-only |
| Header and navigation | Protected management header/sidebar; allowed section only; Back to workspace and public app. |
| Main layout and ordered sections | Private target preview; necessary source/evidence; current state; approve/reject with required reason; withdrawal separate confirmation; blog visibility separate control |
| Primary and secondary actions | Primary: Approve/reject where independently authorized. Secondary: Withdraw approval, visibility change if separately scoped |
| Inputs | G06 per-kind decision fields; reason_code, actual validity/review dates where contract requires; G07 reason; G08 visibility |
| Validation and authorization | G29 authorized read, reviewer != author/applicant; SOP/checklist clinical capability; no blanket admin approval; H03 evidence narrow |
| Required API operations | [G29](api-contracts.md#g29-get-apiv1moderationreviewskindresourceid), [G06](api-contracts.md#g06-post-apiv1moderationreviewskindresourceiddecision), [G07](api-contracts.md#g07-post-apiv1moderationreviewskindresourceidwithdraw), [G08](api-contracts.md#g08-post-apiv1moderationblogspostidvisibility), [H03](api-contracts.md#h03-post-apiv1mediaassetiddownload-link), [G12](api-contracts.md#g12-get-apiv1moderationactions) |
| Loading state | Load target before decision; explicit Saving decision |
| Empty / unavailable state | Out-of-scope/no durable assignment: no content or decision form |
| Error and retry state | 409/412 state race: refresh current target; unknown POST outcome reconcile G29; source-rights withdrawal blocks publication |
| Success and destination | Real typed approval/rejection/withdrawal; next allowed task; no inferred reviewer or submitted_at |
| Mobile behavior | Queue rows become labeled cards; review content above decisions; no mandatory two-column evidence comparison or horizontal-only actions. |
| Accessibility | Table headers/card labels, explicit target/action/reason, focus-managed confirmations; read-only evidence cannot be downloaded merely due to admin role. |
| Limits / special behavior | DB-G05 remains blocker until genuine scope selected; own editor preview never grants decision permission. |

## UG06 Report queue

| Item | Design contract |
| --- | --- |
| Route | `/manage/reports` (proposed frontend route) |
| Purpose | Report queue: Open/claim target within the stated scope. |
| Intended user / role | Scoped moderator or administrator |
| Header and navigation | Protected management header/sidebar; allowed section only; Back to workspace and public app. |
| Main layout and ordered sections | Kind blog/abuse; state filters; minimal rows and assignment indicator only if provided |
| Primary and secondary actions | Primary: Open/claim target. Secondary: Filter |
| Inputs | kind, state, cursor/limit |
| Validation and authorization | No raw private request content from queue; current scope governs claim |
| Required API operations | [G09](api-contracts.md#g09-get-apiv1moderationreports), [G10](api-contracts.md#g10-post-apiv1moderationreportsreportkindreportidclaim) |
| Loading state | Queue skeleton; claim busy per row |
| Empty / unavailable state | No scoped reports |
| Error and retry state | Claim conflict: refresh; not success; missing scope denies |
| Success and destination | Atomic claimed receipt before assigned decision controls |
| Mobile behavior | Queue rows become labeled cards; review content above decisions; no mandatory two-column evidence comparison or horizontal-only actions. |
| Accessibility | Table headers/card labels, explicit target/action/reason, focus-managed confirmations; read-only evidence cannot be downloaded merely due to admin role. |
| Limits / special behavior | Queue does not supply full report detail; UG07 is blocked where necessary evidence absent. |

## UG07 Assigned report case

| Item | Design contract |
| --- | --- |
| Route | `/manage/reports/{reportKind}/{reportId}` (proposed frontend route) |
| Purpose | Assigned report case: Resolve only after sufficient authorized case evidence within the stated scope. |
| Intended user / role | Assigned scoped moderator; extra capability for effect |
| Header and navigation | Protected management header/sidebar; allowed section only; Back to workspace and public app. |
| Main layout and ordered sections | Minimized report context and retained claim receipt; evidence/decision region only with authorized source contract; moderation history |
| Primary and secondary actions | Primary: Resolve only after sufficient authorized case evidence. Secondary: Claim if allowed, inspect supported target review |
| Inputs | G10 claim; G11 outcome/reason_code; no free-form arbitrary target action |
| Validation and authorization | No report-detail GET in catalogue; do not derive raw report note/reporter/private incident via G29 or C02; UI-G06 blocks full case review |
| Required API operations | [G09](api-contracts.md#g09-get-apiv1moderationreports), [G10](api-contracts.md#g10-post-apiv1moderationreportsreportkindreportidclaim), [G11](api-contracts.md#g11-post-apiv1moderationreportsreportkindreportiddecision), [G12](api-contracts.md#g12-get-apiv1moderationactions), [G29](api-contracts.md#g29-get-apiv1moderationreviewskindresourceid) |
| Loading state | Read scoped queue/target; no broad fallback |
| Empty / unavailable state | Missing detail projection: explicit unavailable, not empty case |
| Error and retry state | Unknown claim/decision outcome reconcile queue; forbidden evidence stays hidden |
| Success and destination | Confirmed report state only; decisions disabled if adequate current context absent |
| Mobile behavior | Queue rows become labeled cards; review content above decisions; no mandatory two-column evidence comparison or horizontal-only actions. |
| Accessibility | Table headers/card labels, explicit target/action/reason, focus-managed confirmations; read-only evidence cannot be downloaded merely due to admin role. |
| Limits / special behavior | Additional typed report-read API must be approved separately; no API design changed here. |

## UG08 Scoped moderation action history

| Item | Design contract |
| --- | --- |
| Route | `/manage/actions` (proposed frontend route) |
| Purpose | Scoped moderation action history: Inspect supported target history within the stated scope. |
| Intended user / role | Scoped moderator/admin for specific target |
| Header and navigation | Protected management header/sidebar; allowed section only; Back to workspace and public app. |
| Main layout and ordered sections | Target-bound normalized action/reason/time table; no raw before/after content |
| Primary and secondary actions | Primary: Inspect supported target history. Secondary: Back to originating authorized target |
| Inputs | target_kind, target_id required; cursor/limit |
| Validation and authorization | G12 supports actual moderation_actions targets only; source/policy/contact actions in audit_events have no read API here |
| Required API operations | [G12](api-contracts.md#g12-get-apiv1moderationactions) |
| Loading state | History skeleton |
| Empty / unavailable state | No recorded supported actions: explicit empty, not proof no change ever |
| Error and retry state | Unsupported target: unavailable, not invented global audit feed |
| Success and destination | Minimized actual moderation history |
| Mobile behavior | Queue rows become labeled cards; review content above decisions; no mandatory two-column evidence comparison or horizontal-only actions. |
| Accessibility | Table headers/card labels, explicit target/action/reason, focus-managed confirmations; read-only evidence cannot be downloaded merely due to admin role. |
| Limits / special behavior | No global audit_events browser or export endpoint. |

## UG09 Operational overview

| Item | Design contract |
| --- | --- |
| Route | `/manage/operations` (proposed frontend route) |
| Purpose | Operational overview: Refresh operations within the stated scope. |
| Intended user / role | Administrator with operations scope |
| Header and navigation | Protected management header/sidebar; allowed section only; Back to workspace and public app. |
| Main layout and ordered sections | Actual aggregate jobs/quota/deletion-lag cards; redrive confirmation only for known authorized job context |
| Primary and secondary actions | Primary: Refresh operations. Secondary: Retry one job only if real scoped ID/attempt/state context available |
| Inputs | G14 known jobId and expected_attempts |
| Validation and authorization | G13 only aggregate counts: no job list/detail supplied; disable discover/redrive UI absent approved projection UI-G07; no private payload viewer |
| Required API operations | [G13](api-contracts.md#g13-get-apiv1adminoperations), [G14](api-contracts.md#g14-post-apiv1adminoperationsjobsjobidretry) |
| Loading state | Refreshing aggregate counts; timestamp last checked |
| Empty / unavailable state | Actual zero counts are valid; absent service metrics marked unknown |
| Error and retry state | Dependency/quota unavailable explicit; job retry 409 must not loop |
| Success and destination | Confirmed persisted pending retry, not external effect completed |
| Mobile behavior | Queue rows become labeled cards; review content above decisions; no mandatory two-column evidence comparison or horizontal-only actions. |
| Accessibility | Table headers/card labels, explicit target/action/reason, focus-managed confirmations; read-only evidence cannot be downloaded merely due to admin role. |
| Limits / special behavior | No worker-route buttons, SQL console, live patient map or all-request dashboard. |

## UG10 Register knowledge/source provenance

| Item | Design contract |
| --- | --- |
| Route | `/manage/sources/new` (proposed frontend route) |
| Purpose | Register knowledge/source provenance: Register source within the stated scope. |
| Intended user / role | Knowledge editor or scoped source administrator |
| Header and navigation | Protected management header/sidebar; allowed section only; Back to workspace and public app. |
| Main layout and ordered sections | Source provenance form; usage-rights unreviewed warning; explicit create |
| Primary and secondary actions | Primary: Register source. Secondary: Return workspace |
| Inputs | G15 source_kind,title,publisher,source_uri,licence_reference |
| Validation and authorization | Actual reference only; allowed scheme/length; no auto-verified rights/medical approval |
| Required API operations | [G15](api-contracts.md#g15-post-apiv1admindata-sources) |
| Loading state | Creating source; no automatic repeat |
| Empty / unavailable state | No draft yet |
| Error and retry state | Unknown POST outcome cannot be generically deduped; source-list API absent, UI-G08 recovery gate |
| Success and destination | Confirmed source ID and unreviewed state; source rights screen only with actual context |
| Mobile behavior | Queue rows become labeled cards; review content above decisions; no mandatory two-column evidence comparison or horizontal-only actions. |
| Accessibility | Table headers/card labels, explicit target/action/reason, focus-managed confirmations; read-only evidence cannot be downloaded merely due to admin role. |
| Limits / special behavior | Do not invent source search/list or persist draft IDs as authoritative server state. |

## UG11 Prepare immutable SOP edition

| Item | Design contract |
| --- | --- |
| Route | `/manage/sop-editions/new` (proposed frontend route) |
| Purpose | Prepare immutable SOP edition: Create immutable draft edition within the stated scope. |
| Intended user / role | Qualified knowledge editor; no publication grant assumed |
| Header and navigation | Protected management header/sidebar; allowed section only; Back to workspace and public app. |
| Main layout and ordered sections | Source and immutable edition metadata; locale/translation references; ordered section editor; rights notice; create then submit |
| Primary and secondary actions | Primary: Create immutable draft edition. Secondary: Authorized preview and submit after create |
| Inputs | G17 document_key/version/locale/topic/title/source_id/source_reference/jurisdiction_id/supersedes_id/translation_of_id/sections |
| Validation and authorization | Rights/provenance and independent clinical review; cannot edit saved immutable edition; corrections new edition; no arbitrary blog-to-SOP import |
| Required API operations | [G17](api-contracts.md#g17-post-apiv1adminsop-documents), [G18](api-contracts.md#g18-post-apiv1adminsop-documentsdocumentidsubmit), [G29](api-contracts.md#g29-get-apiv1moderationreviewskindresourceid), [H01](api-contracts.md#h01-post-apiv1media), [H02](api-contracts.md#h02-get-apiv1mediaassetid) |
| Loading state | Creating then independent submit stage |
| Empty / unavailable state | No permitted source context: blocked; no invented source chooser list |
| Error and retry state | Failure retains unsent text in memory; unknown creation requires approved discovery/reconciliation; no generic retry |
| Success and destination | Actual draft ID; authorized editor preview via G29; submission pending_review only |
| Mobile behavior | Queue rows become labeled cards; review content above decisions; no mandatory two-column evidence comparison or horizontal-only actions. |
| Accessibility | Table headers/card labels, explicit target/action/reason, focus-managed confirmations; read-only evidence cannot be downloaded merely due to admin role. |
| Limits / special behavior | No SOP list/draft-update route; G29 preview gate and immutable corrections explicit. |

## UG12 Create safety task identity

| Item | Design contract |
| --- | --- |
| Route | `/manage/checklists/new` (proposed frontend route) |
| Purpose | Create safety task identity: Create task identity within the stated scope. |
| Intended user / role | Knowledge editor |
| Header and navigation | Protected management header/sidebar; allowed section only; Back to workspace and public app. |
| Main layout and ordered sections | Stable task-code form; approved minimum launch-task context; no public enable claim |
| Primary and secondary actions | Primary: Create task identity. Secondary: Prepare edition after receipt |
| Inputs | G19 task_code |
| Validation and authorization | Unique reviewed task code; do not imply new identity has approved content |
| Required API operations | [G19](api-contracts.md#g19-post-apiv1adminchecklists) |
| Loading state | Creating, duplicate lock |
| Empty / unavailable state | No task yet |
| Error and retry state | Duplicate/unknown creation outcome: do not invent listing/replay; reconciliation gap |
| Success and destination | Persisted disabled task ID; lead to UG13 |
| Mobile behavior | Queue rows become labeled cards; review content above decisions; no mandatory two-column evidence comparison or horizontal-only actions. |
| Accessibility | Table headers/card labels, explicit target/action/reason, focus-managed confirmations; read-only evidence cannot be downloaded merely due to admin role. |
| Limits / special behavior | No dedicated enable task mutation documented; UI must not add enable toggle. |

## UG13 Prepare checklist edition

| Item | Design contract |
| --- | --- |
| Route | `/manage/checklists/{checklistId}/versions/new` (proposed frontend route) |
| Purpose | Prepare checklist edition: Create edition within the stated scope. |
| Intended user / role | Authorized knowledge editor |
| Header and navigation | Protected management header/sidebar; allowed section only; Back to workspace and public app. |
| Main layout and ordered sections | Task ID; source/version/locale; reviewed hazards/PPE/clarifications/escalation; ordered items; independent submit stage |
| Primary and secondary actions | Primary: Create edition. Secondary: Own preview, submit to qualified review |
| Inputs | G20 version/locale/title/source_id/source_reference/hazards/ppe_requirements/clarification_schema/professional_escalation/items |
| Validation and authorization | Source-based text only; no live hazardous instruction generation; immutable saved edition, corrections new version; no hidden publish toggle |
| Required API operations | [G20](api-contracts.md#g20-post-apiv1adminchecklistschecklistidversions), [G21](api-contracts.md#g21-post-apiv1adminchecklist-versionsversionidsubmit), [G29](api-contracts.md#g29-get-apiv1moderationreviewskindresourceid) |
| Loading state | Creation and submission separate pending states |
| Empty / unavailable state | No authorized source/task context: blocked |
| Error and retry state | Validation by section; unknown POST requires real discovery before retry; no fake recovered draft |
| Success and destination | Actual draft then pending_review receipt; publication only through independent UG05 |
| Mobile behavior | Queue rows become labeled cards; review content above decisions; no mandatory two-column evidence comparison or horizontal-only actions. |
| Accessibility | Table headers/card labels, explicit target/action/reason, focus-managed confirmations; read-only evidence cannot be downloaded merely due to admin role. |
| Limits / special behavior | Dynamic clarification form needs reviewed schema; editor is not a certification issuer. |

## UG14 Register sourced hospital

| Item | Design contract |
| --- | --- |
| Route | `/manage/hospitals/new` (proposed frontend route) |
| Purpose | Register sourced hospital: Register actual facility within the stated scope. |
| Intended user / role | Hospital curator capability |
| Header and navigation | Protected management header/sidebar; allowed section only; Back to workspace and public app. |
| Main layout and ordered sections | Source record and per-field details; imported/unverified status; safe coordinate entry |
| Primary and secondary actions | Primary: Register actual facility. Secondary: Cancel |
| Inputs | G22 source_id/external_id/name_en/name_ur/coordinates/address/phones/facility_kind/source_observed_at |
| Validation and authorization | No fabricated facility; source licence; missing values null; coordinate/source-key validation |
| Required API operations | [G22](api-contracts.md#g22-post-apiv1adminhospitals) |
| Loading state | Registering |
| Empty / unavailable state | No source context blocks import |
| Error and retry state | Unknown create outcome: no generic replay or invented curator listing |
| Success and destination | Confirmed imported facility ID; no blanket verified/live availability label |
| Mobile behavior | Queue rows become labeled cards; review content above decisions; no mandatory two-column evidence comparison or horizontal-only actions. |
| Accessibility | Table headers/card labels, explicit target/action/reason, focus-managed confirmations; read-only evidence cannot be downloaded merely due to admin role. |
| Limits / special behavior | No additional capability, data field or lifecycle state is implied. Apply the linked API's exact request fields, preconditions and response projection. |

## UG15 Verify facility fields

| Item | Design contract |
| --- | --- |
| Route | `/manage/hospitals/{hospitalId}/verification` (proposed frontend route) |
| Purpose | Verify facility fields: Record verified fields within the stated scope. |
| Intended user / role | Hospital curator capability |
| Header and navigation | Protected management header/sidebar; allowed section only; Back to workspace and public app. |
| Main layout and ordered sections | Actual sourced public details where available; field-by-field evidence; verification due date; explicit decision |
| Primary and secondary actions | Primary: Record verified fields. Secondary: Return facility |
| Inputs | G23 verified_fields,review_due_at,reason_code actual reference |
| Validation and authorization | Only fields actually checked; no verify-all default or live-capacity inference; read context/version must be authoritative |
| Required API operations | [D02](api-contracts.md#d02-get-apiv1hospitalshospitalid), [G23](api-contracts.md#g23-post-apiv1adminhospitalshospitalidverification) |
| Loading state | Loading permitted current facility then recording |
| Empty / unavailable state | Imported hidden/nonpublic facility may lack curator read endpoint: block until approved, UI-G08 |
| Error and retry state | 412/missing context blocks overwrite; no made-up field values |
| Success and destination | Server actual field verification and time; not whole-facility endorsement |
| Mobile behavior | Queue rows become labeled cards; review content above decisions; no mandatory two-column evidence comparison or horizontal-only actions. |
| Accessibility | Table headers/card labels, explicit target/action/reason, focus-managed confirmations; read-only evidence cannot be downloaded merely due to admin role. |
| Limits / special behavior | No additional capability, data field or lifecycle state is implied. Apply the linked API's exact request fields, preconditions and response projection. |

## UG16 Register launch jurisdiction

| Item | Design contract |
| --- | --- |
| Route | `/manage/jurisdictions/new` (proposed frontend route) |
| Purpose | Register launch jurisdiction: Create disabled area within the stated scope. |
| Intended user / role | Current administrator |
| Header and navigation | Protected management header/sidebar; allowed section only; Back to workspace and public app. |
| Main layout and ordered sections | Code and bilingual area-label form; explicit disabled initial state |
| Primary and secondary actions | Primary: Create disabled area. Secondary: Back |
| Inputs | G24 code,name_en,name_ur |
| Validation and authorization | No polygon/GPS-verified coverage inferred from name; no enabled input |
| Required API operations | [G24](api-contracts.md#g24-post-apiv1adminjurisdictions) |
| Loading state | Creating |
| Empty / unavailable state | No initial jurisdiction |
| Error and retry state | Duplicate/unknown creation requires approved admin discovery, not guessed ID |
| Success and destination | Confirmed disabled ID; enable requires UG17 reviewed readiness |
| Mobile behavior | Queue rows become labeled cards; review content above decisions; no mandatory two-column evidence comparison or horizontal-only actions. |
| Accessibility | Table headers/card labels, explicit target/action/reason, focus-managed confirmations; read-only evidence cannot be downloaded merely due to admin role. |
| Limits / special behavior | No additional capability, data field or lifecycle state is implied. Apply the linked API's exact request fields, preconditions and response projection. |

## UG17 Launch-area enablement

| Item | Design contract |
| --- | --- |
| Route | `/manage/jurisdictions/{jurisdictionId}` (proposed frontend route) |
| Purpose | Launch-area enablement: Apply enable/disable only with current authoritative context within the stated scope. |
| Intended user / role | Current administrator |
| Header and navigation | Protected management header/sidebar; allowed section only; Back to workspace and public app. |
| Main layout and ordered sections | Verified area context and readiness checklist; enable/disable confirmation; coverage limitations |
| Primary and secondary actions | Primary: Apply enable/disable only with current authoritative context. Secondary: Back |
| Inputs | G30 enabled |
| Validation and authorization | No admin get/list including disabled areas in API; B11 enabled public list insufficient for general editor; UI-G08 blocks reload hydration |
| Required API operations | [B11](api-contracts.md#b11-get-apiv1jurisdictions), [G30](api-contracts.md#g30-patch-apiv1adminjurisdictionsjurisdictionid) |
| Loading state | Loading allowed context; mutation pending |
| Empty / unavailable state | Unknown/disabled context unavailable; do not fabricate |
| Error and retry state | Missing read/precondition or coverage/contact readiness disables submit |
| Success and destination | Confirmed enabled flag only; no geofence polygon or emergency coverage certification |
| Mobile behavior | Queue rows become labeled cards; review content above decisions; no mandatory two-column evidence comparison or horizontal-only actions. |
| Accessibility | Table headers/card labels, explicit target/action/reason, focus-managed confirmations; read-only evidence cannot be downloaded merely due to admin role. |
| Limits / special behavior | No additional capability, data field or lifecycle state is implied. Apply the linked API's exact request fields, preconditions and response projection. |

## UG18 Prepare emergency contact

| Item | Design contract |
| --- | --- |
| Route | `/manage/emergency-contacts/new` (proposed frontend route) |
| Purpose | Prepare emergency contact: Create draft within the stated scope. |
| Intended user / role | Authorized contact administrator |
| Header and navigation | Protected management header/sidebar; allowed section only; Back to workspace and public app. |
| Main layout and ordered sections | Supported jurisdiction/source, locale, actual service/phone/source-based instruction; unreviewed badge |
| Primary and secondary actions | Primary: Create draft. Secondary: Back |
| Inputs | G25 jurisdiction_id,locale,service_name,phone,instruction,source_id |
| Validation and authorization | No invented/universal number; no publication or approval submitted; clinical wording qualified review as policy requires |
| Required API operations | [B11](api-contracts.md#b11-get-apiv1jurisdictions), [G25](api-contracts.md#g25-post-apiv1adminemergency-contacts) |
| Loading state | Creating draft |
| Empty / unavailable state | No reviewed source/jurisdiction context blocks form |
| Error and retry state | Uncertain creation: no blind repeat or fabricated contact draft search |
| Success and destination | Actual draft ID; no public emergency banner update before decision |
| Mobile behavior | Queue rows become labeled cards; review content above decisions; no mandatory two-column evidence comparison or horizontal-only actions. |
| Accessibility | Table headers/card labels, explicit target/action/reason, focus-managed confirmations; read-only evidence cannot be downloaded merely due to admin role. |
| Limits / special behavior | No additional capability, data field or lifecycle state is implied. Apply the linked API's exact request fields, preconditions and response projection. |

## UG19 Emergency contact review

| Item | Design contract |
| --- | --- |
| Route | `/manage/emergency-contacts/{contactId}/review` (proposed frontend route) |
| Purpose | Emergency contact review: Record decision within the stated scope. |
| Intended user / role | Authorized contact administrator with actual review evidence |
| Header and navigation | Protected management header/sidebar; allowed section only; Back to workspace and public app. |
| Main layout and ordered sections | Actual draft contact/source and locale; verification dates/evidence; approve/reject/publish controls |
| Primary and secondary actions | Primary: Record decision. Secondary: Back |
| Inputs | G26 decision,review_due_at,publish,reason_code |
| Validation and authorization | B10 only published contacts; no draft-contact GET; do not approve on client-held unverified snapshot after reload; UI-G08 |
| Required API operations | [B10](api-contracts.md#b10-get-apiv1emergency-contacts), [G26](api-contracts.md#g26-post-apiv1adminemergency-contactscontactiddecision) |
| Loading state | Load authorized context; decision pending |
| Empty / unavailable state | Draft detail unavailable: blocked review |
| Error and retry state | No current snapshot/precondition means no approval; failed change never updates public UI |
| Success and destination | Confirmed contact publication only; applicability tied to real jurisdiction |
| Mobile behavior | Queue rows become labeled cards; review content above decisions; no mandatory two-column evidence comparison or horizontal-only actions. |
| Accessibility | Table headers/card labels, explicit target/action/reason, focus-managed confirmations; read-only evidence cannot be downloaded merely due to admin role. |
| Limits / special behavior | Required API refinement separately; do not use G29 for unsupported kind emergency_contact. |

## UG20 Propose operational policy version

| Item | Design contract |
| --- | --- |
| Route | `/manage/policies/new` (proposed frontend route) |
| Purpose | Propose operational policy version: Create draft proposal within the stated scope. |
| Intended user / role | Administrator; safety draft additionally qualified editor |
| Header and navigation | Protected management header/sidebar; allowed section only; Back to workspace and public app. |
| Main layout and ordered sections | Kind/scope/version; structured allowlisted settings form; unapproved draft label; policy trade-offs |
| Primary and secondary actions | Primary: Create draft proposal. Secondary: Back |
| Inputs | G27 policy_kind,version,jurisdiction_id,settings per kind |
| Validation and authorization | Example quotas/radii not approved defaults; no arbitrary JSON execution; safety proposer/independent-review evidence missing DB-G08 |
| Required API operations | [G27](api-contracts.md#g27-post-apiv1adminpolicies) |
| Loading state | Creating version |
| Empty / unavailable state | No approved business values: blocked, no fabricated production defaults |
| Error and retry state | Unknown creation requires real reconciliation API; no generic replay |
| Success and destination | Actual draft ID; never activate from editor or silently affect timers |
| Mobile behavior | Queue rows become labeled cards; review content above decisions; no mandatory two-column evidence comparison or horizontal-only actions. |
| Accessibility | Table headers/card labels, explicit target/action/reason, focus-managed confirmations; read-only evidence cannot be downloaded merely due to admin role. |
| Limits / special behavior | Safety activation remains blocked; this screen authors no safety instruction or legal retention promise. |

## UG21 Policy approval and retirement

| Item | Design contract |
| --- | --- |
| Route | `/manage/policies/{policyId}/review` (proposed frontend route) |
| Purpose | Policy approval and retirement: Approve/retire supported policy only after actual review within the stated scope. |
| Intended user / role | Administrator for nonclinical policy; independent qualified safety scope if later supported |
| Header and navigation | Protected management header/sidebar; allowed section only; Back to workspace and public app. |
| Main layout and ordered sections | Actual current proposal/effective context; diff where data exists; decision/date/reason; blocked safety path notice |
| Primary and secondary actions | Primary: Approve/retire supported policy only after actual review. Secondary: Back |
| Inputs | G28 decision,effective_at,reason_code |
| Validation and authorization | No policy-detail/list API for hydration/diff; no proposer audit for safety approval; UI-G08 and DB-G08 block affected actions |
| Required API operations | [G28](api-contracts.md#g28-post-apiv1adminpoliciespolicyiddecision) |
| Loading state | Load current context before decision; pending mutation |
| Empty / unavailable state | Missing context: unavailable, not assumed defaults |
| Error and retry state | No valid read/precondition or independent safety evidence: no active control |
| Success and destination | Receipt confirms persisted approval/effective time only; no claim workers already applied it |
| Mobile behavior | Queue rows become labeled cards; review content above decisions; no mandatory two-column evidence comparison or horizontal-only actions. |
| Accessibility | Table headers/card labels, explicit target/action/reason, focus-managed confirmations; read-only evidence cannot be downloaded merely due to admin role. |
| Limits / special behavior | No live preview of responder locations or healthcare data. |

## UG22 Source usage-rights decision

| Item | Design contract |
| --- | --- |
| Route | `/manage/sources/{sourceId}/rights` (proposed frontend route) |
| Purpose | Source usage-rights decision: Record documented rights decision within the stated scope. |
| Intended user / role | Authorized source-rights administrator |
| Header and navigation | Protected management header/sidebar; allowed section only; Back to workspace and public app. |
| Main layout and ordered sections | Actual provenance/licence evidence; allowed-use scope; permit/restrict/withdraw decision and downstream consequences |
| Primary and secondary actions | Primary: Record documented rights decision. Secondary: Back |
| Inputs | G16 rights_status,allowed_uses,reason_code |
| Validation and authorization | No source-detail read API; no default perpetual licence; cannot borrow G29 for data_source kind; UI-G08 |
| Required API operations | [G16](api-contracts.md#g16-post-apiv1admindata-sourcessourceidrights-decision) |
| Loading state | Loading authorized evidence if separately approved; saving |
| Empty / unavailable state | Unavailable source context blocks decision |
| Error and retry state | Unknown/stale context prevents rights changes; failure never labels source permitted |
| Success and destination | Confirmed rights state only; retrieval/publication must reauthorize separately |
| Mobile behavior | Queue rows become labeled cards; review content above decisions; no mandatory two-column evidence comparison or horizontal-only actions. |
| Accessibility | Table headers/card labels, explicit target/action/reason, focus-managed confirmations; read-only evidence cannot be downloaded merely due to admin role. |
| Limits / special behavior | moderation_actions lacks this target; audit_events persists decision but no audit read endpoint invented. |


