#!/usr/bin/env bash
# Installeert de secrets/outbound-guard in ~/.claude (door Gertjan zelf te draaien met `!`).
# - Back-up van settings.json (rollback: cp settings.json.bak-guard settings.json)
# - Idempotent: twee keer draaien geeft hetzelfde resultaat
# - Bevat geen secret-waarden
set -euo pipefail

SRC_DIR="$(cd "$(dirname "$0")" && pwd)"
CLAUDE_DIR="$HOME/.claude"
SETTINGS="$CLAUDE_DIR/settings.json"
HOOK_DST="$CLAUDE_DIR/hooks/guard_sensitive.py"
BACKUP="$CLAUDE_DIR/settings.json.bak-guard"

command -v jq >/dev/null || { echo "jq ontbreekt"; exit 1; }
[ -f "$SETTINGS" ] || { echo "settings.json niet gevonden"; exit 1; }

# 1. Hook installeren
install -m 755 "$SRC_DIR/guard_sensitive.py" "$HOOK_DST"
echo "hook geïnstalleerd: $HOOK_DST"

# 1b. Goedkeuringsscript + map (alleen voor Gertjan, via `!`)
mkdir -p "$CLAUDE_DIR/bin" "$CLAUDE_DIR/approvals"
chmod 700 "$CLAUDE_DIR/approvals"
install -m 755 "$SRC_DIR/approve" "$CLAUDE_DIR/bin/approve"
echo "approve geïnstalleerd: $CLAUDE_DIR/bin/approve  (gebruik: ! ~/.claude/bin/approve push)"

# 2. Back-up (alleen de eerste keer overschrijven we niet)
[ -f "$BACKUP" ] || cp -p "$SETTINGS" "$BACKUP"
echo "back-up: $BACKUP"

# 3. settings.json samenvoegen
TMP="$(mktemp)"
jq --arg hook "python3 $HOOK_DST" '
  .permissions.deny = ((.permissions.deny // []) + [
    "Read(~/.claude/secrets.env)",
    "Edit(~/.claude/secrets.env)",
    "Read(**/.env)",
    "Read(**/.env.local)",
    "Read(**/.env.production)",
    "Edit(**/.env)",
    "Edit(**/.env.local)",
    "Edit(**/.env.production)",
    "Read(~/.ssh/**)",
    "Read(~/.aws/**)",
    "Read(~/.config/gh/**)",
    "Read(~/.claude/approvals/**)",
    "Edit(~/.claude/approvals/**)",
    "Edit(~/.claude/bin/**)",
    "Edit(~/.claude/hooks/guard_sensitive.py)"
  ] | unique)
  | .permissions.allow = ((.permissions.allow // []) - ["Bash(git push origin main)"])
  | .permissions.ask = ((.permissions.ask // []) + ["Bash(git push *)", "Bash(npm publish *)"] | unique)
  | .hooks.PreToolUse = (
      (.hooks.PreToolUse // [])
      | if any(.[]?; (.hooks // []) | any(.command == $hook)) then .
        else . + [{
          "matcher": "Bash|Read|Grep|Glob|Edit|Write|MultiEdit|NotebookEdit",
          "hooks": [{"type": "command", "command": $hook}]
        }] end
    )
' "$SETTINGS" > "$TMP"

jq empty "$TMP"                      # valideren vóór vervangen
cat "$TMP" > "$SETTINGS"             # inhoud vervangen, rechten van het origineel blijven
rm -f "$TMP"

echo
echo "Klaar. Controle:"
jq '{deny: .permissions.deny, ask: .permissions.ask, push_allow_weg: (([.permissions.allow[] | select(test("git push"))] | length) == 0), guard_hook: ([.hooks.PreToolUse[].hooks[].command | select(test("guard_sensitive"))] | length)}' "$SETTINGS"
echo
echo "Start een nieuwe Claude Code sessie (of /hooks herladen) zodat de hook actief wordt."
echo "Rollback: cp $BACKUP $SETTINGS"
