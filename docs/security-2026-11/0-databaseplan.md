# Database dichtzetten — plan en stand (2026-12-19)

**Uitgevoerd en getest op 2026-12-19. De database is dicht.**

## Wie gebruikt de database

| Gebruiker | Sleutel nu | Na de lockdown |
|---|---|---|
| Mission Control, browser | proxy `/api/db` (live sinds 19-12) | zelfde, achter Vercel SSO (alle deployments) |
| Mission Control, server | publiek (terugval) | `SUPABASE_SECRET_KEY` |
| Hooks `~/.claude/scripts/mc-*.sh` | publiek (terugval) | `SUPABASE_SECRET_KEY` uit `secrets.env` |
| Helix-contactformulier | publiek | alleen insert in `tasks` |
| OBSCURA-contactformulier | publiek | alleen insert in `tasks` |
| saas-landing | geen | geen |

## Stappen

1. [x] Proxy en serverconfiguratie gebouwd en live.
2. [x] Proefrun van `2-lockdown.sql` en `3-rollback.sql` in een teruggedraaide transactie: anon leest niets, beide formulieren werken, delete geweigerd, noodrem herstelt policies en grants exact.
3. [x] Gertjan: `! bash ~/projects/mission-control/docs/security-2026-11/1-sleutel-instellen.sh`
4. [x] Gertjan: Claude Code opnieuw starten (hooks lezen dan de nieuwe sleutel).
5. [x] Claude: Mission Control opnieuw deployen, controleren dat hooks en server met de geheime sleutel werken.
6. [x] Claude: `2-lockdown.sql` toepassen als migratie, daarna testen met de publieke sleutel, dashboard en hooks. Bij problemen `3-rollback.sql`.

Akkoord van Gertjan voor stap 5 en 6 is gegeven op 2026-12-19, mits de tests slagen.

## Niet in dit plan

De oude publieke sleutel staat in de git-geschiedenis. Na stap 6 kan hij alleen nog contactaanvragen insturen. Vervangen kan later.
