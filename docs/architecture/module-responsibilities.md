# Module responsibilities

Status: target boundaries derived from the audit and supplied requirements. No module described as new is implemented by this document. Shared safety/privacy rules are in [product requirements](product-requirements.md); authorization is in [roles and permissions](roles-and-permissions.md).

## 1. Authentication and user management

- **Purpose:** establish identity and scoped permissions independently of UI navigation.
- **Responsibilities:** registration, login/recovery/logout, profile ownership, current role/capability lookup, consent and suspension checks; support legacy requester ownership transition with explicit proof.
- **Inputs/outputs:** verified session and profile edits -> authenticated principal, own-profile DTO and permission decision. Never return server credentials or private verification evidence.
- **Dependencies:** Supabase Auth, profiles/role persistence, abuse limits and audit metadata.
- **Roles:** public visitor for entry/recovery; all authenticated roles for own profile; administrator for controlled grants.
- **Reuse:** `supabaseBrowser.ts`, `server/providerAuth.ts`, `RoleGuard.tsx` and `/api/auth/provider`; retain actual server verification.
- **New work:** account registration/recovery UX, profiles, capability model, role administration, suspension/revocation and scoped requester identity. A client role guard remains a usability feature, not the security boundary.

## 2. First-aid chatbot

- **Purpose:** provide bounded, source-grounded first-aid information in Urdu/English.
- **Responsibilities:** language selection/detection, pre-generation red flags, context minimization, evidence sufficiency, constrained generation, citation/answer checks, escalation and reviewed fallback.
- **Inputs/outputs:** bounded question, locale and relevant recent context -> response mode (`grounded`, `emergency`, `clarify`, `fallback`), approved text, citation metadata and optional speech reference. Proposed contract, not an existing API.
- **Dependencies:** approved SOP retrieval, safety policy, language resources, LLM adapter, public/user quotas and optional speech.
- **Roles:** public visitors and authenticated users; qualified reviewers evaluate safety behavior.
- **Reuse:** Groq SDK invocation, deadline/error patterns, UI primitives, language copy and recording entry points.
- **New work:** conversational endpoint/UI, emergency engine, retrieval grounding, citation rendering, evaluation corpus and prompt-injection defenses. Existing intent extraction is not a chatbot.

## 3. SOP knowledge management

- **Purpose:** make approved and attributable knowledge the only first-aid retrieval source.
- **Responsibilities:** source acquisition/rights, structured sections, clinical review, versioned translations, expiry/withdrawal, chunking, embedding and indexed publication. Track each answer's source revision.
- **Inputs/outputs:** licensed source and reviewed revision -> publishable SOP/chunks/citation records; question embedding/locale -> currently approved evidence set.
- **Dependencies:** qualified review capability, Postgres/Storage, embedding adapter, pgvector and durable indexing jobs.
- **Roles:** authorized knowledge editors, qualified clinical reviewers, administrators for operations; public users read only published material.
- **Reuse:** Supabase persistence and private-storage patterns; no existing SOP corpus or retrieval module exists.
- **New work:** full knowledge lifecycle, provenance/licensing records, embedding version management, bilingual review and retrieval evaluation. Do not index blogs or arbitrary uploads as vetted SOPs.

## 4. Speech processing

- **Purpose:** convert real user speech into editable text and approved displayed text into optional speech.
- **Responsibilities:** input size/codec limits, supported locale, STT provider call, uncertainty/empty-audio handling, TTS selection, private ephemeral storage and deletion deadlines.
- **Inputs/outputs:** consented audio and locale -> transcript plus provider metadata/uncertainty; approved response ID/text and locale -> playable speech or explicit unavailable state.
- **Dependencies:** consent, quotas, provider adapters, private media access, retention jobs and chatbot safety decisions.
- **Roles:** public visitors with bounded usage and authenticated users; no audio access implied by responder/moderator status.
- **Reuse:** `useAudioRecorder.ts`, `audio.ts`, `AudioPlayer.tsx`, `RecorderContext.tsx` and HTTP transcription structure.
- **New work:** evaluate/configure Urdu/English STT/TTS, real-provider failure contracts, accessible text alternatives, speech tests and removal of sample fallback from real traffic. Keep Balti scripts isolated as legacy evaluation tools.

## 5. Community help requests

- **Purpose:** persist a request, assign exactly one eligible responder and track its lifecycle.
- **Responsibilities:** creator authorization, explicit publish confirmation, idempotency, atomic acceptance, on-the-way/resolution/cancellation, transition events, scoped detail access and dispatch stop conditions.
- **Inputs/outputs:** authenticated creator, description/category, private location and consent -> request ID/state; authorized action/current version -> persisted transition or clear conflict.
- **Dependencies:** identity, responder eligibility, private geography, atomic persistence, outbox delivery and safety escalation text.
- **Roles:** creator/requester and explicitly eligible responders; moderators see minimized report-linked records, not routine private details.
- **Reuse:** existing request routes, lifecycle SQL, draft confirmation, `requestStatus.ts`, client API and tracking screens; preserve existing `pending` storage meaning.
- **New work:** account-linked creator, private location separation, on-the-way/expiry extension, history, geographic invitations, real Supabase verification and repair of draft cleanup race. Preserve legacy access until a deliberate migration is approved.

## 6. Responder management

