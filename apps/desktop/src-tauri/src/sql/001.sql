CREATE TABLE schema_version(version INTEGER PRIMARY KEY CHECK(version>0), checksum BLOB NOT NULL) STRICT;
CREATE TABLE workspace(
  id TEXT PRIMARY KEY CHECK(
    length(CAST(id AS BLOB))=36 AND id GLOB '????????-????-????-????-????????????'
    AND length(replace(id,'-',''))=32 AND replace(id,'-','') NOT GLOB '*[^0-9a-f]*'
  ), label TEXT NOT NULL, created_at INTEGER NOT NULL,
  retention_profile_id TEXT CHECK(
    length(CAST(retention_profile_id AS BLOB))=36 AND retention_profile_id GLOB '????????-????-????-????-????????????'
    AND length(replace(retention_profile_id,'-',''))=32 AND replace(retention_profile_id,'-','') NOT GLOB '*[^0-9a-f]*'
  ), active INTEGER NOT NULL CHECK(active IN (0,1))
) STRICT;
CREATE TABLE scope (
  workspace_id TEXT NOT NULL REFERENCES workspace(id),
  id TEXT NOT NULL CHECK(
    length(CAST(id AS BLOB))=36 AND id GLOB '????????-????-????-????-????????????'
    AND length(replace(id,'-',''))=32 AND replace(id,'-','') NOT GLOB '*[^0-9a-f]*'
  ),
  label TEXT NOT NULL,
  zone TEXT NOT NULL,
  class_max TEXT NOT NULL,
  revoked_at INTEGER,
  PRIMARY KEY(workspace_id,id),
  CHECK(zone IN ('local', 'agent')),
  CHECK(class_max IN ('public', 'personal', 'confidential', 'restricted'))
) STRICT;

CREATE VIEW levels(label,level) AS VALUES ('public',0),('personal',1),('confidential',2),('restricted',3);
CREATE VIEW active_class AS
SELECT s.workspace_id,s.id AS scope_id,c.label AS classification
FROM scope s JOIN workspace w ON w.id=s.workspace_id
JOIN levels m ON m.label=s.class_max JOIN levels c ON c.level<=m.level
WHERE w.active=1 AND s.revoked_at IS NULL AND (s.zone='local' OR c.level<2);

CREATE TABLE device (
  workspace_id TEXT NOT NULL REFERENCES workspace(id),
  id TEXT NOT NULL CHECK(
    length(CAST(id AS BLOB))=36 AND id GLOB '????????-????-????-????-????????????'
    AND length(replace(id,'-',''))=32 AND replace(id,'-','') NOT GLOB '*[^0-9a-f]*'
  ),
  label TEXT NOT NULL,
  public_key BLOB NOT NULL,
  registered_at INTEGER NOT NULL,
  last_seen_at INTEGER,
  revoked_at INTEGER,
  PRIMARY KEY(workspace_id,id)
) STRICT;

CREATE TABLE consent (
  workspace_id TEXT NOT NULL REFERENCES workspace(id),
  id TEXT NOT NULL CHECK(
    length(CAST(id AS BLOB))=36 AND id GLOB '????????-????-????-????-????????????'
    AND length(replace(id,'-',''))=32 AND replace(id,'-','') NOT GLOB '*[^0-9a-f]*'
  ),
  purpose TEXT NOT NULL,
  subject TEXT NOT NULL,
  actor TEXT NOT NULL,
  scopes_json TEXT NOT NULL CHECK(json_valid(scopes_json)),
  granted_at INTEGER NOT NULL,
  expires_at INTEGER,
  revoked_at INTEGER,
  policy_version INTEGER NOT NULL,
  PRIMARY KEY(workspace_id,id),
  CHECK(expires_at IS NULL OR expires_at>granted_at)
) STRICT;

