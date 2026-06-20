# Layer 9: Incident Response with TheHive

## What Incident Response Really Is

Incident response is not about being the person who stops the attacker at the last second. It is a structured process for handling security events consistently, thoroughly, and in a way that produces evidence, documentation, and improvement.

The six phases (PICERL):
1. **Preparation** — tools, runbooks, contacts are ready before an incident
2. **Identification** — is this actually an incident? What's the scope?
3. **Containment** — stop the bleeding, preserve evidence
4. **Eradication** — remove the threat from the environment
5. **Recovery** — restore systems, verify integrity
6. **Lessons Learned** — what happened, why, and how do we prevent recurrence

TheHive is a free, open-source Security Incident Response Platform (SIRP) that implements this workflow. You will use it to manage every alert that becomes an investigation.

---

## Installing TheHive

TheHive requires Cassandra (database) and Elasticsearch (indexing). Docker Compose is the cleanest deployment:

```bash
mkdir -p /opt/thehive && cd /opt/thehive
```

Create `docker-compose.yml`:

```yaml
services:
  cassandra:
    image: cassandra:4
    restart: unless-stopped
    environment:
      CASSANDRA_CLUSTER_NAME: thehive
    volumes:
      - cassandra-data:/var/lib/cassandra
    healthcheck:
      test: ["CMD", "cqlsh", "-e", "describe keyspaces"]
      interval: 30s
      timeout: 10s
      retries: 10

  elasticsearch:
    image: docker.elastic.co/elasticsearch/elasticsearch:7.17.12
    restart: unless-stopped
    environment:
      - discovery.type=single-node
      - xpack.security.enabled=false
      - "ES_JAVA_OPTS=-Xms1g -Xmx1g"
    volumes:
      - elasticsearch-data:/usr/share/elasticsearch/data

  thehive:
    image: strangebee/thehive:5
    restart: unless-stopped
    depends_on:
      cassandra:
        condition: service_healthy
    ports:
      - "9000:9000"
    environment:
      - JVM_OPTS=-Xms1g -Xmx1g
    volumes:
      - thehive-data:/opt/thp/thehive/data
      - ./application.conf:/etc/thehive/application.conf

volumes:
  cassandra-data:
  elasticsearch-data:
  thehive-data:
```

Create minimal `application.conf`:
```conf
db.janusgraph {
  storage.backend = cql
  storage.hostname = ["cassandra"]
  storage.cql.cluster-name = thehive
}

index.search {
  backend = elasticsearch
  hostname = ["elasticsearch"]
}

storage {
  provider = localfs
  localfs.location = /opt/thp/thehive/data
}
```

```bash
docker compose up -d
```

Access at `http://192.168.99.60:9000`. Default credentials: `admin@thehive.local` / `secret` — **change immediately**.

---

## TheHive's Core Objects

| Object | Purpose | Analogy |
|---|---|---|
| **Alert** | Incoming notification, not yet investigated | Email in your inbox |
| **Case** | An active investigation | An open ticket |
| **Task** | Work items within a case | Subtasks |
| **Observable** | Evidence items (IP, hash, domain, email) | IOCs in your investigation |
| **TTPs** | MITRE ATT&CK techniques observed | Threat profile |

The workflow: **Alert → Triage → Promote to Case → Work Tasks → Close with Post-Mortem**

---

## Wazuh → TheHive Integration

Connect your SIEM to your incident response platform so alerts automatically create cases.

Install the Wazuh-TheHive integration on the Wazuh manager:

```bash
apt install python3-pip -y
pip3 install thehive4py requests
```

Create `/var/ossec/integrations/custom-thehive`:

```python
#!/usr/bin/env python3
import sys
import json
import requests
from datetime import datetime

THEHIVE_URL = "http://192.168.99.60:9000"
THEHIVE_API_KEY = "YOUR_API_KEY_FROM_THEHIVE"

def create_alert(wazuh_alert):
    alert_data = {
        "title": f"[Wazuh] {wazuh_alert.get('rule', {}).get('description', 'Unknown')}",
        "description": f"**Rule ID:** {wazuh_alert.get('rule', {}).get('id')}\n"
                       f"**Agent:** {wazuh_alert.get('agent', {}).get('name')}\n"
                       f"**Full log:** {wazuh_alert.get('full_log', '')}",
        "type": "wazuh",
        "source": "wazuh-manager",
        "sourceRef": wazuh_alert.get("id"),
        "severity": min(int(wazuh_alert.get("rule", {}).get("level", 1)) // 4 + 1, 4),
        "date": int(datetime.now().timestamp() * 1000),
        "tags": wazuh_alert.get("rule", {}).get("groups", []),
        "observables": []
    }

    # Extract IP observables
    src_ip = wazuh_alert.get("data", {}).get("srcip")
    if src_ip:
        alert_data["observables"].append({
            "dataType": "ip",
            "data": src_ip,
            "message": "Source IP from Wazuh alert"
        })

    headers = {
        "Authorization": f"Bearer {THEHIVE_API_KEY}",
        "Content-Type": "application/json"
    }

    response = requests.post(
        f"{THEHIVE_URL}/api/v1/alert",
        json=alert_data,
        headers=headers
    )
    return response.status_code

if __name__ == "__main__":
    alert_file = sys.argv[1]
    with open(alert_file) as f:
        alert = json.load(f)
    create_alert(alert)
```

