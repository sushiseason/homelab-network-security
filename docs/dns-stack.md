# DNS Stack — Pi-hole + Unbound

Two layers: **Pi-hole** filters and logs; **Unbound** resolves recursively.
The split keeps filtering/visibility separate from resolution and removes any
dependency on a third-party DNS provider.

## Pi-hole (filtering, logging, DHCP)

| Attribute | Value |
|-----------|-------|
| Role | Network-wide DNS filtering + query logging + DHCP |
| Listen port | 53 |
| Web UI | port 80 |
| Upstream | `127.0.0.1#5335` → Unbound (set via `pihole -a setdns`) |
| Blocklist | Hagezi Multi Pro + StevenBlack (~570k unique domains) |
| DNSSEC | Enabled |
| DHCP | Served by Pi-hole (migrated off the router) |

Every device on the LAN uses the Pi as its DNS server (set at the router), so
filtering is network-wide — it protects devices that can't run their own ad
blocker (TVs, IoT, phones on the LAN) and blocks tracker/malware domains before
a connection is ever attempted.

Query logging is on (full visibility) so the query log doubles as a lightweight
network-activity feed — useful for spotting noisy telemetry and, later, for
feeding a SIEM.

## Unbound (recursive resolver)

| Attribute | Value |
|-----------|-------|
| Role | Recursive DNS resolution from the root servers |
| Listen | `127.0.0.1:5335` — **localhost only** |
| Config | `/etc/unbound/unbound.conf.d/pi-hole.conf` |
| Hardening | qname-minimisation, hide-identity, hide-version, harden-below-nxdomain, aggressive-nsec |
| Validation | DNSSEC against the root trust anchor |

Config file: [`../configs/unbound/pi-hole.conf`](../configs/unbound/pi-hole.conf)

### Why recursive instead of forwarding

Most setups forward DNS to a public provider. This one resolves recursively
from the root down, so **no third party sees the network's DNS traffic**. The
trade-off is slightly slower cold lookups (warm cache hides most of it);
privacy won that call.

### Why localhost-only

Binding Unbound to loopback and firewalling it off the LAN does two jobs:

1. It can't be abused as an open resolver from outside.
2. No LAN device can bypass Pi-hole's filtering by pointing straight at the
   resolver.

Verified: an external query to the resolver's port on the LAN IP **times out**
(closed), confirming the resolver isn't reachable off-host.

## Testing performed

```bash
# Resolver answers directly (bypassing Pi-hole):
dig @127.0.0.1 -p 5335 example.com

# DNSSEC validation — good signature returns the AD (authenticated) flag:
dig @127.0.0.1 sigok.verteiltesysteme.net      # -> NOERROR + AD

# DNSSEC validation — bad signature is rejected:
dig @127.0.0.1 sigfail.verteiltesysteme.net    # -> SERVFAIL

# Config sanity before reload:
unbound-checkconf
```

The good/bad DNSSEC pair is the key proof: a validating resolver must *reject*
the deliberately-broken signature, not just accept the good one.

## Maintenance

```bash
sudo pihole -g       # rebuild gravity (refresh blocklists)
sudo pihole -up      # update Pi-hole
pihole -c            # live query dashboard (chronometer)
```

The query database is capped (`maxDBdays`) to keep memory bounded — an
uncapped history grows the in-memory footprint indefinitely on a small host.
