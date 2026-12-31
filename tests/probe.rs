#[test]
fn synthetic_cli_reports_both_runs() {
    let output = std::process::Command::new(env!("CARGO_BIN_EXE_probe"))
        .output()
        .unwrap();
    assert!(output.status.success());
    let r: serde_json::Value = serde_json::from_slice(&output.stdout).unwrap();
    assert_eq!(r["crashRecovered"], true);
    for field in ["coldMs", "warmMs"] {
        assert!(r[field].as_u64().is_some());
    }
    for field in ["sqlcipher", "sqlite", "sqliteVec"] {
        assert!(r[field].as_str().is_some_and(|s| !s.is_empty()));
    }
}
