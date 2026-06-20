# Layer 6: Network Monitoring & IDS with Suricata + Zeek

## Network Visibility: Seeing What Endpoints Can't

Endpoint agents tell you what's happening on each machine. Network monitoring tells you what's happening *between* machines — and catches things agents miss:

- A device with no agent (a smart TV, a guest phone) making suspicious connections
- Lateral movement between VLANs
- Data exfiltration that bypasses endpoint controls
- Protocol anomalies (DNS tunneling, HTTP over non-standard ports)
- Exploit attempts against your exposed services

**Suricata** is a high-performance IDS/IPS that matches traffic against signatures. **Zeek** (formerly Bro) is a network analysis framework that extracts structured metadata from traffic — connection logs, DNS logs, HTTP logs, TLS certificate logs, and more.

Enterprise tools like Darktrace and ExtraHop do the same things, more expensively.

---

## Where to Tap the Network

To see all traffic, you need visibility at the right point. Options:

**Option A: OPNsense inline (easiest)**
Suricata runs directly on OPNsense. Every packet passing through the firewall is inspected.
- No additional hardware needed
- Slight performance impact on the firewall
- Ideal for a single-machine lab

**Option B: Dedicated sensor VM with port mirroring**
A separate VM running Suricata + Zeek receives a copy of all traffic via a SPAN port.
- Better for performance
- Required if you want Zeek's full logging alongside Suricata
- Needs a managed switch that supports port mirroring

This guide uses Option A for Suricata (via OPNsense) and Option B for Zeek.

---

## Suricata on OPNsense

Suricata is built into OPNsense. Enable it under **Services → Intrusion Detection → Administration**.

### Basic Configuration

- **Enabled:** Yes
- **IPS mode:** Start with No (IDS only). Switch to IPS after you understand your baseline.
- **Promiscuous mode:** Yes
- **Interfaces:** Select your WAN and LAN interfaces
- **Rotate log:** Yes, 7 days

### Rule Sets

Navigate to **Download** tab:

Enable these rulesets (all free):
- `ET Open` — Emerging Threats open ruleset. Broad coverage.
- `ET Pro Telemetry Edition` — Enhanced ET rules, free with registration
- `Snort Community` — Community-maintained signatures

Click **Download & Update Rules**, then **Apply**.

### Tuning: Suppressing False Positives

After 24 hours, go to **Alerts** and look at what's firing. You will see false positives. For each one:

1. Click the alert
2. If it's a known-good service (your Wazuh manager, your NAS backup): click **Suppress**
3. If you're unsure: investigate before suppressing

The suppression list you build is real security work — the same thing happens in enterprise SOCs every day.

### Alert Structure

Each Suricata alert includes:
```
Timestamp | Source IP | Dest IP | Dest Port | Protocol | Signature Name | Category | Severity
```

A sample alert worth investigating:
```
ET POLICY DNS Query to Suspicious TLD (.top domain)
```
This fires on DNS queries to `.top` TLD domains — frequently used for malware C2. Look at which device triggered it and what the full domain was.

---

## Zeek: Network Metadata Logging

Zeek doesn't alert — it records. Every connection, every DNS query, every TLS handshake, every HTTP request gets written to structured logs that you can query.

### Installing Zeek

On a dedicated Ubuntu VM (2 vCPU, 4 GB RAM) with a mirrored interface:

```bash
# Add Zeek repository
echo 'deb http://download.opensuse.org/repositories/security:/zeek/xUbuntu_22.04/ /' \
  > /etc/apt/sources.list.d/security:zeek.list
curl -fsSL https://download.opensuse.org/repositories/security:zeek/xUbuntu_22.04/Release.key \
  | gpg --dearmor > /etc/apt/trusted.gpg.d/security_zeek.gpg

apt update && apt install zeek -y
```

Configure the monitored interface in `/etc/zeek/node.cfg`:
```conf
[zeek]
type=standalone
host=localhost
interface=eth1  # The mirrored/SPAN interface
```

```bash
zeekctl deploy
zeekctl status
```

### Zeek Log Files

Zeek writes to `/opt/zeek/logs/current/`:

| Log File | What It Contains |
|---|---|
| `conn.log` | Every network connection: src, dst, port, bytes, duration |
| `dns.log` | Every DNS query and response |
| `http.log` | HTTP requests: method, URI, user-agent, status code |
| `ssl.log` | TLS handshakes: JA3 fingerprint, SNI, certificate info |
| `files.log` | Files transferred over the network |
| `weird.log` | Protocol violations and anomalies — high signal |

### Queries Worth Running

```bash
# Find all connections that transferred >10MB outbound
zeek-cut id.orig_h id.resp_h orig_bytes resp_bytes < conn.log \
  | awk '$4 > 10000000' | sort -k4 -rn | head -20

# Find all DNS queries for .top domains (C2 indicator)
zeek-cut query < dns.log | grep '\.top$' | sort | uniq -c | sort -rn

# Find unique user agents (look for unusual ones)
zeek-cut user_agent < http.log | sort | uniq -c | sort -rn

# Find expired or self-signed TLS certs
zeek-cut id.orig_h id.resp_h validation_status < ssl.log \
  | grep -v 'ok'
```

---

## Forwarding Suricata + Zeek Logs to Wazuh

Get all network logs into your SIEM:

**For Suricata** (from OPNsense syslog — already configured in Layer 1):
Wazuh has a built-in Suricata decoder. Just make sure OPNsense is forwarding syslog to `192.168.99.20:514`.

**For Zeek** (from the Zeek VM — install a Wazuh agent):
```bash
WAZUH_MANAGER='192.168.99.20' apt install wazuh-agent -y
```

Then add to the agent's `ossec.conf`:
```xml
<localfile>
  <log_format>json</log_format>
  <location>/opt/zeek/logs/current/conn.log</location>
</localfile>
<localfile>
  <log_format>json</log_format>
  <location>/opt/zeek/logs/current/dns.log</location>
</localfile>
<localfile>
  <log_format>json</log_format>
  <location>/opt/zeek/logs/current/ssl.log</location>
</localfile>
```

Now Suricata alerts and Zeek metadata are both searchable in your Wazuh/OpenSearch dashboard.

---

## A Real Detection Exercise

After your network sensor is running, try to catch something interesting. Here's a guided exercise:

1. On a test VM, install `nmap` and run a scan against your network: `nmap -sS 192.168.10.0/24`
2. In your Wazuh dashboard, search for Suricata alerts from the scanner's IP
3. In Zeek's `conn.log`, find the connection burst from the scan (many short connections to different ports)
4. Write a Wazuh rule that fires when Zeek logs show >50 connections from a single source in 60 seconds

You just built a detection for reconnaissance activity. Document it.

---

## Interview Talking Points

- "I run Suricata in IDS mode on OPNsense for signature-based threat detection, and Zeek on a separate sensor for network metadata logging."
- "I query Zeek logs directly for threat hunting — things like unusual DNS TLDs, non-standard TLS certificates, or large outbound transfers that don't match normal behavior."
- "I forward all IDS alerts and network logs to Wazuh, so I can correlate a Suricata alert with the specific device and user behind it."

---

## Next Step

→ [Layer 7: Vulnerability Management](07-vulnerability-mgmt.md)
