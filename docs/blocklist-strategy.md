# Blocklist Strategy

Pi-hole's filtering is only as good as the blocklists behind it. The goal here
was strong coverage of ads, trackers, and known-malicious domains **without**
so much aggression that it constantly breaks legitimate sites.

## Lists in use

| List | Purpose | Approx. size |
|------|---------|-------------|
| Hagezi Multi Pro | Ads, tracking, telemetry, some malware/phishing — well-maintained, low false-positive tuning | ~510k domains |
| StevenBlack (unified hosts) | Baseline ads + malware coverage, widely used | ~85k domains |

Combined, after de-duplication: **~570k unique blocked domains.**

## Why these two

- **Hagezi Multi Pro** is chosen as the primary list because it hits a good
  balance: broad tracker/telemetry coverage while being actively maintained to
  keep false positives (over-blocking that breaks sites) manageable. "Pro" is
  the middle tier — more than the light list, less breakage-prone than the
  maximal tiers.
- **StevenBlack** is a well-known, conservative baseline. Running it alongside
  Hagezi adds coverage with little added breakage risk, since the two overlap
  on the obvious offenders and de-dupe cleanly.

The deliberate choice *not* to stack every maximal/"paranoid" list is itself
the point: each list added raises the odds of breaking a legitimate service,
and troubleshooting "why won't this site load" is a real cost. Coverage is
balanced against maintainability.

## Format note

Lists are added in **hosts format**, e.g.:

```
https://raw.githubusercontent.com/hagezi/dns-blocklists/main/hosts/pro.txt
```

Pi-hole v6 parses hosts-format lists directly. (Adding the wrong format variant
of a list is a common footgun — it can parse to zero domains silently.)

## Maintenance

```bash
sudo pihole -g       # rebuild gravity — pulls fresh copies of every list
```

Gravity is rebuilt when lists are changed and periodically to pull upstream
updates. The query log is reviewed occasionally to spot both noisy telemetry
that's being caught and any legitimate domain that a list is over-blocking (which
can then be allow-listed).
