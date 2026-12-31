#!/usr/bin/env bash
set -euo pipefail
dir=$(mktemp -d)
trap 'rm -rf -- "$dir"' EXIT
# No inherited session address, keyring control socket, display or user config.
env -i PATH=/usr/bin:/bin HOME="$dir" XDG_RUNTIME_DIR="$dir" \
  timeout 12 dbus-run-session -- bash -eu <<'SESSION'
gnome-keyring-daemon --foreground --components=secrets >/dev/null &
pid=$!
trap 'kill "$pid" 2>/dev/null || true' EXIT
for attempt in {1..50}; do
  if gdbus call --session --dest org.freedesktop.DBus \
     --object-path /org/freedesktop/DBus --method org.freedesktop.DBus.GetConnectionUnixProcessID \
     org.freedesktop.secrets 2>/dev/null | grep -Fq "uint32 $pid,"; then
    python3 - <<'PY'
import gi
gi.require_version("Secret", "1")
from gi.repository import Secret
schema = Secret.Schema.new("dev.milo.synthetic", Secret.SchemaFlags.NONE,
                           {"fixture": Secret.SchemaAttributeType.STRING})
attrs = {"fixture": "probe"}
assert Secret.password_store_sync(schema, attrs, Secret.COLLECTION_SESSION,
                                  "Synthetic", "fixture-only", None)
assert Secret.password_lookup_sync(schema, attrs, None) == "fixture-only"
assert Secret.password_clear_sync(schema, attrs, None)
assert Secret.password_lookup_sync(schema, attrs, None) is None
print("Disposable session collection passed")
PY
    exit 0
  fi
  sleep 0.1
done
echo "No isolated Secret Service" >&2
exit 1
SESSION
