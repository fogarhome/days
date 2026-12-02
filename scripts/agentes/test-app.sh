#!/usr/bin/env bash
# Tests de la app (arranque y capturas) en el simulador. Solo en macOS, con Xcode y xcodegen.
# Una captura nueva se graba sola la primera vez y ese test falla: vuelve a pasar el script.
set -euo pipefail
cd "$(dirname "$0")/../.."
xcodegen generate >/dev/null
# Carpeta de compilación compartida entre worktrees: si no, cada issue compila de cero y llena el disco.
xcodebuild -project Days.xcodeproj -scheme Days \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  -derivedDataPath "${DAYS_DERIVED:-$HOME/Library/Caches/days-derived}" \
  CODE_SIGNING_ALLOWED=NO test 2>&1 | grep -E 'error:|warning: unable|Test Case .* (passed|failed)|\*\* TEST|Executed' | tail -n 60
