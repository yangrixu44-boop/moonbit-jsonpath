#!/bin/bash
# Codegeist one-shot deploy. Needs FORGE_EMAIL + FORGE_API_TOKEN env (Victor's
# Atlassian API token, via Secure Vault / env only — never commit, never print).
# Site: yangrixu44codegeist.atlassian.net ; deadline 2026-12-23 04:00 CST.
set -e
cd "$(dirname "$0")"
export HOME=/tmp/forgehome   # ~/.config chown EPERM workaround in this sandbox
mkdir -p "$HOME"
forge settings set usage-analytics false || true
# Non-interactive login via env vars (forge reads FORGE_EMAIL/FORGE_API_TOKEN).
forge whoami
# Register only if manifest still has placeholder id.
if grep -q REPLACE_WITH_FORGE_REGISTER_ID manifest.yml; then
  forge register --non-interactive -y -s be0dac61-b483-4d73-9979-f8ff43a2a144 "Context Triage for Jira"
fi
forge lint --non-interactive || true
forge deploy -e production --non-interactive
forge install --non-interactive --confirm-scopes --site yangrixu44codegeist.atlassian.net --product jira -e production || \
  forge install --confirm-scopes --site yangrixu44codegeist.atlassian.net --product jira -e production
echo "DEPLOY+INSTALL DONE. Next (browser): Developer Console -> app -> Distribution -> Sharing -> enable Jira sharing -> copy installation link."
