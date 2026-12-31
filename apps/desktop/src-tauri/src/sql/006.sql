CREATE TABLE export_manifest (
  workspace_id TEXT NOT NULL REFERENCES workspace(id),
  id TEXT NOT NULL CHECK(
    length(CAST(id AS BLOB))=36 AND id GLOB '????????-????-????-????-????????????'
    AND length(replace(id,'-',''))=32 AND replace(id,'-','') NOT GLOB '*[^0-9a-f]*'
  ),
  scope_id TEXT NOT NULL,
  classification TEXT NOT NULL CHECK(classification IN ('public','personal','confidential','restricted')),
  actor TEXT NOT NULL,
  created_at INTEGER NOT NULL,
  format_version INTEGER NOT NULL,
  manifest_json TEXT NOT NULL CHECK(json_valid(manifest_json)),
  checksum TEXT NOT NULL,
  PRIMARY KEY(workspace_id,id),
  UNIQUE(workspace_id,scope_id,id),
  FOREIGN KEY(workspace_id,scope_id) REFERENCES scope(workspace_id,id)
) STRICT;

CREATE TRIGGER export_manifest_scope_insert BEFORE INSERT ON export_manifest
WHEN NOT EXISTS (SELECT 1 FROM active_class WHERE workspace_id=NEW.workspace_id
  AND scope_id=NEW.scope_id AND classification=NEW.classification)
BEGIN SELECT RAISE(ABORT,'scope denied'); END;
CREATE TRIGGER export_manifest_scope_update BEFORE UPDATE ON export_manifest
WHEN NOT EXISTS (SELECT 1 FROM active_class WHERE workspace_id=NEW.workspace_id
  AND scope_id=NEW.scope_id AND classification=NEW.classification)
BEGIN SELECT RAISE(ABORT,'scope denied'); END;
CREATE TABLE deletion_request (
  workspace_id TEXT NOT NULL REFERENCES workspace(id),
  id TEXT NOT NULL CHECK(
    length(CAST(id AS BLOB))=36 AND id GLOB '????????-????-????-????-????????????'
    AND length(replace(id,'-',''))=32 AND replace(id,'-','') NOT GLOB '*[^0-9a-f]*'
  ),
  scope_id TEXT NOT NULL,
  classification TEXT NOT NULL CHECK(classification IN ('public','personal','confidential','restricted')),
  target_type TEXT NOT NULL,
  target_id TEXT NOT NULL CHECK(
    length(CAST(target_id AS BLOB))=36 AND target_id GLOB '????????-????-????-????-????????????'
    AND length(replace(target_id,'-',''))=32 AND replace(target_id,'-','') NOT GLOB '*[^0-9a-f]*'
  ),
  actor TEXT NOT NULL,
  approved_at INTEGER NOT NULL,
  state TEXT NOT NULL,
  report_ref TEXT,
  backup_expiry INTEGER,
  PRIMARY KEY(workspace_id,id),
  UNIQUE(workspace_id,scope_id,id),
  FOREIGN KEY(workspace_id,scope_id) REFERENCES scope(workspace_id,id)
) STRICT;

CREATE TRIGGER deletion_request_scope_insert BEFORE INSERT ON deletion_request
WHEN NOT EXISTS (SELECT 1 FROM active_class WHERE workspace_id=NEW.workspace_id
  AND scope_id=NEW.scope_id AND classification=NEW.classification)
BEGIN SELECT RAISE(ABORT,'scope denied'); END;
CREATE TRIGGER deletion_request_scope_update BEFORE UPDATE ON deletion_request
WHEN NOT EXISTS (SELECT 1 FROM active_class WHERE workspace_id=NEW.workspace_id
  AND scope_id=NEW.scope_id AND classification=NEW.classification)
BEGIN SELECT RAISE(ABORT,'scope denied'); END;
CREATE INDEX deletion_target ON deletion_request(workspace_id,scope_id,target_type,target_id,state);
