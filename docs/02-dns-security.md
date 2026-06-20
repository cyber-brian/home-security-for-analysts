# Layer 2: DNS Security with Pi-hole + Unbound

## Why DNS Is a Security Control

DNS is the phone book of the internet — every connection starts with a name lookup. That makes it both a visibility point and a control plane. In enterprise environments, DNS inspection and filtering (Cisco Umbrella, Infoblox) is a Tier 1 security control. Your home equivalent is Pi-hole backed by Unbound.

**What you're getting:**
- **Blocking** — malware domains, trackers, ad networks blocked before a connection is made
- **Visibility** — a query log of every domain every device has tried to reach
- **Privacy** — recursive resolution that doesn't hand your queries to Google or Cloudflare
- **Detection baseline** — unusual DNS queries are often the first signal of compromise

---

## Architecture

```
[Device] → Pi-hole (192.168.99.10:53) → Unbound (127.0.0.1:5335) → [Root DNS servers]
                ↓
         Blocklist match?
              Yes → NXDOMAIN (blocked)
              No  → Forward to Unbound
```

Pi-hole handles filtering and logging. Unbound is a validating, recursive resolver — it goes to the root servers itself rather than trusting a third party. Together, they mean no DNS provider sees your full query history.

---

## Setting Up Pi-hole

### Option A: Docker (Recommended)

Create `/opt/pihole/docker-compose.yml`:

```yaml
services:
  pihole:
    container_name: pihole
    image: pihole/pihole:latest
    ports:
      - "53:53/tcp"
      - "53:53/udp"
      - "8080:80/tcp"
    environment:
      TZ: 'America/New_York'
      WEBPASSWORD: 'changeme-use-a-real-password'
      PIHOLE_DNS_: '127.0.0.1#5335'  # Unbound
      DNSSEC: 'true'
    volumes:
      - './etc-pihole:/etc/pihole'
      - './etc-dnsmasq.d:/etc/dnsmasq.d'
    cap_add:
      - NET_ADMIN
    restart: unless-stopped
```

```bash
cd /opt/pihole && docker compose up -d
```

Access the dashboard at `http://192.168.99.10:8080/admin`.

---

## Setting Up Unbound

Unbound runs on port 5335 alongside Pi-hole and handles actual resolution:

```bash
apt install unbound -y
```

Create `/etc/unbound/unbound.conf.d/pi-hole.conf`:

```conf
server:
    verbosity: 0
    interface: 127.0.0.1
    port: 5335
    do-ip4: yes
    do-udp: yes
    do-tcp: yes

    # Privacy: don't send hostname to root servers
    harden-glue: yes
    harden-dnssec-stripped: yes
    use-caps-for-id: no
    hide-identity: yes
    hide-version: yes

    # Performance
    prefetch: yes
    num-threads: 1
    so-rcvbuf: 1m

    # DNSSEC validation
    auto-trust-anchor-file: "/var/lib/unbound/root.key"

    # Private address ranges — refuse to resolve to these
    private-address: 192.168.0.0/16
    private-address: 10.0.0.0/8
    private-address: 172.16.0.0/12
    private-address: 169.254.0.0/16
```

```bash
systemctl enable unbound --now
# Test it works:
dig google.com @127.0.0.1 -p 5335
```

---

## Blocklists

Pi-hole ships with one default blocklist. Add industry-standard ones:

**Settings → Adlists** in the Pi-hole UI, add each URL:

```
# Hagezi — well-maintained, low false positives
https://raw.githubusercontent.com/hagezi/dns-blocklists/main/adblock/pro.txt

# Steven Black — consolidated hosts file
https://raw.githubusercontent.com/StevenBlack/hosts/master/hosts

# OISD — broad coverage
https://big.oisd.nl/domainswild

# Malware domains (Maltrail)
https://raw.githubusercontent.com/stamparm/aux/master/maltrail-malware-domains.txt
```

After adding: **Tools → Update Gravity** to pull the lists.

> **On false positives:** Start with Hagezi `pro` only. Run it for a week and note anything broken. Then add more lists. Blocklists that block legitimate services will make you troubleshoot constantly — good practice, but start small.

---

## Pointing Your Network to Pi-hole

In OPNsense, set the DNS server for each DHCP scope to `192.168.99.10`:

**Services → DHCPv4 → [each interface] → DNS Servers: 192.168.99.10**

Also set it as the system DNS:
**System → Settings → General → DNS Servers: 192.168.99.10**

**Block DNS bypass in OPNsense** (critical — otherwise IOT devices can use 8.8.8.8 directly):

```
Firewall → NAT → Port Forward
Interface: IOT_VLAN
Protocol: TCP/UDP
Dest Port: 53
Redirect Target: 192.168.99.10
Redirect Port: 53
Description: "Force DNS through Pi-hole"
```

---

## Using the Query Log as a Security Tool

Pi-hole's query log is underrated. Check it regularly and ask:

- Which device is making the most queries? (Unusual volume = potential compromise or misconfigured app)
- Are any queries going to domains you don't recognize? (Check them against [VirusTotal](https://virustotal.com))
- Are there any queries at unusual hours? (3am DNS lookups from a laptop that should be idle)

Go to **Query Log** in the Pi-hole dashboard. Sort by client. Look for anything that doesn't belong.

This is exactly the workflow a threat hunter uses in enterprise DNS logs. You're practicing it for real.

---

## Creating Custom Block/Allow Rules

Pi-hole lets you manage exact domain rules. Use this to:

```bash
# Block a specific domain across your whole network
pihole --blacklist malicious-domain.com

# Whitelist something that got caught by a blocklist
pihole --whitelist legitimate-service.com

# Check if a domain is currently blocked
pihole --query suspicious-domain.com
```

You can also create **regex rules** for pattern-based blocking — a useful exercise when you start seeing DGA (domain generation algorithm) patterns in your logs.

---

## Local DNS Records

Use Pi-hole as your internal DNS server. Instead of remembering IP addresses for your lab machines, create proper hostnames:

**Local DNS → DNS Records** in the Pi-hole UI:

```
wazuh.lab.home      → 192.168.99.20
authentik.lab.home  → 192.168.99.30
proxmox.lab.home    → 192.168.99.2
pihole.lab.home     → 192.168.99.10
```

This is also how enterprise internal DNS works — you're building the habit of treating internal resources as first-class DNS entries rather than IP-addressed bookmarks.

---

## Interview Talking Points

- "I run Pi-hole with Unbound for recursive DNS resolution — queries never leave my network to a third-party resolver."
- "I use the Pi-hole query log as a lightweight threat hunting tool. I check for anomalous query volume, unusual domains, and off-hours lookups."
- "I force all DNS through Pi-hole using a NAT redirect rule in OPNsense, so IoT devices can't bypass filtering by hardcoding 8.8.8.8."

---

## Next Step

→ [Layer 3: Identity & Access Management](03-identity-access.md)
