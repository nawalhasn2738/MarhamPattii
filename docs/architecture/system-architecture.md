# System architecture

Status: proposed modular monolith; no implementation, deployment or schema change is made by this document. Read [requirements](product-requirements.md) for baseline limitations and release gates.

## Runtime boundaries

```mermaid
flowchart TB
  subgraph Browser[Browser - untrusted presentation]
    UI[Urdu / English screens and RTL]
    Audio[Microphone and audio playback]
    Geo[Consented location or manual area]
    Session[Supabase user session]
    Status[Private status subscription]
  end
  subgraph Next[Next.js App Router - modular monolith]
    API[Route handlers and input limits]
    Gate[Identity, permissions, quotas and object access]
    Chat[Chat orchestration and pre-generation safety rules]
    Search[Approved SOP retrieval and citation validation]
    Speech[STT and TTS adapters]
    Help[Request lifecycle and geographic eligibility]
    Content[Safety checklists, blogs and moderation]
    Jobs[Authenticated scheduled jobs and outbox delivery]
    Adapters[Provider adapters with deadlines]
  end
  subgraph Supabase[Supabase - managed persistence and identity]
    Auth[Auth]
    DB[Postgres with scoped RLS and atomic functions]
    Vector[pgvector SOP chunks - proposed]
    GIS[PostGIS private locations - proposed]
    Storage[Private Storage]
    RT[Authorized Realtime status events - proposed]
  end
  subgraph External[External integrations - conditional selections]
    LLM[Groq response generation]
    Emb[Multilingual embedding provider]
    Voice[Urdu / English STT and TTS]
    Maps[Facility data, map tiles and directions]
    Notify[Push or other approved notification transport]
    Scheduler[Managed scheduler]
  end
  UI --> API
  Audio --> API
  Geo --> API
  Session --> Auth
  API --> Gate
  Gate --> Auth
  Gate --> Chat
  Gate --> Help
  Gate --> Content
  Gate --> Speech
  Chat --> Search
  Chat --> Adapters
  Search --> Vector
  Search --> DB
  Search --> Adapters
  Speech --> Adapters
  Adapters --> LLM
  Adapters --> Emb
  Adapters --> Voice
  Help --> DB
  Help --> GIS
  Help --> Maps
  Content --> DB
  Speech --> Storage
  Help --> Storage
  Scheduler --> Jobs
  Jobs --> DB
  Jobs --> Notify
  Jobs --> Adapters
  DB --> RT
  RT --> Status
  Status --> UI
```

Emergency instructions also have a bundled, reviewed text path that does not depend on generation, retrieval, notification or maps. The user initiates any phone call through the device; this is not an emergency-service API integration.

## Layers and ownership

| Layer | Responsibilities | Prohibited responsibilities |
| --- | --- | --- |
| Presentation | Accessible text/voice/location consent, loading/error states, citations and status views | Assigning roles, selecting eligible responders, persisting authoritative lifecycle state |
| API/service | Typed input/output, authenticated principal, idempotency, quotas, error mapping and orchestration | Accepting actor IDs or roles supplied by clients as authority |
| Authentication/authorization | Supabase identity verification, current role/capability, suspension, ownership, clinical-review and location policies | Treating frontend role selectors or user-editable metadata as permission grants |
| AI orchestration | Pre-generation red flags, retrieval sufficiency checks, constrained generation, grounding/citation checks and safe fallback | Diagnosis/prescribing, writing requests without explicit confirmation, executing model-suggested tools |
| SOP retrieval/embedding | Approved revision filtering, multilingual query embedding, lexical/vector ranking, versioned citations and indexing | Retrieving drafts/blogs or treating embedding similarity as clinical certainty |
| Geography/request management | Consented private location, eligibility, nearest-first waves, state machine and transaction-safe ownership | Publishing exact coordinates through lists/events/invitations |
| Content/moderation | Checklist versions, blog revisions, review decisions, reports, audit metadata | Publishing unreviewed revisions or assuming every moderator is a clinical reviewer |
| Persistence | Constraints, RLS, atomic state changes, durable outbox and deadlines, privacy deletion | Client-wide unrestricted healthcare-table access |
| Integrations | Provider-specific protocols, deadlines, credentials, minimal payloads and normalized failures | Returning provider exceptions/tokens to clients or silently substituting sample data |

## Proposed code organization

Keep `frontend/src/app` for routes/pages and preserve existing components and contexts. Introduce server domain modules under `frontend/src/lib/server/` only when implementing the relevant feature: identity, safety/chat, knowledge, speech, help, responders, geography, hospitals, checklists and content. These are planned boundaries, not folders created by this task.

Route handlers should be thin: parse/limit input, verify identity or public quota, call a domain service and serialize an allowlisted DTO. Domain services depend on explicit adapters, not page components. Shared browser-safe contracts must not import server credentials or clinical publishing logic. Existing `api.ts` is the client boundary to evolve; remove/repair obsolete contracts only in a separately authorized implementation.

