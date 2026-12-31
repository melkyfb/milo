mod bindings;
pub mod dto;
pub mod migrate;
use rusqlite::{ffi, Connection, Error, ErrorCode};
use serde::Serialize;
use std::{path::Path, sync::OnceLock, time::Instant};

#[derive(Serialize)]
#[serde(rename_all = "camelCase")]
pub struct ProbeReport {
    fts: bool,
    vectors: bool,
    protected_reopen: bool,
    wrong_key_rejected: bool,
    no_plaintext: bool,
    offline: bool,
    sensitive_storage_allowed: bool,
    cold_ms: u128,
    warm_ms: u128,
    sqlite: String,
    sqlcipher: String,
    sqlite_vec: String,
}

// Public synthetic fixture only. This is never a user vault.
const MARKER: &str = "milofixture20300101";
const KEY: &str = "public-milo-test-key";

fn open(path: &Path, key: &str) -> rusqlite::Result<Connection> {
    let db = Connection::open(path)?;
    if !key.is_empty() {
        db.pragma_update(None, "key", key)?;
    }
    db.execute_batch("PRAGMA temp_store=MEMORY;")?;
    Ok(db)
}

fn rejected(path: &Path, key: &str) -> bool {
    matches!(open(path,key).and_then(|db| db.query_row("SELECT count(*) FROM sqlite_master",[],|_|Ok(()))),
        Err(Error::SqliteFailure(e,_)) if e.code==ErrorCode::NotADatabase)
}

fn run() -> Result<ProbeReport, Box<dyn std::error::Error>> {
    let start = Instant::now();
    static VEC: OnceLock<i32> = OnceLock::new();
    // sqlite-vec exports SQLite's extension entry point with an opaque C signature.
    let code = VEC.get_or_init(|| unsafe {
        ffi::sqlite3_auto_extension(Some(std::mem::transmute(
            sqlite_vec::sqlite3_vec_init as *const (),
        )))
    });
    if *code != ffi::SQLITE_OK {
        return Err("vec registration failed".into());
    }
    let dir = tempfile::tempdir()?;
    let path = dir.path().join("fixture.db");
    let db = open(&path, KEY)?;
    let sqlcipher = db.query_row("PRAGMA cipher_version", [], |r| r.get(0))?;
    db.execute_batch(
        "CREATE VIRTUAL TABLE notes USING fts5(body);
        CREATE VIRTUAL TABLE embeddings USING vec0(v float[2]);
        INSERT INTO embeddings(rowid,v) VALUES (1,'[1,0]'),(2,'[0,1]');",
    )?;
    db.execute("INSERT INTO notes VALUES (?)", [MARKER])?;
    db.close().map_err(|(_, e)| e)?;
    let cold_ms = start.elapsed().as_millis();
    let bytes = std::fs::read(&path)?;
    let no_plaintext = !bytes.starts_with(b"SQLite format 3")
        && !bytes.windows(MARKER.len()).any(|b| b == MARKER.as_bytes());
    let start = Instant::now();
    let db = open(&path, KEY)?;
    let fts = db.query_row(
        "SELECT body FROM notes WHERE notes MATCH ?",
        [MARKER],
        |r| Ok(r.get::<_, String>(0)? == MARKER),
    )?;
    let vectors = db.query_row(
        "SELECT rowid FROM embeddings WHERE v MATCH '[0,1]' AND k=1",
        [],
        |r| Ok(r.get::<_, i64>(0)? == 2),
    )?;
    let warm_ms = start.elapsed().as_millis();
    let offline = db.path().map(Path::new) == Some(path.as_path()) && fts && vectors;
    let sqlite_vec = db.query_row("SELECT vec_version()", [], |r| r.get(0))?;
    drop(db);
    let wrong_key_rejected = rejected(&path, "wrong");
    let protected_reopen = fts && wrong_key_rejected && no_plaintext && rejected(&path, "");
    dir.close()?;
    Ok(ProbeReport {
        fts,
        vectors,
        protected_reopen,
        wrong_key_rejected,
        no_plaintext,
        offline,
        sensitive_storage_allowed: false,
        cold_ms,
        warm_ms,
        sqlite: rusqlite::version().into(),
        sqlcipher,
        sqlite_vec,
    })
}

pub fn probe() -> Result<ProbeReport, String> {
    run().map_err(|_| "Synthetic compatibility probe failed".into())
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn missing_file_is_not_key_rejection() {
        let dir = tempfile::tempdir().unwrap();
        assert!(!rejected(&dir.path().join("missing/db"), "wrong"));
    }
}
