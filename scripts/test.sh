#!/usr/bin/env bash
# Runs the tests from an empty directory, because the plugin reads and writes its data files in
# the working directory, as it does in Chatterino's data/ folder.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
lua_bin="$(command -v lua5.4 || command -v lua || true)"
[ -x /opt/homebrew/opt/lua@5.4/bin/lua ] && lua_bin=/opt/homebrew/opt/lua@5.4/bin/lua
[ -n "$lua_bin" ] || { echo "Lua 5.4 is required" >&2; exit 1; }
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
cd "$work"
"$lua_bin" "$root/test/run.lua"
