CREATE TABLE chunk (
  workspace_id TEXT NOT NULL REFERENCES workspace(id),
  id TEXT NOT NULL CHECK(
    length(CAST(id AS BLOB))=36 AND id GLOB '????????-????-????-????-????????????'
    AND length(replace(id,'-',''))=32 AND replace(id,'-','') NOT GLOB '*[^0-9a-f]*'
  ),
  scope_id TEXT NOT NULL,
  classification TEXT NOT NULL CHECK(classification IN ('public','personal','confidential','restricted')),
  source_revision_id TEXT,
  block_revision_id TEXT,
  ordinal INTEGER NOT NULL,
  locator_json TEXT NOT NULL CHECK(json_valid(locator_json)),
  text TEXT NOT NULL,
  hash TEXT NOT NULL,
  chunker_version TEXT NOT NULL,
  state TEXT NOT NULL,
  fts_id INTEGER PRIMARY KEY,
  UNIQUE(workspace_id,id),
  UNIQUE(workspace_id,scope_id,id),
  FOREIGN KEY(workspace_id,scope_id) REFERENCES scope(workspace_id,id),
  FOREIGN KEY(workspace_id,scope_id,source_revision_id) REFERENCES source_revision(workspace_id,scope_id,id),
  FOREIGN KEY(workspace_id,scope_id,block_revision_id) REFERENCES block_revision(workspace_id,scope_id,id),
  CHECK((source_revision_id IS NULL)<>(block_revision_id IS NULL)),
  UNIQUE(workspace_id,scope_id,id,source_revision_id,locator_json)
) STRICT;

CREATE TRIGGER chunk_scope_insert BEFORE INSERT ON chunk
WHEN NOT EXISTS (SELECT 1 FROM active_class WHERE workspace_id=NEW.workspace_id
  AND scope_id=NEW.scope_id AND classification=NEW.classification)
