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

## 4. OpenVPN reachability
Make sure clients on your OpenVPN subnet can reach the VM IP on TCP **8642**
(push a route to `192.168.1.0/24` and/or allow forwarding on the VPN server). Note the VPN subnet
(e.g. `10.8.0.0/24`) — the installer needs it for the firewall.

## 5. Tell Claude
Send the VM IP and VPN subnet. Claude will add a `Host hermes` entry to `~/.ssh/config` and run
`infra/install-hermes.sh`.
