#!/usr/bin/with-contenv bash
# Startet den Jarvis-Dienst. Token kommt aus den Add-on-Optionen, nie aus Dateien im Repo.
export HOME=/data
export CLAUDE_CODE_OAUTH_TOKEN="$(jq -r '.claude_token // ""' /data/options.json)"
export JARVIS_MODEL="$(jq -r '.model // ""' /data/options.json)"
export JARVIS_CWD=/config
cd /app && exec node server.js
