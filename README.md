# assistent

Personal voice assistant: **Hermes Agent** on a Proxmox VM + **HermesVoice**, an iPhone app
triggered by the Action button.

```
Action button → HermesVoice (record + on-device speech-to-text)
  → POST /v1/chat/completions (over LAN / OpenVPN, Bearer key)
  → Hermes Agent gateway → Claude (subscription plugin, API-key fallback)
  → reply shown + spoken
```

| Path | What |
|---|---|
| `docs/vm-setup.md` | Creating the VM on Proxmox |
| `infra/install-hermes.sh` | Idempotent installer run on the VM |
| `infra/hermes-gateway.service` | systemd unit for `hermes gateway` |
| `infra/hermes-secrets.py` | Write-only token API (port 8643) behind the app's Integrations screen |
| `infra/env.example` | Template for `~/.hermes/.env` (secrets live only on the VM) |
| `hermes/` | Versioned Hermes config, persona (`SOUL.md`) and skills — symlinked into `~/.hermes` |
| `ios/` | SwiftUI app (XcodeGen spec, no `.xcodeproj` in git) |
| `.github/workflows/ios.yml` | Builds an unsigned `.ipa` on macOS runners |

## Server
1. Follow `docs/vm-setup.md`.
2. On the VM: `git clone git@github.com:Anthonb04/assistent.git ~/assistent`
   then `LAN_CIDRS="192.168.1.0/24 10.8.0.0/24" ~/assistent/infra/install-hermes.sh`
3. `claude auth login`, `hermes doctor`, `sudo systemctl restart hermes-gateway`
4. Test: `curl http://<vm-ip>:8642/v1/chat/completions -H "Authorization: Bearer $KEY" -H "Content-Type: application/json" -d '{"model":"hermes-agent","messages":[{"role":"user","content":"hej"}]}'`

Update config: edit `hermes/` here → push → on the VM `cd ~/assistent && git pull && sudo systemctl restart hermes-gateway`.

## iPhone app
1. Push to `main` (or tag `vX.Y.Z` for a Release) → GitHub Actions builds `HermesVoice.ipa`.
2. On the iPhone, download the `.ipa` (Release asset or Actions artifact, unzip) → Share → **SideStore**.
3. Open the app → Settings: server URL `http://anthon-hermes.bshome:8642` (default) and the API key
   (`grep API_SERVER_KEY ~/.hermes/.env` on the VM).
4. iOS Settings → **Action Button → Shortcut → Hermes → Talk to Hermes**.
5. Away from home: connect OpenVPN first (make sure it pushes the router as DNS so `.bshome` resolves).

SideStore refreshes the app every 7 days (free Apple ID: max 3 apps).

### SideStore source (auto-updates)
In SideStore → **Sources → +** add:
`https://github.com/Anthonb04/assistent/releases/latest/download/source.json`
New versions are published by pushing a tag: `git tag v0.2.0 && git push --tags`.

## Tokens & services
In the app: Settings → **Tokens & services**. Presets for GitHub, Telegram, Discord and fallback LLM
keys, plus custom variables. Values are written to `~/.hermes/.env` on the VM and Hermes is
restarted; the app can only see which names are set, never the values.

## Glenn (default profile)
Hermes' default profile is shown as **Glenn**: a Swedish personal assistant (`hermes/SOUL.md`) speaking with the
`glenn` voice from [speech-server](https://github.com/Anthonb04/speech-server) (private).

- **Calendar:** Google Calendar through the dashboard's **Connectors** (Nous Portal hosted connector
  `googlecalendar`). Check with `hermes connectors list`. Calendar requests go Hermes → Nous Portal → Google.
- **More personas:** one Hermes profile each (`hermes profile create <name>`), with its own SOUL.md and voice
  (`tts.openai.voice` and `voice.speech_server.voice` in that profile's config.yaml, e.g. `emma` or `james`).

## Cody's team (coding) and Issy (issues)
Profiles `cody` (lead, voice `cody`), `frontend`, `backend` (kanban workers) and `issy` (issues, voice `issy`).
Personas: `hermes/profiles/*/SOUL.md`; shared rules: `hermes/team/WAYS_OF_WORKING.md`. Per-repo mode and write
access live only on the VM in `~/.hermes/team/projects.yaml` (template: `hermes/team/projects.example.yaml`).

**GitHub access** goes through two GitHub Apps, so GitHub itself enforces where the team can write:
- **cody-team** app, installed **only** on the repos the team may change: contents, PRs and issues read/write,
  plus Actions + Workflows read/write and Checks read so Cody can run and fix CI.
- **issy** app, installed on all repos: issues read/write, contents and PRs read.

`infra/github/hermes-gh-token` mints short-lived tokens cut down to one repo per request: Cody/frontend/backend
get write from the cody-team app where it's installed and read-only from the issy app elsewhere; the `pr` reviewer
gets PR/issue comments plus code and CI read there (no code write, so no push or merge); Issy gets issues
only; other profiles get nothing. `infra/github/gh` wraps the gh CLI, and git uses the script as credential helper.
On the VM: `~/.config/hermes-github/{team,issy}.env` (`APP_ID=…`) and `{team,issy}.pem`, never in git.

### Handover: "Glenn, I want to talk to Issy"
Glenn's `handover` skill (`hermes/skills/handover`, copied to `~/.hermes/skills/productivity/handover`) runs
`infra/hermes-handover <cody|issy> "<context>"`, which asks that profile (via `/p/<profile>/v1/...` with its own
API key) to phone Anthon through Conduit's `conduit_call_user`. Needs "Calls from Hermes" on in Conduit for Cody and
Issy. Log: `~/.hermes/logs/handover.log`.

## Adam: the persona builder
Profile `adam` (English) interviews Anthon about a new expert or bot and creates it with
`infra/hermes-new-persona` (profile, SOUL.md, model, voice, skills, registration in `hermes/personas.yaml`) and
commits + pushes it here. New voices are designed on the speech server with `infra/hermes-voice`. On the VM,
`~/assistent` is a git clone that pushes with a deploy key limited to this repo (`~/.ssh/assistent_deploy`).
Glenn's handover reads `hermes/personas.yaml`, so new callable personas can be reached through Glenn at once.

### Voices
Glenn's voice is cloned from a clip on the speech server PC. Cody, Issy and Adam use voices cloned from the
**VCTK corpus** (CSTR, University of Edinburgh; Yamagishi, Veaux & MacDonald, *CSTR VCTK Corpus: English
Multi-speaker Corpus for CSTR Voice Cloning Toolkit (version 0.92)*, 2019), licensed **CC BY 4.0**:
Cody = speaker p311, Issy = p276, Adam = p227.
