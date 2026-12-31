import { execFile } from "node:child_process"
import { promisify } from "node:util"
import { copyFileSync, mkdirSync, mkdtempSync, rmSync, writeFileSync } from "node:fs"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { expect, it } from "vitest"
import { validate } from "../packages/contracts/validate"

const id = "a0000000-0000-4000-8000-000000000001"
const now = "2026-12-30T00:00:00Z"
const search = { query: "x", scopes: [id] }
const invalid = [{ workspace: id }, { query: "x".repeat(4001) }, { scopes: Array(21).fill(id) }, { limit: 101 }]

it("keeps generated bindings and OpenAPI in sync", async () => {
  await promisify(execFile)(process.execPath, ["packages/contracts/generate.ts", "--check"])
})

it("contracts", () => {
  const r = { codes: invalid.map(change => {
    const result = validate("searchKnowledge", { ...search, ...change })
    return result.ok ? 200 : result.error.code
  }) }
  expect(r.codes).toEqual([400,400,400,400])
})

it("accepts only the same command DTOs in TS and native code", async () => {
  const idem = { idempotency_key: id }
  const valid: Record<string, object> = {
    importSource: { source_kind: "pdf", artifact_ref: id, class: "personal", scope_id: id, ...idem },
    createNote: { blocks: [{ type: "paragraph" }], scope_id: id, ...idem },
    patchNote: { id, base_revision: id, ops: [{ type: "insert" }], ...idem },
    getTimeline: { scope_id: [id], known_at: now },
    searchKnowledge: { ...search, limit: 1 },
    reviewClaim: { id, base_revision: id, decision: "accept" },
    deleteSource: { id, confirmed_preview_id: id, ...idem },
    getDeletion: { id },
    runAssistant: { intent: "summary", scopes: [id], ...idem },
    runEvents: { id, cursor: "a" },
    decideApproval: { id, decision: "deny", args_digest: "abc", policy_version: 1 },
    pushSync: { device_id: id, operations: [{ op_id: id, seq: 1, envelope: "ciphertext" }] },
    pullSync: { after: "a", limit: 100 },
    getJob: { id },
    cancelJob: { id, ...idem },
    exportData: { scopes: [id], format: "md", attachments: false },
  }
  const fixtures: {operation:string, input:object, expected:object|null}[] = Object.entries(valid).flatMap(([operation, input]) => [
    { operation, input, expected: input },
    { operation, input: { ...input, workspace: id }, expected: null },
    { operation, input: {}, expected: null },
  ])
  const max = { query: "😀".repeat(4000), scopes: Array(20).fill(id), limit: 100, valid_at: now }
  fixtures.push(
    { operation: "searchKnowledge", input: max, expected: max },
    { operation: "searchKnowledge", input: { ...search, known_as_of: now }, expected: { ...search, known_at: now } },
    { operation: "cancelJob", input: { id }, expected: null },
    { operation: "pushSync", input: { device_id: id, operations: [{ op_id: id, seq: 1, envelope: "x", extra: true }] }, expected: null },
    { operation: "exportData", input: { ...valid.exportData, format: "docx" }, expected: null },
    { operation: "unknown", input: {}, expected: null },
    ...[...invalid, { query: "" }, { scopes: [] }, { scopes: ["invalid"] }, { limit: 0 }, { limit: 1.1 },
      { known_at: now, known_as_of: now }, { known_at: "2026-02-30T00:00:00Z" }, { valid_at: "2026-12-30" }]
      .map(change => ({ operation: "searchKnowledge", input: { ...search, ...change }, expected: null })),
  )
  // Preserve the numeric spelling across the native process boundary.
  const rawCases = fixtures.map(({ operation, input }) => JSON.stringify([operation, input]))
  for (const literal of ["1.0", "1e0", "1.1"]) {
    const raw = `["searchKnowledge",{"query":"x","scopes":["${id}"],"limit":${literal}}]`
    rawCases.push(raw)
    const [operation, input] = JSON.parse(raw)
    fixtures.push({ operation, input, expected: literal === "1.1" ? null : { ...search, limit: 1 } })
  }
  const vault = mkdtempSync(join(tmpdir(), "milo-contracts-"))
  try {
    const blood = process.env.MILO_BLOOD_TEST === "1"
    const native = await new Promise<unknown[]>((resolve, reject) => {
      const child = execFile(blood ? "native/milo-contracts" : "cargo", blood ? [] : [
        "run", "--offline", "--locked", "--quiet", "--manifest-path", "apps/desktop/src-tauri/Cargo.toml", "--bin", "contracts",
      ], { env: { ...process.env, TMPDIR: vault } }, (error, output) => {
        if (error) reject(error)
        else {
          try { resolve(JSON.parse(output)) } catch (parseError) { reject(parseError) }
        }
      })
      child.stdin!.end(`[${rawCases.join(",")}]`)
    })
    expect(native).toHaveLength(fixtures.length)
    fixtures.forEach(({ operation, input, expected }, i) => {
      for (const result of [validate(operation, input), native[i]]) {
        if (expected) expect(result, operation).toEqual({ ok: true, value: expected })
        else expect(result, operation).toMatchObject({ ok: false, error: { code: 400, retryable: false } })
      }
    })
  } finally {
    rmSync(vault, { recursive: true, force: true })
  }
}, 300_000)