- **Purpose:** determine who may receive and accept a request, without equating membership with qualification.
- **Responsibilities:** opt-in application, role approval, capability/training evidence, verification expiry/revocation, availability, consented location freshness and eligibility policy.
- **Inputs/outputs:** application/evidence/availability update -> controlled responder profile; request/category/time -> eligible candidate IDs and coarse distance ranks.
- **Dependencies:** identity, moderator/admin verification workflow, private geographic records and abuse handling.
- **Roles:** community responders, verified/trained responders, authorized verifiers and administrators.
- **Reuse:** server-controlled role-check concept and assigned-responder ownership; do not automatically grant legacy providers the new role.
- **New work:** profiles, controlled capability checks, training expiry, evidence privacy and a review queue. Verification is evidence of approved training, not a licence to diagnose or prescribe.

## 7. Geographic discovery

- **Purpose:** provide consented, access-controlled proximity queries shared by help and hospitals.
- **Responsibilities:** coordinate/accuracy validation, manual-area alternative, freshness, bounded radius, nearest-first ranking, coarse result projections and raw-location deletion.
- **Inputs/outputs:** location/accuracy/purpose, radius and filters -> eligible ordered IDs, labeled approximate distance buckets or hospital distances; exact points only through an authorized detail path.
- **Dependencies:** PostGIS, consent, role/object policies, source metadata and retention enforcement.
- **Roles:** requester, eligible responder and hospital-search visitor, each within their own purpose.
- **Reuse:** existing server/persistence infrastructure only; no geolocation implementation exists.
- **New work:** geography storage/indexes/query functions and browser permission UX. This module does not own request transitions, clinical urgency or notification delivery.

## 8. Hospital finder

- **Purpose:** discover facilities and hand the user to a real directions service.
- **Responsibilities:** source-specific lookup/import, deduplication, facility provenance and verification date, distance sorting, details, attribution and user-confirmed direction links.
- **Inputs/outputs:** consented point or selected area and filters -> facility DTOs, distance semantics, supported details and directions URL.
- **Dependencies:** geographic discovery, selected facility/map provider, source terms and quotas.
- **Roles:** public visitors and authenticated users; authorized curators maintain sourced corrections.
- **Reuse:** UI cards, error states and server adapter patterns. The current facility-request button is not a hospital search.
- **New work:** dataset/provider validation, map/list UI, directions and coverage/failure tests. Never infer emergency capacity, live opening or bed availability from a name alone.

## 9. Pre-work safety assistant

- **Purpose:** return approved preventative checklists for supported household tasks.
- **Responsibilities:** task classification, structured clarifying questions, checklist version/locale, completion UI and professional-escalation rules. Initial task set: AC installation, ladder use and household drilling.
- **Inputs/outputs:** task description and reviewed clarification fields -> approved checklist revision with warnings, source and escalation decision.
- **Dependencies:** content approval/versioning, bilingual copy and safety policy; optional classifier adapter, never mandatory generation of procedure steps.
- **Roles:** public visitors/users; qualified checklist reviewers for publishing.
- **Reuse:** cards, confirmation UI patterns and language/RTL primitives.
- **New work:** approved content, task taxonomy, clarification rules and three complete workflows. Do not generate live electrical/refrigerant or other out-of-scope procedures from model knowledge.

## 10. Community blogs

- **Purpose:** let users share community content under publication controls.
- **Responsibilities:** own drafts/revisions, submissions, public published-only feed/search, bookmarks, report submission and contributor status views.
- **Inputs/outputs:** authenticated author's draft -> private revision/submission; search -> published projection; report -> private receipt and moderation queue item.
- **Dependencies:** identity, content persistence, sanitization, moderation decisions, quotas and reporting.
- **Roles:** public reader, authenticated reader/contributor and moderator.
- **Reuse:** general React UI, Supabase, validation/error patterns; no blog implementation exists.
- **New work:** complete content model, search, bookmarks, reports and revision-aware publishing. Publication is not clinical certification; blogs are never automatically RAG sources.

## 11. Moderation and administration

- **Purpose:** govern content, abuse, identity grants and platform configuration with traceable decisions.
- **Responsibilities:** blog/report queues, decision reasons/appeals, responder evidence review, suspension, controlled role grants, jurisdictional emergency-contact configuration and operational audit views.
- **Inputs/outputs:** scoped review task and authorized decision -> versioned state change, reason and minimal audit event; never a broad private-data export.
- **Dependencies:** capability model, module-specific state machines, clinical-review authorization where relevant and secure audit persistence.
- **Roles:** moderator and administrator; clinical approval additionally requires qualified-review permission. No self-approval of own clinical publication or verification grant.
- **Reuse:** provider dashboard layout and verified-server-access pattern, not its broad request-read query.
- **New work:** scoped moderation/admin APIs/UI, evidence privacy, access reviews and audited exceptional access. A moderator cannot assign administrators or routinely read requester location/audio.

## Cross-module contracts

- Identity owns grants; responder management owns eligibility; the help transaction rechecks both before assigning ownership.
- Geography calculates proximity; dispatch decides waves; notification transport reports delivery, never acceptance.
- Knowledge owns source approval; chatbot owns answer policy; speech speaks only the final approved response.
- Moderation changes publication through the content module's state machine, not ad hoc table updates.
- Retention and quotas are shared operations with purpose-specific policies. A failed cleanup job never extends authorization.
- Target tables, interfaces and folders must be introduced incrementally after actual schema inspection. This plan does not authorize migrations or application changes.
