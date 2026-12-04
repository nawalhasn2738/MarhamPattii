# Technical decisions

Status: architecture recommendations, not installed dependencies or verified integrations. Official capability documentation was checked on 2 December 2026; no provider was called with project credentials. Account, region, quota, accuracy, cost and deployment compatibility require separate validation. The proposal PDF remains unavailable; reconcile it before final product sign-off.

## D-01: Retain the Next.js modular monolith

**Decision:** keep the existing App Router, React/TypeScript UI, route handlers and Supabase architecture. Extract domain services behind those handlers incrementally; do not introduce a separate Python API.

**Reason:** current functionality already uses HTTP inference from Node, not a Python subprocess. Another backend adds deployment, authentication and failure boundaries without an established requirement. Python scripts remain offline evaluation tools. A separate inference worker requires evidence of GPU/local inference or processing that exceeds measured managed-runtime limits. No such justification has been established.

**Dependency impact:** none now. New libraries need a module-specific justification and compatibility/security review. Prefer existing SDKs and native browser/HTTP APIs; do not add an orchestration framework merely to call a model and retrieve chunks.

## D-02: Keep Supabase, inspect actual schema before changing it

**Decision:** preserve Auth, Postgres and private Storage; use additive, reviewed migrations only in a later task. Resolve base schema, legacy ownership, current grants/policies and test-project access first.

Use authenticated user-scoped access with RLS where practical, and narrowly scoped server-only privileged operations where necessary. Service-role access bypasses the intended user boundary unless domain authorization is explicit. Lifecycle functions must validate current identity/eligibility/state atomically and restrict execution. Legacy provider privileges are not automatic new responder eligibility.

**Trade-off:** staying in Postgres keeps relationships and transactions coherent. It requires careful RLS, projection design, migration ordering and integration tests; client-side guards alone are insufficient.

## D-03: Recommend pgvector for SOP retrieval, conditionally

