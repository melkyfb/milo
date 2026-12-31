import type { Classification, SearchRequest, SearchResponse, UTC, UUID } from "../contracts/types"

// Adapters are bound to the authenticated workspace and device at construction.
export interface Clock {
  now(): UTC
}

export interface Repository<T> {
  find(id: UUID): Promise<T | null>
  save(value: T, baseRevision: UUID | null, idempotencyKey: string): Promise<UUID>
}

export interface BlobStore {
  read(ref: string): Promise<Uint8Array>
  put(bytes: Uint8Array): Promise<string>
  delete(ref: string): Promise<void>
}

export interface SearchIndex {
  search(request: SearchRequest): Promise<SearchResponse>
  remove(sourceRevision: UUID): Promise<void>
}

export interface ModelGateway<Proposal> {
  propose(intent: string, evidence: SearchResponse["hits"]): Promise<Proposal>
}

export interface PolicyEngine {
  allows(request: {
    action: "retrieve" | "infer" | "commit"
    purpose: string
    sources: { revision: UUID, scope: UUID, classification: Classification }[]
    target: "device" | "remote"
  }): Promise<boolean>
}

export interface JobQueue {
  enqueue(kind: string, payloadRef: string, idempotencyKey: string): Promise<UUID>
  cancel(job: UUID): Promise<void>
}
