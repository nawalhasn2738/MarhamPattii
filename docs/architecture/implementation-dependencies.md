# Implementation dependencies

Status: implementation planning only. This document does not begin another mini-task, authorize migrations or claim that future modules work. See [requirements](product-requirements.md), [module responsibilities](module-responsibilities.md) and the [unresolved decision register](technical-decisions.md#unresolved-decision-register).

## Dependency map

```mermaid
flowchart TD
  Scope[Proposal reconciliation and launch decisions] --> Base[Actual schema and existing integration baseline]
  Base --> Identity[Profiles, identity and controlled capabilities]
  Base --> Privacy[Scoped reads, private media and retention]
  Base --> Quotas[Shared rate limiting and abuse controls]
  Scope --> Review[Qualified review and licensed content]
  Review --> Rules[Reviewed red flags and fallback text]
  Review --> SOP[Approved versioned SOP corpus]
  SOP --> Retrieval[Embedding and retrieval evaluation]
  Rules --> Chat[Grounded bilingual text chat]
  Retrieval --> Chat
  Quotas --> Chat
  Privacy --> Chat
  Chat --> Voice[Evaluated STT and approved-text TTS]
  Scope --> GeoChoice[Geographic coverage and provider decisions]
  Identity --> Responders[Responder approval and availability]
  Privacy --> Geo[Private PostGIS geography and consent]
  GeoChoice --> Geo
  Base --> Lifecycle[Verify ownership and atomic lifecycle]
  Identity --> Lifecycle
  Responders --> Match[Eligible nearest-first matching]
  Geo --> Match
  Lifecycle --> Dispatch[Durable dispatch waves and timeout expansion]
  Match --> Dispatch
  Quotas --> Dispatch
  Dispatch --> Delivery[Real notifications and private status events]
  GeoChoice --> Hospitals[Hospital data, maps and directions]
  Geo --> Hospitals
  Review --> Checklists[Approved task checklists and clarification rules]
  Rules --> Checklists
  Identity --> Moderation[Content review and reports]
  Quotas --> Moderation
  Moderation --> Blogs[Blogs, search and bookmarks]
  Identity --> Admin[Scoped administration and audit]
  Privacy --> Admin
  Voice --> Release[Cross-module real integration and browser release gates]
  Delivery --> Release
  Hospitals --> Release
  Checklists --> Release
  Blogs --> Release
  Admin --> Release
```

## Work packages and gates

| Package | Required predecessors | Completion evidence |
| --- | --- | --- |
| P0. Scope and baseline | Phase 0 audit; proposal access/test-project setup | Reconciled requirements; actual schema/policy/legacy-data inventory; known local changes preserved; isolated live test target verified |
| P1. Security foundations | P0 | Account/profile/capability tests, revocation, scoped request/audio reads, shared quotas, retention access/deletion behavior and denial through direct APIs/database |
| P2. Knowledge and safety | Product jurisdiction and qualified reviewer; source rights | Approved/versioned Urdu/English content, governed publication/withdrawal, reviewed red-flag/fallback rules and safety evaluation cases |
| P3. Grounded text chat | P1 + P2 + selected embedding/generation adapters | Retrieval/citation correctness, unsupported/outdated/conflicting-source fallback, prompt injection and emergency-first behavior, including dependency outages |
| P4. Bilingual speech | P1; approved response contract from P3; selected speech providers | Real Urdu/English/noise/code-switching tests, editable transcription, no sample substitution, exact approved-text playback and browser failures |
| P5. Community request extension | P1 + actual existing lifecycle verification | Real Supabase concurrent acceptance, creator/assignee enforcement, cancellation/completion/expiry and persistence; deliberate on-the-way extension; draft cleanup race resolved |
| P6. Geography and responder eligibility | P1 + launch/eligibility decisions | Private consented points, fresh-location/capability filtering, self-exclusion, nearest-first distance tests and no coordinate leakage |
| P7. Dispatch and status delivery | P5 + P6 + quotas + scheduler/transport choice | Atomic outbox, idempotent bounded waves, no-responder expansion/expiry, offline/retry behavior, scoped Realtime and reconnect snapshots |
| P8. Hospital finder | P6 geography primitive + provider/data decision | Real regional coverage and attribution, labeled sorting, permission denial/manual origin, empty/outage states and directions handoff |
| P9. Safety checklists | P2 review/publication rules | Complete approved AC-installation, ladder-use and household-drilling flows, clarification/unknown inputs and professional escalation |
| P10. Blogs and moderation | P1 + content workflow decision | Own drafts, versioned approval, published-only search, bookmarks/reports, self-approval denial and moderation audit |
| P11. Administration and release | P1; module-specific review controls; P3-P10 for full product release | Controlled grants/verification, privacy-safe operational views, end-to-end negative/browser tests, real-provider evidence, capacity/retention and rollback validation |

Package labels are dependency identifiers, not a replacement for the user's phase/mini-task naming. Foundation work should proceed in small reviewable tasks; a package is not complete merely because its API or UI exists.

## Critical paths

**Safety information:** source rights and qualified bilingual review -> approved corpus/rules -> evaluated retrieval -> grounded text responses -> validated bilingual speech -> clinical/safety release review. Embeddings or a chat UI cannot bypass content approval.

**Community assistance:** actual Supabase/schema baseline -> current identity and scoped access -> verified ownership transaction + eligible responders/private geography -> durable dispatch -> real delivery/reconnect tests. Nearest-first broadcasting cannot be completed by adding browser distance sorting or an unprotected Realtime subscription.

**Shared release path:** elimination of fixed-transcript substitution, broad provider detail access and unbounded costly API access precedes public traffic. Legacy data/credentials need a deliberate compatibility plan; no destructive reset or automatic account assignment.

## Parallelizable planning and implementation work

Once interface contracts and owners are agreed, these streams can proceed independently without sharing mutable module internals:

- Qualified SOP/checklist sourcing and bilingual review alongside identity/schema integration work.
- Consented STT/TTS evaluation alongside retrieval evaluation, using synthetic or approved/consented samples without production health records.
- Regional hospital/provider coverage assessment alongside private geographic-query design.
- Accessible bilingual UI prototypes using explicit states alongside backend services; prototypes must never be presented as live integration evidence.
- Blog revision/moderation development alongside community dispatch after shared identity, authorization and abuse-report contracts stabilize.
- Job/retention observability design alongside domain workflows, with deletion and authorization behavior tested before deployment.

This is a dependency analysis, not an instruction to spawn agents or modify several modules now. Public release still requires all relevant gates; parallel work cannot substitute mocked transport or unsafe content for a finished dependency.

## Existing-code reuse and compatibility order

1. Preserve local ownership migrations/tests and existing working code; inspect the real hosted baseline without applying anything to production.
2. Keep Next.js routes, reusable UI/audio controls, Supabase SDKs and server identity checks. Introduce typed domain services around them, not a replacement application.
3. Repair scoped access, quotas, sample fallback and draft cleanup in explicit implementation tasks with meaningful negative/regression tests.
4. Introduce new state/identity fields additively, with a mapping for legacy `provider` users and proof-based creator migration. Keep `pending` as the persisted OPEN value unless a separate migration is approved.
5. Add source governance and provider adapters. Replace Balti-specific product assumptions incrementally; keep evaluation scripts isolated rather than wiring a new Python server.
6. Extend geographic dispatch, content and administration through their own tested modules. Do not mix unrelated fixes into a feature change.

## Evidence standard and next action

Every implementation report must separate static/type checks, isolated tests, embedded PostgreSQL, hosted Supabase, real external provider calls and browser workflows. Include successful, invalid, unauthorized, empty, duplicate, failure, concurrency, reconnect and retention cases as applicable. Tests that merely render a component are not functional completion evidence.

**Architecture mini-task completion:** seven linked documents, required module/role/workflow coverage, explicit unresolved decisions, valid local links and preservation of all pre-existing files. Full proposal reconciliation and external verification remain open; they do not become verified through this plan.

**Next proposed mini-task, only when explicitly requested:** resolve proposal/test-project access and inspect the actual database/security baseline; then select one bounded foundational implementation task with acceptance criteria. Do not automatically begin implementation, change dependencies, edit environments, apply migrations, commit or push.
