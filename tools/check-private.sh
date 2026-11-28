#!/bin/bash
# Fails if the working tree or any commit reachable from $1 (default HEAD) contains a private pattern (PRD AC6).
# Usage: tools/check-private.sh [rev]. Patterns live OUTSIDE the repo, one extended regex per line (# = comment), case-insensitive:
#   ${SIDEKICK_PRIVATE_PATTERNS:-~/.config/sidekick-dev/private-patterns}
# The pattern list itself is private data, so it is never committed. Exit 0 = clean, 1 = hits, 2 = no pattern file.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
P=${SIDEKICK_PRIVATE_PATTERNS:-$HOME/.config/sidekick-dev/private-patterns}
[ -s "$P" ] || { echo "no pattern file: $P" >&2; exit 2; }
pat=$(mktemp); trap 'rm -f "$pat"' EXIT
grep -v -e '^#' -e '^[[:space:]]*$' "$P" > "$pat"
# LICENSE carries the copyright holder's name on purpose (MIT).
hits=$( { git grep -n -I -i -E -f "$pat" -- . ':!LICENSE' || true
          git log -p "${1:-HEAD}" --format='commit %H%nauthor %an <%ae>%ncommitter %cn <%ce>%n%B' -- . ':!LICENSE' \
            | grep -n -i -E -f "$pat" | sed 's/^/history:/' || true; } )
[ -z "$hits" ] && { echo "clean ($(wc -l < "$pat" | tr -d ' ') patterns)"; exit 0; }
# print where, never the pattern list
echo "$hits" | cut -c1-160; echo "$(echo "$hits" | wc -l | tr -d ' ') hit(s)" >&2; exit 1