OR EXISTS (SELECT 1 FROM source_revision p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.source_revision_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
OR EXISTS (SELECT 1 FROM block_revision p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.block_revision_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
BEGIN SELECT RAISE(ABORT,'scope denied'); END;
CREATE TRIGGER chunk_scope_update BEFORE UPDATE ON chunk
WHEN NOT EXISTS (SELECT 1 FROM active_class WHERE workspace_id=NEW.workspace_id
  AND scope_id=NEW.scope_id AND classification=NEW.classification)
OR EXISTS (SELECT 1 FROM source_revision p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.source_revision_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
OR EXISTS (SELECT 1 FROM block_revision p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.block_revision_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
BEGIN SELECT RAISE(ABORT,'scope denied'); END;
CREATE INDEX chunk_hash ON chunk(workspace_id,scope_id,hash,chunker_version);
CREATE INDEX chunk_access ON chunk(workspace_id,scope_id,classification,state);
CREATE VIRTUAL TABLE chunk_fts USING fts5(text);
CREATE TRIGGER chunk_add AFTER INSERT ON chunk WHEN NEW.state='ready'
BEGIN INSERT INTO chunk_fts(rowid,text) VALUES(NEW.rowid,NEW.text); END;
CREATE TRIGGER chunk_remove AFTER DELETE ON chunk
BEGIN DELETE FROM chunk_fts WHERE rowid=OLD.rowid; END;
CREATE TRIGGER chunk_refresh AFTER UPDATE ON chunk
BEGIN
  DELETE FROM chunk_fts WHERE rowid=OLD.rowid;
  INSERT INTO chunk_fts(rowid,text) SELECT NEW.rowid,NEW.text WHERE NEW.state='ready';
END;
CREATE TRIGGER chunk_registered_delete BEFORE DELETE ON chunk
WHEN EXISTS (SELECT 1 FROM lineage_node WHERE workspace_id=OLD.workspace_id AND id=OLD.id AND type='chunk')
BEGIN SELECT RAISE(ABORT,'registered lineage record'); END;
CREATE TRIGGER chunk_registered_update BEFORE UPDATE OF workspace_id,id,scope_id,classification ON chunk
WHEN EXISTS (SELECT 1 FROM lineage_node WHERE workspace_id=OLD.workspace_id AND id=OLD.id AND type='chunk')
BEGIN SELECT RAISE(ABORT,'registered lineage record'); END;

-- Reject publication after deletion, including stale indexer retries.
CREATE VIEW deleted_node AS
WITH RECURSIVE dead(workspace_id,id,type) AS (
  SELECT r.workspace_id,r.id,'source_revision'
  FROM source_revision r JOIN source s ON s.workspace_id=r.workspace_id AND s.id=r.source_id
  WHERE s.deleted_at IS NOT NULL
  UNION
  SELECT r.workspace_id,r.id,'block_revision' FROM block_revision r
  JOIN block b ON b.workspace_id=r.workspace_id AND b.id=r.block_id
  JOIN note n ON n.workspace_id=r.workspace_id AND n.id=r.note_id
  WHERE b.deleted_at IS NOT NULL OR n.deleted_at IS NOT NULL
  UNION
  SELECT e.workspace_id,e.child_node_id,e.child_type FROM lineage_edge e
  JOIN dead d ON d.workspace_id=e.workspace_id AND d.id=e.parent_node_id AND d.type=e.parent_type
)
SELECT * FROM dead;

CREATE TRIGGER lineage_live BEFORE INSERT ON lineage_edge
WHEN EXISTS (SELECT 1 FROM deleted_node WHERE workspace_id=NEW.workspace_id
  AND type=NEW.parent_type AND id=NEW.parent_node_id)
BEGIN SELECT RAISE(ABORT,'deleted lineage parent'); END;
CREATE TRIGGER chunk_origin BEFORE UPDATE OF source_revision_id,block_revision_id ON chunk
WHEN NEW.source_revision_id IS NOT OLD.source_revision_id OR NEW.block_revision_id IS NOT OLD.block_revision_id
BEGIN SELECT RAISE(ABORT,'immutable chunk origin'); END;
CREATE TRIGGER chunk_live_insert BEFORE INSERT ON chunk
WHEN NEW.state!='invalid' AND EXISTS (SELECT 1 FROM deleted_node
  WHERE workspace_id=NEW.workspace_id AND (
    (type='source_revision' AND id=NEW.source_revision_id) OR
    (type='block_revision' AND id=NEW.block_revision_id) OR
    (type='chunk' AND id=NEW.id)))
BEGIN SELECT RAISE(ABORT,'deleted origin'); END;
CREATE TRIGGER chunk_live_update BEFORE UPDATE ON chunk
WHEN NEW.state!='invalid' AND EXISTS (SELECT 1 FROM deleted_node
  WHERE workspace_id=NEW.workspace_id AND (
    (type='source_revision' AND id=NEW.source_revision_id) OR
    (type='block_revision' AND id=NEW.block_revision_id) OR
    (type='chunk' AND id=NEW.id)))
BEGIN SELECT RAISE(ABORT,'deleted origin'); END;
CREATE VIEW deleted_chunk AS
SELECT c.workspace_id,c.id FROM chunk c JOIN deleted_node d ON c.workspace_id=d.workspace_id AND (
  (d.type='source_revision' AND d.id=c.source_revision_id) OR
  (d.type='block_revision' AND d.id=c.block_revision_id) OR
  (d.type='chunk' AND d.id=c.id));
CREATE TRIGGER source_invalidate AFTER UPDATE OF deleted_at ON source
WHEN NEW.deleted_at IS NOT NULL BEGIN
  UPDATE chunk SET state='invalid' WHERE workspace_id=NEW.workspace_id AND state!='invalid'
    AND id IN (SELECT id FROM deleted_chunk WHERE workspace_id=NEW.workspace_id);
END;
CREATE TRIGGER note_invalidate AFTER UPDATE OF deleted_at ON note
WHEN NEW.deleted_at IS NOT NULL BEGIN
  UPDATE chunk SET state='invalid' WHERE workspace_id=NEW.workspace_id AND state!='invalid'
    AND id IN (SELECT id FROM deleted_chunk WHERE workspace_id=NEW.workspace_id);
END;
CREATE TRIGGER block_invalidate AFTER UPDATE OF deleted_at ON block
WHEN NEW.deleted_at IS NOT NULL BEGIN
  UPDATE chunk SET state='invalid' WHERE workspace_id=NEW.workspace_id AND state!='invalid'
    AND id IN (SELECT id FROM deleted_chunk WHERE workspace_id=NEW.workspace_id);
END;

-- Parent identities and labels are stable. SQLite REPLACE can skip delete triggers.
CREATE TRIGGER chunk_no_replace BEFORE INSERT ON chunk
WHEN EXISTS (SELECT 1 FROM chunk WHERE workspace_id=NEW.workspace_id AND (
    id=NEW.id))
BEGIN SELECT RAISE(ABORT,'existing chunk'); END;
CREATE TRIGGER chunk_identity BEFORE UPDATE OF workspace_id,id,scope_id,classification ON chunk
WHEN NEW.workspace_id<>OLD.workspace_id OR NEW.id<>OLD.id OR NEW.scope_id<>OLD.scope_id OR NEW.classification<>OLD.classification
BEGIN SELECT RAISE(ABORT,'immutable identity or classification'); END;
