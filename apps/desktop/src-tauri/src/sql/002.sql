CREATE TABLE note (
  workspace_id TEXT NOT NULL REFERENCES workspace(id),
  id TEXT NOT NULL CHECK(
    length(CAST(id AS BLOB))=36 AND id GLOB '????????-????-????-????-????????????'
    AND length(replace(id,'-',''))=32 AND replace(id,'-','') NOT GLOB '*[^0-9a-f]*'
  ),
  scope_id TEXT NOT NULL,
  classification TEXT NOT NULL CHECK(classification IN ('public','personal','confidential','restricted')),
  collection_id TEXT,
  status TEXT NOT NULL,
  title TEXT NOT NULL,
  head_revision_id TEXT,
  deleted_at INTEGER,
  PRIMARY KEY(workspace_id,id),
  UNIQUE(workspace_id,scope_id,id),
  FOREIGN KEY(workspace_id,scope_id) REFERENCES scope(workspace_id,id),
  FOREIGN KEY(workspace_id,scope_id,collection_id) REFERENCES collection(workspace_id,scope_id,id),
  FOREIGN KEY(workspace_id,id,head_revision_id) REFERENCES note_revision(workspace_id,note_id,id)
) STRICT;

CREATE TRIGGER note_scope_insert BEFORE INSERT ON note
WHEN NOT EXISTS (SELECT 1 FROM active_class WHERE workspace_id=NEW.workspace_id
  AND scope_id=NEW.scope_id AND classification=NEW.classification)
