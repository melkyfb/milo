CREATE TABLE embedding (
  workspace_id TEXT NOT NULL REFERENCES workspace(id),
  id TEXT NOT NULL CHECK(
    length(CAST(id AS BLOB))=36 AND id GLOB '????????-????-????-????-????????????'
    AND length(replace(id,'-',''))=32 AND replace(id,'-','') NOT GLOB '*[^0-9a-f]*'
  ),
  scope_id TEXT NOT NULL,
  classification TEXT NOT NULL CHECK(classification IN ('public','personal','confidential','restricted')),
  chunk_id TEXT NOT NULL,
  model_version_id TEXT NOT NULL,
  dim INTEGER NOT NULL,
  content_hash TEXT NOT NULL,
  vector BLOB NOT NULL,
  index_generation INTEGER NOT NULL,
  created_at INTEGER NOT NULL,
  state TEXT NOT NULL,
  PRIMARY KEY(workspace_id,id),
  UNIQUE(workspace_id,scope_id,id),
  FOREIGN KEY(workspace_id,scope_id) REFERENCES scope(workspace_id,id),
  FOREIGN KEY(workspace_id,scope_id,chunk_id) REFERENCES chunk(workspace_id,scope_id,id),
  FOREIGN KEY(workspace_id,scope_id,model_version_id,dim) REFERENCES model_registry(workspace_id,scope_id,id,dim),
  UNIQUE(workspace_id,chunk_id,model_version_id,index_generation),
  CHECK(length(vector)=4*dim)
) STRICT;

CREATE TRIGGER embedding_scope_insert BEFORE INSERT ON embedding
WHEN NOT EXISTS (SELECT 1 FROM active_class WHERE workspace_id=NEW.workspace_id
  AND scope_id=NEW.scope_id AND classification=NEW.classification)
OR EXISTS (SELECT 1 FROM chunk p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.chunk_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
OR EXISTS (SELECT 1 FROM model_registry p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.model_version_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
BEGIN SELECT RAISE(ABORT,'scope denied'); END;
CREATE TRIGGER embedding_scope_update BEFORE UPDATE ON embedding
WHEN NOT EXISTS (SELECT 1 FROM active_class WHERE workspace_id=NEW.workspace_id
  AND scope_id=NEW.scope_id AND classification=NEW.classification)
OR EXISTS (SELECT 1 FROM chunk p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.chunk_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
OR EXISTS (SELECT 1 FROM model_registry p JOIN levels l ON l.label=p.classification
  WHERE p.workspace_id=NEW.workspace_id AND p.id=NEW.model_version_id
    AND l.level>(SELECT level FROM levels WHERE label=NEW.classification))
BEGIN SELECT RAISE(ABORT,'scope denied'); END;
CREATE TRIGGER invalidate_embedding AFTER UPDATE OF state ON chunk WHEN NEW.state!='ready'
BEGIN UPDATE embedding SET state='invalid' WHERE workspace_id=NEW.workspace_id AND chunk_id=NEW.id; END;
CREATE TRIGGER embedding_registered_delete BEFORE DELETE ON embedding
WHEN EXISTS (SELECT 1 FROM lineage_node WHERE workspace_id=OLD.workspace_id AND id=OLD.id AND type='embedding')
BEGIN SELECT RAISE(ABORT,'registered lineage record'); END;
CREATE TRIGGER embedding_registered_update BEFORE UPDATE OF workspace_id,id,scope_id,classification ON embedding
WHEN EXISTS (SELECT 1 FROM lineage_node WHERE workspace_id=OLD.workspace_id AND id=OLD.id AND type='embedding')
BEGIN SELECT RAISE(ABORT,'registered lineage record'); END;
CREATE TRIGGER embedding_live_insert BEFORE INSERT ON embedding
WHEN NEW.state='ready' AND NOT EXISTS (
  SELECT 1 FROM chunk WHERE workspace_id=NEW.workspace_id AND id=NEW.chunk_id
    AND state='ready' AND hash=NEW.content_hash
) BEGIN SELECT RAISE(ABORT,'stale embedding'); END;
CREATE TRIGGER embedding_live_update BEFORE UPDATE ON embedding
WHEN NEW.state='ready' AND NOT EXISTS (
  SELECT 1 FROM chunk WHERE workspace_id=NEW.workspace_id AND id=NEW.chunk_id
    AND state='ready' AND hash=NEW.content_hash
) BEGIN SELECT RAISE(ABORT,'stale embedding'); END;

CREATE TRIGGER invalidate_changed_hash AFTER UPDATE OF hash ON chunk WHEN NEW.hash<>OLD.hash
BEGIN UPDATE embedding SET state='invalid' WHERE workspace_id=NEW.workspace_id AND chunk_id=NEW.id; END;

-- Parent identities and labels are stable. SQLite REPLACE can skip delete triggers.
CREATE TRIGGER embedding_no_replace BEFORE INSERT ON embedding
WHEN EXISTS (SELECT 1 FROM embedding WHERE workspace_id=NEW.workspace_id AND (
    id=NEW.id OR
    (chunk_id=NEW.chunk_id AND model_version_id=NEW.model_version_id AND index_generation=NEW.index_generation)))
BEGIN SELECT RAISE(ABORT,'existing embedding'); END;
CREATE TRIGGER embedding_identity BEFORE UPDATE OF workspace_id,id,scope_id,classification ON embedding
WHEN NEW.workspace_id<>OLD.workspace_id OR NEW.id<>OLD.id OR NEW.scope_id<>OLD.scope_id OR NEW.classification<>OLD.classification
BEGIN SELECT RAISE(ABORT,'immutable identity or classification'); END;
