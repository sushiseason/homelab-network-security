# Remote Access — Mesh VPN

Remote access uses a WireGuard-based mesh VPN (Tailscale) instead of forwarding
any port on the router. The design goal: reach the homelab from anywhere
**without exposing a single inbound port to the public internet.**

## Design

| Attribute | Value |
|-----------|-------|
| Transport | WireGuard-based mesh VPN (Tailscale) |
| Inbound ports forwarded on router | **None** |
| Device trust | Tailnet Lock enabled |
| Host VPN IP | `<TAILSCALE_IP>` |
| VPN (MagicDNS) name | `<hostname>.<tailnet>.ts.net` |
| DNS handling | VPN brought up with `--accept-dns=false` so it does **not** override Pi-hole |
| Key expiry | Disabled for this always-on host node |

## Why a mesh VPN over port forwarding

Forwarding SSH (or anything) to the internet puts a service directly in the
path of internet-wide scanning and brute-forcing. A mesh VPN inverts that: the
host makes an outbound, authenticated connection to the mesh, and only enrolled
devices can reach it. There is no public listener to find.

Concretely, on this network the router forwards **zero** inbound ports to the
Pi. Everything remote — SSH, the Pi-hole admin UI, the internal web app —
travels over the encrypted mesh on the `tailscale0` interface, which the host
firewall scopes explicitly (see [`architecture.md`](architecture.md)).

## Tailnet Lock

Tailnet Lock requires new devices to be cryptographically **signed by a trusted
existing node** before they can join the mesh. This closes the "compromised
control-plane adds a rogue device" gap: even if the coordination account were
compromised, an attacker's device still couldn't join without a signature from a
key that never leaves my trusted hardware.

## DNS interaction

The VPN is configured **not** to push its own DNS (`--accept-dns=false`), so
Pi-hole stays the authority for normal name resolution. The VPN's MagicDNS only
resolves its own `.ts.net` names. This prevents the two systems from fighting
over DNS and keeps all filtering/logging in Pi-hole.

## Split home/away access

Client apps are configured to use the **LAN IP when on the home Wi-Fi** and the
**VPN name when away**, switching automatically based on network. Same services,
reached the fast local way at home and the encrypted-mesh way everywhere else —
with no configuration change needed when moving between them.