OR EXISTS (SELECT 1 FROM collection p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.collection_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
BEGIN SELECT RAISE(ABORT,'scope denied'); END;
CREATE TRIGGER note_scope_update BEFORE UPDATE ON note
WHEN NOT EXISTS (SELECT 1 FROM active_class WHERE workspace_id=NEW.workspace_id
  AND scope_id=NEW.scope_id AND classification=NEW.classification)
OR EXISTS (SELECT 1 FROM collection p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.collection_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
BEGIN SELECT RAISE(ABORT,'scope denied'); END;
CREATE TABLE note_revision (
  workspace_id TEXT NOT NULL REFERENCES workspace(id),
  id TEXT NOT NULL CHECK(
    length(CAST(id AS BLOB))=36 AND id GLOB '????????-????-????-????-????????????'
    AND length(replace(id,'-',''))=32 AND replace(id,'-','') NOT GLOB '*[^0-9a-f]*'
  ),
  scope_id TEXT NOT NULL,
  classification TEXT NOT NULL CHECK(classification IN ('public','personal','confidential','restricted')),
  note_id TEXT NOT NULL,
  rev INTEGER NOT NULL,
  base_revision_id TEXT,
  created_at INTEGER NOT NULL,
  actor_kind TEXT NOT NULL,
  title TEXT NOT NULL,
  content_hash TEXT NOT NULL,
  PRIMARY KEY(workspace_id,id),
  UNIQUE(workspace_id,scope_id,id),
  FOREIGN KEY(workspace_id,scope_id) REFERENCES scope(workspace_id,id),
  FOREIGN KEY(workspace_id,scope_id,note_id) REFERENCES note(workspace_id,scope_id,id),
  UNIQUE(workspace_id,note_id,id),
  UNIQUE(workspace_id,note_id,rev),
  CHECK(rev>0),
  FOREIGN KEY(workspace_id,note_id,base_revision_id) REFERENCES note_revision(workspace_id,note_id,id)
) STRICT;

CREATE TRIGGER note_revision_scope_insert BEFORE INSERT ON note_revision
WHEN NOT EXISTS (SELECT 1 FROM active_class WHERE workspace_id=NEW.workspace_id
  AND scope_id=NEW.scope_id AND classification=NEW.classification)
OR EXISTS (SELECT 1 FROM note p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.note_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
OR EXISTS (SELECT 1 FROM note_revision p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.base_revision_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
BEGIN SELECT RAISE(ABORT,'scope denied'); END;
CREATE TRIGGER note_revision_scope_update BEFORE UPDATE ON note_revision
WHEN NOT EXISTS (SELECT 1 FROM active_class WHERE workspace_id=NEW.workspace_id
  AND scope_id=NEW.scope_id AND classification=NEW.classification)
OR EXISTS (SELECT 1 FROM note p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.note_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
OR EXISTS (SELECT 1 FROM note_revision p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.base_revision_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
BEGIN SELECT RAISE(ABORT,'scope denied'); END;
CREATE TABLE block (
  workspace_id TEXT NOT NULL REFERENCES workspace(id),
  id TEXT NOT NULL CHECK(
    length(CAST(id AS BLOB))=36 AND id GLOB '????????-????-????-????-????????????'
    AND length(replace(id,'-',''))=32 AND replace(id,'-','') NOT GLOB '*[^0-9a-f]*'
  ),
  scope_id TEXT NOT NULL,
  classification TEXT NOT NULL CHECK(classification IN ('public','personal','confidential','restricted')),
  note_id TEXT NOT NULL,
  parent_block_id TEXT,
  type TEXT NOT NULL,
  head_revision_id TEXT,
  deleted_at INTEGER,
  PRIMARY KEY(workspace_id,id),
  UNIQUE(workspace_id,scope_id,id),
  FOREIGN KEY(workspace_id,scope_id) REFERENCES scope(workspace_id,id),
  FOREIGN KEY(workspace_id,scope_id,note_id) REFERENCES note(workspace_id,scope_id,id),
  UNIQUE(workspace_id,note_id,id),
  FOREIGN KEY(workspace_id,note_id,parent_block_id) REFERENCES block(workspace_id,note_id,id),
  FOREIGN KEY(workspace_id,id,head_revision_id) REFERENCES block_revision(workspace_id,block_id,id)
) STRICT;

CREATE TRIGGER block_scope_insert BEFORE INSERT ON block
WHEN NOT EXISTS (SELECT 1 FROM active_class WHERE workspace_id=NEW.workspace_id
  AND scope_id=NEW.scope_id AND classification=NEW.classification)
OR EXISTS (SELECT 1 FROM note p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.note_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
OR EXISTS (SELECT 1 FROM block p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.parent_block_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
BEGIN SELECT RAISE(ABORT,'scope denied'); END;
CREATE TRIGGER block_scope_update BEFORE UPDATE ON block
WHEN NOT EXISTS (SELECT 1 FROM active_class WHERE workspace_id=NEW.workspace_id
  AND scope_id=NEW.scope_id AND classification=NEW.classification)
OR EXISTS (SELECT 1 FROM note p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.note_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
OR EXISTS (SELECT 1 FROM block p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.parent_block_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
BEGIN SELECT RAISE(ABORT,'scope denied'); END;
CREATE TRIGGER block_cycle_insert BEFORE INSERT ON block
WHEN NEW.parent_block_id IS NOT NULL AND EXISTS (
  WITH RECURSIVE ancestors(id) AS (
    SELECT NEW.parent_block_id UNION SELECT t.parent_block_id FROM block t JOIN ancestors a ON t.id=a.id
    WHERE t.workspace_id=NEW.workspace_id
  ) SELECT 1 FROM ancestors WHERE id=NEW.id
) BEGIN SELECT RAISE(ABORT,'cycle'); END;
CREATE TRIGGER block_cycle_update BEFORE UPDATE ON block
WHEN NEW.parent_block_id IS NOT NULL AND EXISTS (
  WITH RECURSIVE ancestors(id) AS (
    SELECT NEW.parent_block_id UNION SELECT t.parent_block_id FROM block t JOIN ancestors a ON t.id=a.id
    WHERE t.workspace_id=NEW.workspace_id
  ) SELECT 1 FROM ancestors WHERE id=NEW.id
) BEGIN SELECT RAISE(ABORT,'cycle'); END;
CREATE TABLE block_revision (
  workspace_id TEXT NOT NULL REFERENCES workspace(id),
  id TEXT NOT NULL CHECK(
    length(CAST(id AS BLOB))=36 AND id GLOB '????????-????-????-????-????????????'
    AND length(replace(id,'-',''))=32 AND replace(id,'-','') NOT GLOB '*[^0-9a-f]*'
  ),
  scope_id TEXT NOT NULL,
  classification TEXT NOT NULL CHECK(classification IN ('public','personal','confidential','restricted')),
  note_id TEXT NOT NULL,
  block_id TEXT NOT NULL,
  note_revision_id TEXT NOT NULL,
  rev INTEGER NOT NULL,
  position INTEGER NOT NULL,
  content_json TEXT NOT NULL CHECK(json_valid(content_json)),
  content_hash TEXT NOT NULL,
  created_at INTEGER NOT NULL,
  PRIMARY KEY(workspace_id,id),
  UNIQUE(workspace_id,scope_id,id),
  FOREIGN KEY(workspace_id,scope_id) REFERENCES scope(workspace_id,id),
  FOREIGN KEY(workspace_id,scope_id,note_id) REFERENCES note(workspace_id,scope_id,id),
  UNIQUE(workspace_id,block_id,id),
  UNIQUE(workspace_id,block_id,rev),
  CHECK(rev>0),
  FOREIGN KEY(workspace_id,note_id,block_id) REFERENCES block(workspace_id,note_id,id),
  FOREIGN KEY(workspace_id,note_id,note_revision_id) REFERENCES note_revision(workspace_id,note_id,id)
) STRICT;

CREATE TRIGGER block_revision_scope_insert BEFORE INSERT ON block_revision
WHEN NOT EXISTS (SELECT 1 FROM active_class WHERE workspace_id=NEW.workspace_id
  AND scope_id=NEW.scope_id AND classification=NEW.classification)
OR EXISTS (SELECT 1 FROM note p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.note_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
OR EXISTS (SELECT 1 FROM block p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.block_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
OR EXISTS (SELECT 1 FROM note_revision p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.note_revision_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
BEGIN SELECT RAISE(ABORT,'scope denied'); END;
CREATE TRIGGER block_revision_scope_update BEFORE UPDATE ON block_revision
WHEN NOT EXISTS (SELECT 1 FROM active_class WHERE workspace_id=NEW.workspace_id
  AND scope_id=NEW.scope_id AND classification=NEW.classification)
OR EXISTS (SELECT 1 FROM note p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.note_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
OR EXISTS (SELECT 1 FROM block p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.block_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
OR EXISTS (SELECT 1 FROM note_revision p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.note_revision_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
BEGIN SELECT RAISE(ABORT,'scope denied'); END;
CREATE TABLE entity (
  workspace_id TEXT NOT NULL REFERENCES workspace(id),
  id TEXT NOT NULL CHECK(
    length(CAST(id AS BLOB))=36 AND id GLOB '????????-????-????-????-????????????'
    AND length(replace(id,'-',''))=32 AND replace(id,'-','') NOT GLOB '*[^0-9a-f]*'
  ),
  scope_id TEXT NOT NULL,
  classification TEXT NOT NULL CHECK(classification IN ('public','personal','confidential','restricted')),
  kind TEXT NOT NULL,
  canonical_label TEXT NOT NULL,
  status TEXT NOT NULL,
  merged_into_id TEXT,
  PRIMARY KEY(workspace_id,id),
  UNIQUE(workspace_id,scope_id,id),
  FOREIGN KEY(workspace_id,scope_id) REFERENCES scope(workspace_id,id),
  FOREIGN KEY(workspace_id,scope_id,merged_into_id) REFERENCES entity(workspace_id,scope_id,id)
) STRICT;

CREATE TRIGGER entity_scope_insert BEFORE INSERT ON entity
WHEN NOT EXISTS (SELECT 1 FROM active_class WHERE workspace_id=NEW.workspace_id
  AND scope_id=NEW.scope_id AND classification=NEW.classification)
OR EXISTS (SELECT 1 FROM entity p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.merged_into_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
BEGIN SELECT RAISE(ABORT,'scope denied'); END;
CREATE TRIGGER entity_scope_update BEFORE UPDATE ON entity
WHEN NOT EXISTS (SELECT 1 FROM active_class WHERE workspace_id=NEW.workspace_id
  AND scope_id=NEW.scope_id AND classification=NEW.classification)
OR EXISTS (SELECT 1 FROM entity p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.merged_into_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
BEGIN SELECT RAISE(ABORT,'scope denied'); END;
CREATE TABLE claim (
  workspace_id TEXT NOT NULL REFERENCES workspace(id),
  id TEXT NOT NULL CHECK(
    length(CAST(id AS BLOB))=36 AND id GLOB '????????-????-????-????-????????????'
    AND length(replace(id,'-',''))=32 AND replace(id,'-','') NOT GLOB '*[^0-9a-f]*'
  ),
  scope_id TEXT NOT NULL,
  classification TEXT NOT NULL CHECK(classification IN ('public','personal','confidential','restricted')),
  subject_entity_id TEXT,
  predicate TEXT NOT NULL,
  deleted_at INTEGER,
  PRIMARY KEY(workspace_id,id),
  UNIQUE(workspace_id,scope_id,id),
  FOREIGN KEY(workspace_id,scope_id) REFERENCES scope(workspace_id,id),
  FOREIGN KEY(workspace_id,scope_id,subject_entity_id) REFERENCES entity(workspace_id,scope_id,id)
) STRICT;

CREATE TRIGGER claim_scope_insert BEFORE INSERT ON claim
WHEN NOT EXISTS (SELECT 1 FROM active_class WHERE workspace_id=NEW.workspace_id
  AND scope_id=NEW.scope_id AND classification=NEW.classification)
OR EXISTS (SELECT 1 FROM entity p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.subject_entity_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
BEGIN SELECT RAISE(ABORT,'scope denied'); END;
CREATE TRIGGER claim_scope_update BEFORE UPDATE ON claim
WHEN NOT EXISTS (SELECT 1 FROM active_class WHERE workspace_id=NEW.workspace_id
  AND scope_id=NEW.scope_id AND classification=NEW.classification)
OR EXISTS (SELECT 1 FROM entity p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.subject_entity_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
BEGIN SELECT RAISE(ABORT,'scope denied'); END;
CREATE TABLE claim_revision (
  workspace_id TEXT NOT NULL REFERENCES workspace(id),
  id TEXT NOT NULL CHECK(
    length(CAST(id AS BLOB))=36 AND id GLOB '????????-????-????-????-????????????'
    AND length(replace(id,'-',''))=32 AND replace(id,'-','') NOT GLOB '*[^0-9a-f]*'
  ),
  scope_id TEXT NOT NULL,
  classification TEXT NOT NULL CHECK(classification IN ('public','personal','confidential','restricted')),
  claim_id TEXT NOT NULL,
  version INTEGER NOT NULL,
  valid_mode TEXT NOT NULL,
  valid_from INTEGER,
  valid_until INTEGER,
  recorded_from INTEGER NOT NULL,
  recorded_until INTEGER,
  supersedes_id TEXT,
  value_json TEXT NOT NULL CHECK(json_valid(value_json)),
  kind TEXT NOT NULL,
  status TEXT NOT NULL,
  run_id TEXT,
  quality_json TEXT NOT NULL CHECK(json_valid(quality_json)),
  PRIMARY KEY(workspace_id,id),
  UNIQUE(workspace_id,scope_id,id),
  FOREIGN KEY(workspace_id,scope_id) REFERENCES scope(workspace_id,id),
  FOREIGN KEY(workspace_id,scope_id,claim_id) REFERENCES claim(workspace_id,scope_id,id),
  FOREIGN KEY(workspace_id,scope_id,supersedes_id) REFERENCES claim_revision(workspace_id,scope_id,id),
  FOREIGN KEY(workspace_id,scope_id,run_id) REFERENCES run(workspace_id,scope_id,id),
  UNIQUE(workspace_id,claim_id,version),
  CHECK(version>0),
  CHECK(valid_mode IN ('known_interval', 'unbounded_asserted', 'unknown')),
  CHECK((valid_mode='known_interval')=(valid_from IS NOT NULL)),
  CHECK(valid_mode!='unknown' OR valid_until IS NULL),
  CHECK(valid_until>valid_from),
  CHECK(recorded_until>recorded_from),
  CHECK(kind IN ('original_statement', 'extraction', 'inference', 'hypothesis', 'decision', 'occurrence', 'preference', 'task')),
  CHECK(status IN ('candidate', 'supported', 'confirmed', 'conflict', 'rejected', 'superseded', 'expired', 'revoked'))
) STRICT;

CREATE TRIGGER claim_revision_scope_insert BEFORE INSERT ON claim_revision
WHEN NOT EXISTS (SELECT 1 FROM active_class WHERE workspace_id=NEW.workspace_id
  AND scope_id=NEW.scope_id AND classification=NEW.classification)
OR EXISTS (SELECT 1 FROM claim p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.claim_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
OR EXISTS (SELECT 1 FROM claim_revision p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.supersedes_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
OR EXISTS (SELECT 1 FROM run p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.run_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
BEGIN SELECT RAISE(ABORT,'scope denied'); END;
CREATE TRIGGER claim_revision_scope_update BEFORE UPDATE ON claim_revision
WHEN NOT EXISTS (SELECT 1 FROM active_class WHERE workspace_id=NEW.workspace_id
  AND scope_id=NEW.scope_id AND classification=NEW.classification)
OR EXISTS (SELECT 1 FROM claim p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.claim_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
OR EXISTS (SELECT 1 FROM claim_revision p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.supersedes_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
OR EXISTS (SELECT 1 FROM run p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.run_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
BEGIN SELECT RAISE(ABORT,'scope denied'); END;
CREATE UNIQUE INDEX one_open_revision ON claim_revision(workspace_id,claim_id) WHERE recorded_until IS NULL;
CREATE INDEX history ON claim_revision(workspace_id,claim_id,recorded_from);
CREATE TRIGGER no_overlap BEFORE INSERT ON claim_revision
WHEN EXISTS (SELECT 1 FROM claim_revision r
  WHERE r.workspace_id=NEW.workspace_id AND r.claim_id=NEW.claim_id
    AND (r.recorded_until IS NULL OR NEW.recorded_from<r.recorded_until)
    AND (NEW.recorded_until IS NULL OR r.recorded_from<NEW.recorded_until))
BEGIN SELECT RAISE(ABORT,'overlapping knowledge intervals'); END;
CREATE TRIGGER close_once BEFORE UPDATE ON claim_revision
WHEN OLD.recorded_until IS NOT NULL OR NEW.recorded_until IS NULL
BEGIN SELECT RAISE(ABORT,'only open revisions may close'); END;
CREATE TRIGGER preserve_claim BEFORE UPDATE OF workspace_id,id,scope_id,classification,claim_id,version,
  valid_mode,valid_from,valid_until,recorded_from,supersedes_id,value_json,kind,status,run_id,quality_json ON claim_revision
BEGIN SELECT RAISE(ABORT,'immutable revision'); END;

CREATE TABLE evidence (
  workspace_id TEXT NOT NULL REFERENCES workspace(id),
  id TEXT NOT NULL CHECK(
    length(CAST(id AS BLOB))=36 AND id GLOB '????????-????-????-????-????????????'
    AND length(replace(id,'-',''))=32 AND replace(id,'-','') NOT GLOB '*[^0-9a-f]*'
  ),
  scope_id TEXT NOT NULL,
  classification TEXT NOT NULL CHECK(classification IN ('public','personal','confidential','restricted')),
  claim_revision_id TEXT NOT NULL,
  source_revision_id TEXT NOT NULL,
  chunk_id TEXT,
  locator_json TEXT NOT NULL CHECK(json_valid(locator_json)),
  quote_hash TEXT NOT NULL,
  role TEXT NOT NULL,
  root_source_id TEXT NOT NULL,
  PRIMARY KEY(workspace_id,id),
  UNIQUE(workspace_id,scope_id,id),
  FOREIGN KEY(workspace_id,scope_id) REFERENCES scope(workspace_id,id),
  FOREIGN KEY(workspace_id,scope_id,claim_revision_id) REFERENCES claim_revision(workspace_id,scope_id,id),
  CHECK(role IN ('support', 'refute')),
  FOREIGN KEY(workspace_id,scope_id,source_revision_id,root_source_id) REFERENCES source_revision(workspace_id,scope_id,id,source_id),
  FOREIGN KEY(workspace_id,scope_id,chunk_id,source_revision_id,locator_json) REFERENCES chunk(workspace_id,scope_id,id,source_revision_id,locator_json)
) STRICT;

CREATE TRIGGER evidence_scope_insert BEFORE INSERT ON evidence
WHEN NOT EXISTS (SELECT 1 FROM active_class WHERE workspace_id=NEW.workspace_id
  AND scope_id=NEW.scope_id AND classification=NEW.classification)
OR EXISTS (SELECT 1 FROM claim_revision p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.claim_revision_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
OR EXISTS (SELECT 1 FROM source_revision p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.source_revision_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
OR EXISTS (SELECT 1 FROM chunk p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.chunk_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
OR EXISTS (SELECT 1 FROM source p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.root_source_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
BEGIN SELECT RAISE(ABORT,'scope denied'); END;
CREATE TRIGGER evidence_scope_update BEFORE UPDATE ON evidence
WHEN NOT EXISTS (SELECT 1 FROM active_class WHERE workspace_id=NEW.workspace_id
  AND scope_id=NEW.scope_id AND classification=NEW.classification)
OR EXISTS (SELECT 1 FROM claim_revision p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.claim_revision_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
OR EXISTS (SELECT 1 FROM source_revision p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.source_revision_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
OR EXISTS (SELECT 1 FROM chunk p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.chunk_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
OR EXISTS (SELECT 1 FROM source p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.root_source_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
BEGIN SELECT RAISE(ABORT,'scope denied'); END;
CREATE TABLE relation (
  workspace_id TEXT NOT NULL REFERENCES workspace(id),
  id TEXT NOT NULL CHECK(
    length(CAST(id AS BLOB))=36 AND id GLOB '????????-????-????-????-????????????'
    AND length(replace(id,'-',''))=32 AND replace(id,'-','') NOT GLOB '*[^0-9a-f]*'
  ),
  scope_id TEXT NOT NULL,
  classification TEXT NOT NULL CHECK(classification IN ('public','personal','confidential','restricted')),
  from_entity_id TEXT NOT NULL,
  to_entity_id TEXT NOT NULL,
  kind TEXT NOT NULL,
  evidence_id TEXT,
  status TEXT NOT NULL,
  PRIMARY KEY(workspace_id,id),
  UNIQUE(workspace_id,scope_id,id),
  FOREIGN KEY(workspace_id,scope_id) REFERENCES scope(workspace_id,id),
  FOREIGN KEY(workspace_id,scope_id,from_entity_id) REFERENCES entity(workspace_id,scope_id,id),
  FOREIGN KEY(workspace_id,scope_id,to_entity_id) REFERENCES entity(workspace_id,scope_id,id),
  FOREIGN KEY(workspace_id,scope_id,evidence_id) REFERENCES evidence(workspace_id,scope_id,id),
  CHECK(evidence_id IS NOT NULL OR status='candidate')
) STRICT;

CREATE TRIGGER relation_scope_insert BEFORE INSERT ON relation
WHEN NOT EXISTS (SELECT 1 FROM active_class WHERE workspace_id=NEW.workspace_id
  AND scope_id=NEW.scope_id AND classification=NEW.classification)
OR EXISTS (SELECT 1 FROM entity p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.from_entity_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
OR EXISTS (SELECT 1 FROM entity p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.to_entity_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
OR EXISTS (SELECT 1 FROM evidence p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.evidence_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
BEGIN SELECT RAISE(ABORT,'scope denied'); END;
CREATE TRIGGER relation_scope_update BEFORE UPDATE ON relation
WHEN NOT EXISTS (SELECT 1 FROM active_class WHERE workspace_id=NEW.workspace_id
  AND scope_id=NEW.scope_id AND classification=NEW.classification)
OR EXISTS (SELECT 1 FROM entity p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.from_entity_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
OR EXISTS (SELECT 1 FROM entity p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.to_entity_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
OR EXISTS (SELECT 1 FROM evidence p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.evidence_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
BEGIN SELECT RAISE(ABORT,'scope denied'); END;

-- Parent identities and labels are stable. SQLite REPLACE can skip delete triggers.
CREATE TRIGGER note_no_replace BEFORE INSERT ON note
WHEN EXISTS (SELECT 1 FROM note WHERE workspace_id=NEW.workspace_id AND (
    id=NEW.id))
BEGIN SELECT RAISE(ABORT,'existing note'); END;
CREATE TRIGGER note_identity BEFORE UPDATE OF workspace_id,id,scope_id,classification ON note
WHEN NEW.workspace_id<>OLD.workspace_id OR NEW.id<>OLD.id OR NEW.scope_id<>OLD.scope_id OR NEW.classification<>OLD.classification
BEGIN SELECT RAISE(ABORT,'immutable identity or classification'); END;
CREATE TRIGGER note_revision_no_replace BEFORE INSERT ON note_revision
WHEN EXISTS (SELECT 1 FROM note_revision WHERE workspace_id=NEW.workspace_id AND (
    id=NEW.id OR
    (note_id=NEW.note_id AND rev=NEW.rev)))
BEGIN SELECT RAISE(ABORT,'existing note_revision'); END;
CREATE TRIGGER note_revision_immutable BEFORE UPDATE ON note_revision
BEGIN SELECT RAISE(ABORT,'immutable note_revision'); END;
CREATE TRIGGER block_no_replace BEFORE INSERT ON block
WHEN EXISTS (SELECT 1 FROM block WHERE workspace_id=NEW.workspace_id AND (
    id=NEW.id))
BEGIN SELECT RAISE(ABORT,'existing block'); END;
CREATE TRIGGER block_identity BEFORE UPDATE OF workspace_id,id,scope_id,classification ON block
WHEN NEW.workspace_id<>OLD.workspace_id OR NEW.id<>OLD.id OR NEW.scope_id<>OLD.scope_id OR NEW.classification<>OLD.classification
BEGIN SELECT RAISE(ABORT,'immutable identity or classification'); END;
CREATE TRIGGER block_revision_no_replace BEFORE INSERT ON block_revision
WHEN EXISTS (SELECT 1 FROM block_revision WHERE workspace_id=NEW.workspace_id AND (
    id=NEW.id OR
    (block_id=NEW.block_id AND rev=NEW.rev)))
BEGIN SELECT RAISE(ABORT,'existing block_revision'); END;
CREATE TRIGGER block_revision_immutable BEFORE UPDATE ON block_revision
BEGIN SELECT RAISE(ABORT,'immutable block_revision'); END;
CREATE TRIGGER entity_no_replace BEFORE INSERT ON entity
WHEN EXISTS (SELECT 1 FROM entity WHERE workspace_id=NEW.workspace_id AND (
    id=NEW.id))
BEGIN SELECT RAISE(ABORT,'existing entity'); END;
CREATE TRIGGER entity_identity BEFORE UPDATE OF workspace_id,id,scope_id,classification ON entity
WHEN NEW.workspace_id<>OLD.workspace_id OR NEW.id<>OLD.id OR NEW.scope_id<>OLD.scope_id OR NEW.classification<>OLD.classification
BEGIN SELECT RAISE(ABORT,'immutable identity or classification'); END;
CREATE TRIGGER claim_no_replace BEFORE INSERT ON claim
WHEN EXISTS (SELECT 1 FROM claim WHERE workspace_id=NEW.workspace_id AND (
    id=NEW.id))
BEGIN SELECT RAISE(ABORT,'existing claim'); END;
CREATE TRIGGER claim_identity BEFORE UPDATE OF workspace_id,id,scope_id,classification ON claim
WHEN NEW.workspace_id<>OLD.workspace_id OR NEW.id<>OLD.id OR NEW.scope_id<>OLD.scope_id OR NEW.classification<>OLD.classification
BEGIN SELECT RAISE(ABORT,'immutable identity or classification'); END;
CREATE TRIGGER claim_revision_no_replace BEFORE INSERT ON claim_revision
WHEN EXISTS (SELECT 1 FROM claim_revision WHERE workspace_id=NEW.workspace_id AND (
    id=NEW.id OR
    (claim_id=NEW.claim_id AND version=NEW.version) OR
    (claim_id=NEW.claim_id AND NEW.recorded_until IS NULL AND recorded_until IS NULL)))
BEGIN SELECT RAISE(ABORT,'existing claim_revision'); END;
CREATE TRIGGER evidence_no_replace BEFORE INSERT ON evidence
WHEN EXISTS (SELECT 1 FROM evidence WHERE workspace_id=NEW.workspace_id AND (
    id=NEW.id))
BEGIN SELECT RAISE(ABORT,'existing evidence'); END;
CREATE TRIGGER evidence_immutable BEFORE UPDATE ON evidence
BEGIN SELECT RAISE(ABORT,'immutable evidence'); END;
