# SSH Hardening — Hardware-Backed FIDO2 Keys

Inbound SSH is **key-only and hardware-backed**. Authentication requires a
physical FIDO2 security key (`ed25519-sk`) with a PIN and a physical touch —
there is no password path in or out.

Server hardening block: [`../configs/ssh/sshd_config.hardening`](../configs/ssh/sshd_config.hardening)

## Why hardware-backed keys

A normal SSH private key is a file. If the machine holding it is compromised,
the key can be copied and reused. A FIDO2 `ed25519-sk` key is different: the
secret material lives on the security key hardware and **cannot be exported**.
The file on disk is only a handle that's useless without the physical key
present. To authenticate, an attacker would need the physical device *and* its
PIN *and* to physically touch it — so a compromised laptop alone can't log in.

| Property | Standard key | FIDO2 `ed25519-sk` key |
|----------|-------------|------------------------|
| Private key location | file on disk | on the hardware key |
| Copyable by malware | yes | no |
| Requires physical presence | no | yes (touch) |
| Requires PIN | no | yes |

## sshd hardening applied

From [`sshd_config.hardening`](../configs/ssh/sshd_config.hardening):

- `PasswordAuthentication no` — removes brute-forceable password auth entirely
- `PermitRootLogin no` — no direct root login
- `ClientAliveInterval 300` / `ClientAliveCountMax 2` — drop idle sessions
  (~10 min ceiling)
- `X11Forwarding no` — reduce attack surface
- `LogLevel VERBOSE` — log the key fingerprint used per login, for auditability

### Safe-change procedure

SSH changes can lock you out, so every change followed this order:

```bash
sudo cp /etc/ssh/sshd_config /etc/ssh/sshd_config.bak   # 1. back up
sudo nano /etc/ssh/sshd_config                          # 2. edit
sudo sshd -t                                            # 3. validate (no output = OK)
sudo systemctl restart ssh                              # 4. restart
# 5. open a NEW terminal and confirm a fresh login works
#    BEFORE closing the existing session (the safety net)
```

## Client-side note (macOS)

The workstation is a Mac, whose bundled OpenSSH is built against LibreSSL and
**cannot generate or use FIDO2/SK keys at all**. The fix was to install
Homebrew's OpenSSH and libfido2 and use those, plus set `IdentityAgent none` in
`~/.ssh/config` to bypass the macOS system agent, which otherwise fails to sign
with SK keys. This is a platform quirk worth documenting because the error it
produces ("provider unsupported for FIDO authenticator enrollment") is opaque
until you realize the wrong `ssh` binary is being invoked.

## Backup key

A second FIDO2 security key is enrolled as a backup and appended to
`authorized_keys`. Hardware auth with a single key is a single point of failure
— lose the key, lose access — so a spare, tested independently, is essential
before committing to hardware-only auth.
