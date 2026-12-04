# Roles and permissions

Status: proposed authorization contract. Existing code recognizes a server-controlled `provider` role and browser patient/provider navigation; the target permissions below are not implemented grants.

## Identity rules

A public visitor has no verified account identity. An authenticated user has a server-verified Supabase session and an own profile, but no responder/moderator/admin entitlement by default. Requester and reader/contributor are ordinary authenticated capabilities. Community responder, verified/trained responder, moderator and administrator require controlled grants. Roles may coexist; each operation still checks ownership, current capability, suspension and lifecycle state.

User-editable metadata, form values, headers such as a claimed role, and frontend route guards cannot grant authority. Sensitive mutations check current server-controlled grants rather than relying exclusively on an old JWT. Suspended/revoked users lose write and matching rights. Admin status does not bypass clinical-review or routine location/audio restrictions.

## Role responsibilities

| Role | Responsibilities | Explicit limits |
| --- | --- | --- |
| Public visitor | Read published material, use bounded first-aid chat/voice, search facilities/checklists, access emergency instructions | No help creation/acceptance, drafts, bookmarks, in-app reports or private user data; prompt sign-in for those operations |
| Requester | Create and track own help requests, provide consented location, cancel permitted active requests and report abuse | Cannot set assignee, progress a responder state, view other private requests or gain responder status by creating a request |
| Community responder | Apply/opt in, maintain availability and location consent, accept invitations for allowed help categories, manage an owned active response | Approval and current eligibility required; cannot accept self-created or already assigned requests; no medical qualifications implied |
| Verified/trained responder | Perform community-responder duties within recorded, unexpired training capabilities | Verification alone does not permit diagnosis, medication advice, SOP publication or all request categories |
| Reader/contributor | Read published blogs, bookmark, author own drafts, submit revisions and report content | Cannot publish directly or edit another author's content; submission does not make content clinically approved |
| Moderator | Review assigned content/reports, publish/reject eligible blog revisions, hide harmful material, record reasons and process abuse | No admin-role grants, routine exact location/audio access or clinical approval without an additional qualified capability |
| Administrator | Manage platform configuration, controlled role grants/suspensions, verification operations and operational audits | No automatic clinical authority, self-verification or unrestricted sensitive-data browsing; exceptional access requires a scoped audited process |

Clinical SOP/checklist reviewer is an additional verified capability held by a qualified person, not a default privilege of any listed role. Knowledge editors prepare drafts; a distinct qualified reviewer approves clinical publication. Product owner must designate who can grant and renew that capability.

## Resource permission matrix

Legend: Own = actor owns the resource; Eligible = current approved capability, availability, location freshness and category constraints pass; Assigned = actor is the current assignee. Unlisted permission is denied.

| Operation | Public | Ordinary authenticated requester/contributor | Community / verified responder | Moderator | Administrator |
| --- | --- | --- | --- | --- | --- |
| Read published SOP/checklist/blog | Yes | Yes | Yes | Yes | Yes |
| Bounded chat, STT/TTS, hospital search | Public quota | User quota | User quota | User quota | User quota |
| Create help request | No | Yes, own identity | Yes as creator; cannot self-accept | Yes as creator | Yes as creator |
| Read coarse invitation | No | No | Eligible recipient only | No routine access | No routine access |
| Read full request / private audio | No | Own | Assigned active request only | No routine access | No routine access |
| Read exact request location | No | Own, within retention | Assigned active request only, after atomic acceptance | No | No routine access |
| Accept OPEN request | No | No | Eligible recipient, not creator | Only with separate responder capability | Only with separate responder capability |
| Set on-the-way / clarification / complete | No | No | Assigned, active, currently authorized | No | No |
| Cancel request | No | Own, permitted state | Assigned active request | No ad hoc lifecycle override | No ad hoc lifecycle override |
| Edit request location/category while open | No | Own; re-evaluate invitations/version | No | No | No |
| Edit location after acceptance | No | No silent update; controlled reconfirmation or cancel/new request | No | No | No |
| Create/edit blog draft, bookmark/report | No | Own | Own | Own; cannot self-approve | Own; cannot self-approve |
| Read private blog draft | No | Own | Own | Assigned review | Scoped content administration |
| Approve/reject/publish blog revision | No | No | No | Yes, excluding own submission | Yes if explicitly granted review capability, excluding own submission |
| Prepare SOP/checklist revision | No | Only separately granted editor | Only separately granted editor | Only separately granted editor | Only separately granted editor |
| Approve clinical revision | No | Qualified reviewer capability only | Qualified reviewer capability only | Qualified reviewer capability only | Qualified reviewer capability only |
| Review responder training evidence | No | Own submission status | Own submission status | Only separately granted verifier | Authorized verifier; no self-approval |
| Grant/revoke privileged roles | No | No | No | No | Controlled, audited operation |

## Exact-location and media authorization

Public profiles, invitations, notifications, search results and Realtime events never carry precise requester coordinates, exact addresses, raw transcripts, requester credentials or signed private-audio URLs. Coarse area/distance buckets must not permit easy reconstruction through unlimited queries; apply query limits and stable bucketing.

Acceptance first commits the assignee; only a subsequent authorized detail read reveals necessary location/description. Being notified or racing to accept does not grant detail access. Losing responders receive a conflict and retain no detail permission. Terminal states revoke assignee location/audio access immediately at the application authorization layer. Existing issued audio URLs may remain usable until their short expiry; document that residual window and do not claim instantaneous revocation of bearer URLs or copied information.

For abuse investigations, default moderator data is a minimized report-linked projection. Any exceptional private access must have a named purpose, scoped capability, audit event and expiry, with no bulk export. An exceptional access process is unresolved and must not be implemented as unrestricted admin SELECT.

## Enforcement boundaries

1. Verify the session on the server, derive actor ID, and resolve current grants and suspensions.
2. Authorize the specific resource and purpose before returning details or calling Storage.
3. Enforce RLS/privileges and database constraints in addition to route checks. Restrict privileged RPC execution and prevent ownership/capability updates by ordinary users.
4. Recheck eligibility, creator exclusion, current owner, source state, request version and deadline inside atomic acceptance/transition operations.
5. Protect private Realtime membership, emit only minimal invalidation/status events and reauthorize snapshot reads on reconnect.
6. Apply distributed quotas to public and authenticated routes; an administrator's UI is not an unrestricted data API.

Negative tests must attempt direct API/database writes, forged actor/role metadata, stale/revoked sessions, self-acceptance, expired training, unrelated-user reads, lost acceptance races, private channel joins and signed-media issuance without access.

## Legacy compatibility and unresolved choices

Preserve existing provider login and legacy requester credentials while defining a staged migration. A legacy `provider` grant is not automatic community responder approval. A stored request ID is not proof of ownership. Existing credentials authorize only their documented legacy operations; the new account-backed creation path must not continue anonymous privileged writes by accident.

Before implementation, decide the provider-to-responder review process, legacy ownership proof/credential sunset, training standards and allowed help categories, sensitive-access escalation, administrator bootstrap, account recovery and minimum user age. Decisions must be reconciled with the proposal and launch jurisdiction.
