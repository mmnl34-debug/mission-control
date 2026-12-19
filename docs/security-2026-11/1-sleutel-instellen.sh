#!/usr/bin/env bash
# Door Gertjan zelf te draaien in Claude Code:
#   ! bash ~/projects/mission-control/docs/security-2026-11/1-sleutel-instellen.sh
# Haalt de geheime Supabase-sleutel op (of maakt er een) en zet hem in secrets.env,
# .env.local en Vercel (production). De waarde wordt nooit getoond.
set -euo pipefail
umask 077

REF="logkkueavewqmaquuwfw"
API="https://api.supabase.com/v1/projects/$REF/api-keys"
MC="$HOME/projects/mission-control"
SECRETS="$HOME/.claude/secrets.env"

set +u; source "$SECRETS"; set -u
[ -n "${SUPABASE_ACCESS_TOKEN:-}" ] || { echo "SUPABASE_ACCESS_TOKEN ontbreekt in secrets.env"; exit 1; }

sb() { curl -sS --fail -K <(printf 'header = "Authorization: Bearer %s"\n' "$SUPABASE_ACCESS_TOKEN") "$@"; }

KEY="$(sb "$API?reveal=true" | jq -r '[.[] | select(.type=="secret")][0].api_key // empty')"
if [ -z "$KEY" ]; then
  echo "Nog geen geheime sleutel: ik maak 'mission_control' aan."
  KEY="$(sb -X POST "$API?reveal=true" -H 'Content-Type: application/json' \
    -d '{"type":"secret","name":"mission_control","secret_jwt_template":{"role":"service_role"}}' | jq -r '.api_key // empty')"
fi
[[ "$KEY" == sb_secret_* ]] || { echo "Geen bruikbare sleutel ontvangen. Niets gewijzigd."; exit 1; }

CODE="$(curl -sS -o /dev/null -w '%{http_code}' -K <(printf 'header = "apikey: %s"\n' "$KEY") \
  "https://$REF.supabase.co/rest/v1/tasks?select=id&limit=1")"
[ "$CODE" = "200" ] || { echo "Testverzoek gaf HTTP $CODE. Niets gewijzigd."; exit 1; }
echo "Sleutel getest: HTTP 200."

set_line() { # bestand, voorvoegsel
  local tmp; tmp="$(mktemp "$1.XXXXXX")"
  grep -v "^$2SUPABASE_SECRET_KEY=" "$1" > "$tmp" || true
  [ -z "$(tail -c1 "$tmp")" ] || echo >> "$tmp"
  printf '%sSUPABASE_SECRET_KEY=%s\n' "$2" "$KEY" >> "$tmp"
  mv "$tmp" "$1"
  chmod 600 "$1"
}
set_line "$SECRETS" "export "
set_line "$MC/.env.local" ""
echo "Opgeslagen in secrets.env en .env.local."

cd "$MC"
printf '%s' "$KEY" | vercel env add SUPABASE_SECRET_KEY production --sensitive --force
echo "Klaar. Zeg tegen Claude: 'sleutel staat erin'."