if (process.env.MILO_BLOOD_TEST === "1") {
  const run = (bin: string, input: string) => new Promise<{ status: number, stdout: string, stderr: string }>(resolve => {
    const child = execFile(bin, { timeout: 8000 }, (err, stdout, stderr) => {
      resolve({ status: err ? Number(err.code) : 0, stdout, stderr })
    })
    child.stdin!.end(input)
  })

  it("denies a foreign scope and strips command error details", async () => {
    const input = JSON.stringify([
      ["searchKnowledge", { query: "private", scopes: [id, "b0000000-0000-4000-8000-000000000001"] }],
      ["getJob", { id: "private" }],
    ])
    const result = await run("native/milo-contracts", input)
    expect(result.status).toBe(0)
    expect(result.stderr).toBe("")
    expect(JSON.parse(result.stdout)).toEqual([
      { ok: false, error: { code: 403, retryable: false } },
      { ok: false, error: { code: 400, retryable: false } },
    ])
  })

  it("fails silently on malformed batches and missing, broken or malformed helpers", async () => {
    const root = mkdtempSync(join(tmpdir(), "milo-transport-"))
    try {
      const bin = join(root, "native/milo-contracts")
      const debug = join(root, "apps/desktop/src-tauri/target/debug")
      mkdirSync(join(root, "native"))
      mkdirSync(debug, { recursive: true })
      copyFileSync("native/milo-contracts", bin)
      const batch = JSON.stringify([["getJob", { id }]])
      const fails = async (input: string) => {
        const r = await run(bin, input)
        expect(r.status).toBe(1)
        expect([r.stdout, r.stderr]).toEqual(["", ""])
      }
      await fails(batch)
      const fake = (out: string, status = 0) => writeFileSync(join(debug, "contracts"),
        `#!/bin/sh\ncat >/dev/null\necho private >&2\necho '${out}'\nexit ${status}\n`, { mode: 0o700 })
      const ok = JSON.stringify([{ ok: true, value: { id } }])
      fake(ok, 7)
      await fails(batch)
      for (const bad of ["private", "[]", ok + "x", '[{"ok":false,"error":"private"}]']) {
        fake(bad)
        await fails(batch)
      }
      fake(ok)
      expect((await run(bin, batch)).status).toBe(0)
      await fails("private")
      await fails(batch.replace('"id":', '"id":"private","id":'))
    } finally {
      rmSync(root, { recursive: true, force: true })
    }
  })
}