Register the integration in `/var/ossec/etc/ossec.conf`:
```xml
<integration>
  <name>custom-thehive</name>
  <level>10</level>  <!-- Only send level 10+ alerts -->
  <alert_format>json</alert_format>
</integration>
```

---

## Incident Response Runbooks

A runbook is a documented procedure for handling a specific type of incident. Building runbooks is how security teams ensure consistent response regardless of who's on shift.

Create runbooks as TheHive **Case Templates**:

### Runbook: SSH Brute Force

**In TheHive → Case Templates → New Template:**

Name: `SSH Brute Force Response`

Tasks:
1. **Identify** — Confirm source IP and target host from Wazuh alert. How many attempts? Over what timeframe?
2. **Assess Damage** — Check if any attempt succeeded (look for subsequent successful auth from same IP)
3. **Contain** — Verify OPNsense active response has blocked the IP. Manually block if not.
4. **Hunt** — Search Wazuh for same source IP across all agents. Any other targets?
5. **Enrich** — Look up source IP on VirusTotal, AbuseIPDB, Shodan. Is this a known scanner?
6. **Document** — Add all findings as case notes. Tag observables.
7. **Close** — Set outcome (True Positive / False Positive). Write summary.

### Runbook: Unusual Outbound Connection

Tasks:
1. Identify the source host and destination IP/domain
2. Check Pi-hole logs for DNS query history for this domain
3. Check Zeek conn.log for volume and duration of connection
4. Look up domain/IP on VirusTotal
5. Determine if this is expected behavior for this host
6. If suspicious: isolate the host from LAN, preserve logs, investigate process that made connection
7. Document and close

---

## Observable Enrichment with Cortex

TheHive integrates with **Cortex** — a free analyzer platform that automatically enriches observables with threat intelligence.

```bash
# Add to docker-compose.yml:
  cortex:
    image: thehiveproject/cortex:3
    ports:
      - "9001:9001"
    environment:
      - "JVM_OPTS=-Xms512m -Xmx512m"
```

In Cortex, enable free analyzers:
- **VirusTotal** — IP/domain/hash reputation (free API key)
- **AbuseIPDB** — IP abuse reports (free API key)
- **Shodan** — Exposed services on an IP (free API key)
- **URLScan** — Website screenshot and analysis
- **MalwareBazaar** — File hash lookup

When you add an IP observable to a TheHive case and click "Run Analyzers," Cortex automatically runs all of these and returns results. This is what enterprise SOC analysts do on every case — you're just doing it for real.

---

## Post-Incident Review: The Most Important Step

Every closed case should have a post-incident review entry. Even false positives. Especially false positives.

Template for case closure notes:
```
## Incident Summary
What triggered the alert? What was the actual activity?

## Timeline
[HH:MM] Alert generated by Wazuh rule XXXXX
[HH:MM] Investigation opened in TheHive
[HH:MM] Source IP identified as [benign/malicious]
[HH:MM] Case closed as [TP/FP]

## Findings
What did I find? What confirmed or ruled out a threat?

## Actions Taken
What did I change? (firewall rule, patch, config change)

## Improvements
What rule should I tune? What detection was missing? What runbook should I update?
```

This document is your evidence of security operations experience.

---

## Interview Talking Points

- "I use TheHive to manage every alert that reaches Level 10 in my Wazuh environment. Each one becomes a case with documented tasks, observables, and closure notes."
- "I've written incident response runbooks for the most common alert types — SSH brute force, unexpected outbound connections, FIM changes — so my response is consistent and documented."
- "I run Cortex alongside TheHive to automatically enrich observables with VirusTotal, AbuseIPDB, and Shodan data. The enrichment step is part of every runbook."

---

## Next Step

→ [Layer 10: Putting It All Together](10-putting-it-together.md)
