# Layer 4: Endpoint Security with Wazuh Agents

## What "Endpoint Security" Actually Means

EDR (Endpoint Detection and Response) is one of the most in-demand skill sets in security. The core job of an EDR platform is:

1. **Collect** — gather file events, process events, network connections, log entries from every endpoint
2. **Detect** — compare activity against rules, behavioral baselines, and threat intel
3. **Respond** — isolate, terminate, or alert based on findings

Wazuh is an open-source SIEM and EDR platform used by real security teams. The agent runs on every machine you own. The manager receives and processes all of it. Together, they give you genuine EDR capability — not a simulation.

This layer covers agent deployment. The SIEM side (the manager and dashboards) is Layer 5.

---

## What the Wazuh Agent Does

Once installed, the agent continuously sends to the Wazuh manager:

| Data Type | What It Catches |
|---|---|
| **Log collection** | Syslog, auth.log, Windows Event Log, application logs |
| **File integrity monitoring (FIM)** | Any change to monitored files/directories |
| **Rootkit detection** | Anomalous kernel modules, hidden processes |
| **Vulnerability assessment** | Installed packages vs. CVE database |
| **Active response** | Can automatically block IPs, kill processes |
| **Process monitoring** | What's running and what it's doing |
| **Network connections** | Active sockets and listening ports |

---

## Installing the Wazuh Manager (Quick Setup)

The manager needs to exist before agents can connect. The fastest path is the official install script on a dedicated Ubuntu VM (4 vCPU, 8 GB RAM, 100 GB disk):

```bash
curl -sO https://packages.wazuh.com/4.x/wazuh-install.sh
curl -sO https://packages.wazuh.com/4.x/config.yml
```

Edit `config.yml` to set your node name and IP, then:

```bash
bash wazuh-install.sh -a
```

This installs Wazuh Manager, Indexer (OpenSearch), and Dashboard in one shot. Access the dashboard at `https://192.168.99.20` with credentials printed at the end of installation.

---

## Deploying Agents

### Linux (Ubuntu/Debian)

```bash
# On each Linux machine you want to monitor:
curl -s https://packages.wazuh.com/key/GPG-KEY-WAZUH | gpg --dearmor -o /usr/share/keyrings/wazuh.gpg
echo "deb [signed-by=/usr/share/keyrings/wazuh.gpg] https://packages.wazuh.com/4.x/apt/ stable main" \
  > /etc/apt/sources.list.d/wazuh.list

apt update
WAZUH_MANAGER='192.168.99.20' apt install wazuh-agent -y

systemctl enable wazuh-agent --now
```

Verify it's connected: in the Wazuh dashboard, **Agents** should show your machine as Active.

### Windows

On each Windows machine:
1. Download the MSI installer from the Wazuh dashboard: **Agents → Deploy New Agent**
2. Choose Windows, enter manager IP `192.168.99.20`
3. It generates a one-liner PowerShell command — run it as Administrator
4. Agent registers and starts reporting immediately

### macOS

```bash
# Download the PKG from Wazuh dashboard or:
curl -so wazuh-agent.pkg \
  https://packages.wazuh.com/4.x/macos/wazuh-agent-4.x.x.pkg

sudo WAZUH_MANAGER='192.168.99.20' installer -pkg wazuh-agent.pkg -target /
sudo /Library/Ossec/bin/wazuh-control start
```

---

## Configuring File Integrity Monitoring (FIM)

FIM is the control that answers "did anything change on this system?" — essential for detecting persistence mechanisms, config tampering, and supply chain attacks.

Edit `/var/ossec/etc/ossec.conf` on each agent (or push centrally from the manager):

```xml
<syscheck>
  <!-- Scan frequency in seconds (default: 43200 = 12 hours) -->
  <frequency>3600</frequency>

  <!-- Directories to monitor -->
  <directories check_all="yes" realtime="yes">/etc</directories>
  <directories check_all="yes" realtime="yes">/usr/bin,/usr/sbin</directories>
  <directories check_all="yes" realtime="yes">/bin,/sbin</directories>
  <directories check_all="yes">/home</directories>

  <!-- Ignore noisy paths -->
  <ignore>/etc/mtab</ignore>
  <ignore>/etc/hosts.deny</ignore>
  <ignore>/etc/adjtime</ignore>
  <ignore type="sregex">.log$|.tmp$|.swp$</ignore>
</syscheck>
```

Test it: modify a file in `/etc` and watch the Wazuh dashboard for an alert within the realtime scan interval.

---

## Log Collection Configuration

Tell Wazuh what local logs to ingest. Add to `ossec.conf`:

```xml
<localfile>
  <log_format>syslog</log_format>
  <location>/var/log/auth.log</location>
</localfile>

<localfile>
  <log_format>syslog</log_format>
  <location>/var/log/syslog</location>
</localfile>

<!-- For Docker hosts: -->
<localfile>
  <log_format>json</log_format>
  <location>/var/lib/docker/containers/*/*-json.log</location>
</localfile>
```

For OPNsense (firewall logs), configure syslog forwarding:
**System → Settings → Logging → Remote → Add**
- Transport: UDP
- Remote syslog host: `192.168.99.20`
- Port: `514`

---

## Exploring Your First Alerts

After running agents for a day, go to the Wazuh dashboard and look at:

1. **Security Events** — the main alert feed. Sort by severity.
2. **Integrity Monitoring** — any file changes across your fleet
3. **Vulnerabilities** — CVEs affecting packages installed on your machines

You will almost certainly see:
- SSH brute force attempts (if any machine is exposed)
- Failed sudo attempts
- Unexpected cron job changes
- Packages with known CVEs

Each one of these is a real exercise in triage:
- Is this a real threat or expected behavior?
- What's the affected asset?
- What's the potential impact?
- What's the right response?

Document your triage process in your lab journal. This is SOC analyst work.

---

## Active Response: Automated Blocking

Wazuh can automatically respond to threats. This is a powerful feature — use it carefully to avoid locking yourself out.

In `/var/ossec/etc/ossec.conf` on the **manager**:

```xml
<active-response>
  <!-- Block IPs with >5 failed SSH attempts in 60 seconds -->
  <command>firewall-drop</command>
  <location>local</location>
  <rules_id>5763</rules_id>
  <timeout>600</timeout>
</active-response>
```

Start with a high threshold (`timeout` = 600 seconds = 10 minute block). Watch it fire. Check that it unblocks correctly. Only tighten the screws when you understand the behavior.

---

## Interview Talking Points

- "I deploy Wazuh agents on every machine in my network — Linux, Windows, and macOS. The manager centralizes everything into one dashboard."
- "I configure FIM on critical directories like `/etc` and `/usr/bin` with realtime monitoring, so any unexpected change generates an alert."
- "I've tuned active response to block brute-force IPs automatically, but I started with conservative timeouts and monitored for false positives before tightening the policy."

---

## Next Step

→ [Layer 5: Logging & SIEM](05-logging-siem.md)
