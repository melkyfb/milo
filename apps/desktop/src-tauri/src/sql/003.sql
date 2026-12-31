CREATE TABLE task (
  workspace_id TEXT NOT NULL REFERENCES workspace(id),
  id TEXT NOT NULL CHECK(
    length(CAST(id AS BLOB))=36 AND id GLOB '????????-????-????-????-????????????'
    AND length(replace(id,'-',''))=32 AND replace(id,'-','') NOT GLOB '*[^0-9a-f]*'
  ),
  scope_id TEXT NOT NULL,
  classification TEXT NOT NULL CHECK(classification IN ('public','personal','confidential','restricted')),
  title TEXT NOT NULL,
  status TEXT NOT NULL,
  due_at INTEGER,
  source_event_id TEXT,
  evidence_id TEXT,
  owner TEXT NOT NULL,
  version INTEGER NOT NULL,
  PRIMARY KEY(workspace_id,id),
  UNIQUE(workspace_id,scope_id,id),
  FOREIGN KEY(workspace_id,scope_id) REFERENCES scope(workspace_id,id),
  FOREIGN KEY(workspace_id,scope_id,source_event_id) REFERENCES event(workspace_id,scope_id,id),
  FOREIGN KEY(workspace_id,scope_id,evidence_id) REFERENCES evidence(workspace_id,scope_id,id),
  CHECK(status IN ('todo', 'doing', 'done', 'cancelled')),
  CHECK(version>0)
) STRICT;

CREATE TRIGGER task_scope_insert BEFORE INSERT ON task
WHEN NOT EXISTS (SELECT 1 FROM active_class WHERE workspace_id=NEW.workspace_id
  AND scope_id=NEW.scope_id AND classification=NEW.classification)
