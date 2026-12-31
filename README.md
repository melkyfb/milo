# Milo

**A second brain for you.** Milo is a local-first personal knowledge assistant in early development. The goal is to answer questions about your work and show the exact source behind each answer.

One example is a project budget corrected in March. Ask what you knew in February, then ask what the February budget was according to the corrected record. Milo should be able to show both answers and explain the difference.

## What runs today

The Linux desktop opens a **synthetic storage diagnostic** built in [Blood](https://github.com/anomalyco/blood). It checks an encrypted database, incorrect-key rejection, full-text and vector search, and recovery after an interrupted migration. Press **R** to repeat the checks and **Escape** to close the window.

The diagnostic uses a public test key and disposable fixtures. **Keep personal files, real credentials and meeting recordings out of this build.** Document Q&A, repository analysis, meeting transcription, email and calendar integrations are planned features.

## Getting started

For the native app, follow the [Linux build and run guide](native/README.md). The tested environment uses Blood 0.0.28, Clang 21, wgpu-native 29 and Wayland. Building the native diagnostic does not require the historical Tauri UI.

For the storage and contract tests alone, install Rust, Cargo, a C toolchain, Perl, Make, Node.js 26 and pnpm 12.31.0. Run these commands from the repository root. The first two commands fetch dependencies.

```sh
pnpm install --frozen-lockfile
cargo fetch --locked --manifest-path apps/desktop/src-tauri/Cargo.toml
cargo test --offline --locked --manifest-path apps/desktop/src-tauri/Cargo.toml
pnpm exec vitest run
```

After building the native CLI and both Rust helpers, run `MILO_BLOOD_TEST=1 pnpm exec vitest run` to include Blood in the shared validation suite. The fixtures exercise 16 operation schemas. They do not execute external actions.

## Contributing

English is Milo's default language for the project, technical communication and user interface. See the [contribution guide](CONTRIBUTING.md) and [agent instructions](AGENTS.md). Milo retains multilingual user data, source quotations and language-specific test fixtures.

## Monorepo guide

| Directory | Contents |
| --- | --- |
| [native](native/) | Blood workspace, desktop window, core and diagnostic CLI |
| [apps/desktop/src-tauri](apps/desktop/src-tauri/) | Rust storage probe, migrations and contract validator retained from the initial prototype |
| [packages](packages/) | Shared schemas, generated OpenAPI and TypeScript contracts |
| [tests](tests/) | Synthetic fixtures, parity tests and evaluation tooling |
| [docs](docs/) | [Architecture decisions](docs/adr/index.md), [verification results](docs/acceptance/M0.md) and [implementation plan](docs/superpowers/plans/2026-12-30-milo.md) |

The first product milestone is offline capture and retrieval with source history. See the [Blood architecture decision](docs/adr/015.md) for the boundaries between native application code and external libraries.
