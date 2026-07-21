# Hardened Raspberry Pi Homelab — Network Security & DNS Filtering

A self-built, security-hardened home network lab running network-wide DNS
filtering, a self-hosted recursive resolver, encrypted remote access, and
layered host-based defenses on a Raspberry Pi 5.

This repository documents the architecture, configuration, and — most
importantly — the **security decisions and reasoning** behind each control.
It was built hands-on as part of self-directed study toward a SOC analyst
role, alongside a CompTIA Security+ (SY0-701) certification.

> **Note on redaction:** All host-specific values in this repo (IP addresses,
> hostnames, usernames, VPN identifiers, MAC addresses) are replaced with
> generic placeholders. Nothing here exposes the live environment. See
> [Placeholders](#placeholders) below.

---

## What this is

A single Raspberry Pi 5 acts as the network's DNS authority and security
hub. Every device on the LAN resolves DNS through it, so ad/tracker/malware
domains are blocked network-wide before a connection is ever made. The Pi
resolves queries recursively on its own — it does **not** forward to a
third-party DNS provider — so no external company sees the network's browsing
data. Remote access is handled by an encrypted mesh VPN rather than any
open inbound port, and the host itself is locked down with an interface-scoped
firewall, hardware-backed SSH, brute-force protection, and automatic security
patching.

## Why I built it

To learn network security, DNS internals, firewall management, and Linux
hardening the way they actually work — by standing up real infrastructure,
breaking it, auditing it, and fixing it. Every control in this repo was added
because I understood the threat it addresses, not because a tutorial said to.
That "understand the *why*" habit is the same one a SOC analyst applies when
triaging alerts and reviewing configurations.

---

## Architecture at a glance

```
                         Internet (root DNS servers)
                                   ▲
                                   │ recursive queries (DNSSEC-validated)
                                   │
   ┌───────────────────────────────────────────────────────────┐
   │  Raspberry Pi 5  (host-hardened)                            │
   │                                                             │
   │   Unbound  (127.0.0.1:5335)  ── recursive resolver         │
   │      ▲   localhost only, not reachable from the LAN         │
   │      │                                                      │
   │   Pi-hole (:53)  ── filtering + logging + DHCP             │
   │      ▲   ~570k domains blocked (Hagezi Pro + StevenBlack)   │
   │      │                                                      │
   │   UFW (interface-scoped)  ·  fail2ban  ·  SSH (FIDO2)       │
   └───────────────────────────────────────────────────────────┘
        ▲ eth0 (LAN)                     ▲ tailscale0 (mesh VPN)
        │                                │
   LAN devices                     Remote access (encrypted,
   resolve DNS here                no open inbound ports)
```

Full detail: [`docs/architecture.md`](docs/architecture.md)

---

## Security controls implemented

| Layer | Control | What it addresses |
|-------|---------|-------------------|
| **DNS filtering** | Pi-hole with ~570k blocked domains | Blocks ads, trackers, and known-malicious domains network-wide |
| **DNS privacy** | Unbound recursive resolver (localhost-only) | Removes dependency on/visibility to any third-party DNS provider |
| **DNS integrity** | DNSSEC validation | Detects forged/tampered DNS responses |
| **Host firewall** | UFW, rules scoped per interface | Limits every service to only the interfaces that should reach it |
| **Remote access** | Tailscale mesh VPN + Tailnet Lock | Encrypted remote access with no public inbound ports exposed |
| **SSH auth** | Hardware-backed FIDO2 keys (`ed25519-sk`) | Phishing- and theft-resistant; requires physical key + PIN + touch |
| **SSH hardening** | Key-only, no root, verbose logging, idle timeout | Reduces attack surface and improves auditability |
| **Brute-force defense** | fail2ban | Automatically bans repeated failed auth attempts |
| **Patch management** | unattended-upgrades | Automatic security updates without manual intervention |
| **Resilience** | Imaged/shrunk SD backups (`dd` + PiShrink) | Fast recovery from card failure or corruption |

---

## Key security decisions (the interesting part)

These are the design trade-offs I reasoned through — the kind of thinking the
repo is really meant to demonstrate.

- **Recursive resolution over DNS forwarding.** Unbound resolves from the root
  servers down rather than forwarding to a provider like a public resolver.
  Trade-off: slightly slower cold lookups, but no third party sees the
  network's DNS traffic. Privacy won.

- **Unbound bound to localhost only.** The resolver listens on `127.0.0.1:5335`
  and is firewalled off from the LAN. This prevents it from being abused as an
  open resolver *and* stops any device from bypassing Pi-hole's filtering by
  querying Unbound directly. I confirmed this by testing that an external query
  to the resolver's port times out.

- **Interface-scoped firewall rules.** Every UFW rule is bound to a specific
  interface (`eth0` for LAN, `tailscale0` for the VPN) instead of being global.
  I originally had broad `allow 22 / 53 / 80` rules from early setup; I later
  audited the whole ruleset, added scoped replacements, and removed the broad
  originals. Catching "rules added at different times by past-me with different
  levels of care, never reviewed as a whole" is exactly the audit mindset I'm
  training for. See [`docs/architecture.md`](docs/architecture.md).

- **Mesh VPN instead of port forwarding.** Remote access goes over an encrypted
  WireGuard-based mesh (Tailscale) with **no inbound ports forwarded on the
  router at all**. Tailnet Lock is enabled so a new device can't join the
  network without being cryptographically signed by a trusted existing node.

- **Hardware-backed SSH keys.** Authentication requires a physical FIDO2
  security key (`ed25519-sk`) with PIN and touch. The private key can't be
  copied off the hardware, so a compromised laptop alone can't authenticate.

- **Single-point-of-failure, documented on purpose.** The Pi is currently the
  sole DNS/DHCP authority with no secondary. I documented this as a deliberate,
  accepted trade-off (full query logging and filtering in one place) rather than
  an oversight — and noted redundancy as a known roadmap item. Naming your
  residual risk is itself part of the discipline.

---

## Repository contents

```
homelab-network-security/
├── README.md                       ← you are here
├── docs/
│   ├── architecture.md             ← full network + control architecture
│   ├── dns-stack.md                ← Pi-hole + Unbound design and testing
│   ├── remote-access.md            ← Tailscale / Tailnet Lock design
│   ├── ssh-hardening.md            ← FIDO2 key + sshd hardening walkthrough
│   └── blocklist-strategy.md       ← blocklist choices and rationale
├── configs/
│   ├── ufw/ufw-rules.sh            ← interface-scoped firewall rules (sanitized)
│   ├── ssh/sshd_config.hardening   ← the hardening block added to sshd_config
│   ├── unbound/pi-hole.conf        ← recursive resolver config (sanitized)
│   └── fail2ban/jail.local         ← brute-force protection (template)
└── scripts/
    ├── sd-backup.sh                ← dd + PiShrink SD imaging workflow
    └── health-check.sh             ← post-reboot service verification sweep
```

---

## Skills demonstrated

Linux system administration (Debian) · DNS (recursive resolution, DNSSEC,
filtering) · host-based firewalls and interface scoping · VPN / zero-trust
remote access · SSH and public-key / FIDO2 hardware authentication ·
brute-force mitigation · patch management · configuration auditing · backup
and recovery · security decision-making and risk documentation.

---

## Placeholders

Every environment-specific value has been redacted. When reading the configs,
substitute your own:

| Placeholder | Meaning |
|-------------|---------|
| `homelab-pi` | the Pi's hostname |
| `<username>` | the Linux user account |
| `192.168.X.X` / `192.168.X.0/24` | your LAN IP / subnet |
| `<TAILSCALE_IP>` | the host's mesh-VPN IP |
| `<hostname>.<tailnet>.ts.net` | the mesh-VPN (MagicDNS) name |
| `eth0` / `tailscale0` | LAN / VPN interface names |

---

*Built and documented as a self-directed learning project. Feedback welcome.*
