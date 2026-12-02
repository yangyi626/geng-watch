#!/bin/sh
set -eu
cd "$(dirname "$0")"
if ! command -v node >/dev/null 2>&1; then
  echo 'Node.js 20 or later is required. To play, open Play.html instead.'
  exit 1
fi
echo 'Open http://localhost:5173 — Ctrl+C to stop.'
exec node scripts/serve.mjs
