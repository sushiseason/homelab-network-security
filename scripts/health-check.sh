#!/usr/bin/env bash
#
# Post-reboot / post-migration health check
# -----------------------------------------
# A quick sweep to confirm every critical service and the DNS pipeline came
# back cleanly after a reboot, power outage, or SD card swap — ordered roughly
# "what hurts most if it's wrong" first.
#
# Read-only: this only reports state, it changes nothing.

set -uo pipefail

echo "=== Homelab health check ==="
echo

# --- 1. Filesystem / disk ---------------------------------------------------
echo "--- Disk usage ---"
df -h / 2>/dev/null
echo

# --- 2. Core services -------------------------------------------------------
echo "--- Service status ---"
for svc in pihole-FTL unbound tailscaled fail2ban ssh ufw; do
    state=$(systemctl is-active "$svc" 2>/dev/null || echo "unknown")
    enabled=$(systemctl is-enabled "$svc" 2>/dev/null || echo "unknown")
    printf "  %-14s active=%-8s enabled=%s\n" "$svc" "$state" "$enabled"
done
echo

# --- 3. Firewall ------------------------------------------------------------
echo "--- UFW status ---"
sudo ufw status verbose 2>/dev/null | sed 's/^/  /'
echo

# --- 4. DNS pipeline end-to-end ---------------------------------------------
# Confirms the resolver chain actually answers, not just that daemons are up.
echo "--- DNS resolution tests ---"

echo "  [Unbound direct]  dig @127.0.0.1 -p 5335 example.com"
dig @127.0.0.1 -p 5335 +short example.com 2>/dev/null | sed 's/^/    -> /'

echo "  [Pi-hole]         dig @127.0.0.1 example.com"
dig @127.0.0.1 +short example.com 2>/dev/null | sed 's/^/    -> /'

echo "  [DNSSEC good]     dig sigok.verteiltesysteme.net   (expect an answer)"
dig @127.0.0.1 +short sigok.verteiltesysteme.net 2>/dev/null | sed 's/^/    -> /'

echo "  [DNSSEC bad]      dig sigfail.verteiltesysteme.net (expect SERVFAIL/empty)"
dig @127.0.0.1 +short sigfail.verteiltesysteme.net 2>/dev/null | sed 's/^/    -> /'
echo

echo "=== Done. Review anything not active/enabled or any empty DNS answer. ==="