OR EXISTS (SELECT 1 FROM event p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.source_event_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
OR EXISTS (SELECT 1 FROM evidence p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.evidence_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
BEGIN SELECT RAISE(ABORT,'scope denied'); END;
CREATE TRIGGER task_scope_update BEFORE UPDATE ON task
WHEN NOT EXISTS (SELECT 1 FROM active_class WHERE workspace_id=NEW.workspace_id
  AND scope_id=NEW.scope_id AND classification=NEW.classification)
OR EXISTS (SELECT 1 FROM event p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.source_event_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
OR EXISTS (SELECT 1 FROM evidence p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.evidence_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
BEGIN SELECT RAISE(ABORT,'scope denied'); END;
CREATE TABLE decision (
  workspace_id TEXT NOT NULL REFERENCES workspace(id),
  id TEXT NOT NULL CHECK(
    length(CAST(id AS BLOB))=36 AND id GLOB '????????-????-????-????-????????????'
    AND length(replace(id,'-',''))=32 AND replace(id,'-','') NOT GLOB '*[^0-9a-f]*'
  ),
  scope_id TEXT NOT NULL,
  classification TEXT NOT NULL CHECK(classification IN ('public','personal','confidential','restricted')),
  title TEXT NOT NULL,
  rationale TEXT NOT NULL,
  alternatives_json TEXT NOT NULL CHECK(json_valid(alternatives_json)),
  chosen_at INTEGER,
  review_condition TEXT,
  evidence_id TEXT,
  state TEXT NOT NULL,
  PRIMARY KEY(workspace_id,id),
  UNIQUE(workspace_id,scope_id,id),
  FOREIGN KEY(workspace_id,scope_id) REFERENCES scope(workspace_id,id),
  FOREIGN KEY(workspace_id,scope_id,evidence_id) REFERENCES evidence(workspace_id,scope_id,id),
  CHECK(state IN ('draft', 'accepted', 'revisited', 'superseded'))
) STRICT;

CREATE TRIGGER decision_scope_insert BEFORE INSERT ON decision
WHEN NOT EXISTS (SELECT 1 FROM active_class WHERE workspace_id=NEW.workspace_id
  AND scope_id=NEW.scope_id AND classification=NEW.classification)
OR EXISTS (SELECT 1 FROM evidence p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.evidence_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
BEGIN SELECT RAISE(ABORT,'scope denied'); END;
CREATE TRIGGER decision_scope_update BEFORE UPDATE ON decision
WHEN NOT EXISTS (SELECT 1 FROM active_class WHERE workspace_id=NEW.workspace_id
  AND scope_id=NEW.scope_id AND classification=NEW.classification)
OR EXISTS (SELECT 1 FROM evidence p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.evidence_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
BEGIN SELECT RAISE(ABORT,'scope denied'); END;
CREATE TABLE policy (
  workspace_id TEXT NOT NULL REFERENCES workspace(id),
  id TEXT NOT NULL CHECK(
    length(CAST(id AS BLOB))=36 AND id GLOB '????????-????-????-????-????????????'
    AND length(replace(id,'-',''))=32 AND replace(id,'-','') NOT GLOB '*[^0-9a-f]*'
  ),
  scope_id TEXT NOT NULL,
  classification TEXT NOT NULL CHECK(classification IN ('public','personal','confidential','restricted')),
  version INTEGER NOT NULL,
  rules_json TEXT NOT NULL CHECK(json_valid(rules_json)),
  revoked_at INTEGER,
  PRIMARY KEY(workspace_id,id),
  UNIQUE(workspace_id,scope_id,id),
  FOREIGN KEY(workspace_id,scope_id) REFERENCES scope(workspace_id,id),
  UNIQUE(workspace_id,scope_id,version)
) STRICT;

CREATE TRIGGER policy_scope_insert BEFORE INSERT ON policy
WHEN NOT EXISTS (SELECT 1 FROM active_class WHERE workspace_id=NEW.workspace_id
  AND scope_id=NEW.scope_id AND classification=NEW.classification)
BEGIN SELECT RAISE(ABORT,'scope denied'); END;
CREATE TRIGGER policy_scope_update BEFORE UPDATE ON policy
WHEN NOT EXISTS (SELECT 1 FROM active_class WHERE workspace_id=NEW.workspace_id
  AND scope_id=NEW.scope_id AND classification=NEW.classification)
BEGIN SELECT RAISE(ABORT,'scope denied'); END;
CREATE TABLE approval (
  workspace_id TEXT NOT NULL REFERENCES workspace(id),
  id TEXT NOT NULL CHECK(
    length(CAST(id AS BLOB))=36 AND id GLOB '????????-????-????-????-????????????'
    AND length(replace(id,'-',''))=32 AND replace(id,'-','') NOT GLOB '*[^0-9a-f]*'
  ),
  scope_id TEXT NOT NULL,
  classification TEXT NOT NULL CHECK(classification IN ('public','personal','confidential','restricted')),
  args_digest TEXT NOT NULL,
  actor TEXT NOT NULL,
  expires_at INTEGER NOT NULL,
  decision TEXT NOT NULL,
  consumed_at INTEGER,
  PRIMARY KEY(workspace_id,id),
  UNIQUE(workspace_id,scope_id,id),
  FOREIGN KEY(workspace_id,scope_id) REFERENCES scope(workspace_id,id),
  UNIQUE(workspace_id,scope_id,id,args_digest)
) STRICT;

CREATE TRIGGER approval_scope_insert BEFORE INSERT ON approval
WHEN NOT EXISTS (SELECT 1 FROM active_class WHERE workspace_id=NEW.workspace_id
  AND scope_id=NEW.scope_id AND classification=NEW.classification)
BEGIN SELECT RAISE(ABORT,'scope denied'); END;
CREATE TRIGGER approval_scope_update BEFORE UPDATE ON approval
WHEN NOT EXISTS (SELECT 1 FROM active_class WHERE workspace_id=NEW.workspace_id
  AND scope_id=NEW.scope_id AND classification=NEW.classification)
BEGIN SELECT RAISE(ABORT,'scope denied'); END;
CREATE TABLE model_registry (
  workspace_id TEXT NOT NULL REFERENCES workspace(id),
  id TEXT NOT NULL CHECK(
    length(CAST(id AS BLOB))=36 AND id GLOB '????????-????-????-????-????????????'
    AND length(replace(id,'-',''))=32 AND replace(id,'-','') NOT GLOB '*[^0-9a-f]*'
  ),
  scope_id TEXT NOT NULL,
  classification TEXT NOT NULL CHECK(classification IN ('public','personal','confidential','restricted')),
  provider TEXT NOT NULL,
  model_name TEXT NOT NULL,
  version TEXT NOT NULL,
  modality TEXT NOT NULL,
  dim INTEGER,
  policy_ref TEXT NOT NULL,
  price_version TEXT,
  active INTEGER NOT NULL,
  PRIMARY KEY(workspace_id,id),
  UNIQUE(workspace_id,scope_id,id),
  FOREIGN KEY(workspace_id,scope_id) REFERENCES scope(workspace_id,id),
  FOREIGN KEY(workspace_id,scope_id,policy_ref) REFERENCES policy(workspace_id,scope_id,id),
  UNIQUE(workspace_id,scope_id,id,dim),
  CHECK(dim>0)
) STRICT;

CREATE TRIGGER model_registry_scope_insert BEFORE INSERT ON model_registry
WHEN NOT EXISTS (SELECT 1 FROM active_class WHERE workspace_id=NEW.workspace_id
  AND scope_id=NEW.scope_id AND classification=NEW.classification)
OR EXISTS (SELECT 1 FROM policy p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.policy_ref
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
BEGIN SELECT RAISE(ABORT,'scope denied'); END;
CREATE TRIGGER model_registry_scope_update BEFORE UPDATE ON model_registry
WHEN NOT EXISTS (SELECT 1 FROM active_class WHERE workspace_id=NEW.workspace_id
  AND scope_id=NEW.scope_id AND classification=NEW.classification)
OR EXISTS (SELECT 1 FROM policy p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.policy_ref
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
BEGIN SELECT RAISE(ABORT,'scope denied'); END;
CREATE TABLE prompt_version (
  workspace_id TEXT NOT NULL REFERENCES workspace(id),
  id TEXT NOT NULL CHECK(
    length(CAST(id AS BLOB))=36 AND id GLOB '????????-????-????-????-????????????'
    AND length(replace(id,'-',''))=32 AND replace(id,'-','') NOT GLOB '*[^0-9a-f]*'
  ),
  scope_id TEXT NOT NULL,
  classification TEXT NOT NULL CHECK(classification IN ('public','personal','confidential','restricted')),
  prompt_key TEXT NOT NULL,
  rev INTEGER NOT NULL,
  hash TEXT NOT NULL,
  schema_version INTEGER NOT NULL,
  created_at INTEGER NOT NULL,
  active INTEGER NOT NULL,
  PRIMARY KEY(workspace_id,id),
  UNIQUE(workspace_id,scope_id,id),
  FOREIGN KEY(workspace_id,scope_id) REFERENCES scope(workspace_id,id),
  UNIQUE(workspace_id,prompt_key,rev)
) STRICT;

CREATE TRIGGER prompt_version_scope_insert BEFORE INSERT ON prompt_version
WHEN NOT EXISTS (SELECT 1 FROM active_class WHERE workspace_id=NEW.workspace_id
  AND scope_id=NEW.scope_id AND classification=NEW.classification)
BEGIN SELECT RAISE(ABORT,'scope denied'); END;
CREATE TRIGGER prompt_version_scope_update BEFORE UPDATE ON prompt_version
WHEN NOT EXISTS (SELECT 1 FROM active_class WHERE workspace_id=NEW.workspace_id
  AND scope_id=NEW.scope_id AND classification=NEW.classification)
BEGIN SELECT RAISE(ABORT,'scope denied'); END;
CREATE TABLE run (
  workspace_id TEXT NOT NULL REFERENCES workspace(id),
  id TEXT NOT NULL CHECK(
    length(CAST(id AS BLOB))=36 AND id GLOB '????????-????-????-????-????????????'
    AND length(replace(id,'-',''))=32 AND replace(id,'-','') NOT GLOB '*[^0-9a-f]*'
  ),
  scope_id TEXT NOT NULL,
  classification TEXT NOT NULL CHECK(classification IN ('public','personal','confidential','restricted')),
  intent_hash TEXT NOT NULL,
  actor TEXT NOT NULL,
  state TEXT NOT NULL,
  policy_version INTEGER NOT NULL,
  model_version_id TEXT,
  prompt_version_id TEXT,
  budget_reservation_id TEXT,
  parent_run_id TEXT,
  correlation_id TEXT NOT NULL CHECK(
    length(CAST(correlation_id AS BLOB))=36 AND correlation_id GLOB '????????-????-????-????-????????????'
    AND length(replace(correlation_id,'-',''))=32 AND replace(correlation_id,'-','') NOT GLOB '*[^0-9a-f]*'
  ),
  PRIMARY KEY(workspace_id,id),
  UNIQUE(workspace_id,scope_id,id),
  FOREIGN KEY(workspace_id,scope_id) REFERENCES scope(workspace_id,id),
  FOREIGN KEY(workspace_id,scope_id,model_version_id) REFERENCES model_registry(workspace_id,scope_id,id),
  FOREIGN KEY(workspace_id,scope_id,prompt_version_id) REFERENCES prompt_version(workspace_id,scope_id,id),
  FOREIGN KEY(workspace_id,scope_id,budget_reservation_id) REFERENCES budget_entry(workspace_id,scope_id,id),
  FOREIGN KEY(workspace_id,scope_id,parent_run_id) REFERENCES run(workspace_id,scope_id,id),
  FOREIGN KEY(workspace_id,scope_id,policy_version) REFERENCES policy(workspace_id,scope_id,version),
  CHECK(state IN ('pending', 'queued', 'running', 'succeeded', 'failed', 'cancelled', 'blocked'))
) STRICT;

CREATE TRIGGER run_scope_insert BEFORE INSERT ON run
WHEN NOT EXISTS (SELECT 1 FROM active_class WHERE workspace_id=NEW.workspace_id
  AND scope_id=NEW.scope_id AND classification=NEW.classification)
OR EXISTS (SELECT 1 FROM model_registry p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.model_version_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
OR EXISTS (SELECT 1 FROM prompt_version p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.prompt_version_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
OR EXISTS (SELECT 1 FROM budget_entry p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.budget_reservation_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
OR EXISTS (SELECT 1 FROM run p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.parent_run_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
BEGIN SELECT RAISE(ABORT,'scope denied'); END;
CREATE TRIGGER run_scope_update BEFORE UPDATE ON run
WHEN NOT EXISTS (SELECT 1 FROM active_class WHERE workspace_id=NEW.workspace_id
  AND scope_id=NEW.scope_id AND classification=NEW.classification)
OR EXISTS (SELECT 1 FROM model_registry p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.model_version_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
OR EXISTS (SELECT 1 FROM prompt_version p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.prompt_version_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
OR EXISTS (SELECT 1 FROM budget_entry p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.budget_reservation_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
OR EXISTS (SELECT 1 FROM run p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.parent_run_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
BEGIN SELECT RAISE(ABORT,'scope denied'); END;
CREATE TABLE run_evidence (
  workspace_id TEXT NOT NULL REFERENCES workspace(id),
  id TEXT NOT NULL CHECK(
    length(CAST(id AS BLOB))=36 AND id GLOB '????????-????-????-????-????????????'
    AND length(replace(id,'-',''))=32 AND replace(id,'-','') NOT GLOB '*[^0-9a-f]*'
  ),
  scope_id TEXT NOT NULL,
  classification TEXT NOT NULL CHECK(classification IN ('public','personal','confidential','restricted')),
  run_id TEXT NOT NULL,
  evidence_id TEXT,
  chunk_id TEXT,
  source_revision_id TEXT NOT NULL,
  rank INTEGER NOT NULL,
  locator_hash TEXT NOT NULL,
  PRIMARY KEY(workspace_id,id),
  UNIQUE(workspace_id,scope_id,id),
  FOREIGN KEY(workspace_id,scope_id) REFERENCES scope(workspace_id,id),
  FOREIGN KEY(workspace_id,scope_id,run_id) REFERENCES run(workspace_id,scope_id,id),
  FOREIGN KEY(workspace_id,scope_id,evidence_id) REFERENCES evidence(workspace_id,scope_id,id),
  FOREIGN KEY(workspace_id,scope_id,chunk_id) REFERENCES chunk(workspace_id,scope_id,id),
  FOREIGN KEY(workspace_id,scope_id,source_revision_id) REFERENCES source_revision(workspace_id,scope_id,id),
  CHECK((evidence_id IS NULL)<>(chunk_id IS NULL))
) STRICT;

CREATE TRIGGER run_evidence_scope_insert BEFORE INSERT ON run_evidence
WHEN NOT EXISTS (SELECT 1 FROM active_class WHERE workspace_id=NEW.workspace_id
  AND scope_id=NEW.scope_id AND classification=NEW.classification)
OR EXISTS (SELECT 1 FROM run p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.run_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
OR EXISTS (SELECT 1 FROM evidence p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.evidence_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
OR EXISTS (SELECT 1 FROM chunk p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.chunk_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
OR EXISTS (SELECT 1 FROM source_revision p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.source_revision_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
BEGIN SELECT RAISE(ABORT,'scope denied'); END;
CREATE TRIGGER run_evidence_scope_update BEFORE UPDATE ON run_evidence
WHEN NOT EXISTS (SELECT 1 FROM active_class WHERE workspace_id=NEW.workspace_id
  AND scope_id=NEW.scope_id AND classification=NEW.classification)
OR EXISTS (SELECT 1 FROM run p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.run_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
OR EXISTS (SELECT 1 FROM evidence p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.evidence_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
OR EXISTS (SELECT 1 FROM chunk p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.chunk_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
OR EXISTS (SELECT 1 FROM source_revision p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.source_revision_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
BEGIN SELECT RAISE(ABORT,'scope denied'); END;
CREATE TABLE tool_execution (
  workspace_id TEXT NOT NULL REFERENCES workspace(id),
  id TEXT NOT NULL CHECK(
    length(CAST(id AS BLOB))=36 AND id GLOB '????????-????-????-????-????????????'
    AND length(replace(id,'-',''))=32 AND replace(id,'-','') NOT GLOB '*[^0-9a-f]*'
  ),
  scope_id TEXT NOT NULL,
  classification TEXT NOT NULL CHECK(classification IN ('public','personal','confidential','restricted')),
  run_id TEXT NOT NULL,
  tool_key TEXT NOT NULL,
  args_digest TEXT NOT NULL,
  approval_id TEXT,
  idempotency_key TEXT NOT NULL,
  state TEXT NOT NULL,
  receipt_ref TEXT,
  PRIMARY KEY(workspace_id,id),
  UNIQUE(workspace_id,scope_id,id),
  FOREIGN KEY(workspace_id,scope_id) REFERENCES scope(workspace_id,id),
  FOREIGN KEY(workspace_id,scope_id,run_id) REFERENCES run(workspace_id,scope_id,id),
  UNIQUE(workspace_id,idempotency_key),
  UNIQUE(workspace_id,approval_id),
  FOREIGN KEY(workspace_id,scope_id,approval_id,args_digest) REFERENCES approval(workspace_id,scope_id,id,args_digest)
) STRICT;

CREATE TRIGGER tool_execution_scope_insert BEFORE INSERT ON tool_execution
WHEN NOT EXISTS (SELECT 1 FROM active_class WHERE workspace_id=NEW.workspace_id
  AND scope_id=NEW.scope_id AND classification=NEW.classification)
OR EXISTS (SELECT 1 FROM run p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.run_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
OR EXISTS (SELECT 1 FROM approval p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.approval_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
BEGIN SELECT RAISE(ABORT,'scope denied'); END;
CREATE TRIGGER tool_execution_scope_update BEFORE UPDATE ON tool_execution
WHEN NOT EXISTS (SELECT 1 FROM active_class WHERE workspace_id=NEW.workspace_id
  AND scope_id=NEW.scope_id AND classification=NEW.classification)
OR EXISTS (SELECT 1 FROM run p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.run_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
OR EXISTS (SELECT 1 FROM approval p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.approval_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
BEGIN SELECT RAISE(ABORT,'scope denied'); END;
CREATE TABLE budget_entry (
  workspace_id TEXT NOT NULL REFERENCES workspace(id),
  id TEXT NOT NULL CHECK(
    length(CAST(id AS BLOB))=36 AND id GLOB '????????-????-????-????-????????????'
    AND length(replace(id,'-',''))=32 AND replace(id,'-','') NOT GLOB '*[^0-9a-f]*'
  ),
  scope_id TEXT NOT NULL,
  classification TEXT NOT NULL CHECK(classification IN ('public','personal','confidential','restricted')),
  run_id TEXT NOT NULL,
  reservation INTEGER NOT NULL,
  amount_minor INTEGER NOT NULL,
  currency TEXT NOT NULL,
  price_version TEXT NOT NULL,
  state TEXT NOT NULL,
  measured_at INTEGER NOT NULL,
  PRIMARY KEY(workspace_id,id),
  UNIQUE(workspace_id,scope_id,id),
  FOREIGN KEY(workspace_id,scope_id) REFERENCES scope(workspace_id,id),
  FOREIGN KEY(workspace_id,scope_id,run_id) REFERENCES run(workspace_id,scope_id,id),
  CHECK(currency GLOB '[A-Z][A-Z][A-Z]')
) STRICT;

CREATE TRIGGER budget_entry_scope_insert BEFORE INSERT ON budget_entry
WHEN NOT EXISTS (SELECT 1 FROM active_class WHERE workspace_id=NEW.workspace_id
  AND scope_id=NEW.scope_id AND classification=NEW.classification)
OR EXISTS (SELECT 1 FROM run p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.run_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
BEGIN SELECT RAISE(ABORT,'scope denied'); END;
CREATE TRIGGER budget_entry_scope_update BEFORE UPDATE ON budget_entry
WHEN NOT EXISTS (SELECT 1 FROM active_class WHERE workspace_id=NEW.workspace_id
  AND scope_id=NEW.scope_id AND classification=NEW.classification)
OR EXISTS (SELECT 1 FROM run p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.run_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
BEGIN SELECT RAISE(ABORT,'scope denied'); END;
CREATE TABLE job (
  workspace_id TEXT NOT NULL REFERENCES workspace(id),
  id TEXT NOT NULL CHECK(
    length(CAST(id AS BLOB))=36 AND id GLOB '????????-????-????-????-????????????'
    AND length(replace(id,'-',''))=32 AND replace(id,'-','') NOT GLOB '*[^0-9a-f]*'
  ),
  scope_id TEXT NOT NULL,
  classification TEXT NOT NULL CHECK(classification IN ('public','personal','confidential','restricted')),
  kind TEXT NOT NULL,
  payload_ref TEXT NOT NULL,
  state TEXT NOT NULL,
  attempts INTEGER NOT NULL,
  run_after INTEGER NOT NULL,
  lease_until INTEGER,
  fencing_token INTEGER NOT NULL,
  dedup_key TEXT NOT NULL,
  PRIMARY KEY(workspace_id,id),
  UNIQUE(workspace_id,scope_id,id),
  FOREIGN KEY(workspace_id,scope_id) REFERENCES scope(workspace_id,id),
  UNIQUE(workspace_id,scope_id,dedup_key),
  CHECK(attempts>=0 AND fencing_token>=0)
) STRICT;

CREATE TRIGGER job_scope_insert BEFORE INSERT ON job
WHEN NOT EXISTS (SELECT 1 FROM active_class WHERE workspace_id=NEW.workspace_id
  AND scope_id=NEW.scope_id AND classification=NEW.classification)
BEGIN SELECT RAISE(ABORT,'scope denied'); END;
CREATE TRIGGER job_scope_update BEFORE UPDATE ON job
WHEN NOT EXISTS (SELECT 1 FROM active_class WHERE workspace_id=NEW.workspace_id
  AND scope_id=NEW.scope_id AND classification=NEW.classification)
BEGIN SELECT RAISE(ABORT,'scope denied'); END;
CREATE TRIGGER job_fence BEFORE UPDATE ON job
WHEN NEW.fencing_token<OLD.fencing_token BEGIN SELECT RAISE(ABORT,'stale fence'); END;
CREATE TABLE outbox (
  workspace_id TEXT NOT NULL REFERENCES workspace(id),
  id TEXT NOT NULL CHECK(
    length(CAST(id AS BLOB))=36 AND id GLOB '????????-????-????-????-????????????'
    AND length(replace(id,'-',''))=32 AND replace(id,'-','') NOT GLOB '*[^0-9a-f]*'
  ),
  scope_id TEXT NOT NULL,
  classification TEXT NOT NULL CHECK(classification IN ('public','personal','confidential','restricted')),
  kind TEXT NOT NULL,
  payload_ref TEXT NOT NULL,
  state TEXT NOT NULL,
  attempts INTEGER NOT NULL,
  run_after INTEGER NOT NULL,
  lease_until INTEGER,
  fencing_token INTEGER NOT NULL,
  dedup_key TEXT NOT NULL,
  event_id TEXT NOT NULL CHECK(
    length(CAST(event_id AS BLOB))=36 AND event_id GLOB '????????-????-????-????-????????????'
    AND length(replace(event_id,'-',''))=32 AND replace(event_id,'-','') NOT GLOB '*[^0-9a-f]*'
  ),
  payload_json TEXT NOT NULL CHECK(json_valid(payload_json)),
  published_at INTEGER,
  PRIMARY KEY(workspace_id,id),
  UNIQUE(workspace_id,scope_id,id),
  FOREIGN KEY(workspace_id,scope_id) REFERENCES scope(workspace_id,id),
  UNIQUE(workspace_id,scope_id,dedup_key),
  CHECK(attempts>=0 AND fencing_token>=0)
) STRICT;

CREATE TRIGGER outbox_scope_insert BEFORE INSERT ON outbox
WHEN NOT EXISTS (SELECT 1 FROM active_class WHERE workspace_id=NEW.workspace_id
  AND scope_id=NEW.scope_id AND classification=NEW.classification)
BEGIN SELECT RAISE(ABORT,'scope denied'); END;
CREATE TRIGGER outbox_scope_update BEFORE UPDATE ON outbox
WHEN NOT EXISTS (SELECT 1 FROM active_class WHERE workspace_id=NEW.workspace_id
  AND scope_id=NEW.scope_id AND classification=NEW.classification)
BEGIN SELECT RAISE(ABORT,'scope denied'); END;
CREATE TRIGGER outbox_fence BEFORE UPDATE ON outbox
WHEN NEW.fencing_token<OLD.fencing_token BEGIN SELECT RAISE(ABORT,'stale fence'); END;
CREATE TABLE audit_event (
  workspace_id TEXT NOT NULL REFERENCES workspace(id),
  id TEXT NOT NULL CHECK(
    length(CAST(id AS BLOB))=36 AND id GLOB '????????-????-????-????-????????????'
    AND length(replace(id,'-',''))=32 AND replace(id,'-','') NOT GLOB '*[^0-9a-f]*'
  ),
  scope_id TEXT NOT NULL,
  classification TEXT NOT NULL CHECK(classification IN ('public','personal','confidential','restricted')),
  actor TEXT NOT NULL,
  action TEXT NOT NULL,
  timestamp INTEGER NOT NULL,
  policy_version INTEGER NOT NULL,
  outcome TEXT NOT NULL,
  safe_digest TEXT NOT NULL,
  PRIMARY KEY(workspace_id,id),
  UNIQUE(workspace_id,scope_id,id),
  FOREIGN KEY(workspace_id,scope_id) REFERENCES scope(workspace_id,id)
) STRICT;

CREATE TRIGGER audit_event_scope_insert BEFORE INSERT ON audit_event
WHEN NOT EXISTS (SELECT 1 FROM active_class WHERE workspace_id=NEW.workspace_id
  AND scope_id=NEW.scope_id AND classification=NEW.classification)
BEGIN SELECT RAISE(ABORT,'scope denied'); END;
CREATE TRIGGER audit_event_scope_update BEFORE UPDATE ON audit_event
WHEN NOT EXISTS (SELECT 1 FROM active_class WHERE workspace_id=NEW.workspace_id
  AND scope_id=NEW.scope_id AND classification=NEW.classification)
BEGIN SELECT RAISE(ABORT,'scope denied'); END;
CREATE TRIGGER audit_preserve BEFORE UPDATE ON audit_event BEGIN SELECT RAISE(ABORT,'immutable audit'); END;
CREATE INDEX scheduled ON job(state,run_after);
CREATE INDEX pending ON approval(expires_at,decision);

CREATE TABLE lineage_node (
  workspace_id TEXT NOT NULL REFERENCES workspace(id),
  id TEXT NOT NULL CHECK(
    length(CAST(id AS BLOB))=36 AND id GLOB '????????-????-????-????-????????????'
    AND length(replace(id,'-',''))=32 AND replace(id,'-','') NOT GLOB '*[^0-9a-f]*'
  ),
  scope_id TEXT NOT NULL,
  classification TEXT NOT NULL CHECK(classification IN ('public','personal','confidential','restricted')),
  type TEXT NOT NULL,
  PRIMARY KEY(workspace_id,id),
  UNIQUE(workspace_id,scope_id,id),
  FOREIGN KEY(workspace_id,scope_id) REFERENCES scope(workspace_id,id),
  CHECK(type IN ('source_revision', 'block_revision', 'note_revision', 'claim_revision', 'chunk', 'embedding', 'run', 'evidence')),
  UNIQUE(workspace_id,scope_id,id,type)
) STRICT;

CREATE TRIGGER lineage_node_scope_insert BEFORE INSERT ON lineage_node
WHEN NOT EXISTS (SELECT 1 FROM active_class WHERE workspace_id=NEW.workspace_id
  AND scope_id=NEW.scope_id AND classification=NEW.classification)
BEGIN SELECT RAISE(ABORT,'scope denied'); END;
CREATE TRIGGER lineage_node_scope_update BEFORE UPDATE ON lineage_node
WHEN NOT EXISTS (SELECT 1 FROM active_class WHERE workspace_id=NEW.workspace_id
  AND scope_id=NEW.scope_id AND classification=NEW.classification)
BEGIN SELECT RAISE(ABORT,'scope denied'); END;
CREATE TABLE lineage_edge (
  workspace_id TEXT NOT NULL REFERENCES workspace(id),
  id TEXT NOT NULL CHECK(
    length(CAST(id AS BLOB))=36 AND id GLOB '????????-????-????-????-????????????'
    AND length(replace(id,'-',''))=32 AND replace(id,'-','') NOT GLOB '*[^0-9a-f]*'
  ),
  scope_id TEXT NOT NULL,
  classification TEXT NOT NULL CHECK(classification IN ('public','personal','confidential','restricted')),
  parent_node_id TEXT NOT NULL,
  parent_type TEXT NOT NULL,
  child_node_id TEXT NOT NULL,
  child_type TEXT NOT NULL,
  relation TEXT NOT NULL,
  created_at INTEGER NOT NULL,
  PRIMARY KEY(workspace_id,id),
  UNIQUE(workspace_id,scope_id,id),
  FOREIGN KEY(workspace_id,scope_id) REFERENCES scope(workspace_id,id),
  FOREIGN KEY(workspace_id,scope_id,parent_node_id,parent_type) REFERENCES lineage_node(workspace_id,scope_id,id,type),
  FOREIGN KEY(workspace_id,scope_id,child_node_id,child_type) REFERENCES lineage_node(workspace_id,scope_id,id,type)
) STRICT;

CREATE TRIGGER lineage_edge_scope_insert BEFORE INSERT ON lineage_edge
WHEN NOT EXISTS (SELECT 1 FROM active_class WHERE workspace_id=NEW.workspace_id
  AND scope_id=NEW.scope_id AND classification=NEW.classification)
OR EXISTS (SELECT 1 FROM lineage_node p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.parent_node_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
OR EXISTS (SELECT 1 FROM lineage_node p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.child_node_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
BEGIN SELECT RAISE(ABORT,'scope denied'); END;
CREATE TRIGGER lineage_edge_scope_update BEFORE UPDATE ON lineage_edge
WHEN NOT EXISTS (SELECT 1 FROM active_class WHERE workspace_id=NEW.workspace_id
  AND scope_id=NEW.scope_id AND classification=NEW.classification)
OR EXISTS (SELECT 1 FROM lineage_node p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.parent_node_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
OR EXISTS (SELECT 1 FROM lineage_node p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.child_node_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
BEGIN SELECT RAISE(ABORT,'scope denied'); END;
CREATE TRIGGER lineage_preserve BEFORE UPDATE ON lineage_edge BEGIN SELECT RAISE(ABORT,'immutable edge'); END;
CREATE TRIGGER lineage_dag BEFORE INSERT ON lineage_edge
WHEN EXISTS (
  WITH RECURSIVE descendants(id) AS (
    SELECT NEW.child_node_id UNION SELECT e.child_node_id FROM lineage_edge e JOIN descendants d
      ON e.parent_node_id=d.id WHERE e.workspace_id=NEW.workspace_id
  ) SELECT 1 FROM descendants WHERE id=NEW.parent_node_id
) BEGIN SELECT RAISE(ABORT,'lineage cycle'); END;

CREATE TRIGGER run_transition BEFORE UPDATE OF state ON run
WHEN NEW.state<>OLD.state AND NOT (
  (OLD.state='pending' AND NEW.state IN ('queued','blocked','cancelled')) OR
  (OLD.state='queued' AND NEW.state IN ('running','blocked','cancelled','failed')) OR
  (OLD.state='blocked' AND NEW.state IN ('queued','cancelled')) OR
  (OLD.state='running' AND NEW.state IN ('succeeded','failed','cancelled','blocked'))
) BEGIN SELECT RAISE(ABORT,'invalid run transition'); END;

CREATE TRIGGER audit_no_delete BEFORE DELETE ON audit_event
BEGIN SELECT RAISE(ABORT,'immutable audit'); END;
CREATE TRIGGER audit_no_replace BEFORE INSERT ON audit_event
WHEN EXISTS (SELECT 1 FROM audit_event WHERE workspace_id=NEW.workspace_id AND id=NEW.id)
BEGIN SELECT RAISE(ABORT,'immutable audit'); END;

-- Polymorphic references must resolve by type and exact security label.
CREATE VIEW lineage_record AS
SELECT workspace_id,id,scope_id,classification,'source_revision' AS type FROM source_revision
UNION ALL
SELECT workspace_id,id,scope_id,classification,'block_revision' AS type FROM block_revision
UNION ALL
SELECT workspace_id,id,scope_id,classification,'note_revision' AS type FROM note_revision
UNION ALL
SELECT workspace_id,id,scope_id,classification,'claim_revision' AS type FROM claim_revision
UNION ALL
SELECT workspace_id,id,scope_id,classification,'chunk' AS type FROM chunk
UNION ALL
SELECT workspace_id,id,scope_id,classification,'embedding' AS type FROM embedding
UNION ALL
SELECT workspace_id,id,scope_id,classification,'run' AS type FROM run
UNION ALL
SELECT workspace_id,id,scope_id,classification,'evidence' AS type FROM evidence;
CREATE TRIGGER lineage_register BEFORE INSERT ON lineage_node
WHEN NOT EXISTS (SELECT 1 FROM lineage_record
  WHERE workspace_id=NEW.workspace_id AND id=NEW.id AND type=NEW.type
    AND scope_id=NEW.scope_id AND classification=NEW.classification)
BEGIN SELECT RAISE(ABORT,'missing lineage record'); END;
CREATE TRIGGER lineage_fixed BEFORE UPDATE ON lineage_node
BEGIN SELECT RAISE(ABORT,'immutable lineage registration'); END;
CREATE TRIGGER lineage_validate BEFORE INSERT ON lineage_edge
WHEN NOT EXISTS (
  SELECT 1 FROM lineage_record p JOIN lineage_record c
    ON c.workspace_id=p.workspace_id AND c.scope_id=p.scope_id
  JOIN levels a ON a.label=p.classification JOIN levels b ON b.label=c.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.scope_id=NEW.scope_id
    AND p.type=NEW.parent_type AND p.id=NEW.parent_node_id
    AND c.type=NEW.child_type AND c.id=NEW.child_node_id AND b.level>=a.level
) BEGIN SELECT RAISE(ABORT,'invalid lineage endpoints'); END;
CREATE TRIGGER source_revision_registered_delete BEFORE DELETE ON source_revision
WHEN EXISTS (SELECT 1 FROM lineage_node WHERE workspace_id=OLD.workspace_id AND id=OLD.id AND type='source_revision')
BEGIN SELECT RAISE(ABORT,'registered lineage record'); END;
CREATE TRIGGER source_revision_registered_update BEFORE UPDATE OF workspace_id,id,scope_id,classification ON source_revision
WHEN EXISTS (SELECT 1 FROM lineage_node WHERE workspace_id=OLD.workspace_id AND id=OLD.id AND type='source_revision')
BEGIN SELECT RAISE(ABORT,'registered lineage record'); END;
CREATE TRIGGER block_revision_registered_delete BEFORE DELETE ON block_revision
WHEN EXISTS (SELECT 1 FROM lineage_node WHERE workspace_id=OLD.workspace_id AND id=OLD.id AND type='block_revision')
BEGIN SELECT RAISE(ABORT,'registered lineage record'); END;
CREATE TRIGGER block_revision_registered_update BEFORE UPDATE OF workspace_id,id,scope_id,classification ON block_revision
WHEN EXISTS (SELECT 1 FROM lineage_node WHERE workspace_id=OLD.workspace_id AND id=OLD.id AND type='block_revision')
BEGIN SELECT RAISE(ABORT,'registered lineage record'); END;
CREATE TRIGGER note_revision_registered_delete BEFORE DELETE ON note_revision
WHEN EXISTS (SELECT 1 FROM lineage_node WHERE workspace_id=OLD.workspace_id AND id=OLD.id AND type='note_revision')
BEGIN SELECT RAISE(ABORT,'registered lineage record'); END;
CREATE TRIGGER note_revision_registered_update BEFORE UPDATE OF workspace_id,id,scope_id,classification ON note_revision
WHEN EXISTS (SELECT 1 FROM lineage_node WHERE workspace_id=OLD.workspace_id AND id=OLD.id AND type='note_revision')
BEGIN SELECT RAISE(ABORT,'registered lineage record'); END;
CREATE TRIGGER claim_revision_registered_delete BEFORE DELETE ON claim_revision
WHEN EXISTS (SELECT 1 FROM lineage_node WHERE workspace_id=OLD.workspace_id AND id=OLD.id AND type='claim_revision')
BEGIN SELECT RAISE(ABORT,'registered lineage record'); END;
CREATE TRIGGER claim_revision_registered_update BEFORE UPDATE OF workspace_id,id,scope_id,classification ON claim_revision
WHEN EXISTS (SELECT 1 FROM lineage_node WHERE workspace_id=OLD.workspace_id AND id=OLD.id AND type='claim_revision')
BEGIN SELECT RAISE(ABORT,'registered lineage record'); END;
CREATE TRIGGER run_registered_delete BEFORE DELETE ON run
WHEN EXISTS (SELECT 1 FROM lineage_node WHERE workspace_id=OLD.workspace_id AND id=OLD.id AND type='run')
BEGIN SELECT RAISE(ABORT,'registered lineage record'); END;
CREATE TRIGGER run_registered_update BEFORE UPDATE OF workspace_id,id,scope_id,classification ON run
WHEN EXISTS (SELECT 1 FROM lineage_node WHERE workspace_id=OLD.workspace_id AND id=OLD.id AND type='run')
BEGIN SELECT RAISE(ABORT,'registered lineage record'); END;
CREATE TRIGGER evidence_registered_delete BEFORE DELETE ON evidence
WHEN EXISTS (SELECT 1 FROM lineage_node WHERE workspace_id=OLD.workspace_id AND id=OLD.id AND type='evidence')
BEGIN SELECT RAISE(ABORT,'registered lineage record'); END;
CREATE TRIGGER evidence_registered_update BEFORE UPDATE OF workspace_id,id,scope_id,classification ON evidence
WHEN EXISTS (SELECT 1 FROM lineage_node WHERE workspace_id=OLD.workspace_id AND id=OLD.id AND type='evidence')
BEGIN SELECT RAISE(ABORT,'registered lineage record'); END;

-- Parent identities and labels are stable. SQLite REPLACE can skip delete triggers.
CREATE TRIGGER policy_no_replace BEFORE INSERT ON policy
WHEN EXISTS (SELECT 1 FROM policy WHERE workspace_id=NEW.workspace_id AND (
    id=NEW.id OR
    (scope_id=NEW.scope_id AND version=NEW.version)))
BEGIN SELECT RAISE(ABORT,'existing policy'); END;
CREATE TRIGGER policy_identity BEFORE UPDATE OF workspace_id,id,scope_id,classification ON policy
WHEN NEW.workspace_id<>OLD.workspace_id OR NEW.id<>OLD.id OR NEW.scope_id<>OLD.scope_id OR NEW.classification<>OLD.classification
BEGIN SELECT RAISE(ABORT,'immutable identity or classification'); END;
CREATE TRIGGER approval_no_replace BEFORE INSERT ON approval
WHEN EXISTS (SELECT 1 FROM approval WHERE workspace_id=NEW.workspace_id AND (
    id=NEW.id))
BEGIN SELECT RAISE(ABORT,'existing approval'); END;
CREATE TRIGGER approval_identity BEFORE UPDATE OF workspace_id,id,scope_id,classification ON approval
WHEN NEW.workspace_id<>OLD.workspace_id OR NEW.id<>OLD.id OR NEW.scope_id<>OLD.scope_id OR NEW.classification<>OLD.classification
BEGIN SELECT RAISE(ABORT,'immutable identity or classification'); END;
CREATE TRIGGER model_registry_no_replace BEFORE INSERT ON model_registry
WHEN EXISTS (SELECT 1 FROM model_registry WHERE workspace_id=NEW.workspace_id AND (
    id=NEW.id))
BEGIN SELECT RAISE(ABORT,'existing model_registry'); END;
CREATE TRIGGER model_registry_identity BEFORE UPDATE OF workspace_id,id,scope_id,classification ON model_registry
WHEN NEW.workspace_id<>OLD.workspace_id OR NEW.id<>OLD.id OR NEW.scope_id<>OLD.scope_id OR NEW.classification<>OLD.classification
BEGIN SELECT RAISE(ABORT,'immutable identity or classification'); END;
CREATE TRIGGER prompt_version_no_replace BEFORE INSERT ON prompt_version
WHEN EXISTS (SELECT 1 FROM prompt_version WHERE workspace_id=NEW.workspace_id AND (
    id=NEW.id OR
    (prompt_key=NEW.prompt_key AND rev=NEW.rev)))
BEGIN SELECT RAISE(ABORT,'existing prompt_version'); END;
CREATE TRIGGER prompt_version_identity BEFORE UPDATE OF workspace_id,id,scope_id,classification ON prompt_version
WHEN NEW.workspace_id<>OLD.workspace_id OR NEW.id<>OLD.id OR NEW.scope_id<>OLD.scope_id OR NEW.classification<>OLD.classification
BEGIN SELECT RAISE(ABORT,'immutable identity or classification'); END;
CREATE TRIGGER run_no_replace BEFORE INSERT ON run
WHEN EXISTS (SELECT 1 FROM run WHERE workspace_id=NEW.workspace_id AND (
    id=NEW.id))
BEGIN SELECT RAISE(ABORT,'existing run'); END;
CREATE TRIGGER run_identity BEFORE UPDATE OF workspace_id,id,scope_id,classification ON run
WHEN NEW.workspace_id<>OLD.workspace_id OR NEW.id<>OLD.id OR NEW.scope_id<>OLD.scope_id OR NEW.classification<>OLD.classification
BEGIN SELECT RAISE(ABORT,'immutable identity or classification'); END;
CREATE TRIGGER budget_entry_no_replace BEFORE INSERT ON budget_entry
WHEN EXISTS (SELECT 1 FROM budget_entry WHERE workspace_id=NEW.workspace_id AND (
    id=NEW.id))
BEGIN SELECT RAISE(ABORT,'existing budget_entry'); END;
CREATE TRIGGER budget_entry_identity BEFORE UPDATE OF workspace_id,id,scope_id,classification ON budget_entry
WHEN NEW.workspace_id<>OLD.workspace_id OR NEW.id<>OLD.id OR NEW.scope_id<>OLD.scope_id OR NEW.classification<>OLD.classification
BEGIN SELECT RAISE(ABORT,'immutable identity or classification'); END;
