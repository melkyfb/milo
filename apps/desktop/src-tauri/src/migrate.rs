//! M0 synthetic SQLCipher vault. No user paths or credentials from IPC.
use rusqlite::{Connection, TransactionBehavior};
use sha2::{Digest, Sha256};
use std::path::{Path, PathBuf};
type Result<T> = std::result::Result<T, Box<dyn std::error::Error>>;

// Only reviewed additive scripts can run. Destructive steps and downgrades
// have no execution path and require separate human approval.
const STEPS: [&str; 6] = [
    include_str!("sql/001.sql"),
    include_str!("sql/002.sql"),
    include_str!("sql/003.sql"),
    include_str!("sql/004.sql"),
    include_str!("sql/005.sql"),
    include_str!("sql/006.sql"),
];

#[derive(serde::Serialize)]
pub struct SchemaVersion {
    pub version: usize,
    pub state: &'static str,
}
pub struct Vault {
    path: PathBuf,
    db: Connection,
}
impl Vault {
    pub fn synthetic(dir: &tempfile::TempDir) -> Result<Self> {
        Self::open(&dir.path().join("vault"))
    }
    fn open(path: &Path) -> Result<Self> {
        if path.try_exists()? {
            let db = Self::read_only(path)?;
            match db.query_row("PRAGMA user_version", [], |r| r.get::<_, usize>(0)) {
                Ok(version) if version > STEPS.len() => {
                    return Ok(Self {
                        path: path.into(),
                        db,
                    })
                }
                Ok(_) => (),
                // A hot rollback journal needs a writer for recovery.
                Err(rusqlite::Error::SqliteFailure(e, _))
                    if e.extended_code == rusqlite::ffi::SQLITE_READONLY_ROLLBACK =>
                {
                    ()
                }
                Err(e) => return Err(e.into()),
            }
        }
        let db = super::open(path, super::KEY)?;
        db.execute_batch("PRAGMA foreign_keys=ON; PRAGMA recursive_triggers=ON;")?;
        Ok(Self {
            path: path.into(),
            db,
        })
    }
    fn read_only(path: &Path) -> Result<Connection> {
        let db = Connection::open_with_flags(path, rusqlite::OpenFlags::SQLITE_OPEN_READ_ONLY)?;
        db.pragma_update(None, "key", super::KEY)?;
        db.execute_batch(
            "PRAGMA foreign_keys=ON; PRAGMA recursive_triggers=ON; PRAGMA temp_store=MEMORY;",
        )?;
        Ok(db)
    }
    pub fn migrate(&mut self, target: usize) -> Result<SchemaVersion> {
        self.upgrade(target, |_| {})
    }
    fn upgrade(
        &mut self,
        target: usize,
        before_commit: impl Fn(&Connection),
    ) -> Result<SchemaVersion> {
        if !(1..=STEPS.len()).contains(&target) {
            return Err("unsupported target".into());
        }
        if self.db.is_readonly(rusqlite::DatabaseName::Main)? {
            return Ok(SchemaVersion {
                version: self.db.query_row("PRAGMA user_version", [], |r| r.get(0))?,
                state: "read_only",
            });
        }
        // Keep this descriptor open until after SQLite releases its POSIX locks.
        let mut source = std::fs::File::open(&self.path)?;
        loop {
            let tx = self
                .db
                .transaction_with_behavior(TransactionBehavior::Immediate)?;
            let version: usize = tx.query_row("PRAGMA user_version", [], |r| r.get(0))?;
            if version > STEPS.len() {
                tx.rollback()?;
                self.db = Self::read_only(&self.path)?;
                return Ok(SchemaVersion {
                    version,
                    state: "read_only",
                });
            }
            if version > target {
                return Err("downgrade requires approval".into());
            }
            let checksum = |sql: &str| Sha256::digest(sql.as_bytes()).to_vec();
            if version > 0 {
                let mut stmt =
                    tx.prepare("SELECT version,checksum FROM schema_version ORDER BY version")?;
                let hashes = stmt
                    .query_map([], |r| Ok((r.get::<_, usize>(0)?, r.get::<_, Vec<u8>>(1)?)))?
                    .collect::<rusqlite::Result<Vec<_>>>()?;
                if hashes.into_iter().ne(STEPS[..version]
                    .iter()
                    .enumerate()
                    .map(|(i, sql)| (i + 1, checksum(sql))))
                {
                    return Err("migration checksum mismatch".into());
                }
            }
            if version == target {
                return Ok(SchemaVersion {
                    version,
                    state: "current",
                });
            }
            // Copy ciphertext only under the writer lock, before any dirty page.
            let mode: String = tx.query_row("PRAGMA journal_mode", [], |r| r.get(0))?;
            if mode != "delete" {
                return Err("backup requires DELETE journal".into());
            }
            let backup = self
                .path
                .with_file_name(format!("backup-{version}-{}", uuid::Uuid::new_v4()));
            let mut file = std::fs::File::create_new(backup)?;
            std::io::Seek::rewind(&mut source)?;
            std::io::copy(&mut source, &mut file)?;
            file.sync_all()?;
            let sql = STEPS[version];
            tx.execute_batch(sql)?;
            tx.execute(
                "INSERT INTO schema_version(version,checksum) VALUES(?,?)",
                rusqlite::params![version + 1, checksum(sql)],
            )?;
            tx.pragma_update(None, "user_version", version + 1)?;
            if tx.prepare("PRAGMA foreign_key_check")?.exists([])? {
                return Err("foreign key violation".into());
            }
            before_commit(&tx);
            tx.commit()?;
        }
    }
}
#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::{json, Value};
    use std::process::Command;

    fn fixture() -> Value {
        serde_json::from_str(include_str!("../../../../tests/fixtures/storage.json")).unwrap()
    }

    // Expand quoted @aliases into stable canonical UUIDs in test SQL only.
    fn ids(sql: &str) -> String {
        sql.split('\'')
            .enumerate()
            .map(|(i, token)| {
                if i % 2 == 1 && token.starts_with('@') {
                    let n = token
                        .as_bytes()
                        .iter()
                        .fold(0u64, |n, b| n.checked_mul(256).unwrap() + u64::from(*b));
                    format!("00000000-0000-4000-8000-{n:012x}")
                } else {
                    token.to_string()
                }
            })
            .collect::<Vec<_>>()
            .join("'")
    }
    fn rejected(db: &Connection, sql: &str) {
        assert_eq!(
            db.execute_batch(&ids(sql))
                .err()
                .and_then(|e| e.sqlite_error_code()),
            Some(rusqlite::ErrorCode::ConstraintViolation),
            "{sql}"
        );
    }

    fn seeded(dir: &tempfile::TempDir) -> Result<Vault> {
        let mut vault = Vault::synthetic(dir)?;
        vault.migrate(6)?;
        vault.db.execute_batch(&ids("
          INSERT INTO workspace(id,label,created_at,active) VALUES('@w','fixture',0,1),('@z','other',0,1);
          INSERT INTO scope(workspace_id,id,label,zone,class_max) VALUES
            ('@w','@a','first','local','personal'),('@w','@b','second','local','personal'),('@z','@c','other','local','public');
          INSERT INTO entity(workspace_id,id,scope_id,classification,kind,canonical_label,status)
            VALUES('@w','@e','@a','personal','person','fixture','candidate');
          INSERT INTO claim(workspace_id,id,scope_id,classification,predicate) VALUES('@w','@c','@a','personal','budget');
          INSERT INTO source(workspace_id,id,scope_id,classification,kind,created_at) VALUES('@w','@src','@a','personal','text',0);
          INSERT INTO source_revision(workspace_id,id,scope_id,classification,source_id,rev,content_hash,observed_at,mime,author_kind,status)
            VALUES('@w','@sr','@a','personal','@src',1,'hash',0,'text/plain','user','ready');
          INSERT INTO policy VALUES('@w','@p','@a','personal',1,'{}',NULL);
        "))?;
        Ok(vault)
    }

    #[test]
    fn canonical_ids() -> Result<()> {
        let dir = tempfile::tempdir()?;
        let v = seeded(&dir)?;
        rejected(
            &v.db,
            "INSERT INTO workspace VALUES('bad','label',0,NULL,1)",
        );
        rejected(
            &v.db,
            "UPDATE scope SET id='00000000-0000-4000-8000-00000000000F' WHERE id='@b'",
        );
        rejected(
            &v.db,
            "UPDATE entity SET id='00000000-0000-4000-8000-00000000000g'",
        );
        Ok(())
    }

    #[test]
    fn run_and_audit() -> Result<()> {
        let dir = tempfile::tempdir()?;
        let v = seeded(&dir)?;
        let db = &v.db;
        let run="INSERT INTO run VALUES('@w','@run','@a','personal','hash','user','queued',1,NULL,NULL,NULL,NULL,'@corr')";
        rejected(db, &run.replace("queued", "unknown"));
        db.execute_batch(&ids(run))?;
        db.execute_batch("UPDATE run SET state='running'; UPDATE run SET state='succeeded'")?;
        rejected(db, "UPDATE run SET state='running'");
        rejected(db, &run.replace("INSERT", "INSERT OR REPLACE"));
        let audit="INSERT INTO audit_event VALUES('@w','@au','@a','personal','user','read',0,1,'ok','digest')";
        db.execute_batch(&ids(audit))?;
        rejected(db, "DELETE FROM audit_event");
        rejected(db, &audit.replace("INSERT", "INSERT OR REPLACE"));
        Ok(())
    }

    #[test]
    fn lineage_identity() -> Result<()> {
        let dir = tempfile::tempdir()?;
        let v = seeded(&dir)?;
        let db = &v.db;
        let node = "INSERT INTO lineage_node VALUES('@w','@sr','@a','personal','source_revision')";
        for (key, bad) in [
            ("@sr", "@none"),
            ("@a", "@b"),
            ("personal", "public"),
            ("source_revision", "claim_revision"),
        ] {
            rejected(db, &node.replace(key, bad));
        }
        db.execute_batch(&ids(node))?;
        rejected(db, "UPDATE lineage_node SET classification='public'");
        rejected(db, "UPDATE source_revision SET scope_id='@b'");
        Ok(())
    }

    #[test]
    fn parent_labels_are_stable() -> Result<()> {
        let dir = tempfile::tempdir()?;
        let v = seeded(&dir)?;
        let db = &v.db;
        // REPLACE must also fail when SQLite suppresses implicit DELETE triggers.
        db.execute_batch("PRAGMA recursive_triggers=OFF;")?;
        db.execute_batch(&ids("
          INSERT INTO note VALUES('@w','@n','@a','public',NULL,'draft','note',NULL,NULL);
          INSERT INTO note_revision VALUES('@w','@nr','@a','public','@n',1,NULL,0,'user','title','hash');
          INSERT INTO block VALUES('@w','@b','@a','public','@n',NULL,'text',NULL,NULL);
          INSERT INTO block_revision VALUES('@w','@br','@a','public','@n','@b','@nr',1,0,'{}','hash',0);
          INSERT INTO source(workspace_id,id,scope_id,classification,kind,created_at) VALUES('@w','@s','@a','public','text',0);
          INSERT INTO source_revision(workspace_id,id,scope_id,classification,source_id,rev,content_hash,observed_at,mime,author_kind,status)
            VALUES('@w','@rev','@a','public','@s',1,'hash',0,'text/plain','user','ready');
          INSERT INTO claim(workspace_id,id,scope_id,classification,predicate) VALUES('@w','@pub','@a','public','topic');
          INSERT INTO claim_revision(workspace_id,id,scope_id,classification,claim_id,version,value_json,valid_mode,recorded_from,status,kind,quality_json)
            VALUES('@w','@r','@a','public','@pub',1,'{}','unknown',0,'confirmed','decision','{}');
          INSERT INTO evidence VALUES('@w','@ev','@a','public','@r','@rev',NULL,'{}','hash','support','@s');
        "))?;
        for table in [
            "note_revision",
            "source_revision",
            "source",
            "note",
            "block",
            "block_revision",
            "claim",
            "claim_revision",
        ] {
            rejected(
                db,
                &format!(
                    "UPDATE {table} SET classification='personal' WHERE classification='public'"
                ),
            );
            rejected(db,&format!("INSERT OR REPLACE INTO {table} SELECT * FROM {table} WHERE classification='public'"));
        }
        rejected(db,"INSERT OR REPLACE INTO note_revision VALUES('@w','@nr','@a','personal','@n',1,NULL,0,'user','title','hash')");
        rejected(db,"INSERT OR REPLACE INTO source(workspace_id,id,scope_id,classification,kind,created_at) VALUES('@w','@s','@a','personal','text',0)");
        rejected(db, "UPDATE note_revision SET title='other'");
        Ok(())
    }

    #[test]
    fn classification_floor() -> Result<()> {
        let dir = tempfile::tempdir()?;
        let v = seeded(&dir)?;
        let db = &v.db;
        db.execute_batch(&ids("
          INSERT INTO note VALUES('@w','@n','@a','public',NULL,'draft','note',NULL,NULL);
          INSERT INTO note_revision VALUES('@w','@nr','@a','personal','@n',1,NULL,0,'user','title','hash');
          INSERT INTO block VALUES('@w','@b','@a','public','@n',NULL,'text',NULL,NULL);
          INSERT INTO claim(workspace_id,id,scope_id,classification,predicate) VALUES('@w','@pub','@a','public','topic');
          INSERT INTO claim_revision(workspace_id,id,scope_id,classification,claim_id,version,value_json,valid_mode,recorded_from,status,kind,quality_json)
            VALUES('@w','@r','@a','public','@pub',1,'{}','unknown',0,'confirmed','decision','{}');
        "))?;
        let block="INSERT INTO block_revision VALUES('@w','@br','@a','personal','@n','@b','@nr',1,0,'{}','hash',0)";
        let evidence="INSERT INTO evidence VALUES('@w','@ev','@a','personal','@r','@sr',NULL,'{}','hash','support','@src')";
        for sql in [block, evidence] {
            rejected(db, &sql.replace("personal", "public"));
            db.execute_batch(&ids(sql))?;
        }
        rejected(db, "UPDATE block_revision SET classification='public'");
        rejected(db, "UPDATE evidence SET classification='public'");
        db.execute_batch(&ids("
          INSERT INTO lineage_node VALUES('@w','@sr','@a','personal','source_revision'),('@w','@br','@a','personal','block_revision');
          INSERT INTO lineage_edge VALUES('@w','@edge','@a','personal','@sr','source_revision','@br','block_revision','derived',0);
          INSERT INTO chunk VALUES('@w','@ch','@a','personal',NULL,'@br',0,'{}','milotest','hash','1','ready',NULL);
          UPDATE source SET deleted_at=10;
        "))?;
        assert!(!db.prepare("SELECT 1 FROM chunk_fts")?.exists([])?);
        rejected(db, "UPDATE chunk SET state='ready'");
        rejected(db, "UPDATE source SET deleted_at=NULL");
        Ok(())
    }

    #[test]
    fn deletion() -> Result<()> {
        let dir = tempfile::tempdir()?;
        let v = seeded(&dir)?;
        let db = &v.db;
        let chunk="INSERT INTO chunk VALUES('@w','@ch','@a','personal','@sr',NULL,0,'{}','milotest','hash','1','ready',NULL)";
        rejected(db, &chunk.replace("'@sr'", "NULL"));
        rejected(db, &chunk.replace("'personal'", "'public'"));
        db.execute_batch(&ids(chunk))?;
        let hits = || {
            db.prepare("SELECT 1 FROM chunk_fts WHERE chunk_fts MATCH 'milotest'")?
                .exists([])
        };
        assert!(hits()?);
        db.execute_batch(&ids("INSERT INTO model_registry VALUES('@w','@m','@a','personal','local','test','1','text',1,'@p',NULL,1)"))?;
        let embedding="INSERT INTO embedding VALUES('@w','@emb','@a','personal','@ch','@m',1,'hash',x'00000000',1,0,'ready')";
        db.execute_batch(&ids(embedding))?;
        db.execute_batch("UPDATE source SET deleted_at=12")?;
        assert!(!hits()?);
        assert!(db
            .prepare("SELECT 1 FROM embedding WHERE state='invalid'")?
            .exists([])?);
        rejected(db,"INSERT OR REPLACE INTO source(workspace_id,id,scope_id,classification,kind,created_at) VALUES('@w','@src','@a','personal','text',0)");
        rejected(db, &chunk.replace("@ch", "@new"));
        rejected(db, &chunk.replace("INSERT", "INSERT OR REPLACE"));
        rejected(db, &embedding.replace("INSERT", "INSERT OR REPLACE"));
        assert!(!hits()?);
        rejected(db, "UPDATE chunk SET state='ready'");
        rejected(db, "UPDATE embedding SET state='ready'");
        rejected(
            db,
            &embedding.replace("@emb", "@new").replace(",1,0,", ",2,0,"),
        );
        Ok(())
    }

    #[test]
    fn boundaries() -> Result<()> {
        let dir = tempfile::tempdir()?;
        let mut vault = seeded(&dir)?;
        assert!(vault.migrate(5).is_err());
        let db = &vault.db;
        for (scope, class) in [("c", "public"), ("a", "restricted")] {
            rejected(db,&format!("INSERT INTO claim(workspace_id,id,scope_id,classification,predicate) VALUES('@w','@other','@{scope}','{class}','budget')"));
        }
        rejected(db,"INSERT INTO claim(workspace_id,id,scope_id,classification,predicate,subject_entity_id) VALUES('@w','@other','@b','personal','budget','@e')");
        let insert = |v, start, end: &str| {
            format!("INSERT INTO claim_revision(workspace_id,id,scope_id,classification,claim_id,version,value_json,valid_mode,recorded_from,recorded_until,status,kind,quality_json) VALUES('@w','@r{v}','@a','personal','@c',{v},'{{}}','unknown',{start},{end},'confirmed','decision','{{}}')")
        };
        db.execute_batch(&ids(&insert(1, 10, "20")))?;
        for (start, end) in [(9, "11"), (12, "15"), (10, "21"), (19, "NULL"), (20, "20")] {
            rejected(db, &insert(2, start, end));
        }
        db.execute_batch(&ids(&insert(2, 20, "NULL")))?;
        rejected(db, &insert(3, 30, "NULL"));
        rejected(
            db,
            "UPDATE claim_revision SET recorded_until=21 WHERE version=1",
        );
        rejected(db, "UPDATE claim_revision SET value_json='1'");
        db.execute_batch(&ids("
          INSERT INTO lineage_node VALUES ('@w','@r1','@a','personal','claim_revision'),('@w','@r2','@a','personal','claim_revision');
          INSERT INTO lineage_edge VALUES ('@w','@edge','@a','personal','@r1','claim_revision','@r2','claim_revision','derived',20);
        "))?;
        rejected(db,"INSERT INTO lineage_edge VALUES ('@w','@rev','@a','personal','@r2','claim_revision','@r1','claim_revision','derived',21)");
        db.execute_batch("UPDATE schema_version SET checksum=x'00' WHERE version=3")?;
        assert!(vault.migrate(6).is_err());
        Ok(())
    }

    #[test]
    fn schema() -> Result<()> {
        let f = fixture();
        let target = f["target"].as_u64().unwrap() as usize;
        let dir = tempfile::tempdir()?;
        let path = dir.path().join("vault");
        let mut v = Vault::open(&path)?;
        v.migrate(target - 1)?;
        v.db.execute(
            "INSERT INTO workspace(id,label,created_at,active) VALUES(?1,'fixture',?2,1)",
            rusqlite::params![f["workspace"].as_str(), f["epochMs"].as_i64()],
        )?;
        drop(v);
        let status = Command::new(std::env::current_exe()?)
            .args(["--exact", "migrate::tests::interrupt"])
            .env("MILO_CRASH_DIR", dir.path())
            .status()?;
        assert_eq!(status.code(), Some(73));
        assert!(dir.path().join("vault-journal").exists());
        let mut v = Vault::open(&path)?;
        let backup = std::fs::read_dir(dir.path())?
            .flatten()
            .find(|e| e.file_name().to_string_lossy().starts_with("backup-5-"))
            .unwrap()
            .path();
        assert!(!std::fs::read(&backup)?.starts_with(b"SQLite format"));
        let restored = dir.path().join("restore");
        std::fs::copy(backup, &restored)?;
        for mut old in [Vault::open(&restored)?, Vault::open(&path)?] {
            assert_eq!(old.migrate(target - 1)?.version, target - 1);
            assert!(!old
                .db
                .prepare("SELECT 1 FROM sqlite_schema WHERE name='deletion_request'")?
                .exists([])?);
            assert_eq!(
                old.db
                    .query_row("SELECT id FROM workspace", [], |r| r.get::<_, String>(0))?,
                f["workspace"]
            );
        }
        let current = v.migrate(target)?;
        assert!(v
            .db
            .prepare("SELECT 1 FROM sqlite_schema WHERE name='deletion_request'")?
            .exists([])?);
        v.db.pragma_update(None, "user_version", target + 1)?;
        drop(v);
        let mut v = Vault::open(&path)?;
        let newer = v.migrate(target)?;
        assert!(v.db.is_readonly(rusqlite::DatabaseName::Main)?);
        assert_eq!(
            v.db.execute_batch("DELETE FROM workspace")
                .unwrap_err()
                .sqlite_error_code(),
            Some(rusqlite::ErrorCode::ReadOnly)
        );
        println!(
            "STORAGE {}",
            json!({"states":["restored",current.state,newer.state],"version":current.version})
        );
        Ok(())
    }

    #[test]
    fn interrupt() -> Result<()> {
        if let Some(dir) = std::env::var_os("MILO_CRASH_DIR") {
            let mut v = Vault::open(&Path::new(&dir).join("vault"))?;
            v.upgrade(6, |db| {
                db.cache_flush().unwrap();
                std::process::exit(73)
            })?;
        }
        Ok(())
    }
}

// Called in a child of the synthetic diagnostic. Never open an existing directory.
pub fn interrupt_fixture() -> Result<()> {
    std::fs::create_dir("interrupted")?;
    let mut vault = Vault::open(Path::new("interrupted/vault"))?;
    vault.migrate(5)?;
    vault.db.execute(
        "INSERT INTO workspace(id,label,created_at,active) VALUES(?1,'fixture',0,1)",
        ["a0000000-0000-4000-8000-000000000001"],
    )?;
    vault.upgrade(6, |db| {
        if db.cache_flush().is_ok() {
            std::process::exit(73)
        }
    })?;
    Err("interrupt failed".into())
}

pub fn recover_fixture() -> Result<bool> {
    let dir = tempfile::tempdir()?;
    let status = std::process::Command::new(std::env::current_exe()?)
        .arg("--interrupt")
        .current_dir(dir.path())
        .status()?;
    let root = dir.path().join("interrupted");
    if status.code() != Some(73) || !root.join("vault-journal").try_exists()? {
        return Ok(false);
    }
    let path = root.join("vault");
    let mut vault = Vault::open(&path)?;
    let version: usize = vault
        .db
        .query_row("PRAGMA user_version", [], |row| row.get(0))?;
    if version != 5
        || vault
            .db
            .prepare("SELECT 1 FROM sqlite_schema WHERE name='deletion_request'")?
            .exists([])?
    {
        return Ok(false);
    }
    vault.migrate(6)?;
    drop(vault);
    let vault = Vault::open(&path)?;
    let restored = vault
        .db
        .prepare("SELECT 1 FROM sqlite_schema WHERE name='deletion_request'")?
        .exists([])?
        && vault
            .db
            .prepare("SELECT 1 FROM workspace WHERE label='fixture'")?
            .exists([])?;
    drop(vault);
    dir.close()?;
    Ok(restored)
}
