# Architecture

## Overview

A single Raspberry Pi 5 serves as the network's DNS authority and security hub.
It runs a filtering DNS server, a self-hosted recursive resolver, an
interface-scoped host firewall, hardware-backed SSH, brute-force protection,
and encrypted remote access. All device DNS on the LAN flows through it.

## Host

| Attribute | Value |
|-----------|-------|
| Hardware | Raspberry Pi 5 (4 GB), active cooler |
| OS | Debian-based (Raspberry Pi OS, 64-bit, Trixie/systemd) |
| Network | Wired ethernet only; on-board Wi-Fi disabled at boot |
| Addressing | Static LAN IP; hostname `homelab-pi`, user `<username>` |
| Storage | High-endurance microSD (OS) + external SSD (bulk/backup) |

Wi-Fi is disabled at the firmware level so the host has exactly one LAN path
(`eth0`) plus the mesh VPN interface (`tailscale0`) — a smaller, more
predictable attack surface than leaving an unused radio enabled.

## Traffic flow

```
   LAN device
      │  DNS query
      ▼
   Pi-hole  (:53)  ── checks query against ~570k blocked domains
      │                blocked? → returned as 0.0.0.0 (never leaves the network)
      │  allowed
      ▼
   Unbound  (127.0.0.1:5335)  ── recursive lookup from the root servers down,
      │                            DNSSEC-validated
      ▼
   Authoritative nameservers on the internet
```

Return path reverses; Pi-hole caches and logs the result.

## Interfaces and the firewall

UFW default policy is **deny inbound / allow outbound**. Every allow rule is
scoped to a specific interface rather than left global:

| Service | Port | eth0 (LAN) | tailscale0 (VPN) | Notes |
|---------|------|:---------:|:----------------:|-------|
| SSH | 22 | ✓ | ✓ | key-only, FIDO2 |
| DNS | 53 | ✓ | ✓ | Pi-hole |
| Web admin | 80 | ✓ | ✓ | Pi-hole UI |
| SMB | 445 | ✓ | ✓ | file share |
| DHCP | 67/68 | ✓ | — | LAN only |
| Internal app | 8080 | — | ✓ | VPN only, never on LAN |
| Recursive resolver | 5335 | — | — | localhost only |

Two decisions worth calling out:

- **The resolver (5335) is allowed on no interface at all.** It listens only on
  loopback. This blocks two things at once: the resolver being abused as an open
  resolver from outside, and any LAN device bypassing Pi-hole's filtering by
  querying Unbound directly.
- **8080 is VPN-only.** An internal web app is reachable over the mesh VPN from
  anywhere I am, but is never exposed on the LAN.

### How the ruleset got audited

The scoped rules weren't all there from day one. Early setup used broad global
rules (`allow 22`, `allow 53`, `allow 80`) added before interface-scoping was a
habit. Later, reviewing the whole ruleset as one artifact, I:

1. Added interface-scoped replacements for each broad rule.
2. Listed rules numbered (`ufw status numbered`) to target the old ones.
3. Deleted the broad originals, highest-numbered first so indexes didn't shift.

The general lesson — *rules accumulate over a system's life, added by past
versions of yourself with different levels of care, and never get reviewed as a
whole until you deliberately audit them* — is exactly the pattern a SOC analyst
is trained to catch in real environments.

## Remote access

Remote access uses a WireGuard-based mesh VPN (Tailscale). **No inbound ports
are forwarded on the router.** Tailnet Lock is enabled, so a new device cannot
join the network unless its key is cryptographically signed by a trusted
existing node. See [`remote-access.md`](remote-access.md).

## Known trade-offs (documented, not hidden)

- **Single DNS/DHCP authority.** The Pi is currently the only resolver and DHCP
  server, with no secondary — a single point of failure for LAN name
  resolution. Accepted deliberately for unified logging and filtering; a
  secondary resolver is a known roadmap item.
- **Power resilience.** A clean reboot re-applies all firewall rules and
  restarts services automatically, but an unclean power loss risks SD
  filesystem damage. Mitigated today by recent shrunk backups
  ([`../scripts/sd-backup.sh`](../scripts/sd-backup.sh)); a UPS for clean
  shutdown is a noted improvement.

## Roadmap

- Secondary/redundant DNS resolver
- Centralized log management (SIEM) with the Pi shipping logs to it
- Containerized services with data on the external SSD, bound to the VPN
  interface so they can't bypass the host firewall
