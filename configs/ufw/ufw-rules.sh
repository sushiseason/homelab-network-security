#!/usr/bin/env bash
#
# UFW firewall ruleset — interface-scoped
# ----------------------------------------
# Every service is bound to a specific interface rather than being globally
# open. eth0 = LAN-facing; tailscale0 = encrypted mesh VPN. Nothing is exposed
# to the public internet (the router forwards no inbound ports to this host).
#
# Design note: the DNS resolver (Unbound, :5335) is intentionally NOT allowed
# on any interface here — it stays localhost-only so no device can bypass
# Pi-hole filtering by querying it directly.
#
# SANITIZED: substitute your own subnet for 192.168.X.0/24.
#
# Run with sudo. Review each line before applying to your own host.

set -euo pipefail

# --- Default posture: deny all inbound, allow all outbound ------------------
sudo ufw default deny incoming
sudo ufw default allow outgoing

# --- SSH (22) — LAN + VPN only ---------------------------------------------
sudo ufw allow in on eth0        to any port 22 proto tcp
sudo ufw allow in on tailscale0  to any port 22 proto tcp

# --- DNS (53) — Pi-hole, LAN + VPN only ------------------------------------
sudo ufw allow in on eth0        to any port 53 proto udp
sudo ufw allow in on eth0        to any port 53 proto tcp
sudo ufw allow in on tailscale0  to any port 53 proto udp
sudo ufw allow in on tailscale0  to any port 53 proto tcp

# --- Pi-hole web admin (80) — LAN + VPN only -------------------------------
sudo ufw allow in on eth0        to any port 80 proto tcp
sudo ufw allow in on tailscale0  to any port 80 proto tcp

# --- Samba / SMB file share (445) — LAN + VPN only -------------------------
sudo ufw allow in on eth0        to any port 445 proto tcp
sudo ufw allow in on tailscale0  to any port 445 proto tcp

# --- DHCP (67/68) — LAN only (has no business over the VPN) -----------------
sudo ufw allow in on eth0        to any port 67 proto udp
sudo ufw allow in on eth0        to any port 68 proto udp

# --- Internal web app (8080) — VPN only (never exposed on the LAN) ----------
sudo ufw allow in on tailscale0  to any port 8080 proto tcp

# --- LAN multicast (IGMP) — silence benign router multicast log noise -------
sudo ufw allow from 192.168.X.0/24 to any proto igmp

# --- Enable + show -----------------------------------------------------------
sudo ufw enable
sudo ufw status verbose

# ---------------------------------------------------------------------------
# Auditing your own ruleset:
#   sudo ufw status numbered      # rules with index numbers
#   sudo ufw status verbose       # includes default policies + logging state
#
# To remove a broad/global rule after adding a scoped replacement, list them
# numbered first, then delete highest-numbered first so indexes don't shift:
#   sudo ufw delete <number>
# ---------------------------------------------------------------------------
