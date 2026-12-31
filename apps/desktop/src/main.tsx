import { invoke } from "@tauri-apps/api/core"
import { createRoot } from "react-dom/client"

export interface ProbeReport {
  fts: boolean
  protectedReopen: boolean
  offline: boolean
  wrongKeyRejected: boolean
  noPlaintext: boolean
  sensitiveStorageAllowed: false
  vectors: boolean
  coldMs: number
  warmMs: number
  sqlite: string
  sqlcipher: string
  sqliteVec: string
}

export function probe(): Promise<ProbeReport> {
  return invoke("probe")
}

const root = createRoot(document.getElementById("root")!)
let pending = false
function show(message: string) {
  root.render(<>
    <h1>Milo</h1>
    <p role="status">{message}</p>
    <p>Sensitive data is blocked. This test uses only synthetic data.</p>
    <button disabled={pending} onClick={run} aria-keyshortcuts="Control+Enter">
      Run test again
    </button> <kbd>Ctrl + Enter</kbd>
  </>)
}

async function run() {
  if (pending) return
  pending = true
  show("Checking local storage…")
  let message = "Could not complete the local test."
  try {
    const r = await probe()
    message = r.fts && r.protectedReopen && r.offline && r.vectors
      ? `Local test completed. Created in ${r.coldMs} ms and reopened in ${r.warmMs} ms.`
      : "Local storage failed verification."
  } catch {
    // Keep native errors out of the UI.
  }
  pending = false
  show(message)
}

window.addEventListener("keydown", event => {
  if (event.ctrlKey && event.key === "Enter" && !event.repeat) {
    event.preventDefault()
    void run()
  }
})
void run()
