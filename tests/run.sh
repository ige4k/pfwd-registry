#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
export PFWD_REGISTRY="$TMP/registry.json"
PFWD="$ROOT/bin/pfwd"

fail() {
  printf 'not ok - %s\n' "$*" >&2
  exit 1
}

ok() {
  printf 'ok - %s\n' "$*"
}

"$PFWD" add rpc-local 8545 127.0.0.1:8545 "execution node" >/dev/null
"$PFWD" add rpc-ws 8546 127.0.0.1:8546 "websocket" >/dev/null
[[ -f "$PFWD_REGISTRY" ]] || fail "registry file missing"
grep -q '"forwards": \[' "$PFWD_REGISTRY" || fail "forwards array missing"
grep -q '"name": "rpc-local"' "$PFWD_REGISTRY" || fail "first entry missing"
grep -q '"port": 8546' "$PFWD_REGISTRY" || fail "second entry missing"
ok "add writes entries"

if "$PFWD" add other 8545 127.0.0.1:9999 >/dev/null 2>&1; then
  fail "duplicate port accepted"
fi
ok "duplicate port rejected"

if "$PFWD" add rpc-local 9999 127.0.0.1:9999 >/dev/null 2>&1; then
  fail "duplicate name accepted"
fi
ok "duplicate name rejected"

out="$("$PFWD" check 8545 || true)"
case "$out" in
  *rpc-local*) ok "check reports owner" ;;
  *) fail "check did not report owner" ;;
esac

if "$PFWD" check 9000 | grep -q 'free'; then
  ok "check reports free port"
else
  fail "check did not report free port"
fi

"$PFWD" remove rpc-local >/dev/null
if grep -q '"name": "rpc-local"' "$PFWD_REGISTRY"; then
  fail "remove left entry"
fi
ok "remove drops entry"

if "$PFWD" list | grep -q 'rpc-ws'; then
  ok "list shows remaining entry"
else
  fail "list missing entry"
fi

printf 'all tests passed\n'
