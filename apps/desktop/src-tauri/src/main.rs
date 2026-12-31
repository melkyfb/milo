#[tauri::command]
async fn probe() -> Result<milo::ProbeReport, String> {
    let report = tauri::async_runtime::spawn_blocking(milo::probe)
        .await
        .map_err(|_| "Probe interrupted".to_string())??;
    #[cfg(debug_assertions)]
    eprintln!("Synthetic probe completed");
    Ok(report)
}

#[cfg(feature = "smoke")]
#[tauri::command]
fn rendered(app: tauri::AppHandle, start: tauri::State<'_, std::time::Instant>, status: String) {
    if status.starts_with("Local test completed. Created in ") && status.ends_with(" ms.") {
        println!("renderedMs={}", start.elapsed().as_millis());
        app.exit(0);
    } else {
        app.exit(1);
    }
}

fn main() {
    #[cfg(feature="smoke")]
    let builder = tauri::Builder::default()
        .manage(std::time::Instant::now())
        .invoke_handler(tauri::generate_handler![probe, rendered])
        .on_page_load(|view, payload| {
            if matches!(payload.event(), tauri::webview::PageLoadEvent::Finished) {
                view.eval(r#"
                    (() => {
                      const check = () => {
                        const node = document.querySelector('[role=status]');
                        if (!node?.getClientRects().length || node.innerText.startsWith('Checking local storage')) {
                          requestAnimationFrame(check);
                          return;
                        }
                        window.__TAURI_INTERNALS__.invoke('rendered', {status: node.innerText});
                      };
                      requestAnimationFrame(check);
                    })()
                "#).expect("could not install smoke observer");
            }
        });
    #[cfg(not(feature = "smoke"))]
    let builder = tauri::Builder::default().invoke_handler(tauri::generate_handler![probe]);
    builder
        .run(tauri::generate_context!())
        .expect("Milo desktop failed to start");
}
