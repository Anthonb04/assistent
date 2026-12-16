#!/usr/bin/env bash
# Idempotent setup of Hermes Agent on a fresh Ubuntu 24.04 VM.
# Run as your normal user (with sudo) from a copy of this repo on the VM, e.g. ~/assistent:
#   HERMES_FULL_SUDO=1 LAN_CIDRS="192.168.1.0/24" ~/assistent/infra/install-hermes.sh
# The real security boundary is the Proxmox firewall (docs/vm-setup.md): with full sudo,
# Hermes can change anything inside the VM, including ufw.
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
# config.yaml is a real file: Hermes and Conduit write to it (dashboard password hash, voice settings),
# and none of that may end up in this public repo. The repo copy is only the starting template.
if [ ! -f "$HERMES_HOME/config.yaml" ] || [ -L "$HERMES_HOME/config.yaml" ]; then
  cp --remove-destination "$REPO_DIR/hermes/config.yaml" "$HERMES_HOME/config.yaml"
fi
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

log "systemd services"
for svc in hermes-gateway hermes-secrets; do
  sed -e "s|__USER__|$USER|g" -e "s|__HOME__|$HOME|g" -e "s|__REPO__|$REPO_DIR|g" \
    "$REPO_DIR/infra/$svc.service" | sudo tee "/etc/systemd/system/$svc.service" >/dev/null
done
sudo systemctl daemon-reload
sudo systemctl enable hermes-gateway hermes-secrets

log "sudo rules"
# Always: the secrets API may restart the gateway after a token change.
echo "$USER ALL=(root) NOPASSWD: /usr/bin/systemctl restart hermes-gateway" \
  | sudo tee /etc/sudoers.d/hermes-restart >/dev/null
# Opt-in: full passwordless sudo so Hermes can install tools itself (HERMES_FULL_SUDO=1).
if [ "${HERMES_FULL_SUDO:-0}" = "1" ]; then
  echo "$USER ALL=(ALL) NOPASSWD:ALL" | sudo tee /etc/sudoers.d/hermes-full >/dev/null
  echo "Full passwordless sudo enabled for $USER (remove /etc/sudoers.d/hermes-full to revoke)"
fi
sudo chmod 440 /etc/sudoers.d/hermes-*
sudo visudo -c >/dev/null

log "Firewall"
sudo ufw allow OpenSSH
for cidr in $LAN_CIDRS; do
  for port in 8642 8643 9119; do sudo ufw allow from "$cidr" to any port "$port" proto tcp; done
done
sudo ufw --force enable

cat <<MSG

Done. Remaining manual steps:
  1. claude auth login          # sign in with your Claude Pro/Max account
  2. claude auth status         # should show credentials ✓
  3. (optional) add a fallback key to ~/.hermes/.env
  4. hermes doctor
  5. sudo systemctl restart hermes-gateway hermes-secrets
     curl -s localhost:8642/health; curl -s localhost:8643/health
  API key for the iPhone app:  grep API_SERVER_KEY ~/.hermes/.env
MSG
