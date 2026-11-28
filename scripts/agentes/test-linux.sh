#!/usr/bin/env bash
# swift test de la lógica pura en el mismo contenedor que la CI.
set -euo pipefail
cd "$(dirname "$0")/../.."
docker run --rm -v "$PWD":/w -w /w/Packages/DaysCore swift:6.3-bookworm swift test
