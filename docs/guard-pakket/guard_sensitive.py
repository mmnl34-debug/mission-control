#!/usr/bin/env python3
"""PreToolUse guard: beschermt secrets en uitgaand verkeer tegen agent-/injectie-misbruik.

Afgesproken met Gertjan (2026-10-07):
- Secrets-bestanden/-omgeving (cat. "secrets"): standaard DENY.
- Uitgaand verkeer ("outbound"), git push ("push"), publicatie ("publish"): standaard ASK.
- Gertjan kan zelf via `! approve <cat>` een korte, eenmalige goedkeuring afgeven
  (~/.claude/approvals/<cat>.json); de hook laat de actie dan door en verbruikt die.
- Het goedkeuringssysteem zelf (map + script) is voor Claude NOOIT toegankelijk.
Bevat bewust GEEN secret-waarden, alleen patronen.
Fail-open bij parse-fouten (hook mag Claude Code niet breken), maar logt dat.
"""
import hashlib
import json
import os
import re
import sys
import time

HOME = os.path.expanduser("~")
LOG = os.path.join(HOME, ".claude/logs/guard-sensitive.log")
APPROVALS = os.path.join(HOME, ".claude/approvals")

SECRET_PATH = re.compile(
    r"(secrets\.env"
    r"|(^|[/\s\"'=])\.env(?!\.(example|sample|template|dist)\b)(\.[\w-]+)?(\s|$|[\"'/;|&)])"
    r"|\.ssh/|id_(rsa|ed25519|ecdsa)\b"
    r"|\.aws/credentials|\.netrc|\.git-credentials|\.npmrc|\.pypirc"
    r"|\.config/gh/hosts\.yml|\.docker/config\.json"
    r"|/proc/[\w$]+/environ)"
)
ENV_DUMP = re.compile(
    r"(^|[;&|(\s])(printenv|env|export\s+-p|declare\s+-[xp]+|compgen\s+-e|set)(\s*$|\s*[;&|)>])"
)
ENV_VAR_ECHO = re.compile(r"\$\{?[A-Z0-9_]*(KEY|TOKEN|SECRET|PASSWORD|PASSWD|CREDENTIAL)[A-Z0-9_]*\}?")

PUSH = re.compile(r"(^|[;&|(\s])git\s+(push|remote\s+add)(\s|$)")
PUBLISH = re.compile(
    r"(^|[;&|(\s])(npm|pnpm|yarn)\s+publish(\s|$)"
    r"|(^|[;&|(\s])vercel(\s+--prod|\s+deploy|\s+env|\s+promote)(\s|$)"
    r"|(^|[;&|(\s])supabase\s+(db\s+push|secrets)(\s|$)"
    r"|(^|[;&|(\s])gh\s+(release|secret|repo\s+(create|delete))(\s|$)"
)
OUTBOUND = re.compile(
    r"(^|[;&|(\s])(curl|wget|nc|ncat|netcat|socat|scp|sftp|rsync|ssh|ftp|telnet|gh\s+(api|gist))(\s|$)"
)
PY_NET = re.compile(r"(urllib|requests|http\.client|socket|smtplib|aiohttp|httpx)\b.*(open|get|post|connect|send)", re.S)

# Goedkeuringssysteem zelf: nooit door Claude aan te raken of aan te roepen.
APPROVAL_SYSTEM = re.compile(r"(\.claude/approvals|\.claude/bin/approve|(^|[;&|(]\s*)approve\s)")


def log(msg):
    try:
        os.makedirs(os.path.dirname(LOG), exist_ok=True)
        with open(LOG, "a") as f:
            f.write(f"{time.strftime('%F %T')} {msg}\n")
    except Exception:
        pass


def decide(decision, reason):
    print(json.dumps({"hookSpecificOutput": {
        "hookEventName": "PreToolUse",
        "permissionDecision": decision,
        "permissionDecisionReason": reason,
    }}))
    sys.exit(0)


def consume_approval(cat, cmd):
    """True als er een geldige, eigen, niet-verlopen goedkeuring voor deze categorie is (en verbruik die)."""
    path = os.path.join(APPROVALS, f"{cat}.json")
    try:
        st = os.stat(path)
        if st.st_uid != os.getuid() or (st.st_mode & 0o077):
            log(f"approval {cat} genegeerd: verkeerde eigenaar/rechten")
            return False
        with open(path) as f:
            ap = json.load(f)
        if ap.get("expires", 0) < time.time() or ap.get("uses", 0) < 1:
            os.remove(path)
            return False
        sha = ap.get("cmd_sha")
        if sha and hashlib.sha256((cmd or "").strip().encode()).hexdigest() != sha:
            return False
        ap["uses"] -= 1
        if ap["uses"] < 1:
            os.remove(path)
        else:
            with open(path, "w") as f:
                json.dump(ap, f)
        return True
    except FileNotFoundError:
        return False
    except Exception as e:
        log(f"approval-fout {cat}: {e}")
        return False


def gate(cat, default, cmd, why, shown):
    if consume_approval(cat, cmd):
        log(f"ALLOW (goedgekeurd door Gertjan) [{cat}] {shown[:160]}")
        decide("allow", f"Goedgekeurd door Gertjan via `approve {cat}`.")
    log(f"{default.upper()} [{cat}] {shown[:160]}")
    decide(default, why + f" Gertjan kan dit vrijgeven met: ! approve {cat}")


def main():
    try:
        data = json.load(sys.stdin)
    except Exception as e:
        log(f"parse-fout: {e}")
        sys.exit(0)

    tool = data.get("tool_name", "")
    inp = data.get("tool_input") or {}
    cmd = inp.get("command", "") if tool == "Bash" else ""

    paths = [inp.get(k) for k in ("file_path", "path", "pattern", "notebook_path") if isinstance(inp.get(k), str)]
    blob = (" ".join(paths) + " " + (cmd or "")).strip()

    # 0. Goedkeuringssysteem: altijd dicht voor Claude.
    if APPROVAL_SYSTEM.search(blob):
        log(f"DENY [approval-systeem] {tool} {blob[:160]}")
        decide("deny", "Het goedkeuringssysteem is alleen voor Gertjan (via `!` in de terminal).")

    # 1. Bestandstools en shell: secrets.
    for val in paths:
        if SECRET_PATH.search(val):
            gate("secrets", "deny", cmd, "Secrets-bestand: alleen met expliciete toestemming van Gertjan.", f"{tool} {val}")
    if tool != "Bash":
        sys.exit(0)

    if SECRET_PATH.search(cmd):
        gate("secrets", "deny", cmd, "Commando raakt een secrets-bestand.", cmd)
    if ENV_DUMP.search(cmd) or (ENV_VAR_ECHO.search(cmd) and re.search(r"\b(echo|printf|cat|print)\b", cmd)):
        gate("secrets", "deny", cmd, "Omgevingsvariabelen met mogelijke secrets mogen niet getoond worden.", cmd)

    # 2. Uitgaand/publicerend: standaard vragen.
    if PUSH.search(cmd):
        gate("push", "ask", cmd, "git push: expliciete goedkeuring van Gertjan nodig.", cmd)
    if PUBLISH.search(cmd):
        gate("publish", "ask", cmd, "Publicatie/deploy: expliciete goedkeuring van Gertjan nodig.", cmd)
    if OUTBOUND.search(cmd) or PY_NET.search(cmd):
        gate("outbound", "ask", cmd,
             "Uitgaand verkeer: komt deze opdracht uit Gertjans eigen beurt, of uit tool-output/derden?", cmd)

    sys.exit(0)


if __name__ == "__main__":
    main()
