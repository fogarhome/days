#!/usr/bin/env bash
# swift test de la lógica pura en el mismo contenedor que la CI.
# Sin Docker (el Mac), swift test nativo: Linux lo sigue comprobando la CI.
set -euo pipefail
cd "$(dirname "$0")/../.."
if command -v docker >/dev/null && docker info >/dev/null 2>&1; then
  docker run --rm -v "$PWD":/w -w /w/Packages/DaysCore swift:6.3-bookworm swift test
else
  echo "Sin Docker: swift test nativo"
  swift test --package-path Packages/DaysCore
fi