CREATE TABLE connector (
  workspace_id TEXT NOT NULL REFERENCES workspace(id),
  id TEXT NOT NULL CHECK(
    length(CAST(id AS BLOB))=36 AND id GLOB '????????-????-????-????-????????????'
    AND length(replace(id,'-',''))=32 AND replace(id,'-','') NOT GLOB '*[^0-9a-f]*'
  ),
  scope_id TEXT NOT NULL,
  classification TEXT NOT NULL CHECK(classification IN ('public','personal','confidential','restricted')),
  provider TEXT NOT NULL,
  account_alias TEXT NOT NULL,
  credential_ref TEXT,
  cursor TEXT,
  state TEXT NOT NULL,
  consent_id TEXT NOT NULL,
  PRIMARY KEY(workspace_id,id),
  UNIQUE(workspace_id,scope_id,id),
  FOREIGN KEY(workspace_id,scope_id) REFERENCES scope(workspace_id,id),
  FOREIGN KEY(workspace_id,consent_id) REFERENCES consent(workspace_id,id)
) STRICT;

CREATE TRIGGER connector_scope_insert BEFORE INSERT ON connector
WHEN NOT EXISTS (SELECT 1 FROM active_class WHERE workspace_id=NEW.workspace_id
  AND scope_id=NEW.scope_id AND classification=NEW.classification)
BEGIN SELECT RAISE(ABORT,'scope denied'); END;
CREATE TRIGGER connector_scope_update BEFORE UPDATE ON connector
WHEN NOT EXISTS (SELECT 1 FROM active_class WHERE workspace_id=NEW.workspace_id
  AND scope_id=NEW.scope_id AND classification=NEW.classification)
BEGIN SELECT RAISE(ABORT,'scope denied'); END;
CREATE TABLE collection (
  workspace_id TEXT NOT NULL REFERENCES workspace(id),
  id TEXT NOT NULL CHECK(
    length(CAST(id AS BLOB))=36 AND id GLOB '????????-????-????-????-????????????'
    AND length(replace(id,'-',''))=32 AND replace(id,'-','') NOT GLOB '*[^0-9a-f]*'
  ),
  scope_id TEXT NOT NULL,
  classification TEXT NOT NULL CHECK(classification IN ('public','personal','confidential','restricted')),
  parent_id TEXT,
  name TEXT NOT NULL,
  routing_rule_id TEXT CHECK(
    length(CAST(routing_rule_id AS BLOB))=36 AND routing_rule_id GLOB '????????-????-????-????-????????????'
    AND length(replace(routing_rule_id,'-',''))=32 AND replace(routing_rule_id,'-','') NOT GLOB '*[^0-9a-f]*'
  ),
  deleted_at INTEGER,
  PRIMARY KEY(workspace_id,id),
  UNIQUE(workspace_id,scope_id,id),
  FOREIGN KEY(workspace_id,scope_id) REFERENCES scope(workspace_id,id),
  FOREIGN KEY(workspace_id,scope_id,parent_id) REFERENCES collection(workspace_id,scope_id,id)
) STRICT;

CREATE TRIGGER collection_scope_insert BEFORE INSERT ON collection
WHEN NOT EXISTS (SELECT 1 FROM active_class WHERE workspace_id=NEW.workspace_id
  AND scope_id=NEW.scope_id AND classification=NEW.classification)
