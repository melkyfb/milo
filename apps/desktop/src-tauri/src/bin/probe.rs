fn main() -> Result<(), &'static str> {
    let failed = "Synthetic compatibility probe failed";
    if std::env::args_os().nth(1).as_deref() == Some("--interrupt".as_ref()) {
        milo::migrate::interrupt_fixture().map_err(|_| failed)?;
        return Err(failed);
    }
    let mut report =
        serde_json::to_value(milo::probe().map_err(|_| failed)?).map_err(|_| failed)?;
    report["crashRecovered"] = milo::migrate::recover_fixture().map_err(|_| failed)?.into();
    println!("{report}");
    Ok(())
}
