# VM setup (Proxmox)

You do these steps by hand; afterwards Claude can connect over SSH and finish the install.

## 1. Remove the old OpenHands VM
In the Proxmox UI: select the VM → **Shutdown** → **More → Remove** (tick *Purge* and *Destroy unreferenced disks*).
Back up anything you want to keep first.

## 2. Create the new VM
- ISO: **Ubuntu Server 24.04 LTS**
- CPU: 2–4 cores (type `host`) · RAM: 4–8 GB · Disk: 32 GB (VirtIO SCSI, discard on)
- Network: bridge `vmbr0`, VirtIO
- During install: enable **OpenSSH server**, create user **`hermes`**
- Give it a **static IP** or a DHCP reservation on your router (e.g. `192.168.1.50`)

## 3. Allow Claude's SSH key
On the VM, as `hermes`:
```bash
mkdir -p ~/.ssh && chmod 700 ~/.ssh
echo 'PASTE ~/.ssh/id_ed25519.pub FROM THE DEV MACHINE HERE' >> ~/.ssh/authorized_keys
chmod 600 ~/.ssh/authorized_keys
# passwordless sudo makes automated setup possible (optional, you can revoke later)
echo 'hermes ALL=(ALL) NOPASSWD:ALL' | sudo tee /etc/sudoers.d/hermes
```

## 4. Proxmox firewall (`/etc/pve/firewall/<VMID>.fw`)
Hermes gets full sudo inside the VM, so the VM's own ufw is not a security boundary: the Proxmox
firewall is. Recommended rules (dev machine = 192.168.1.125, LAN = 192.168.1.0/24):

```
[OPTIONS]
enable: 1
policy_in: DROP
policy_out: ACCEPT
dhcp: 1

[RULES]
IN ACCEPT -source 192.168.1.0/24 -p tcp -dport 22      # SSH from the LAN (key-only auth recommended)
IN ACCEPT -source 192.168.1.0/24 -p tcp -dport 8642    # Hermes API (iPhone on Wi-Fi / OpenVPN)
IN ACCEPT -source 192.168.1.0/24 -p tcp -dport 8643    # secrets API (app Integrations screen)
OUT ACCEPT -dest 192.168.1.1 -p udp -dport 53          # DNS via router
OUT ACCEPT -dest 192.168.1.1 -p tcp -dport 53
OUT DROP -dest 10.0.0.0/8                              # no access to the rest of the LAN
OUT DROP -dest 172.16.0.0/12
OUT DROP -dest 192.168.0.0/16
OUT DROP -dest 2000::/3                                # no IPv6 to the internet
OUT DROP -dest fc00::/7
```
Replies to allowed inbound connections pass anyway (the firewall is stateful). The firewall must
also be enabled at Datacenter level and on the VM's network device (`firewall=1`).

## 5. Tell Claude
Send the VM IP and VPN subnet. Claude will add a `Host hermes` entry to `~/.ssh/config` and run
`infra/install-hermes.sh`.

## Remote access with Tailscale
The phone only talks to Hermes (Conduit relays voice to the speech server from the VM), so only the VM is on
Tailscale; the speech server PC stays LAN-only.
- Install: `curl -fsSL https://tailscale.com/install.sh | sudo sh && sudo tailscale up --hostname=anthon-hermes`
  (open the printed login link, approve the device).
- ufw: `sudo ufw allow in on tailscale0 to any port 9119 proto tcp` and the same for 8642.
- Conduit address away from home (and at home): `http://anthon-hermes.<tailnet>.ts.net:9119`. Conduit allows
  plain HTTP to `*.ts.net` and 100.64.0.0/10; WireGuard encrypts the traffic.
- In the Tailscale admin console, **Disable key expiry** for anthon-hermes, or it drops off after 180 days.
- No Proxmox firewall change is needed: Tailscale only makes outbound connections (UDP 41641 / HTTPS relays).
