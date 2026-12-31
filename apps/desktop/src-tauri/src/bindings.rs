// Generated from v1.json by packages/contracts/generate.ts
use serde::{Deserialize, Serialize};
pub type UUID = String;
pub type UTC = String;
pub type Text = String;
pub type Query = String;
pub type Scopes = Vec<UUID>;
pub type Limit = u64;
pub type Count = u64;
pub type Bool = bool;
pub type Score = f64;
#[derive(Debug, Serialize, Deserialize)]
pub enum Classification {
    #[serde(rename = "public")]
    Public,
    #[serde(rename = "personal")]
    Personal,
    #[serde(rename = "confidential")]
    Confidential,
    #[serde(rename = "restricted")]
    Restricted,
}
#[derive(Debug, Serialize, Deserialize)]
pub enum Mode {
    #[serde(rename = "lexical")]
    Lexical,
    #[serde(rename = "hybrid")]
    Hybrid,
}
#[derive(Debug, Serialize, Deserialize)]
pub enum Format {
    #[serde(rename = "md")]
    Md,
    #[serde(rename = "json")]
    Json,
}
pub type Record = serde_json::Map<String, serde_json::Value>;
pub type Records = Vec<Record>;
pub type Ids = Vec<UUID>;
pub type Cursor = Option<String>;
pub type Currency = String;
#[derive(Debug, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Money {
    pub minor_units: Count,
    pub currency: Currency,
}
#[derive(Debug, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Operation {
    pub op_id: UUID,
    pub seq: Count,
    pub envelope: Text,
}
pub type Operations = Vec<Operation>;
pub type Envelopes = Vec<Text>;
#[derive(Debug, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct SourceHit {
    pub source_revision_id: UUID,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub chunk_id: Option<UUID>,
    pub locator: Record,
    pub excerpt: Text,
    pub kind: Text,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub score: Option<Score>,
    pub recorded_at: UTC,
    pub classification: Classification,
}
pub type Hits = Vec<SourceHit>;
pub type Items = Vec<Record>;
pub type ErrorCode = u64;
#[derive(Debug, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct ErrorEnvelope {
    pub code: ErrorCode,
    pub message: Text,
    pub correlation_id: UUID,
    pub retryable: Bool,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub details: Option<Record>,
}
#[derive(Debug, Serialize, Deserialize)]
pub enum EventType {
    #[serde(rename = "source.imported")]
    SourceImported,
    #[serde(rename = "source.indexed")]
    SourceIndexed,
    #[serde(rename = "source.deleted")]
    SourceDeleted,
    #[serde(rename = "claim.proposed")]
    ClaimProposed,
    #[serde(rename = "claim.revised")]
    ClaimRevised,
    #[serde(rename = "approval.requested")]
    ApprovalRequested,
    #[serde(rename = "approval.decided")]
    ApprovalDecided,
    #[serde(rename = "policy.revoked")]
    PolicyRevoked,
    #[serde(rename = "run.completed")]
    RunCompleted,
    #[serde(rename = "job.failed")]
    JobFailed,
}
#[derive(Debug, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct EventEnvelope {
    pub event_id: UUID,
    pub schema_version: Count,
    pub r#type: EventType,
    pub occurred_at: UTC,
    pub workspace: UUID,
    pub scope: UUID,
    pub correlation_id: UUID,
    pub idempotency_key: Text,
    pub payload_ref: Text,
}
#[derive(Debug, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct ImportRequest {
    pub source_kind: Text,
    pub artifact_ref: Text,
    pub class: Classification,
    pub scope_id: UUID,
    pub idempotency_key: Text,
}
#[derive(Debug, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct ImportResponse {
    pub job_id: UUID,
    pub state: Text,
}
#[derive(Debug, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct CreateNoteRequest {
    #[serde(skip_serializing_if = "Option::is_none")]
    pub title: Option<Text>,
    pub blocks: Records,
    pub scope_id: UUID,
    pub idempotency_key: Text,
}
#[derive(Debug, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct CreateNoteResponse {
    pub note_id: UUID,
    pub revision_id: UUID,
}
#[derive(Debug, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct PatchNoteRequest {
    pub id: UUID,
    pub base_revision: UUID,
    pub ops: Records,
    pub idempotency_key: Text,
}
#[derive(Debug, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct PatchNoteResponse {
    pub revision_id: UUID,
}
#[derive(Debug, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct TimelineRequest {
    pub scope_id: Scopes,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub cursor: Option<Text>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub known_at: Option<UTC>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub valid_at: Option<UTC>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub limit: Option<Limit>,
}
#[derive(Debug, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct TimelineResponse {
    pub items: Items,
    pub next_cursor: Cursor,
}
#[derive(Debug, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct SearchRequest {
    pub query: Query,
    pub scopes: Scopes,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub known_at: Option<UTC>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub valid_at: Option<UTC>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub limit: Option<Limit>,
}
#[derive(Debug, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct SearchResponse {
    pub hits: Hits,
    pub mode: Mode,
    pub partial: Bool,
}
#[derive(Debug, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct ReviewClaimRequest {
    pub id: UUID,
    pub base_revision: UUID,
    pub decision: Text,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub correction: Option<Text>,
}
#[derive(Debug, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct ReviewClaimResponse {
    pub revision_id: UUID,
    pub status: Text,
}
#[derive(Debug, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct DeleteSourceRequest {
    pub id: UUID,
    pub confirmed_preview_id: UUID,
    pub idempotency_key: Text,
}
#[derive(Debug, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct DeleteSourceResponse {
    pub deletion_id: UUID,
}
#[derive(Debug, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct DeletionRequest {
    pub id: UUID,
}
#[derive(Debug, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct DeletionResponse {
    pub state: Text,
    pub counts: Record,
    pub pending: Bool,
}
#[derive(Debug, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct AssistantRequest {
    pub intent: Text,
    pub scopes: Scopes,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub model_override: Option<Text>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub budget_cap: Option<Money>,
    pub idempotency_key: Text,
}
#[derive(Debug, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct AssistantResponse {
    pub run_id: UUID,
}
#[derive(Debug, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct RunEventRequest {
    pub id: UUID,
    pub cursor: Text,
}
#[derive(Debug, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct RunEventResponse {
    pub event_id: UUID,
    pub r#type: Text,
    pub data: Record,
}
#[derive(Debug, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct DecideApprovalRequest {
    pub id: UUID,
    pub decision: Text,
    pub args_digest: Text,
    pub policy_version: Count,
}
#[derive(Debug, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct DecideApprovalResponse {
    pub state: Text,
}
#[derive(Debug, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct PushSyncRequest {
    pub device_id: UUID,
    pub operations: Operations,
}
#[derive(Debug, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct PushSyncResponse {
    pub acked: Ids,
    pub cursor: Text,
}
#[derive(Debug, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct PullSyncRequest {
    pub after: Text,
    pub limit: Limit,
}
#[derive(Debug, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct PullSyncResponse {
    pub envelopes: Envelopes,
    pub next_cursor: Cursor,
}
#[derive(Debug, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct JobRequest {
    pub id: UUID,
}
#[derive(Debug, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct JobResponse {
    pub state: Text,
    pub progress: Score,
    pub retry_count: Count,
}
#[derive(Debug, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct CancelJobRequest {
    pub id: UUID,
    pub idempotency_key: Text,
}
#[derive(Debug, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct CancelJobResponse {
    pub cancel_requested: Bool,
}
#[derive(Debug, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct ExportRequest {
    pub scopes: Scopes,
    pub format: Format,
    pub attachments: Bool,
}
#[derive(Debug, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct ExportResponse {
    pub job_id: UUID,
}
#[derive(Debug, Serialize)]
#[serde(untagged)]
pub enum DTO {
    ImportRequest(ImportRequest),
    CreateNoteRequest(CreateNoteRequest),
    PatchNoteRequest(PatchNoteRequest),
    TimelineRequest(TimelineRequest),
    SearchRequest(SearchRequest),
    ReviewClaimRequest(ReviewClaimRequest),
    DeleteSourceRequest(DeleteSourceRequest),
    DeletionRequest(DeletionRequest),
    AssistantRequest(AssistantRequest),
    RunEventRequest(RunEventRequest),
    DecideApprovalRequest(DecideApprovalRequest),
    PushSyncRequest(PushSyncRequest),
    PullSyncRequest(PullSyncRequest),
    JobRequest(JobRequest),
    CancelJobRequest(CancelJobRequest),
    ExportRequest(ExportRequest),
}
pub(super) fn decode(operation: &str, input: serde_json::Value) -> Option<DTO> {
    match operation {
        "importSource" => serde_json::from_value(input).ok().map(DTO::ImportRequest),
        "createNote" => serde_json::from_value(input)
            .ok()
            .map(DTO::CreateNoteRequest),
        "patchNote" => serde_json::from_value(input)
            .ok()
            .map(DTO::PatchNoteRequest),
        "getTimeline" => serde_json::from_value(input).ok().map(DTO::TimelineRequest),
        "searchKnowledge" => serde_json::from_value(input).ok().map(DTO::SearchRequest),
        "reviewClaim" => serde_json::from_value(input)
            .ok()
            .map(DTO::ReviewClaimRequest),
        "deleteSource" => serde_json::from_value(input)
            .ok()
            .map(DTO::DeleteSourceRequest),
        "getDeletion" => serde_json::from_value(input).ok().map(DTO::DeletionRequest),
        "runAssistant" => serde_json::from_value(input)
            .ok()
            .map(DTO::AssistantRequest),
        "runEvents" => serde_json::from_value(input).ok().map(DTO::RunEventRequest),
        "decideApproval" => serde_json::from_value(input)
            .ok()
            .map(DTO::DecideApprovalRequest),
        "pushSync" => serde_json::from_value(input).ok().map(DTO::PushSyncRequest),
        "pullSync" => serde_json::from_value(input).ok().map(DTO::PullSyncRequest),
        "getJob" => serde_json::from_value(input).ok().map(DTO::JobRequest),
        "cancelJob" => serde_json::from_value(input)
            .ok()
            .map(DTO::CancelJobRequest),
        "exportData" => serde_json::from_value(input).ok().map(DTO::ExportRequest),
        _ => None,
    }
}
