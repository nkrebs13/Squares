#!/usr/bin/env bash
# Install (or refresh) the daily keep-alive job com.nkrebs.squares-keepalive on this Mac.
#   with-secrets fleet -- ops/keepalive/install.sh <supabase-project-ref>
# Needs SUPABASE_PERSONAL_ACCESS_TOKEN (vault: fleet/prd) in the environment, which `with-secrets fleet`
# provides; the keychain's Supabase CLI token is for another account and gets a 403. Copies the script out of
# the checkout so the job does not depend on the repo staying on a given branch, writes the config (mode 600),
# registers the job with homelab-cron (hot-reloaded; the job runs under `with-secrets fleet`) and runs it once.
set -euo pipefail
ref="${1:?usage: with-secrets fleet -- install.sh <supabase-project-ref>}"
: "${SUPABASE_PERSONAL_ACCESS_TOKEN:?not set: run this as: with-secrets fleet -- ops/keepalive/install.sh <ref>}"
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
label="com.nkrebs.squares-keepalive"
bin_dir="$HOME/.local/share/squares-keepalive"
conf_dir="$HOME/.config/squares-keepalive"
log="$HOME/Library/Logs/squares-keepalive.log"

# The header goes through a config on stdin so the token never appears in argv (ps).
anon="$(printf 'header = "Authorization: Bearer %s"\n' "$SUPABASE_PERSONAL_ACCESS_TOKEN" |
  curl -fsS -m 30 --config - "https://api.supabase.com/v1/projects/$ref/api-keys" |
  python3 -c 'import sys,json; print(next(k["api_key"] for k in json.load(sys.stdin) if k.get("name")=="anon"))')"
mkdir -p "$bin_dir" "$conf_dir"
install -m 755 "$here/squares-keepalive.sh" "$bin_dir/squares-keepalive.sh"
( umask 077; printf 'SQUARES_REF=%s\nSQUARES_ANON_KEY=%s\n' "$ref" "$anon" >"$conf_dir/env" )

homelab-cron add "$label" --calendar '[{"Hour":9,"Minute":17}]' --run-at-load --stderr "$log" \
  --env "PATH=$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin" -- \
  "$HOME/.local/bin/with-secrets" fleet -- /bin/bash "$bin_dir/squares-keepalive.sh"
sleep 5
homelab-cron kickstart "$label"
sleep 15
tail -n 2 "$log"
