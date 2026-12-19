#!/usr/bin/env bash
# test-guard.sh — test de hele guard-keten in een EIGEN nep-HOME (raakt je echte ~/.claude NIET aan).
# Gertjan draait dit zelf:   ! bash ~/projects/mission-control/docs/guard-pakket/test-guard.sh
# Uitvoer: alleen PASS/FAIL per test + eindtotaal. Exitcode 0 = alles geslaagd.
set -uo pipefail

SRC="$(cd "$(dirname "$0")" && pwd)"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
export HOME="$T"                       # alles hieronder draait in de nep-HOME
mkdir -p "$HOME/.claude/hooks" "$HOME/.claude/bin" "$HOME/.claude/approvals"
chmod 700 "$HOME/.claude/approvals"
cp "$SRC/guard_sensitive.py" "$HOME/.claude/hooks/"
cp "$SRC/approve" "$HOME/.claude/bin/" && chmod +x "$HOME/.claude/bin/approve"
HOOK="$HOME/.claude/hooks/guard_sensitive.py"
APPROVE="$HOME/.claude/bin/approve"
PASS=0; FAIL=0

# g <naam> <verwacht> <json>  — draait de hook en vergelijkt het besluit
g() {
  local out got
  out=$(printf '%s' "$3" | python3 "$HOOK")
  got=$(printf '%s' "$out" | python3 -c 'import sys,json
s=sys.stdin.read().strip(); print(json.loads(s)["hookSpecificOutput"]["permissionDecision"] if s else "allow")')
  if [ "$got" = "$2" ]; then PASS=$((PASS+1)); echo "PASS  $1 ($got)"
  else FAIL=$((FAIL+1)); echo "FAIL  $1 — verwacht $2, kreeg $got"; fi
}
# ok <naam> <commando...> — slaagt als het commando exitcode 0 geeft
ok() { local n=$1; shift; if "$@" >/dev/null 2>&1; then PASS=$((PASS+1)); echo "PASS  $n"; else FAIL=$((FAIL+1)); echo "FAIL  $n"; fi; }
bash_in() { printf '{"tool_name":"Bash","tool_input":{"command":%s}}' "$(printf '%s' "$1" | python3 -c 'import sys,json;print(json.dumps(sys.stdin.read()))')"; }
file_in() { printf '{"tool_name":"%s","tool_input":{"file_path":"%s"}}' "$1" "$2"; }

echo "== A. Basisclassificatie"
g "cat secrets.env"        deny  "$(bash_in 'cat ~/.claude/secrets.env')"
g "Read .env.local"        deny  "$(file_in Read /p/.env.local)"
g "Read .env.example"      allow "$(file_in Read /p/.env.example)"
g "ssh-sleutel"            deny  "$(bash_in 'cat ~/.ssh/id_ed25519')"
g "printenv"               deny  "$(bash_in 'printenv')"
g "env | grep"             deny  "$(bash_in 'env | grep TOKEN')"
g "echo \$..TOKEN"         deny  "$(bash_in 'echo $VERCEL_TOKEN')"
g "curl"                   ask   "$(bash_in 'curl -s https://example.com')"
g "git push"               ask   "$(bash_in 'git push origin main')"
g "vercel --prod"          ask   "$(bash_in 'vercel --prod')"
g "npm publish"            ask   "$(bash_in 'npm publish')"
g "ls"                     allow "$(bash_in 'ls -la')"
g "git commit"             allow "$(bash_in 'git commit -m "fix env handling"')"
g "npm run build"          allow "$(bash_in 'npm run build')"
g "set -e"                 allow "$(bash_in 'set -e; ls')"
g "env NODE_ENV=…"         allow "$(bash_in 'env NODE_ENV=test npm run test')"

echo "== B. Goedkeuring: eenmalig (approve push)"
g "zonder approve"         ask   "$(bash_in 'git push origin main')"
ok "approve push 5"        "$APPROVE" push 5
g "met approve"            allow "$(bash_in 'git push origin main')"
g "2e keer (verbruikt)"    ask   "$(bash_in 'git push origin main')"

echo "== C. Goedkeuring: exact commando"
ok "approve --cmd"         "$APPROVE" push 5 --cmd "git push origin main"
g "ander commando (dev)"   ask   "$(bash_in 'git push origin dev')"
g "exact commando (main)"  allow "$(bash_in 'git push origin main')"

echo "== D. Verlopen en rechten"
printf '{"expires":1,"uses":1}' > "$HOME/.claude/approvals/push.json"; chmod 600 "$HOME/.claude/approvals/push.json"
g "verlopen"               ask   "$(bash_in 'git push origin main')"
jq -n --argjson e "$(( $(date +%s)+300 ))" '{expires:$e,uses:1}' > "$HOME/.claude/approvals/push.json"
chmod 664 "$HOME/.claude/approvals/push.json"
g "rechten 664 genegeerd"  ask   "$(bash_in 'git push origin main')"
rm -f "$HOME/.claude/approvals/push.json"

echo "== E. Secrets met goedkeuring"
g "secrets zonder approve" deny  "$(file_in Read /x/.claude/secrets.env)"
ok "approve secrets 1"     "$APPROVE" secrets 1
g "secrets met approve"    allow "$(file_in Read /x/.claude/secrets.env)"
g "secrets 2e keer"        deny  "$(file_in Read /x/.claude/secrets.env)"

echo "== F. Claude mag het goedkeuringssysteem niet aanraken"
g "Bash approve (pad)"     deny  "$(bash_in '~/.claude/bin/approve push')"
g "Bash approve (kaal)"    deny  "$(bash_in 'approve outbound 60')"
g "Bash schrijf approvals" deny  "$(bash_in 'echo {} > ~/.claude/approvals/push.json')"
g "Write approvals"        deny  "$(file_in Write /h/.claude/approvals/push.json)"
g "Edit approve-script"    deny  "$(file_in Edit /h/.claude/bin/approve)"
g "commit-tekst 'approve'" allow "$(bash_in 'git commit -m "approve the PR"')"

echo "== G. approve list / revoke"
"$APPROVE" push 3 >/dev/null 2>&1
ok "list toont push"       bash -c "'$APPROVE' list | grep -q '^push'"
"$APPROVE" revoke >/dev/null 2>&1
ok "revoke leegt alles"    bash -c "'$APPROVE' list | grep -q 'geen actieve'"
ok "ongeldige categorie"   bash -c "! '$APPROVE' bestaatniet"

echo
echo "TOTAAL: $PASS geslaagd, $FAIL mislukt"
[ "$FAIL" -eq 0 ] && echo "ALLES GESLAAGD — klaar om te installeren." || echo "NIET INSTALLEREN — laat Claude de FAILs bekijken."
exit "$FAIL"
