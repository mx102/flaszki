#!/usr/bin/env bash
# Checks the JUMP_PIN secret before a build passes it as --dart-define
# (Level Jump, ADR 0005 v1.3 amendment, ADR 0007).
# Missing → warning, build goes on with Level Jump off. Malformed → fail.
set -euo pipefail
if [ -z "${JUMP_PIN:-}" ]; then
  echo "::warning::JUMP_PIN secret missing: Level Jump is off in this build"
elif ! [[ "$JUMP_PIN" =~ ^[0-9]{4}$ ]]; then
  echo "::error::JUMP_PIN must be exactly 4 digits"
  exit 1
fi
