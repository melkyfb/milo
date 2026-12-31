import Ajv from "ajv/dist/2020.js"
import addFormats from "ajv-formats"
import schema from "./v1.json" with { type: "json" }
import type { Commands, DTO, ErrorEnvelope } from "./types"

export type Result<T> = { ok: true, value: T } | { ok: false, error: ErrorEnvelope }
const ajv = addFormats(new Ajv({ ownProperties: true }))
const validators = new Map(Object.entries(schema["x-operations"]).map(([name, route]) => [
  name, ajv.compile<DTO>({ $defs: schema.$defs, $ref: "#/$defs/" + route.request }),
]))

export function validate<K extends keyof Commands>(operation: K, input: unknown): Result<Commands[K]["input"]>
export function validate(operation: string, input: unknown): Result<DTO>
export function validate(operation: string, input: unknown): Result<DTO> {
  if (input && typeof input === "object" && !Array.isArray(input)
    && "known_as_of" in input && !("known_at" in input)) {
    const { known_as_of, ...rest } = input
    input = { ...rest, known_at: known_as_of }
  }
  const check = validators.get(operation)
  if (check && check(input)) return { ok: true, value: input }
  return { ok: false, error: {
    code: 400, message: "Invalid command", correlation_id: crypto.randomUUID(), retryable: false,
  } }
}