Supabase documents pgvector storage and semantic/hybrid search in Postgres. This supports a single persistence platform rather than a separate vector database. Enabling/version-checking the extension and selecting an index are future implementation work, not existing configuration. [Vector columns](https://supabase.com/docs/guides/ai/vector-columns), [search overview](https://supabase.com/docs/guides/ai).

**Design:** store approved source/revision/locale metadata alongside chunks; filter publication, jurisdiction and expiry at retrieval and response time. Combine lexical retrieval with multilingual embeddings; evaluate whether a reranker materially improves evidence selection before adding it. Pin embedding provider/model, dimensions and chunking version together; rebuild a new index version before switching models. Do not compare incompatible vector spaces.

**Trade-offs:** convenient joins, access rules and backups versus index tuning, filter recall, embedding cost and operational maintenance. Similarity is not a calibrated clinical confidence score. Start with measured corpus queries; add HNSW only after corpus size/latency evidence warrants it.

**Unresolved:** multilingual model/provider, dimensions, chunking, index settings, retrieval threshold and benchmark criteria. Choose from real Urdu/English/code-switched evaluations and licensed approved material, not an assumed universal threshold. Groq generation is not assumed to supply embeddings.

## D-04: Recommend PostGIS for geographic queries

PostGIS is a Supabase-supported geographic extension. Use private geography points and a suitable spatial index for bounded distance queries; keep geographic calculations on the server. Its presence/version/schema in this project is unknown. [Supabase PostGIS guide](https://supabase.com/docs/guides/database/extensions/postgis).

**Design:** use geography-distance semantics in metres; filter using a bounded radius, eligibility and location freshness, then order actual distance with a deterministic tie-breaker. Store accuracy and timestamp. Public/invitation results use coarse areas and distance buckets rather than raw points. Hospital straight-line distances must not be labeled travel distances or ETAs.

**Trade-offs:** consistent proximity filtering with request transactions versus extension management, privacy-sensitive data and operational indexing. Browser-only sorting cannot enforce recipient eligibility or privacy. Geocoding, facility data, map tiles and routing are separate choices; PostGIS does not provide them.

## D-05: Use Supabase Realtime for status hints, not dispatch authority

Supabase supports authorization for private broadcast channels. Prefer minimal private per-user/request events; use an authorized HTTP snapshot after reconnect. Verify project channel policies before subscribing. [Realtime authorization](https://supabase.com/docs/guides/realtime/authorization).

**Trade-offs:** responsive UI versus disconnects, channel-policy complexity and event leakage risk. Do not expose complete request-table changes or exact locations. Events contain ID/state/version only; delivery does not prove acceptance. Sensitive reads reauthorize regardless of channel membership. Use bounded polling as an explicit recovery path, not a pretend realtime integration.

**Dependency:** durable request/outbox persistence and current grants must precede status delivery. Realtime cannot guarantee offline push notifications or replace scheduled dispatch deadlines.

## D-06: Keep Groq behind configurable adapters

Reuse the installed Groq SDK. Separate generation, transcription and embedding contracts even if one provider handles more than one. Provider/model configuration is server-only, versioned for evaluation, and replaceable without changing business permissions or response policy.

Generation receives the minimal question/context and retrieved approved chunks, never requester location or credentials. Bound duration/retries and validate output shape, citation IDs and instruction support before display. Provider outage returns reviewed fallback. Provider switching requires safety evaluation; it is not an automatic retry against an arbitrary model. Do not allow model output to create requests, grant roles or bypass red-flag escalation.

**Unresolved:** the existing `openai/gpt-oss-20b` identifier is the current configured default in code, not a verified best choice or current service guarantee. Benchmark available models for bilingual grounded responses, policy compliance, latency and budget before choosing a target.

## D-07: Evaluate real Urdu/English STT

| Option | Why consider it | Trade-off / validation required |
| --- | --- | --- |
| Groq Whisper transcription | Existing SDK/provider relationship; documented multilingual `whisper-large-v3` and `whisper-large-v3-turbo` transcription | Trial first to minimize integration changes, but benchmark Urdu, English, mixed language, noise and medical vocabulary; advertised multilingual support is not project accuracy evidence |
| Google Cloud Speech-to-Text | Documented Urdu (Pakistan) and English language support in its language matrix | Additional credentials/billing; exact API version, model, region, privacy and streaming/batch capabilities need validation |
| Azure Speech | Candidate managed speech platform, especially if selected for Urdu TTS | Validate the exact STT locale/model/region separately; do not infer STT support from a TTS voice listing |
| Hosted multilingual Whisper via Hugging Face | Reuses the existing HTTP adapter pattern | Dedicated endpoint readiness, latency/cost and model choice need validation; the existing Balti fine-tune is not acceptance evidence for Urdu/English |
| Browser speech recognition | Potential optional enhancement with no application-hosted inference | Device/browser/service availability and privacy vary; not the sole required Urdu/English transcription path |

Groq documents separate transcription and English-translation endpoints; use transcription to preserve the user's language rather than silently translating it. [Groq STT](https://console.groq.com/docs/speech-to-text). Google lists locale/model support that must be checked for the chosen API. [Google STT language matrix](https://docs.cloud.google.com/speech-to-text/docs/v1/speech-to-text-supported-languages).

**Recommendation:** run a small blinded, consented Urdu/English comparison, starting with Groq transcription and a managed alternative. Agree error/latency budgets and high-risk word handling with reviewers before committing. Preserve text input and correction UX. Never manufacture a confidence score when the provider does not supply a validated one, and never use a fixed recording/transcript as a real failure fallback.

## D-08: Hosted TTS for dependable bilingual coverage; browser optional

Browser `speechSynthesis.getVoices()` exposes voices available on the current device; an Urdu voice cannot be assumed on every device. Detect locale availability and allow text-only operation. Browser voices may use a remote service; do not promise local/private processing based only on API presence. [MDN voice API](https://developer.mozilla.org/en-US/docs/Web/API/SpeechSynthesis/getVoices).

Azure lists `ur-PK` neural voices, making it a concrete hosted TTS candidate alongside English. This is documentation evidence only; naturalness, safety-critical pronunciation, account/region and actual latency remain untested. [Azure language/voice support](https://learn.microsoft.com/azure/cognitive-services/speech-service/language-support?tabs=stt-tts).

**Recommendation:** evaluate hosted Urdu/English TTS for the required path; allow a matching browser voice as an explicit optional choice. Reuse audio playback, synthesize only approved displayed text, minimize payloads, use private ephemeral outputs, and expose stop/retry/text controls. No silent fallback to another language. Voice vendor and budget remain unresolved.

## D-09: Separate hospital data, maps and directions

| Choice | Strength | Cost/constraint |
| --- | --- | --- |
| OSM-derived facility catalogue with a managed tile/geocoding provider | Portable map/data approach; can combine sourced facilities with reviewed local corrections | Regional coverage/freshness varies; attribution/licensing and actual hosting must be planned. OSM is not itself a guaranteed production facility API or live-capacity feed |
| Google Places/Maps | Nearby Search supports location/type filtering and distance ranking | Billing, key restrictions, field selection, attribution and storage/display terms require review; cannot assume provider data can be permanently copied into an unrestricted local catalogue |

The public OSM tile service is best-effort, not an SLA-backed production dependency; choose a suitable managed service or planned hosting rather than assuming unlimited free tiles. [OSM tile policy](https://operations.osmfoundation.org/policies/tiles/). Public Nominatim imposes usage restrictions and is not an unrestricted autocomplete/bulk-geocoding backend. [Nominatim policy](https://operations.osmfoundation.org/policies/nominatim/). Google documents Nearby Search and its field selection/policy requirements. [Google Nearby Search](https://developers.google.com/maps/documentation/places/web-service/nearby-search).

**Provisional recommendation:** benchmark OSM-derived and Google facility results in the actual launch area. Prefer a sourced/maintainable local facility catalogue plus an OSM-based managed map if coverage and operational support pass; choose Google if its coverage and contractual/budget fit are materially better. Do not pretend this choice is final without location and budget evidence.

For initial directions, an explicit user-selected external directions link can avoid building a routing backend. Disclose origin/destination sharing. Add a map renderer only when needed; a simple raster-map UI can justify a focused library such as Leaflet after provider selection. No map dependency is added by this plan.

## D-10: Durable outbox, bounded jobs and minimal notifications

Use a Postgres outbox written transactionally with request transitions. A managed scheduler invokes authenticated Next.js handlers that claim leases, check state/version, send bounded waves and persist retry/expiry state. Polling/retries reconcile crashes; duplicate transport delivery must not duplicate invitations or ownership.

Use private in-app invitations initially, with an explicit limitation for offline users. Production claims about responder notification require an approved push/SMS/other transport and real delivery tests; Realtime alone is insufficient. Select the scheduler/transport based on supported runtime, device reachability and budget. No external message or paid service is provisioned by this task.

## D-11: Persistent quotas, privacy and reviewed publication

Rate limiting must be shared across instances. Start by evaluating transaction-safe Postgres quota counters with short retention, keeping the existing stack; select a dedicated shared limiter only if measured throughput/latency justifies another dependency. Use separate public/session/user and expensive-provider limits, request idempotency and bounded upload parsing. An unavailable limiter fails closed for paid calls/write operations while static emergency instructions remain accessible. Final limits must come from capacity/cost/abuse tests.

Location/audio retention defaults are defined in [requirements](product-requirements.md#proposed-retention-policy). Enforce deletion jobs and request-time expiry, and separately approve backup/provider retention. Blog publication is revision-specific and moderator-approved. Clinical SOP/checklist approval needs qualified review and cannot be inferred from admin status. These are mandatory release conditions, not optional UI refinements.

## Unresolved decision register

| ID | Decision owner | Evidence/decision needed before implementation or release |
| --- | --- | --- |
| U-01 | Product owner | Provide/reconcile the full proposal PDF; approve scope and workflow labels |
| U-02 | Product + local operations | Launch jurisdiction, official emergency contacts/coverage and review cadence |
| U-03 | Qualified safety/clinical lead | Vetted sources, usage rights, qualified reviewers, red-flag/escalation rules, task checklist content and bilingual acceptance criteria |
| U-04 | Product + responder operations | Training/eligibility categories, credential expiry, legacy provider mapping, assignment cancellation and dispute handling |
| U-05 | Engineering + privacy owner | Actual Supabase schema/RLS/extensions, test project, legacy credential migration and scoped exceptional access |
| U-06 | Engineering + qualified reviewers | Embedding/STT/TTS/generation models, evaluation sets and measurable quality/latency thresholds |
| U-07 | Product + engineering | Maps/facility provider based on regional coverage, licensing and recurring cost |
| U-08 | Product + operations | Approved wave radii/timeouts, scheduler, offline notification channel and delivery expectations |
| U-09 | Privacy + operations | Retention defaults, backup/provider maximum retention, consent/deletion process, minimum user age and any applicable legal review |
| U-10 | Engineering + product | Quotas, paid-service budget ceilings, monitoring, hosting/runtime capacity and deployment rollback criteria |

These choices do not block completing architecture documentation; they block the relevant production commitments. Do not infer approval from an absent answer or from a vendor's documentation.
