#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
for helper in WebKitNetworkProcess WebKitWebProcess; do
  if [[ ! -x /usr/lib/x86_64-linux-gnu/webkit2gtk-4.1/$helper ]]; then
    echo "BLOCKED: install WebKitGTK 4.1 runtime ($helper missing)" >&2
    exit 77
  fi
done
if [[ -z ${WAYLAND_DISPLAY:-} ]]; then
  echo "BLOCKED: no Wayland session" >&2
  exit 77
fi
pnpm --filter @milo/desktop build
cd apps/desktop/src-tauri
cargo build --locked --offline --features smoke --bin milo
# Fail closed if this host disallows network namespaces.
result=$(timeout -k 2s 20s unshare --user --map-current-user --net -- target/debug/milo)
printf '%s\n' "$result"
grep -Eq '^renderedMs=[0-9]+$' <<<"$result"