No separate Python HTTP backend is required. Existing Python scripts may remain offline evaluation tools. Reconsider a separate inference worker only if measured requirements demand local GPU execution or jobs that cannot fit the chosen managed runtime; that would need an explicit architecture decision.

## Conceptual persistence boundaries

Names below are domain concepts, not an executed schema proposal.

- Identity: profiles, controlled role grants, responder capabilities, training/verification evidence and suspension state.
- Knowledge: sources, SOP revisions/translations, approvals, sections/chunks, embedding model/version and publication/expiry metadata.
- Help: requests, private request location, assignments, transition events, coarse invitations, delivery receipts, outbox and dispatch deadlines.
- Responder presence: availability, capability, consented location and freshness. Keep coordinates out of publicly readable profiles.
- Facilities: external/curated identifiers, source and verification timestamps, coordinates and confirmed attributes.
- Checklists: task taxonomy, approved checklist revisions and rule-based clarification fields.
- Content: blog revisions, moderation decisions, public search projection, bookmarks, reports and minimal audit records.
- Operations: rate-limit counters, job leases, retry state, retention deadlines and deletion outcomes.

Reuse `requests` where compatible. Add versioned extensions instead of dropping/replacing it. Exact location and raw health/audio data should be separated from invitation/list projections so a future column cannot accidentally widen public access. Base schema, actual hosted RLS and legacy rows must be inspected before any migration is authored.

## Server request and privacy contract

1. Verify Supabase session for authenticated operations. Public chat/content uses a restricted public identity and persistent abuse controls.
2. Derive the actor on the server, validate body/size/locale and enforce permissions before external calls.
3. Use user-scoped database access and RLS where practical. Keep privileged operations narrowly encapsulated; service-role bypass requires explicit object authorization.
4. Atomic lifecycle functions receive only a server-verified actor. Recheck current eligibility, ownership, state and version inside the transaction. Raw service RPCs are not executable by public/authenticated clients.
5. Return explicit projections: public content, coarse invitation, creator detail or assigned-responder detail. Never serialize a complete private row by default.
6. Reauthorize audio/location reads independently of prior page/channel access. Signed audio URLs are short-lived and issued on demand; do not pre-sign every dashboard row.

Retain the current `{success, request}` / `{success:false, error, code}` conventions where applicable. Proposed standardized error semantics are 400 invalid input, 401 missing/expired identity, 403 forbidden capability, 404 inaccessible/missing object, 409 stale/duplicate transition, 413 oversized media, 429 quota, 502 provider failure, 503 unavailable dependency and 504 deadline. Use consistent non-enumerating reads and never include raw upstream bodies. The exact API additions belong to later implementation tasks.

## State and compatibility

The existing persisted lifecycle is `pending_confirmation -> pending -> accepted -> clarification_requested/completed`, with cancellation for active states. `pending` remains the storage meaning of OPEN; do not rename existing values as an incidental UI change.

Target extension: `accepted -> on_the_way -> completed`; allow completion from accepted/clarification when appropriate. Add an explicit open-request expiry and append-only transition metadata. Creators control cancellation, not responder progress. Terminal states cannot reopen; a renewed request requires explicit new submission. See [workflow state rules](user-workflows.md#request-state-rules).

Existing `provider` users are not automatically community responders. Introduce a reviewed mapping/eligibility process. Anonymous requester credentials remain a limited legacy bridge: retain their existing scoped behavior during migration, never expose them, and never attach a legacy request to an account solely because its ID is known. Decide an ownership-proof and expiry/sunset process before changing access.

## Durable background work

Request creation/transition and its outbox entry commit together. Scheduled invocations claim jobs with leases, validate current request version and send idempotent delivery attempts. Repeated invocations cannot create repeated invitations. Persist next-wave deadlines and stop conditions; no browser tab or serverless process timer is authoritative.

Use the same Next.js domain services for scheduled work. A selected managed scheduler calls an authenticated server endpoint. Dispatch and embedding/retention batches must fit measured runtime limits and be resumable. The exact scheduler and notification transport are unresolved, not running services.

Realtime is a status hint, not a durable dispatch queue or database authority. Private per-user/request channels carry minimal IDs, state/version and invalidation messages. Clients fetch an authorized snapshot after reconnect or a version gap. Never include exact location, tokens, raw audio URLs or full health text in events. Revoke/rotate channel membership when eligibility changes; sensitive HTTP reads still reauthorize every time. [Supabase authorization](https://supabase.com/docs/guides/realtime/authorization).

## Operational requirements

- Separate development/test/production credentials and explicit live-test project designation; never infer a safe test target from a URL alone.
- Enforce per-provider and overall request deadlines, bounded retries and idempotent writes. A generation retry cannot create a help request.
- Record correlation IDs, latency, source revision IDs, normalized errors and minimized decision metadata, not secret or clinical payloads.
- Keep reviewed emergency text available on dependency failure; no claim of full offline operation is made.
- Resolve runtime limits, backups, retention enforcement, geographic coverage and external-service budgets before release. None is validated merely by drawing this architecture.
