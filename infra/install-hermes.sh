#!/usr/bin/env bash
# Idempotent setup of Hermes Agent on a fresh Ubuntu 24.04 VM.
# Run as the `hermes` user (with sudo) from a checkout of this repo:
#   git clone git@github.com:Anthonb04/assistent.git ~/assistent && ~/assistent/infra/install-hermes.sh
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
if [ ! -f "$HERMES_HOME/.env" ]; then
  cp "$REPO_DIR/infra/env.example" "$HERMES_HOME/.env"
  sed -i "s/^API_SERVER_KEY=.*/API_SERVER_KEY=$(openssl rand -hex 32)/" "$HERMES_HOME/.env"
  chmod 600 "$HERMES_HOME/.env"
  echo "Created $HERMES_HOME/.env with a random API_SERVER_KEY"
fi

log "systemd service"
sudo cp "$REPO_DIR/infra/hermes-gateway.service" /etc/systemd/system/hermes-gateway.service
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
