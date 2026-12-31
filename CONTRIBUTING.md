# Contributing to Milo

Milo uses English as the default language for project communication and
built-in interface text. Read [AGENTS.md](AGENTS.md) for the complete language
policy, including intentional multilingual exceptions.

## Language review

Before opening a pull request:

1. Write the description, commit messages, new identifiers, documentation,
   comments, and default interface and diagnostic text in English.
2. Check the diff for untranslated project-owned content; preserve user
   content, test fixtures, third-party material and stable interfaces.
3. Update the assertions for changed UI copy and verify the default locale.
   The browser acceptance test checks English copy even with a Portuguese
   browser locale. The multilingual corpus tests must remain unchanged.

Use the [native build and verification guide](native/README.md) for Blood
changes and the [main README](README.md#getting-started) for shared contracts
and storage diagnostics. The historical Tauri compatibility frontend can be
checked with:

```sh
pnpm --filter @milo/desktop build
pnpm exec playwright test
```

Use only synthetic data during development and validation. The language policy
is reviewed by contributors and coding agents; an automated locale check does
not establish the language of arbitrary prose.
