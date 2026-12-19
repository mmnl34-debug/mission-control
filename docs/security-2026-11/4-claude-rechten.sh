#!/usr/bin/env bash
# Door Gertjan zelf te draaien in Claude Code:  ! bash ~/projects/mission-control/docs/security-2026-11/4-claude-rechten.sh
# 1) test het guard-pakket, 2) installeert het, 3) laat Claude voortaan vragen bij python3/node/npm/pip/push.
set -euo pipefail
DIR="$(cd "$(dirname "$0")/../guard-pakket" && pwd)"
SETTINGS="$HOME/.claude/settings.json"

# Uitvoer eerst opvangen: `test | grep -q` kan met pipefail ten onrechte falen.
OUT="$(bash "$DIR/test-guard.sh")" || { echo "$OUT"; echo "Test niet schoon: niets geïnstalleerd."; exit 1; }
tail -3 <<<"$OUT"
cp -p "$SETTINGS" "$SETTINGS.bak-rechten-$(date +%Y%m%d-%H%M%S)"
bash "$DIR/install-guard.sh" >/dev/null

TMP="$(mktemp)"
jq '["Bash(python3 *)","Bash(node *)","Bash(npm run *)","Bash(npm install *)","Bash(pip install *)","Bash(pip3 install *)"] as $move
  | .permissions.allow = (.permissions.allow - $move - ["Bash(git push origin main)"])
  | .permissions.ask = (((.permissions.ask // []) + $move + ["Bash(git push *)"]) | unique)' "$SETTINGS" > "$TMP"
jq empty "$TMP"; cat "$TMP" > "$SETTINGS"; rm -f "$TMP"
jq '{ask: .permissions.ask, allow: .permissions.allow}' "$SETTINGS"
echo "Klaar. Start Claude Code opnieuw. Terugdraaien: kopieer de oudste settings.json.bak-rechten-* terug."
