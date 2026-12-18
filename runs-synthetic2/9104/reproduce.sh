#!/usr/bin/env bash
# Re-check this verdict without any model call: vuln-pass on the pinned code, fix-fail on the fixed copy.
# Needs the pinned contest checkout (commit in verdict.json); `exhibit prepare` creates it.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../.." && pwd)"
exec "$root/.venv/bin/python" -m exhibit.cli reproduce "$here"
