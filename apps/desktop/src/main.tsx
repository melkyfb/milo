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
    <p>Dados sensíveis bloqueados. Este teste usa apenas dados fictícios.</p>
    <button disabled={pending} onClick={run} aria-keyshortcuts="Control+Enter">
      Testar novamente
    </button> <kbd>Ctrl + Enter</kbd>
  </>)
}

async function run() {
  if (pending) return
  pending = true
  show("Verificando armazenamento local…")
  let message = "Não foi possível concluir o teste local."
  try {
    const r = await probe()
    message = r.fts && r.protectedReopen && r.offline && r.vectors
      ? `Teste local concluído. Criação em ${r.coldMs} ms e reabertura em ${r.warmMs} ms.`
      : "O armazenamento local falhou na verificação."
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
