# RLS and access-control matrix

Status: target policy design, not installed grants/policies. Table names match the [dictionary](database-design.md) and [ERD](database-erd.md).

## 1. Direct database boundary versus effective permission

**All 41 application base tables:** enable RLS and revoke direct SELECT/INSERT/UPDATE/DELETE from `anon` and `authenticated`; do not add permissive base-table policies in the initial target. Default-deny RLS plus table/column privilege denial protects direct PostgREST/database attempts. Public/own data is served through narrowly scoped Next.js routes and database functions returning allowlisted DTOs. This consistently extends the existing ownership migration's server-only table pattern rather than silently switching to unrestricted browser access.

The matrix below records **effective S / I / U / D through authorized application/database contracts**, not raw browser table grants. A public-read cell never grants SELECT * on a source table. A denied standalone insert may still occur as a protected side effect of a permitted parent transaction (for example an event, citation or moderation-action insert).

Route identity is derived from verified Supabase Auth; restricted DB functions independently check current profile/grants, object ownership, purpose and state using that server-derived principal. All privileged public-schema RPC entry points explicitly revoke default PUBLIC/anon/authenticated EXECUTE and grant only the intended server role. Never accept an unverified actor ID from a client request.

**Important limitation:** service-role/secret access bypasses RLS. Default-deny RLS does not protect against a compromised server secret or an arbitrary server SELECT *. Domain functions/read projections and server-key isolation are essential; service-role use is not itself an authorization decision. Function owners must have only needed privileges, a fixed empty/qualified search_path, no dynamic SQL from callers and no accidental public EXECUTE. [Supabase RLS guidance](https://supabase.com/docs/guides/database/postgres/row-level-security).

No broad direct view is proposed. If later introducing browser-readable views, explicitly review both column projection and security-invoker/underlying grants; a default owner-executed view must not bypass the target controls. That would be a separate reviewed design change.

## 2. Matrix notation and shared predicates

- Every cell has exactly **SELECT / INSERT / UPDATE / DELETE** entries; `-` is deny.
- `own` means active verified identity owns the row; parent-owned resources inherit that check. It never permits editing role/state/reviewer/owner columns.
- `creator` means recorded requester identity, or the narrowly validated legacy requester credential on a legacy route only.
- `active-assignee` means the current assigned eligible responder, for accepted/clarification/on-the-way states, before access expiry. Terminal state revokes precise/detail access regardless of cleanup delay.
- `invited-own`/`invitation` means current intended eligible recipient, valid invitation/generation/deadline, **coarse summary only**. It does not include health text, exact location, credential or signed audio URL.
- `published` is a safe projection of the current permitted nonwithdrawn revision. SOP/checklist/contact publication also checks source rights and review expiry. Blog publication additionally requires active parent visibility and its current approved-version pointer.
- Source rights are operation-specific through `data_sources.allowed_uses`: retrieval/quoting/embedding/caching/full-file redistribution are separate permissions. Erased chunk content is never returned, even if old citation metadata remains.
- `public-count` is an aggregate, never reaction identities. `public-safe` excludes internal quota keys/settings and personal data.
- `*-min`, `report-min`, `ops-min`, `own-receipt` are minimized DTOs; no full health text, exact coordinates, private media paths, verification evidence or tokens.
- `moderate` requires current moderator scope, assigned queue item where applicable, independent review and a recorded reason. It never grants role assignment or clinical approval.
- `editor`/`knowledge`/`clinical-decision`/`verifier`/`curator` require the additional capabilities described below, not role-name inference.
- `own-upload` grants only a bounded purpose-bound upload intent after parent authorization. `request-removal` enqueues authorized removal rather than arbitrary object deletion.
- `index-job`, `retire-job` and worker operations are server-service actions, not authority given to the user initiating a request.

All authenticated roles retain ordinary requester/contributor rights. Roles can coexist; effective permissions are their union subject to all state/privacy restrictions. Additional editor/reviewer/verifier/curator capabilities are an explicit overlay for any authenticated role, not automatic moderator/admin powers. No role can self-grant that overlay.

## 3. Per-table effective operations

| Table | Public visitor | Authenticated requester | Community responder | Verified responder | Contributor | Moderator | Administrator |
| --- | --- | --- | --- | --- | --- | --- | --- |
| profiles | - / - / - / - | own / - / own-fields / - | own / - / own-fields / - | own / - / own-fields / - | own / - / own-fields / - | assigned-profile-min / - / - / - | admin-profile-min / - / account-control / - |
| user_role_grants | - / - / - / - | own / - / - / - | own / - / - / - | own / - / - / - | own / - / - / - | own / - / - / - | admin-grants / grant / revoke / - |
| incident_categories | public / - / - / - | public / - / - / - | public / - / - / - | public / - / - / - | public / - / - / - | public / - / - / - | public / configure / configure / - |
| responder_profiles | - / - / - / - | own / apply / own-application / - | own / apply / own-application / - | own / apply / own-application / - | own / apply / own-application / - | verifier / - / verifier-decision / - | verifier / - / verifier-decision / - |
| responder_verifications | - / - / - / - | own / own-evidence / - / - | own / own-evidence / - / - | own / own-evidence / - / - | own / own-evidence / - / - | verifier / - / verifier-decision / - | verifier / - / verifier-decision / - |
| responder_availability | - / - / - / - | - / - / - / - | own / own / own / - | own / own / own / - | - / - / - / - | - / - / - / - | ops-min / - / disable / - |
| responder_locations | - / - / - / - | - / - / - / - | own / own / own / own | own / own / own / own | - / - / - / - | - / - / - / - | - / - / - / - |
| data_sources | public-citation / - / - / - | public-citation / - / - / - | public-citation / - / - / - | public-citation / - / - / - | public-citation / - / - / - | source-editor / source-editor / source-review / - | source-editor / source-editor / source-review / - |
| embedding_models | - / - / - / - | - / - / - / - | - / - / - / - | - / - / - / - | - / - / - / - | - / - / - / - | ops-min / register / activate-retire / - |
| sop_documents | published / - / - / - | published / - / - / - | published / - / - / - | published / - / - / - | published / - / - / - | knowledge / editor / clinical-decision / - | knowledge / editor / clinical-decision / - |
| sop_chunks | published-section / - / - / - | published-section / - / - / - | published-section / - / - / - | published-section / - / - / - | published-section / - / - / - | knowledge / index-job / - / - | knowledge / index-job / - / - |
| sop_chunk_embeddings | - / - / - / - | - / - / - / - | - / - / - / - | - / - / - / - | - / - / - / - | - / - / - / - | ops-min / index-job / index-job / retire-job |
| chat_sessions | - / - / - / - | own / save-own / own / own | own / save-own / own / own | own / save-own / own / own | own / save-own / own / own | own / save-own / own / own | own / save-own / own / own |
| chat_messages | - / - / - / - | own / append-own / - / own-session-delete | own / append-own / - / own-session-delete | own / append-own / - / own-session-delete | own / append-own / - / own-session-delete | own / append-own / - / own-session-delete | own / append-own / - / own-session-delete |
| chat_message_citations | - / - / - / - | own / - / - / own-session-delete | own / - / - / own-session-delete | own / - / - / own-session-delete | own / - / - / own-session-delete | own / - / - / own-session-delete | own / - / - / own-session-delete |
| requests | - / - / - / - | own-min / create-own / own-cancel-edit / - | own-or-invitation / create-own / accept-assigned / - | own-or-invitation / create-own / accept-assigned / - | own-min / create-own / own-cancel-edit / - | report-min / create-own / own-cancel-edit / - | ops-min / create-own / own-cancel-edit / - |
| request_private_details | - / - / - / - | creator / own-request / own-open / - | creator-or-active-assignee / own-request / own-open / - | creator-or-active-assignee / own-request / own-open / - | creator / own-request / own-open / - | creator / own-request / own-open / - | creator / own-request / own-open / - |
| help_request_locations | - / - / - / - | creator / own-request / own-open / revoke-consent | creator-or-active-assignee / own-request / own-open / revoke-consent | creator-or-active-assignee / own-request / own-open / revoke-consent | creator / own-request / own-open / revoke-consent | creator / own-request / own-open / revoke-consent | creator / own-request / own-open / revoke-consent |
| help_request_events | - / - / - / - | own-min / - / - / - | own-or-assigned-min / - / - / - | own-or-assigned-min / - / - / - | own-min / - / - / - | report-min / - / - / - | ops-min / - / - / - |
| request_dispatch_waves | - / - / - / - | own-summary / - / - / - | own-summary / - / - / - | own-summary / - / - / - | own-summary / - / - / - | - / - / - / - | ops-min / - / - / - |
| responder_dispatches | - / - / - / - | - / - / - / - | invited-own / - / accept-or-decline / - | invited-own / - / accept-or-decline / - | - / - / - / - | - / - / - / - | delivery-min / - / - / - |
| hospitals | published-facility / - / - / - | published-facility / - / - / - | published-facility / - / - / - | published-facility / - / - / - | published-facility / - / - / - | curator / curator-import / curator-review / - | curator / curator-import / curator-review / - |
| safety_checklists | published / - / - / - | published / - / - / - | published / - / - / - | published / - / - / - | published / - / - / - | knowledge / editor / editor / - | knowledge / editor / editor / - |
| safety_checklist_versions | published / - / - / - | published / - / - / - | published / - / - / - | published / - / - / - | published / - / - / - | knowledge / editor / clinical-decision / - | knowledge / editor / clinical-decision / - |
| safety_checklist_items | published / - / - / - | published / - / - / - | published / - / - / - | published / - / - / - | published / - / - / - | knowledge / editor / editor / - | knowledge / editor / editor / - |
| blog_posts | published / - / - / - | published / own / own-draft-metadata / archive-own | published / own / own-draft-metadata / archive-own | published / own / own-draft-metadata / archive-own | published-or-own / own / own-draft-metadata / archive-own | review / own / moderate / archive-own | review / own / moderate / archive-own |
| blog_post_versions | published / - / - / - | published / own-draft / own-draft / discard-own-draft | published / own-draft / own-draft / discard-own-draft | published / own-draft / own-draft / discard-own-draft | published-or-own / own-draft / own-draft / discard-own-draft | review / own-draft / moderate / discard-own-draft | review / own-draft / moderate / discard-own-draft |
| blog_reports | - / - / - / - | own-receipt / own-report / - / - | own-receipt / own-report / - / - | own-receipt / own-report / - / - | own-receipt / own-report / - / - | assigned-report / own-report / moderate / - | report-min / own-report / moderate / - |
| blog_bookmarks | - / - / - / - | own / own / - / own | own / own / - / own | own / own / - / own | own / own / - / own | own / own / - / own | own / own / - / own |
| blog_reactions | public-count / - / - / - | own / own / - / own | own / own / - / own | own / own / - / own | own / own / - / own | own / own / - / own | own / own / - / own |
| moderation_actions | - / - / - / - | - / - / - / - | - / - / - / - | - / - / - / - | - / - / - / - | assigned-actions / - / - / - | audit-min / - / - / - |
| media_assets | public-approved-linked / - / - / - | linked-only / own-upload / - / request-removal | linked-only / own-upload / - / request-removal | linked-only / own-upload / - / request-removal | linked-only / own-upload / - / request-removal | linked-review-only / own-upload / - / request-removal | linked-review-only / own-upload / - / request-removal |
| jurisdictions | public / - / - / - | public / - / - / - | public / - / - / - | public / - / - / - | public / - / - / - | public / - / - / - | public / configure / configure / - |
| emergency_contacts | published / - / - / - | published / - / - / - | published / - / - / - | published / - / - / - | published / - / - / - | published / - / - / - | contact-review / configure / contact-review / - |
| policy_versions | public-safe / - / - / - | public-safe / - / - / - | public-safe / - / - / - | public-safe / - / - / - | public-safe / - / - / - | policy-min / - / - / - | policy-min / propose / approve-retire / - |
| rate_limit_buckets | - / - / - / - | - / - / - / - | - / - / - / - | - / - / - / - | - / - / - / - | - / - / - / - | quota-min / - / - / - |
| operation_idempotency | - / - / - / - | own-receipt / - / - / - | own-receipt / - / - / - | own-receipt / - / - / - | own-receipt / - / - / - | own-receipt / - / - / - | own-receipt / - / - / - |
| outbox_jobs | - / - / - / - | - / - / - / - | - / - / - / - | - / - / - / - | - / - / - / - | - / - / - / - | job-min / - / retry-dead-letter / - |
| notification_subscriptions | - / - / - / - | own-min / own / own / own | own-min / own / own / own | own-min / own / own / own | own-min / own / own / own | own-min / own / own / own | own-min / own / own / own |
| abuse_reports | - / - / - / - | own-receipt / own-report / - / - | own-receipt / own-report / - / - | own-receipt / own-report / - / - | own-receipt / own-report / - / - | assigned-report / own-report / moderate / - | report-min / own-report / moderate / - |
| audit_events | - / - / - / - | - / - / - / - | - / - / - / - | - / - / - / - | - / - / - / - | assigned-audit-min / - / - / - | audit-min / - / - / - |

### Explicit capability overlays

| Capability | Additional scope/operations | Mandatory conditions |
| --- | --- | --- |
| knowledge_editor | Read assigned/draft source/SOP/checklist content; create drafts/chunks/items; edit own unsubmitted drafts | Cannot set approved/published/rights-attested state; published content immutable; no clinical claim from role alone |
| clinical_reviewer | Read assigned SOP/checklist revisions and needed source evidence; invoke approve/reject/withdraw decision | Qualified unexpired grant; reviewer != creator; genuine source/review facts, no fabricated approval; DB appends moderation action |
| responder_verifier | Read assigned responder applications/verification evidence; invoke decision | Reviewer != responder; actual evidence/capability/validity dates; no routine requester location/audio access |
| hospital_curator | Import permitted sourced facility facts and review specific fields | Source licence, provenance and per-field verification evidence; no inferred live capacity |
| administrator | Grant/revoke additional capabilities; configure approved operational/contact/rights decisions | Audited, no self-verification; source rights/contact verification documented; no routine private request/audio/location read |
| scoped investigator | Not enabled by this design | Exceptional-access workflow/approval/expiry unresolved. No row in this matrix implies a break-glass permission |

`public-approved-linked` media means only the safe derivative of a current approved blog cover or redistributable published SOP source. It never covers request audio, responder evidence, quarantined uploads or unconsented profile media. A media DTO does not reveal raw manifest rows or list a bucket.

Ordinary authenticated creation of profiles is performed by a protected account-bootstrap operation, not an open INSERT profile permission. Creation must not synthesize clinical/responder grants. A responder's own location/availability writes also require current approval and consent even where the cell says own.

## 4. Critical enforcement cases

### Requests, transcripts and exact location

- The canonical aggregate is private; expose creator status/detail, an eligible invitation projection, or active-assignee detail. Do not reuse the old provider-wide dashboard query for community rows.
- `request_private_details` and legacy `requests.transcript/audio_url` are always excluded from invitation and admin operational projections.
- Only a committed assignee and the creator can read precise request location within the permitted period. A moderator/admin role does not satisfy this predicate; acting as a genuine creator is a separate permission.
- Signed audio issuance checks the same resource access plus ready scan/manifest state, purpose and expiry. The short URL remains a bearer capability until expiry; disclose the residual window.
- Requester cancellation/open edits are constrained functions. They cannot set assignee, acceptance, on-the-way or completion timestamps. An assigned responder cannot act on someone else's request or cancel an unassigned OPEN case.
- Legacy requester-token routes remain an explicitly scoped compatibility exception to the target public-visitor denial. Token validation is server-only, legacy rows only; no new anonymous community-write permission is introduced.

### Content and anonymous display

- Public SOP/chunk/checklist reads require actual approved publication/current review; contributors cannot invent reviewers.
- Public blogs expose only the current approved revision of an active post. Flagged/archived parents are hidden; editing creates a new pending revision rather than mutating public content.
- Anonymous display hides author identity from public DTOs, not from the internal post-author link and authorized moderation. Account identifiers and reporter identities never leak through joins, search or Realtime.
- Reports/bookmarks/reactions are own-scoped; public reaction totals reveal no user list. Reports do not automatically publish or expose a draft.
- Moderation/clinical decisions append events inside the same function transaction. Neither role can independently fabricate an audit or review row.

### Role escalation and eligibility

- User profile fields exclude privilege/status columns from own-edit operations. Role grant, responder approval and verification decision functions validate current grantor capability and reject self-approval.
- Verified/trained response requires an active training verification for the required category and current responder approval/availability; an app_metadata label alone is insufficient.
- Recheck eligibility inside atomic acceptance, not only during candidate discovery. Revocation/capacity changes use the same serialization convention as acceptance.
- Current service-only legacy RPC must reject or route new community records through stricter checks; no downgrade route may bypass invitation/eligibility rules.

## 5. Managed Supabase resource decisions

These are managed schemas, not new application tables; their actual hosted definitions are unknown. Do not recreate them.

| Managed table | Public visitor | Requester | Community responder | Verified responder | Contributor | Moderator | Administrator |
| --- | --- | --- | --- | --- | --- | --- | --- |
| auth.users | - / - / - / - | - / - / - / - | - / - / - / - | - / - / - / - | - / - / - / - | - / - / - / - | - / - / - / - |
| storage.buckets | - / - / - / - | - / - / - / - | - / - / - / - | - / - / - / - | - / - / - / - | - / - / - / - | - / - / - / - |
| storage.objects | - / - / - / - | - / - / - / - | - / - / - / - | - / - / - / - | - / - / - / - | - / - / - / - | - / - / - / - |
| realtime.messages | - / - / - / - | own-channel / - / - / - | own-channel / - / - / - | own-channel / - / - / - | own-channel / - / - / - | assigned-channel / - / - / - | ops-channel / - / - / - |

Authentication/account management uses supported Supabase Auth APIs, not direct application CRUD on auth.users. Storage uses authorized server calls and narrowly scoped signed URLs/upload grants, not raw storage.objects DML. Short-lived signed upload/download capabilities are an intentional exception to raw SQL denial, still bound to a validated parent/purpose/size/type.

Realtime `SELECT` denotes private channel authorization, not unrestricted stored-message history. Clients cannot publish authoritative lifecycle transitions. Only intended active members receive minimal ID/status/version events; no sensitive data is broadcast. Reconnect re-fetches scoped state, and authorization changes revoke/rotate membership. Server-only background jobs are separate operational principals, never end-user roles.

## 6. Function-only operations and privilege tests

Keep create/confirm/discard/accept/transition/expire/dispatch, scoped sensitive reads, signed-media issuance, clinical publication, moderation, grants/verification, quotas, outbox and retention behind the [restricted contracts](database-design.md#4-function-and-transaction-contracts). Bind request IDs and parameters, reject unsupported states and enforce current grants. The service key must not become a generic database proxy.

Required later tests:

1. For every table, anon/authenticated raw SELECT/INSERT/UPDATE/DELETE and default PUBLIC RPC execution are denied; no forgotten permissive policies, views or column grants.
2. For each positive matrix cell, test the permitted projection/action and a cross-user/state/expired-role negative case.
3. Test actual service-backed routes, not only policy simulation: service-role bypass means a correct raw RLS test can coexist with an unsafe API.
4. Race accepts, cancel/complete/expiry and responder capacity/revocation over independent real Supabase transactions; verify canonical ownership, event and outbox consistency.
5. Attempt private-location/media reads as a notified loser, unrelated responder, moderator and admin, before/after acceptance and terminal/access expiry.
6. Ensure source/blog withdrawal removes public search/retrieval and prevents signed source/cover issuance; verify anonymous publication does not reveal internal author IDs.
7. Verify quota-store failure blocks expensive/writing actions while reviewed emergency instructions remain available.
8. Test cleanup delays, existing signed-URL residual lifetime and Realtime reconnect/version gaps without sensitive payloads.

## 7. Decision status

**Confirmed:** existing ownership migration uses server-only requests and RPC privileges; older provider policies and service-backed broad reads conflict with target privacy. **Proposed:** consistent raw-table default denial plus function/DTO effective permissions and capability overlays. **Unresolved:** actual hosted grants/Storage/Realtime configuration and exceptional investigative access. **Owner approval:** legacy compatibility sunset, clinical/verification authority, anonymous display, account erasure and optional transport. None is implemented by this matrix.

