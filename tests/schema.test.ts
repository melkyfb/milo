import { execFile } from "node:child_process"
import { promisify } from "node:util"
import { expect, it } from "vitest"
import fixture from "./fixtures/storage.json"

it("schema", async () => {
  expect(Date.parse(fixture.clock)).toBe(fixture.epochMs)
  const { stdout } = await promisify(execFile)("cargo", [
    "test", "--offline", "--locked", "--quiet",
    "--manifest-path", "apps/desktop/src-tauri/Cargo.toml",
    "--lib", "migrate::tests::", "--", "--nocapture", "--test-threads=1",
  ])
  const result = stdout.match(/STORAGE (\{.*\})/)
  expect(result, "native migration scenario did not run").toBeTruthy()
  const r = JSON.parse(result![1])
  expect(r.states).toEqual(["restored","current","read_only"])
  expect(r.version).toBe(fixture.target)
}, 300_000)
