#!/usr/bin/env bash
# Analyse statique avec Slither, avant puis après correction.
# Les résultats bruts sont enregistrés dans audit/. Leur tri (vrais et faux positifs)
# est expliqué dans audit/RAPPORT_AUDIT.md.
set -uo pipefail
cd "$(dirname "$0")" || exit 1
export PATH="$HOME/.local/bin:$PATH"

analyser() { # analyser <dossier à analyser> <dossier à ignorer>
  echo "Analyse de src/$1..."
  slither . --filter-paths "lib/|test/|script/|src/attack|src/$2" --disable-color >"audit/slither-$1.txt" 2>&1
  grep -E '^Detector' "audit/slither-$1.txt" | sed 's/^/   /'
  grep -oE '[0-9]+ result\(s\) found' "audit/slither-$1.txt" | sed 's/^/   /'
}

analyser vulnerable secure
analyser secure vulnerable
echo "Détail complet : audit/slither-vulnerable.txt et audit/slither-secure.txt"
