// Generated from v1.json by packages/contracts/generate.ts
export type UUID = string
export type UTC = string
export type Text = string
export type Query = string
export type Scopes = UUID[]
export type Limit = number
export type Count = number
export type Bool = boolean
export type Score = number
export type Classification = "public" | "personal" | "confidential" | "restricted"
export type Mode = "lexical" | "hybrid"
export type Format = "md" | "json"
export type Record = { [key: string]: unknown }
export type Records = Record[]
export type Ids = UUID[]
export type Cursor = string | null
export type Currency = string
export interface Money {
  minor_units: Count
  currency: Currency
}
export interface Operation {
  op_id: UUID
  seq: Count
  envelope: Text
}
export type Operations = Operation[]
export type Envelopes = Text[]
export interface SourceHit {
  source_revision_id: UUID
  chunk_id?: UUID
  locator: Record
  excerpt: Text
  kind: Text
  score?: Score
  recorded_at: UTC
  classification: Classification
}
export type Hits = SourceHit[]
export type Items = Record[]
export type ErrorCode = 400 | 401 | 403 | 404 | 409 | 413 | 415 | 429 | 503
export interface ErrorEnvelope {
  code: ErrorCode
  message: Text
  correlation_id: UUID
  retryable: Bool
  details?: Record
}
export type EventType = "source.imported" | "source.indexed" | "source.deleted" | "claim.proposed" | "claim.revised" | "approval.requested" | "approval.decided" | "policy.revoked" | "run.completed" | "job.failed"
export interface EventEnvelope {
  event_id: UUID
  schema_version: Count
  type: EventType
  occurred_at: UTC
  workspace: UUID
  scope: UUID
  correlation_id: UUID
  idempotency_key: Text
  payload_ref: Text
}
export interface ImportRequest {
  source_kind: Text
  artifact_ref: Text
  class: Classification
  scope_id: UUID
  idempotency_key: Text
}
export interface ImportResponse {
  job_id: UUID
  state: Text
}
export interface CreateNoteRequest {
  title?: Text
  blocks: Records
  scope_id: UUID
  idempotency_key: Text
}
export interface CreateNoteResponse {
  note_id: UUID
  revision_id: UUID
}
export interface PatchNoteRequest {
  id: UUID
  base_revision: UUID
  ops: Records
  idempotency_key: Text
}
export interface PatchNoteResponse {
  revision_id: UUID
}
export interface TimelineRequest {
  scope_id: Scopes
  cursor?: Text
  known_at?: UTC
  valid_at?: UTC
  limit?: Limit
}
export interface TimelineResponse {
  items: Items
  next_cursor: Cursor
}
export interface SearchRequest {
  query: Query
  scopes: Scopes
  known_at?: UTC
  valid_at?: UTC
  limit?: Limit
}
export interface SearchResponse {
  hits: Hits
  mode: Mode
  partial: Bool
}
export interface ReviewClaimRequest {
  id: UUID
  base_revision: UUID
  decision: Text
  correction?: Text
}
export interface ReviewClaimResponse {
  revision_id: UUID
  status: Text
}
export interface DeleteSourceRequest {
  id: UUID
  confirmed_preview_id: UUID
  idempotency_key: Text
}
export interface DeleteSourceResponse {
  deletion_id: UUID
}
export interface DeletionRequest {
  id: UUID
}
export interface DeletionResponse {
  state: Text
  counts: Record
  pending: Bool
}
export interface AssistantRequest {
  intent: Text
  scopes: Scopes
  model_override?: Text
  budget_cap?: Money
  idempotency_key: Text
}
export interface AssistantResponse {
  run_id: UUID
}
export interface RunEventRequest {
  id: UUID
  cursor: Text
}
export interface RunEventResponse {
  event_id: UUID
  type: Text
  data: Record
}
export interface DecideApprovalRequest {
  id: UUID
  decision: Text
  args_digest: Text
  policy_version: Count
}
export interface DecideApprovalResponse {
  state: Text
}
export interface PushSyncRequest {
  device_id: UUID
  operations: Operations
}
export interface PushSyncResponse {
  acked: Ids
  cursor: Text
}
export interface PullSyncRequest {
  after: Text
  limit: Limit
}
export interface PullSyncResponse {
  envelopes: Envelopes
  next_cursor: Cursor
}
export interface JobRequest {
  id: UUID
}
export interface JobResponse {
  state: Text
  progress: Score
  retry_count: Count
}
export interface CancelJobRequest {
  id: UUID
  idempotency_key: Text
}
export interface CancelJobResponse {
  cancel_requested: Bool
}
export interface ExportRequest {
  scopes: Scopes
  format: Format
  attachments: Bool
}
export interface ExportResponse {
  job_id: UUID
}
export interface Commands {
  importSource: { input: ImportRequest, output: ImportResponse }
  createNote: { input: CreateNoteRequest, output: CreateNoteResponse }
  patchNote: { input: PatchNoteRequest, output: PatchNoteResponse }
  getTimeline: { input: TimelineRequest, output: TimelineResponse }
  searchKnowledge: { input: SearchRequest, output: SearchResponse }
  reviewClaim: { input: ReviewClaimRequest, output: ReviewClaimResponse }
  deleteSource: { input: DeleteSourceRequest, output: DeleteSourceResponse }
  getDeletion: { input: DeletionRequest, output: DeletionResponse }
  runAssistant: { input: AssistantRequest, output: AssistantResponse }
  runEvents: { input: RunEventRequest, output: RunEventResponse }
  decideApproval: { input: DecideApprovalRequest, output: DecideApprovalResponse }
  pushSync: { input: PushSyncRequest, output: PushSyncResponse }
  pullSync: { input: PullSyncRequest, output: PullSyncResponse }
  getJob: { input: JobRequest, output: JobResponse }
  cancelJob: { input: CancelJobRequest, output: CancelJobResponse }
  exportData: { input: ExportRequest, output: ExportResponse }
}
export type DTO = Commands[keyof Commands]["input"]