OR EXISTS (SELECT 1 FROM collection p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.parent_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
BEGIN SELECT RAISE(ABORT,'scope denied'); END;
CREATE TRIGGER collection_scope_update BEFORE UPDATE ON collection
WHEN NOT EXISTS (SELECT 1 FROM active_class WHERE workspace_id=NEW.workspace_id
  AND scope_id=NEW.scope_id AND classification=NEW.classification)
OR EXISTS (SELECT 1 FROM collection p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.parent_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
BEGIN SELECT RAISE(ABORT,'scope denied'); END;
CREATE TRIGGER collection_cycle_insert BEFORE INSERT ON collection
WHEN NEW.parent_id IS NOT NULL AND EXISTS (
  WITH RECURSIVE ancestors(id) AS (
    SELECT NEW.parent_id UNION SELECT t.parent_id FROM collection t JOIN ancestors a ON t.id=a.id
    WHERE t.workspace_id=NEW.workspace_id
  ) SELECT 1 FROM ancestors WHERE id=NEW.id
) BEGIN SELECT RAISE(ABORT,'cycle'); END;
CREATE TRIGGER collection_cycle_update BEFORE UPDATE ON collection
WHEN NEW.parent_id IS NOT NULL AND EXISTS (
  WITH RECURSIVE ancestors(id) AS (
    SELECT NEW.parent_id UNION SELECT t.parent_id FROM collection t JOIN ancestors a ON t.id=a.id
    WHERE t.workspace_id=NEW.workspace_id
  ) SELECT 1 FROM ancestors WHERE id=NEW.id
) BEGIN SELECT RAISE(ABORT,'cycle'); END;
CREATE TABLE source (
  workspace_id TEXT NOT NULL REFERENCES workspace(id),
  id TEXT NOT NULL CHECK(
    length(CAST(id AS BLOB))=36 AND id GLOB '????????-????-????-????-????????????'
    AND length(replace(id,'-',''))=32 AND replace(id,'-','') NOT GLOB '*[^0-9a-f]*'
  ),
  scope_id TEXT NOT NULL,
  classification TEXT NOT NULL CHECK(classification IN ('public','personal','confidential','restricted')),
  kind TEXT NOT NULL,
  external_ref TEXT,
  connector_id TEXT,
  created_at INTEGER NOT NULL,
  deleted_at INTEGER,
  PRIMARY KEY(workspace_id,id),
  UNIQUE(workspace_id,scope_id,id),
  FOREIGN KEY(workspace_id,scope_id) REFERENCES scope(workspace_id,id),
  FOREIGN KEY(workspace_id,scope_id,connector_id) REFERENCES connector(workspace_id,scope_id,id),
  UNIQUE(workspace_id,connector_id,kind,external_ref)
) STRICT;

CREATE TRIGGER source_scope_insert BEFORE INSERT ON source
WHEN NOT EXISTS (SELECT 1 FROM active_class WHERE workspace_id=NEW.workspace_id
  AND scope_id=NEW.scope_id AND classification=NEW.classification)
OR EXISTS (SELECT 1 FROM connector p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.connector_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
BEGIN SELECT RAISE(ABORT,'scope denied'); END;
CREATE TRIGGER source_scope_update BEFORE UPDATE ON source
WHEN NOT EXISTS (SELECT 1 FROM active_class WHERE workspace_id=NEW.workspace_id
  AND scope_id=NEW.scope_id AND classification=NEW.classification)
OR EXISTS (SELECT 1 FROM connector p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.connector_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
BEGIN SELECT RAISE(ABORT,'scope denied'); END;
CREATE TABLE source_revision (
  workspace_id TEXT NOT NULL REFERENCES workspace(id),
  id TEXT NOT NULL CHECK(
    length(CAST(id AS BLOB))=36 AND id GLOB '????????-????-????-????-????????????'
    AND length(replace(id,'-',''))=32 AND replace(id,'-','') NOT GLOB '*[^0-9a-f]*'
  ),
  scope_id TEXT NOT NULL,
  classification TEXT NOT NULL CHECK(classification IN ('public','personal','confidential','restricted')),
  source_id TEXT NOT NULL,
  rev INTEGER NOT NULL,
  content_hash TEXT NOT NULL,
  observed_at INTEGER NOT NULL,
  authored_at INTEGER,
  mime TEXT NOT NULL,
  author_kind TEXT NOT NULL,
  status TEXT NOT NULL,
  PRIMARY KEY(workspace_id,id),
  UNIQUE(workspace_id,scope_id,id),
  FOREIGN KEY(workspace_id,scope_id) REFERENCES scope(workspace_id,id),
  FOREIGN KEY(workspace_id,scope_id,source_id) REFERENCES source(workspace_id,scope_id,id),
  UNIQUE(workspace_id,source_id,rev),
  CHECK(rev>0),
  UNIQUE(workspace_id,scope_id,id,source_id),
  CHECK(author_kind IN ('user', 'third_party', 'model', 'system'))
) STRICT;

CREATE TRIGGER source_revision_scope_insert BEFORE INSERT ON source_revision
WHEN NOT EXISTS (SELECT 1 FROM active_class WHERE workspace_id=NEW.workspace_id
  AND scope_id=NEW.scope_id AND classification=NEW.classification)
OR EXISTS (SELECT 1 FROM source p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.source_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
BEGIN SELECT RAISE(ABORT,'scope denied'); END;
CREATE TRIGGER source_revision_scope_update BEFORE UPDATE ON source_revision
WHEN NOT EXISTS (SELECT 1 FROM active_class WHERE workspace_id=NEW.workspace_id
  AND scope_id=NEW.scope_id AND classification=NEW.classification)
OR EXISTS (SELECT 1 FROM source p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.source_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
BEGIN SELECT RAISE(ABORT,'scope denied'); END;
CREATE TABLE artifact (
  workspace_id TEXT NOT NULL REFERENCES workspace(id),
  id TEXT NOT NULL CHECK(
    length(CAST(id AS BLOB))=36 AND id GLOB '????????-????-????-????-????????????'
    AND length(replace(id,'-',''))=32 AND replace(id,'-','') NOT GLOB '*[^0-9a-f]*'
  ),
  scope_id TEXT NOT NULL,
  classification TEXT NOT NULL CHECK(classification IN ('public','personal','confidential','restricted')),
  source_revision_id TEXT NOT NULL,
  blob_ref TEXT NOT NULL,
  size_bytes INTEGER NOT NULL,
  hash TEXT NOT NULL,
  mime TEXT NOT NULL,
  persistence_state TEXT NOT NULL,
  deleted_at INTEGER,
  PRIMARY KEY(workspace_id,id),
  UNIQUE(workspace_id,scope_id,id),
  FOREIGN KEY(workspace_id,scope_id) REFERENCES scope(workspace_id,id),
  FOREIGN KEY(workspace_id,scope_id,source_revision_id) REFERENCES source_revision(workspace_id,scope_id,id),
  CHECK(size_bytes>=0),
  CHECK(persistence_state IN ('staged', 'ready', 'quarantined', 'deleted'))
) STRICT;

CREATE TRIGGER artifact_scope_insert BEFORE INSERT ON artifact
WHEN NOT EXISTS (SELECT 1 FROM active_class WHERE workspace_id=NEW.workspace_id
  AND scope_id=NEW.scope_id AND classification=NEW.classification)
OR EXISTS (SELECT 1 FROM source_revision p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.source_revision_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
BEGIN SELECT RAISE(ABORT,'scope denied'); END;
CREATE TRIGGER artifact_scope_update BEFORE UPDATE ON artifact
WHEN NOT EXISTS (SELECT 1 FROM active_class WHERE workspace_id=NEW.workspace_id
  AND scope_id=NEW.scope_id AND classification=NEW.classification)
OR EXISTS (SELECT 1 FROM source_revision p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.source_revision_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
BEGIN SELECT RAISE(ABORT,'scope denied'); END;
CREATE TABLE event (
  workspace_id TEXT NOT NULL REFERENCES workspace(id),
  id TEXT NOT NULL CHECK(
    length(CAST(id AS BLOB))=36 AND id GLOB '????????-????-????-????-????????????'
    AND length(replace(id,'-',''))=32 AND replace(id,'-','') NOT GLOB '*[^0-9a-f]*'
  ),
  scope_id TEXT NOT NULL,
  classification TEXT NOT NULL CHECK(classification IN ('public','personal','confidential','restricted')),
  source_revision_id TEXT,
  kind TEXT NOT NULL,
  occurred_from INTEGER,
  occurred_to INTEGER,
  time_precision TEXT NOT NULL,
  observed_at INTEGER NOT NULL,
  payload_json TEXT NOT NULL CHECK(json_valid(payload_json)),
  PRIMARY KEY(workspace_id,id),
  UNIQUE(workspace_id,scope_id,id),
  FOREIGN KEY(workspace_id,scope_id) REFERENCES scope(workspace_id,id),
  FOREIGN KEY(workspace_id,scope_id,source_revision_id) REFERENCES source_revision(workspace_id,scope_id,id),
  CHECK(occurred_to>=occurred_from)
) STRICT;

CREATE TRIGGER event_scope_insert BEFORE INSERT ON event
WHEN NOT EXISTS (SELECT 1 FROM active_class WHERE workspace_id=NEW.workspace_id
  AND scope_id=NEW.scope_id AND classification=NEW.classification)
OR EXISTS (SELECT 1 FROM source_revision p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.source_revision_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
BEGIN SELECT RAISE(ABORT,'scope denied'); END;
CREATE TRIGGER event_scope_update BEFORE UPDATE ON event
WHEN NOT EXISTS (SELECT 1 FROM active_class WHERE workspace_id=NEW.workspace_id
  AND scope_id=NEW.scope_id AND classification=NEW.classification)
OR EXISTS (SELECT 1 FROM source_revision p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.source_revision_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
BEGIN SELECT RAISE(ABORT,'scope denied'); END;
CREATE INDEX timeline ON event(workspace_id,occurred_from,observed_at);

CREATE TRIGGER source_tombstone BEFORE UPDATE OF deleted_at ON source
WHEN OLD.deleted_at IS NOT NULL AND NEW.deleted_at IS NOT OLD.deleted_at
BEGIN SELECT RAISE(ABORT,'source already deleted'); END;
CREATE TRIGGER source_revision_live BEFORE INSERT ON source_revision
WHEN EXISTS (SELECT 1 FROM source WHERE workspace_id=NEW.workspace_id AND id=NEW.source_id AND deleted_at IS NOT NULL)
BEGIN SELECT RAISE(ABORT,'source deleted'); END;

-- Parent identities and labels are stable. SQLite REPLACE can skip delete triggers.
CREATE TRIGGER connector_no_replace BEFORE INSERT ON connector
WHEN EXISTS (SELECT 1 FROM connector WHERE workspace_id=NEW.workspace_id AND (
    id=NEW.id))
BEGIN SELECT RAISE(ABORT,'existing connector'); END;
CREATE TRIGGER connector_identity BEFORE UPDATE OF workspace_id,id,scope_id,classification ON connector
WHEN NEW.workspace_id<>OLD.workspace_id OR NEW.id<>OLD.id OR NEW.scope_id<>OLD.scope_id OR NEW.classification<>OLD.classification
BEGIN SELECT RAISE(ABORT,'immutable identity or classification'); END;
CREATE TRIGGER collection_no_replace BEFORE INSERT ON collection
WHEN EXISTS (SELECT 1 FROM collection WHERE workspace_id=NEW.workspace_id AND (
    id=NEW.id))
BEGIN SELECT RAISE(ABORT,'existing collection'); END;
CREATE TRIGGER collection_identity BEFORE UPDATE OF workspace_id,id,scope_id,classification ON collection
WHEN NEW.workspace_id<>OLD.workspace_id OR NEW.id<>OLD.id OR NEW.scope_id<>OLD.scope_id OR NEW.classification<>OLD.classification
BEGIN SELECT RAISE(ABORT,'immutable identity or classification'); END;
CREATE TRIGGER source_no_replace BEFORE INSERT ON source
WHEN EXISTS (SELECT 1 FROM source WHERE workspace_id=NEW.workspace_id AND (
    id=NEW.id OR
    (connector_id=NEW.connector_id AND kind=NEW.kind AND external_ref=NEW.external_ref)))
BEGIN SELECT RAISE(ABORT,'existing source'); END;
CREATE TRIGGER source_identity BEFORE UPDATE OF workspace_id,id,scope_id,classification ON source
WHEN NEW.workspace_id<>OLD.workspace_id OR NEW.id<>OLD.id OR NEW.scope_id<>OLD.scope_id OR NEW.classification<>OLD.classification
BEGIN SELECT RAISE(ABORT,'immutable identity or classification'); END;
CREATE TRIGGER source_revision_no_replace BEFORE INSERT ON source_revision
WHEN EXISTS (SELECT 1 FROM source_revision WHERE workspace_id=NEW.workspace_id AND (
    id=NEW.id OR
    (source_id=NEW.source_id AND rev=NEW.rev)))
BEGIN SELECT RAISE(ABORT,'existing source_revision'); END;
CREATE TRIGGER source_revision_immutable BEFORE UPDATE ON source_revision
BEGIN SELECT RAISE(ABORT,'immutable source_revision'); END;
CREATE TRIGGER event_no_replace BEFORE INSERT ON event
WHEN EXISTS (SELECT 1 FROM event WHERE workspace_id=NEW.workspace_id AND (
    id=NEW.id))
BEGIN SELECT RAISE(ABORT,'existing event'); END;
CREATE TRIGGER event_identity BEFORE UPDATE OF workspace_id,id,scope_id,classification ON event
WHEN NEW.workspace_id<>OLD.workspace_id OR NEW.id<>OLD.id OR NEW.scope_id<>OLD.scope_id OR NEW.classification<>OLD.classification
BEGIN SELECT RAISE(ABORT,'immutable identity or classification'); END;
