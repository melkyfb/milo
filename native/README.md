# Milo native M0

Run this Linux x86-64 diagnostic only from a trusted development checkout. Keep the executable in `native/`. It resolves the debug probe relative to its own location using Linux procfs. It never accepts a path, key or user content. The Rust probe owns its temporary directory and closes it before returning a synthetic report. Press R to rerun or Escape to close.

The workspace lives here to isolate the Blood packages from the Tauri compatibility project. The `milo` library declares no host capabilities. The desktop package uses Fs for executable discovery and Process for two fixed helpers. Only the CLI entry requests Stdio. Its two direct official UI dependencies require FFI. Only `ui` gets the live relayout callback. The lock pins 11 dependencies. The native host uses C libraries outside Blood capability enforcement.

## Prepare once

Use Blood 0.0.28, Clang 21, bubblewrap, a Vulkan driver, Wayland, XCB/RandR, xkbcommon, FreeType, HarfBuzz and Fontconfig development libraries. Install the existing Rust probe prerequisites and cache its dependencies. From the repository root, fetch the [official wgpu-native release](https://github.com/gfx-rs/wgpu-native/releases/tag/v29.0.0.0) and verify it.

```sh
export MILO_WGPU="$PWD/.superpowers/sdk/wgpu"
mkdir -p "$MILO_WGPU"
curl -fL https://github.com/gfx-rs/wgpu-native/releases/download/v29.0.0.0/wgpu-linux-x86_64-release.zip -o "$MILO_WGPU/wgpu.zip"
echo "cf614af80f23c6364a13f6569e7ae4ca7367ebf6062e3d3d6e80e205264636b4  $MILO_WGPU/wgpu.zip" | sha256sum -c - &&
  unzip -o "$MILO_WGPU/wgpu.zip" -d "$MILO_WGPU"
(cd native && blood pkg fetch)
```

The included `build-env` launcher assumes a private Clang installation under `~/.local/blood/clang/usr` with `~/.local/blood/blood-clang` invoking its clang-21. It mounts the compiler and WebGPU headers read-only in a temporary system include directory for Blood's external package checks. It isolates networking and leaves the system include tree unchanged. Adjust those two compiler paths for other installations. Keep the SDK library in place because the executable links to its absolute path.

## Offline verification

```sh
cargo build --offline --locked --manifest-path apps/desktop/src-tauri/Cargo.toml --bin probe --bin contracts
cd native
./build-env blood --frozen test
./build-env blood --frozen check
./build-env blood --frozen lint
./build-env blood --frozen build desktop.cli.main -o milo-contracts
./build-env blood --frozen build desktop.main -o milo-ui
bwrap --die-with-parent --unshare-net --ro-bind / / --dev /dev --dev-bind /dev/dri /dev/dri --proc /proc --tmpfs /tmp --unsetenv DISPLAY ./milo-ui
```

This last command requires a Wayland session. The child runs synchronously with a five-second timeout. A missing binary, a nonzero exit or invalid check results show a generic failure. A forced termination may leave a synthetic fixture in the temporary directory until the sandbox exits.

## Synthetic contracts and crash recovery

From the repository root after building both helpers and both Blood entries, run

```sh
cargo test --locked --offline --manifest-path apps/desktop/src-tauri/Cargo.toml
pnpm exec vitest run
MILO_BLOOD_TEST=1 pnpm exec vitest run
```

The default suite calls Rust directly. The opt-in suite sends the identical 16-operation fixtures through Blood, including literal numeric spellings. The CLI accepts only synthetic JSON batches on stdin (64 KiB, 1–128 operation/object pairs, at most 256 keys per object). It sends the original bytes to the local Rust DTO validator through a pipe. Blood checks envelope shape and count, rejects duplicate keys, filters explicit scopes to the single test UUID and reconstructs output. Invalid commands yield 400 and foreign scopes yield 403. Protocol or helper failures exit 1 without payload. The transport rejects U+FFFD because the child API decodes malformed UTF-8 lossily. Validation has no command execution path. Cancellation is a preflight flag in the adapter. This fixture policy cannot authorize real operations.

The UI requires the probe to pass crash recovery. The probe starts itself inside its own temporary directory. Its child creates a fresh synthetic vault, commits a marker at schema 5, flushes dirty pages and exits before schema 6 commits. The parent checks the journal, rollback, successful retry and marker after reopening. Never use this diagnostic with user data.
