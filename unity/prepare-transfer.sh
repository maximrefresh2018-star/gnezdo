#!/usr/bin/env bash
# Unity Build Automation resolves hooks from this Unity project folder.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
exec bash "$ROOT/tools/unity-transfer/uba-prebuild.sh"
