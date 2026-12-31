// Run from the repository root with node packages/contracts/generate.ts [--check].
import { readFileSync, writeFileSync } from "node:fs"
import { execFile } from "node:child_process"
import schema from "./v1.json" with { type: "json" }

function emit(file: string, content: string) {
  if (process.argv.includes("--check")) {
    if (readFileSync(file, "utf8") !== content) throw new Error("Regenerate " + file)
  } else writeFileSync(file, content)
}

const routes = Object.entries(schema["x-operations"])
const defs = schema.$defs
const ref = (name: string) => ({ $ref: "#/components/schemas/" + name })
const paths: Record<string, unknown> = {}
const content = (name: string, mime = "application/json") => ({ [mime]: { schema: ref(name) } })
const errors = Object.fromEntries(defs.ErrorCode.enum.map(code =>
  [code, { $ref: "#/components/responses/CommandError" }]))
for (const [operationId, route] of routes) {
  const { path, method, request, response, status } = route
  const { properties, required } = defs[request as keyof typeof defs] as ObjectDef
  const parameters = Object.entries(properties)
    .filter(([key]) => method === "get" || key === "id")
    .map(([name, field]) => ({
      name, in: name === "id" ? "path" : "query", required: required.includes(name), schema: field,
    }))
  const body = method === "get" ? undefined : {
    required: true, content: content(request),
  }
  paths[path] = { [method]: {
    operationId, parameters, requestBody: body,
    responses: {
      [status]: { description: "Success", content: content(response, "stream" in route ? "text/event-stream" : undefined) },
      ...errors,
    },
  } }
}
// The local command includes the path id. HTTP carries it only in the URL.
const schemas = structuredClone(defs)
for (const [, route] of routes) {
  if (!route.path.includes("{id}")) continue
  const input = schemas[route.request as keyof typeof defs] as ObjectDef
  delete input.properties.id
  input.required = input.required.filter(k => k !== "id")
}
const api = {
  openapi: "3.1.0", info: { title: "Milo", version: "1.0.0" },
  security: [{ bearerAuth: [] }], paths,
  components: {
    schemas,
    responses: { CommandError: { description: "Command error", content: content("ErrorEnvelope") } },
    securitySchemes: { bearerAuth: { type: "http", scheme: "bearer" } },
  },
}
// JSON is also YAML 1.2.
emit("packages/contracts/openapi.yaml", JSON.stringify(api, null, 2).replaceAll("#/$defs/", "#/components/schemas/") + "\n")

type Field = { $ref: string }
type ObjectDef = { properties: Record<string, Field>, required: string[] }
const typeOf = (field: Field) => field.$ref.split("/").pop()!
const header = "// Generated from v1.json by packages/contracts/generate.ts\n"
let ts = header
let rust = header + "use serde::{Deserialize, Serialize};\n"
const derive = "#[derive(Debug, Serialize, Deserialize)]\n"
for (const [name, def] of Object.entries(defs)) {
  if ("properties" in def) {
    ts += `export interface ${name} {\n`
    rust += `${derive}#[serde(deny_unknown_fields)]\npub struct ${name} {\n`
    for (const [key, field] of Object.entries(def.properties)) {
      const required = def.required.includes(key)
      const type = typeOf(field)
      ts += `  ${key}${required ? "" : "?"}: ${type}\n`
      if (!required) rust += '#[serde(skip_serializing_if="Option::is_none")]\n'
      rust += `pub ${key === "type" ? "r#type" : key}: ${required ? type : "Option<"+type+">"},\n`
    }
    ts += "}\n"
    rust += "}\n"
  } else if ("enum" in def && def.type === "string") {
    ts += `export type ${name} = ${def.enum.map(v => JSON.stringify(v)).join(" | ")}\n`
    rust += derive + `pub enum ${name} {\n`
    for (const value of def.enum) {
      const variant = String(value).split(".").map(s => s[0].toUpperCase() + s.slice(1)).join("")
      rust += `#[serde(rename="${value}")] ${variant},\n`
    }
    rust += "}\n"
  } else {
    const types: Record<string, string[]> = {
      string: ["string", "String"], integer: ["number", "u64"], number: ["number", "f64"],
      boolean: ["boolean", "bool"], object: ["{ [key: string]: unknown }", "serde_json::Map<String, serde_json::Value>"],
      "string,null": ["string | null", "Option<String>"],
    }
    const [js, rs] = "items" in def ? [typeOf(def.items)+"[]", "Vec<"+typeOf(def.items)+">"] : types[String(def.type)]
    ts += `export type ${name} = ${"enum" in def ? def.enum.join(" | ") : js}\n`
    rust += `pub type ${name} = ${rs};\n`
  }
}
ts += "export interface Commands {\n"
rust += "#[derive(Debug, Serialize)]\n#[serde(untagged)]\npub enum DTO {\n"
let arms = ""
for (const [op, {request, response}] of routes) {
  ts += `  ${op}: { input: ${request}, output: ${response} }\n`
  rust += `${request}(${request}),\n`
  arms += `"${op}" => serde_json::from_value(input).ok().map(DTO::${request}),\n`
}
ts += '}\nexport type DTO = Commands[keyof Commands]["input"]\n'
rust += `}\npub(super) fn decode(operation: &str, input: serde_json::Value) -> Option<DTO> {
  match operation { ${arms} _ => None }
}\n`
emit("packages/contracts/types.ts", ts)
execFile("rustfmt", ["--edition", "2021"], (error, formatted) => {
  if (error) throw error
  emit("apps/desktop/src-tauri/src/bindings.rs", formatted)
}).stdin!.end(rust)
