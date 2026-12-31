use milo::dto::validate;
use serde_json::{json, Value};

fn main() -> Result<(), serde_json::Error> {
    let cases: Vec<(String, Value)> = serde_json::from_reader(std::io::stdin())?;
    let results: Vec<_> = cases
        .into_iter()
        .map(|(operation, input)| match validate(&operation, input) {
            Ok(value) => json!({"ok":true,"value":value}),
            Err(error) => json!({"ok":false,"error":error}),
        })
        .collect();
    serde_json::to_writer(std::io::stdout(), &results)
}
