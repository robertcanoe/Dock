#!/bin/bash
# Publica como anotaciones de GitHub los errores, avisos y tests fallidos de los registros de
# xcodebuild, para verlos en el commit sin tener que abrir el registro completo.
set -uo pipefail

root="$(pwd)/"
for log in "$@"; do
  [ -f "$log" ] || continue

  grep -E '^/.*:[0-9]+:[0-9]+: (error|warning): ' "$log" | sort -u | head -40 |
    while IFS= read -r line; do
      if [[ "$line" =~ ^(/.*):([0-9]+):([0-9]+):\ (error|warning):\ (.*)$ ]]; then
        echo "::${BASH_REMATCH[4]} file=${BASH_REMATCH[1]#"$root"},line=${BASH_REMATCH[2]},col=${BASH_REMATCH[3]}::${BASH_REMATCH[5]}"
      fi
    done

  grep -E '^(error|xcodebuild: error|ld: |Undefined symbol)' "$log" | sort -u | head -10 |
    while IFS= read -r line; do echo "::error::$line"; done

  grep -E "recorded an issue|Expectation failed|Test run with|Test Case .* failed|Fatal error|\*\* .* FAILED \*\*" "$log" | sort -u | head -30 |
    while IFS= read -r line; do
      case "$line" in
        *passed*) echo "::notice::$line" ;;
        *) echo "::error::$line" ;;
      esac
    done
done
exit 0
