import { promisify } from "node:util"
import { execFile } from "node:child_process"
import { mkdtempSync, readdirSync, rmSync } from "node:fs"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { expect, it } from "vitest"

it("probe", async () => {
  const vault = mkdtempSync(join(tmpdir(), "milo-test-"))
  try {
    const {stdout: output} = await promisify(execFile)("cargo", [
      "run", "--offline", "--locked", "--quiet",
      "--manifest-path", "apps/desktop/src-tauri/Cargo.toml", "--bin", "probe",
    ], { env: { ...process.env, TMPDIR: vault }, encoding: "utf8" })
    const r = JSON.parse(output)
    expect(r.fts && r.protectedReopen && r.offline).toEqual(true)
    expect(r.wrongKeyRejected && r.noPlaintext && r.vectors).toEqual(true)
    expect(r.crashRecovered).toBe(true)
    expect(r.sensitiveStorageAllowed).toBe(false)
    expect(readdirSync(vault)).toEqual([])
  } finally {
    rmSync(vault, { recursive: true, force: true })
  }
}, 300_000)
