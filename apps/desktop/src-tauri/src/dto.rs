pub use crate::bindings::*;
use serde_json::{json, Value};
use std::{collections::HashMap, sync::LazyLock};

static SCHEMA: LazyLock<Value> = LazyLock::new(|| {
    serde_json::from_str(include_str!("../../../../packages/contracts/v1.json")).unwrap()
});

static COMMANDS: LazyLock<HashMap<String, jsonschema::Validator>> = LazyLock::new(|| {
    let schema = &*SCHEMA;
    schema["x-operations"]
        .as_object()
        .unwrap()
        .iter()
        .map(|(name, route)| {
            let validator = jsonschema::options()
                .should_validate_formats(true)
                .build(&json!({
                    "$defs": schema["$defs"],
                    "$ref": format!("#/$defs/{}", route["request"].as_str().unwrap()),
                }))
                .expect("valid embedded command schema");
            (name.clone(), validator)
        })
        .collect()
});

// Called only after schema validation. All v1 integer fields are bounded
// non-negative safe integers. Serde requires their integer representation.
fn normalize_integers(value: &mut Value, definition: &Value) {
    let resolve = |field: &Value| SCHEMA.pointer(field["$ref"].as_str()?.strip_prefix('#')?);
    match value {
        Value::Number(n) if n.is_f64() && definition["type"] == "integer" => {
            *n = (n.as_f64().unwrap() as u64).into();
        }
        Value::Object(fields) => {
            for (key, child) in fields {
                if let Some(schema) = resolve(&definition["properties"][key]) {
                    normalize_integers(child, schema);
                }
            }
        }
        Value::Array(items) => {
            if let Some(schema) = resolve(&definition["items"]) {
                for item in items {
                    normalize_integers(item, schema);
                }
            }
        }
        _ => {}
    }
}

pub fn validate(operation: &str, mut input: Value) -> Result<DTO, ErrorEnvelope> {
    if let Some(fields) = input.as_object_mut() {
        if !fields.contains_key("known_at") {
            if let Some(date) = fields.remove("known_as_of") {
                fields.insert("known_at".into(), date);
            }
        }
    }
    COMMANDS
        .get(operation)
        .filter(|schema| schema.is_valid(&input))
        .and_then(|_| {
            let request = SCHEMA["x-operations"][operation]["request"].as_str()?;
            normalize_integers(&mut input, &SCHEMA["$defs"][request]);
            decode(operation, input)
        })
        .ok_or_else(|| ErrorEnvelope {
            code: 400,
            message: "Invalid command".into(),
            correlation_id: uuid::Uuid::new_v4().to_string(),
            retryable: false,
            details: None,
        })
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn normalizes_nested_integers_but_preserves_opaque_blocks() {
        let id = "a0000000-0000-4000-8000-000000000001";
        let push = json!({"device_id":id,"operations":[{"op_id":id,"seq":1.0,"envelope":"x"}]});
        let value = serde_json::to_value(validate("pushSync", push).unwrap()).unwrap();
        assert!(value["operations"][0]["seq"].is_u64());
        let note = json!({"scope_id":id,"blocks":[{"seq":1.0}],"idempotency_key":id});
        let value = serde_json::to_value(validate("createNote", note).unwrap()).unwrap();
        assert!(value["blocks"][0]["seq"].is_f64());
    }

    #[test]
    fn errors_do_not_echo_input() {
        let error = validate("getJob", json!({"id":"private"})).unwrap_err();
        assert_eq!(error.code, 400);
        assert!(!serde_json::to_string(&error).unwrap().contains("private"));
    }
}
