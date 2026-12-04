# Database ERD

Status: proposed schema relationship model, not a hosted-schema export. The [database dictionary](database-design.md#3-dictionary-conventions) is authoritative for every field/type/nullability/check/index. Existing repository evidence and unknown hosted details are explicitly separated there.

## Entity and foreign-key diagram

This is a complete **key/relationship view** of all 41 proposed application tables, including existing `requests`. Non-key attributes remain in the dictionary for readability. Solid lines denote actual proposed FKs; optional parent ends denote nullable FKs. Default parent deletion is RESTRICT except documented lifecycle overrides; an ERD does not imply cascading deletion.

`auth_users` denotes managed `auth.users`; it is not a new application table. A generic person's role is not a separate identity table and does not imply medical qualification. No physical `help_requests` table is added.

```mermaid
erDiagram
  auth_users {
    uuid id PK
  }
  profiles {
    uuid id PK,FK
    uuid avatar_asset_id FK
  }
  user_role_grants {
    uuid id PK
    uuid profile_id FK
    uuid granted_by FK
  }
  incident_categories {
    uuid id PK
  }
  responder_profiles {
    uuid profile_id PK,FK
    uuid approved_by FK
  }
  responder_verifications {
    uuid id PK
    uuid responder_id FK
    uuid evidence_asset_id FK
    uuid reviewed_by FK
  }
  responder_availability {
    uuid responder_id PK,FK
  }
  responder_locations {
    uuid responder_id PK,FK
  }
  data_sources {
    uuid id PK
    uuid reviewed_by FK
  }
  embedding_models {
    uuid id PK
  }
  sop_documents {
    uuid id PK
    uuid source_id FK
    uuid jurisdiction_id FK
    uuid translation_of_id FK
    uuid supersedes_id FK
    uuid source_asset_id FK
    uuid created_by FK
    uuid reviewed_by FK
  }
  sop_chunks {
    uuid id PK
    uuid document_id FK
  }
  sop_chunk_embeddings {
    uuid chunk_id PK,FK
    uuid model_id PK,FK
  }
  chat_sessions {
    uuid id PK
    uuid owner_id FK
  }
  chat_messages {
    uuid id PK
    uuid session_id FK
    uuid policy_version_id FK
  }
  chat_message_citations {
    uuid message_id PK,FK
    integer ordinal PK
    uuid chunk_id FK
  }
  requests {
    uuid id PK
    uuid assigned_responder_id FK
    uuid requester_id FK
    uuid category_id FK
    uuid jurisdiction_id FK
    uuid cancelled_by FK
  }
  request_private_details {
    uuid request_id PK,FK
    uuid audio_asset_id FK
  }
  help_request_locations {
    uuid request_id PK,FK
  }
  help_request_events {
    uuid id PK
    uuid request_id FK
    uuid actor_id FK
  }
  request_dispatch_waves {
    uuid id PK
    uuid request_id FK
    uuid policy_version_id FK
  }
  responder_dispatches {
    uuid id PK
    uuid request_id FK
    uuid wave_id FK
    uuid responder_id FK
  }
  hospitals {
    uuid id PK
    uuid source_id FK
    uuid verified_by FK
  }
  safety_checklists {
    uuid id PK
  }
  safety_checklist_versions {
    uuid id PK
    uuid checklist_id FK
    uuid source_id FK
    uuid created_by FK
    uuid reviewed_by FK
  }
  safety_checklist_items {
    uuid id PK
    uuid version_id FK
  }
  blog_posts {
    uuid id PK
    uuid author_id FK
    uuid current_approved_version_id FK
  }
  blog_post_versions {
    uuid id PK
    uuid post_id FK
    uuid cover_asset_id FK
    uuid reviewed_by FK
  }
  blog_reports {
    uuid id PK
    uuid post_id FK
    uuid version_id FK
    uuid reporter_id FK
    uuid assigned_moderator_id FK
  }
  blog_bookmarks {
    uuid user_id PK,FK
    uuid post_id PK,FK
  }
  blog_reactions {
    uuid user_id PK,FK
    uuid post_id PK,FK
  }
  moderation_actions {
    uuid id PK
    uuid actor_id FK
    uuid sop_document_id FK
    uuid checklist_version_id FK
    uuid blog_version_id FK
    uuid blog_report_id FK
    uuid verification_id FK
    uuid abuse_report_id FK
  }
  media_assets {
    uuid id PK
    uuid owner_id FK
  }
  jurisdictions {
    uuid id PK
  }
  emergency_contacts {
    uuid id PK
    uuid jurisdiction_id FK
    uuid source_id FK
    uuid reviewed_by FK
  }
  policy_versions {
    uuid id PK
    uuid jurisdiction_id FK
    uuid approved_by FK
  }
  rate_limit_buckets {
    uuid policy_id PK,FK
    bytea principal_hash PK
    text route_key PK
    timestamptz window_start PK
  }
  operation_idempotency {
    uuid actor_id PK,FK
    text operation PK
    uuid idempotency_key PK
    uuid result_request_id FK
  }
  outbox_jobs {
    uuid id PK
    uuid request_id FK
  }
  notification_subscriptions {
    uuid id PK
    uuid owner_id FK
  }
  abuse_reports {
    uuid id PK
    uuid reporter_id FK
    uuid assigned_moderator_id FK
  }
  audit_events {
    uuid id PK
    uuid actor_id FK
  }
  auth_users ||--o| profiles : "id"
  media_assets |o--o{ profiles : "avatar_asset_id"
  profiles ||--o{ user_role_grants : "profile_id"
  profiles |o--o{ user_role_grants : "granted_by"
  profiles ||--o| responder_profiles : "profile_id"
  profiles |o--o{ responder_profiles : "approved_by"
  responder_profiles ||--o{ responder_verifications : "responder_id"
  media_assets |o--o{ responder_verifications : "evidence_asset_id"
  profiles |o--o{ responder_verifications : "reviewed_by"
  responder_profiles ||--o| responder_availability : "responder_id"
  responder_profiles ||--o| responder_locations : "responder_id"
  profiles |o--o{ data_sources : "reviewed_by"
  data_sources ||--o{ sop_documents : "source_id"
  jurisdictions |o--o{ sop_documents : "jurisdiction_id"
  sop_documents |o--o{ sop_documents : "translation_of_id"
  sop_documents |o--o{ sop_documents : "supersedes_id"
  media_assets |o--o{ sop_documents : "source_asset_id"
  profiles |o--o{ sop_documents : "created_by"
  profiles |o--o{ sop_documents : "reviewed_by"
  sop_documents ||--o{ sop_chunks : "document_id"
  sop_chunks ||--o{ sop_chunk_embeddings : "chunk_id"
  embedding_models ||--o{ sop_chunk_embeddings : "model_id"
  profiles ||--o{ chat_sessions : "owner_id"
  chat_sessions ||--o{ chat_messages : "session_id"
  policy_versions |o--o{ chat_messages : "policy_version_id"
  chat_messages ||--o{ chat_message_citations : "message_id"
  sop_chunks ||--o{ chat_message_citations : "chunk_id"
  auth_users |o--o{ requests : "assigned_responder_id"
  profiles |o--o{ requests : "requester_id"
  incident_categories |o--o{ requests : "category_id"
  jurisdictions |o--o{ requests : "jurisdiction_id"
  profiles |o--o{ requests : "cancelled_by"
  requests ||--o| request_private_details : "request_id"
  media_assets |o--o| request_private_details : "audio_asset_id"
  requests ||--o| help_request_locations : "request_id"
  requests ||--o{ help_request_events : "request_id"
  profiles |o--o{ help_request_events : "actor_id"
  requests ||--o| request_dispatch_waves : "request_id"
  policy_versions ||--o{ request_dispatch_waves : "policy_version_id"
  requests ||--o| responder_dispatches : "request_id"
  request_dispatch_waves ||--o{ responder_dispatches : "wave_id"
  responder_profiles ||--o{ responder_dispatches : "responder_id"
  data_sources ||--o{ hospitals : "source_id"
  profiles |o--o{ hospitals : "verified_by"
  safety_checklists ||--o{ safety_checklist_versions : "checklist_id"
  data_sources ||--o{ safety_checklist_versions : "source_id"
  profiles |o--o{ safety_checklist_versions : "created_by"
  profiles |o--o{ safety_checklist_versions : "reviewed_by"
  safety_checklist_versions ||--o{ safety_checklist_items : "version_id"
  profiles |o--o{ blog_posts : "author_id"
  blog_post_versions |o--o{ blog_posts : "current_approved_version_id"
  blog_posts ||--o{ blog_post_versions : "post_id"
  media_assets |o--o{ blog_post_versions : "cover_asset_id"
  profiles |o--o{ blog_post_versions : "reviewed_by"
  blog_posts ||--o{ blog_reports : "post_id"
  blog_post_versions ||--o{ blog_reports : "version_id"
  profiles |o--o{ blog_reports : "reporter_id"
  profiles |o--o{ blog_reports : "assigned_moderator_id"
  profiles ||--o{ blog_bookmarks : "user_id"
  blog_posts ||--o{ blog_bookmarks : "post_id"
  profiles ||--o{ blog_reactions : "user_id"
  blog_posts ||--o{ blog_reactions : "post_id"
  profiles |o--o{ moderation_actions : "actor_id"
  sop_documents |o--o{ moderation_actions : "sop_document_id"
  safety_checklist_versions |o--o{ moderation_actions : "checklist_version_id"
  blog_post_versions |o--o{ moderation_actions : "blog_version_id"
  blog_reports |o--o{ moderation_actions : "blog_report_id"
  responder_verifications |o--o{ moderation_actions : "verification_id"
  abuse_reports |o--o{ moderation_actions : "abuse_report_id"
  profiles |o--o{ media_assets : "owner_id"
  jurisdictions ||--o{ emergency_contacts : "jurisdiction_id"
  data_sources ||--o{ emergency_contacts : "source_id"
  profiles |o--o{ emergency_contacts : "reviewed_by"
  jurisdictions |o--o{ policy_versions : "jurisdiction_id"
  profiles |o--o{ policy_versions : "approved_by"
  policy_versions ||--o{ rate_limit_buckets : "policy_id"
  profiles ||--o{ operation_idempotency : "actor_id"
  requests |o--o{ operation_idempotency : "result_request_id"
  requests |o--o{ outbox_jobs : "request_id"
  profiles ||--o{ notification_subscriptions : "owner_id"
  profiles |o--o{ abuse_reports : "reporter_id"
  profiles |o--o{ abuse_reports : "assigned_moderator_id"
  profiles |o--o{ audit_events : "actor_id"
```

## Relationship register and normalization

The following register lists every FK column explicitly, including multiple links between the same two entities. Nullable markers are repeated to distinguish required from optional relationships. Delete behavior is defined in [lifecycle rules](database-design.md#7-lifecycle-deletes-and-retention); cross-row same-parent guards are not silently replaced by an incomplete FK.

| Child table | FK column | Parent column | Nullable |
| --- | --- | --- | --- |
| profiles | id | auth.users.id | No |
| profiles | avatar_asset_id | media_assets.id | Yes |
| user_role_grants | profile_id | profiles.id | No |
| user_role_grants | granted_by | profiles.id | Yes |
| responder_profiles | profile_id | profiles.id | No |
| responder_profiles | approved_by | profiles.id | Yes |
| responder_verifications | responder_id | responder_profiles.profile_id | No |
| responder_verifications | evidence_asset_id | media_assets.id | Yes |
| responder_verifications | reviewed_by | profiles.id | Yes |
| responder_availability | responder_id | responder_profiles.profile_id | No |
| responder_locations | responder_id | responder_profiles.profile_id | No |
| data_sources | reviewed_by | profiles.id | Yes |
| sop_documents | source_id | data_sources.id | No |
| sop_documents | jurisdiction_id | jurisdictions.id | Yes |
| sop_documents | translation_of_id | sop_documents.id | Yes |
| sop_documents | supersedes_id | sop_documents.id | Yes |
| sop_documents | source_asset_id | media_assets.id | Yes |
| sop_documents | created_by | profiles.id | Yes |
| sop_documents | reviewed_by | profiles.id | Yes |
| sop_chunks | document_id | sop_documents.id | No |
| sop_chunk_embeddings | chunk_id | sop_chunks.id | No |
| sop_chunk_embeddings | model_id | embedding_models.id | No |
| chat_sessions | owner_id | profiles.id | No |
| chat_messages | session_id | chat_sessions.id | No |
| chat_messages | policy_version_id | policy_versions.id | Yes |
| chat_message_citations | message_id | chat_messages.id | No |
| chat_message_citations | chunk_id | sop_chunks.id | No |
| requests | assigned_responder_id | auth.users.id | Yes |
| requests | requester_id | profiles.id | Yes |
| requests | category_id | incident_categories.id | Yes |
| requests | jurisdiction_id | jurisdictions.id | Yes |
| requests | cancelled_by | profiles.id | Yes |
| request_private_details | request_id | requests.id | No |
| request_private_details | audio_asset_id | media_assets.id | Yes |
| help_request_locations | request_id | requests.id | No |
| help_request_events | request_id | requests.id | No |
| help_request_events | actor_id | profiles.id | Yes |
| request_dispatch_waves | request_id | requests.id | No |
| request_dispatch_waves | policy_version_id | policy_versions.id | No |
| responder_dispatches | request_id | requests.id | No |
| responder_dispatches | wave_id | request_dispatch_waves.id | No |
| responder_dispatches | responder_id | responder_profiles.profile_id | No |
| hospitals | source_id | data_sources.id | No |
| hospitals | verified_by | profiles.id | Yes |
| safety_checklist_versions | checklist_id | safety_checklists.id | No |
| safety_checklist_versions | source_id | data_sources.id | No |
| safety_checklist_versions | created_by | profiles.id | Yes |
| safety_checklist_versions | reviewed_by | profiles.id | Yes |
| safety_checklist_items | version_id | safety_checklist_versions.id | No |
| blog_posts | author_id | profiles.id | Yes |
| blog_posts | current_approved_version_id | blog_post_versions.id | Yes |
| blog_post_versions | post_id | blog_posts.id | No |
| blog_post_versions | cover_asset_id | media_assets.id | Yes |
| blog_post_versions | reviewed_by | profiles.id | Yes |
| blog_reports | post_id | blog_posts.id | No |
| blog_reports | version_id | blog_post_versions.id | No |
| blog_reports | reporter_id | profiles.id | Yes |
| blog_reports | assigned_moderator_id | profiles.id | Yes |
| blog_bookmarks | user_id | profiles.id | No |
| blog_bookmarks | post_id | blog_posts.id | No |
| blog_reactions | user_id | profiles.id | No |
| blog_reactions | post_id | blog_posts.id | No |
| moderation_actions | actor_id | profiles.id | Yes |
| moderation_actions | sop_document_id | sop_documents.id | Yes |
| moderation_actions | checklist_version_id | safety_checklist_versions.id | Yes |
| moderation_actions | blog_version_id | blog_post_versions.id | Yes |
| moderation_actions | blog_report_id | blog_reports.id | Yes |
| moderation_actions | verification_id | responder_verifications.id | Yes |
| moderation_actions | abuse_report_id | abuse_reports.id | Yes |
| media_assets | owner_id | profiles.id | Yes |
| emergency_contacts | jurisdiction_id | jurisdictions.id | No |
| emergency_contacts | source_id | data_sources.id | No |
| emergency_contacts | reviewed_by | profiles.id | Yes |
| policy_versions | jurisdiction_id | jurisdictions.id | Yes |
| policy_versions | approved_by | profiles.id | Yes |
| rate_limit_buckets | policy_id | policy_versions.id | No |
| operation_idempotency | actor_id | profiles.id | No |
| operation_idempotency | result_request_id | requests.id | Yes |
| outbox_jobs | request_id | requests.id | Yes |
| notification_subscriptions | owner_id | profiles.id | No |
| abuse_reports | reporter_id | profiles.id | Yes |
| abuse_reports | assigned_moderator_id | profiles.id | Yes |
| audit_events | actor_id | profiles.id | Yes |

Additional integrity beyond this FK graph:

- `requests.assigned_responder_id` intentionally continues to reference `auth.users` for legacy provider compatibility. New community acceptance additionally requires a matching approved responder profile/capabilities; no new unconditional FK may reject existing providers.
- `profiles.id` is the same UUID as its Auth identity. Application tables contain no passwords, auth access/refresh tokens or duplicated login identities.
- `sop_documents.translation_of_id` and `supersedes_id` are optional self-references; functions prevent cycles and validate intended locale/version relationships.
- `blog_posts.current_approved_version_id` must belong to that post and an approved published version; `blog_reports.version_id` must belong to its post. FKs to IDs alone cannot enforce those paired invariants; use a deferred constraint trigger or properly reviewed composite FKs in later DDL.
- `responder_dispatches.wave_id` must match its request and generation; acceptance must match canonical request owner. Constraint triggers and the single locked transaction enforce those relationships.
- `chat_message_citations` may reference only retrieved SOP chunks for an assistant response. It cannot turn a blog, draft or unrelated chunk into supporting evidence.
- The dictionary's controlled chunk-content erasure preserves the cited chunk ID/metadata while removing text and embeddings; it does not delete a still-referenced row or permit edits to published instructions. Source allowed-use flags distinguish ingestion from redistribution/cache permission.
- `moderation_actions` has exactly one typed review target and is inserted with the corresponding decision transaction.
- `media_assets` resolves attachment permissions through typed incoming links, not arbitrary object paths. Kind/owner/resource consistency is validated by attachment functions.
- Temporal `audit_events.resource_id`, `abuse_reports.target_id` and job `resource_id` intentionally have no FK arrows: their normalized target-kind/ID metadata can outlive a purged resource. Function validation and allowlists replace creation-time loose polymorphic references.
- Bucket/path linkage to managed Storage is an application manifest relationship, **not an application FK to storage.objects**. Storage deletion occurs through the supported API and is reconciled with metadata.
- Private exact user locations are separate entities from public hospital coordinates. Neither invitation nor blog/media projection joins private points for public output.
- Optional `blog_reactions` and `notification_subscriptions` are evaluated designs, not configured product features.

## Coverage and decision status

The diagram/register covers 41 application entities and 83 FKs plus the external Auth identity. [Access decisions](rls-access-matrix.md) cover the same table set and separately address managed Auth/Storage/Realtime resources.

**Confirmed:** existing request identity/ownership relationships from repository code. **Proposed:** all new entities/relationships and explicit same-parent guards. **Unresolved:** actual hosted catalog and optional transport/provider dimensions. **Owner approval:** legacy identity mapping, retention/erasure, source rights and optional reaction/notification rollout. This diagram cannot certify a hosted schema or RLS policy.

