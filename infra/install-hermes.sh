#!/usr/bin/env bash
# Idempotent setup of Hermes Agent on a fresh Ubuntu 24.04 VM.
# Run as your normal user (with sudo) from a copy of this repo on the VM, e.g. ~/assistent:
#   LAN_CIDRS="192.168.1.0/24 10.8.0.0/24" ~/assistent/infra/install-hermes.sh
set -euo pipefail

REPO_DIR="$(cd "$(dirname "$0")/.." && pwd)"
HERMES_HOME="$HOME/.hermes"
LAN_CIDRS="${LAN_CIDRS:-192.168.1.0/24}"   # space-separated; add your OpenVPN subnet, e.g. "192.168.1.0/24 10.8.0.0/24"

log() { printf '\n==> %s\n' "$*"; }

log "Base packages"
sudo apt-get update -y
sudo apt-get install -y curl git ca-certificates python3 python3-venv ufw openssl

log "Hermes Agent"
if ! command -v hermes >/dev/null 2>&1; then
  curl -fsSL https://hermesagent.com/install.sh | bash
  # shellcheck disable=SC1090
  source "$HOME/.bashrc" || true
fi
export PATH="$HOME/.local/bin:$HERMES_HOME/bin:$PATH"
hermes --version

log "Claude Code CLI"
if ! command -v claude >/dev/null 2>&1; then
  curl -fsSL https://claude.ai/install.sh | bash
fi
claude update || true

log "Claude subscription plugin"
hermes plugins install claude-subscription-directsdk || echo "(plugin already installed?)"

log "Link versioned config into ~/.hermes"
mkdir -p "$HERMES_HOME/skills"
ln -sfn "$REPO_DIR/hermes/config.yaml" "$HERMES_HOME/config.yaml"
ln -sfn "$REPO_DIR/hermes/SOUL.md"     "$HERMES_HOME/SOUL.md"
for s in "$REPO_DIR"/hermes/skills/*/; do
  [ -d "$s" ] && ln -sfn "$s" "$HERMES_HOME/skills/$(basename "$s")"
done

log "Secrets (.env)"
touch "$HERMES_HOME/.env"; chmod 600 "$HERMES_HOME/.env"
setenv() { grep -q "^$1=" "$HERMES_HOME/.env" || echo "$1=$2" >> "$HERMES_HOME/.env"; }
setenv API_SERVER_ENABLED true
setenv API_SERVER_HOST 0.0.0.0
setenv API_SERVER_PORT 8642
setenv API_SERVER_KEY "$(openssl rand -hex 32)"

log "systemd service"
sed -e "s|__USER__|$USER|g" -e "s|__HOME__|$HOME|g" "$REPO_DIR/infra/hermes-gateway.service" \
  | sudo tee /etc/systemd/system/hermes-gateway.service >/dev/null
sudo systemctl daemon-reload
sudo systemctl enable hermes-gateway

log "Firewall"
sudo ufw allow OpenSSH
for cidr in $LAN_CIDRS; do sudo ufw allow from "$cidr" to any port 8642 proto tcp; done
sudo ufw --force enable

cat <<MSG

Done. Remaining manual steps:
  1. claude auth login          # sign in with your Claude Pro/Max account
  2. claude auth status         # should show credentials ✓
  3. (optional) add a fallback key to ~/.hermes/.env
  4. hermes doctor
  5. sudo systemctl restart hermes-gateway && curl -s localhost:8642/health
  API key for the iPhone app:  grep API_SERVER_KEY ~/.hermes/.env
MSG
