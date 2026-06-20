# Layer 5: Logging & SIEM

## What a SIEM Actually Does

SIEM (Security Information and Event Management) is the centralized brain of a security program. Every log from every system flows in. Rules fire on patterns. Analysts triage alerts. The goal is to answer one question faster than an attacker can move: *what is happening on this network right now?*

Wazuh (already installed for your agents) includes a full SIEM stack:
- **Wazuh Manager** — collects, parses, and correlates events from agents
- **OpenSearch** — indexes all the data (fork of Elasticsearch)
- **OpenSearch Dashboards** — visualization and alerting UI (fork of Kibana)

This layer is about going deeper: writing your own detection rules, building dashboards, creating alerts, and developing a real SOC workflow.

---

## Understanding the Alert Pipeline

```
Agent (on endpoint)
  → ossec.conf: which logs to collect
  → Sends to Wazuh Manager on port 1514

Wazuh Manager
  → Decodes: what type of log is this?
  → Rules: does this match a detection rule?
  → If match: generate alert with severity level (1-15)
  → Forward to OpenSearch for indexing

OpenSearch Dashboards
  → Alert appears in Security Events
  → Notification triggers (email, Slack webhook, etc.)
  → Analyst triages
```

---

## Rule Structure: Writing Your Own Detections

This is where the real skill-building happens. Wazuh ships with thousands of rules, but writing your own is how you internalize detection logic.

Rules live in `/var/ossec/ruleset/rules/` (built-in) and `/var/ossec/etc/rules/local_rules.xml` (yours — never edit built-in files).

**Anatomy of a rule:**

```xml
<rule id="100001" level="10">
  <if_sid>5501</if_sid>           <!-- Parent rule: user login -->
  <time>6 pm - 6 am</time>        <!-- Condition: outside business hours -->
  <description>Login outside of business hours</description>
  <group>authentication,policy</group>
  <mitre>
    <id>T1078</id>                 <!-- MITRE ATT&CK: Valid Accounts -->
  </mitre>
</rule>
```

**Example: Detect sudo to root on a non-admin machine**

```xml
<rule id="100010" level="12">
  <if_sid>5402</if_sid>           <!-- sudo used -->
  <match>to=root</match>
  <list field="srcip" lookup="not_match_key">etc/lists/admin-hosts</list>
  <description>Sudo to root on non-admin host - investigate</description>
  <group>privilege_escalation</group>
  <mitre>
    <id>T1548.003</id>
  </mitre>
</rule>
```

**Example: Detect a new listening port**

```xml
<rule id="100020" level="9">
  <if_sid>533</if_sid>
  <match>listening</match>
  <regex>0.0.0.0</regex>
  <description>New process listening on all interfaces</description>
  <group>network,anomaly</group>
  <mitre>
    <id>T1049</id>
  </mitre>
</rule>
```

After editing `local_rules.xml`, restart the manager:
```bash
systemctl restart wazuh-manager
```

Test your rule:
```bash
/var/ossec/bin/wazuh-logtest
# Then paste a sample log line and watch which rules fire
```

---

## MITRE ATT&CK Integration

Every rule you write should map to a MITRE ATT&CK technique. This is how enterprise security teams communicate about threats — not "we saw something weird" but "we observed T1078 Valid Accounts with T1053 Scheduled Task persistence."

The Wazuh dashboard has a MITRE ATT&CK matrix view. Over time, as your rules accumulate, you'll see which parts of the matrix you have coverage for and which you don't. This gap analysis is something security engineers do professionally.

**Key techniques to build coverage for in a home environment:**

| Technique | ID | What to Detect |
|---|---|---|
| Valid Accounts | T1078 | Logins from unexpected IPs |
| Brute Force | T1110 | Multiple failed auth attempts |
| Scheduled Task | T1053 | New cron jobs, systemd timers |
| Command and Scripting | T1059 | Shells spawned from unexpected parents |
| Data to Cloud Storage | T1567 | Large outbound transfers |
| Modify Auth Process | T1556 | Changes to PAM config, sudoers |

---

## Building Dashboards

OpenSearch Dashboards is your primary interface for investigation. Build dashboards that answer the questions you ask most often.

**Navigate to Dashboards → Create Dashboard**

Useful visualizations to build:

1. **Authentication Overview**
   - Metric: total logins in last 24h
   - Split by: user, source IP
   - Filter: `rule.groups: authentication`

2. **Top Alerting Endpoints**
   - Bar chart: alert count by `agent.name`
   - Time: last 7 days
   - Lets you spot which machine is noisiest

3. **Alert Severity Timeline**
   - Line chart over time, split by `rule.level`
   - Shows spikes in alert activity

4. **FIM Changes**
   - Table: filename, agent, change type, timestamp
   - Filter: `rule.groups: syscheck`

5. **Geographic Authentication Map**
   - Map: `data.srcip` using geo enrichment
   - Any login from an unexpected country is immediately visible

---

## Log Retention Policy

Real SIEMs have log retention policies — legal, compliance, and operational requirements define how long logs are kept. Practice making this decision intentionally.

In OpenSearch, set index lifecycle policies:

**Index Management → Policies → Create Policy**

```json
{
  "policy": {
    "description": "90-day retention for security events",
    "states": [
      {
        "name": "hot",
        "actions": [],
        "transitions": [
          {
            "state_name": "delete",
            "conditions": { "min_index_age": "90d" }
          }
        ]
      },
      {
        "name": "delete",
        "actions": [{ "delete": {} }]
      }
    ]
  }
}
```

The decisions you make here — and why — are what an interviewer wants to hear. "I set 90-day retention because that covers the typical attacker dwell time window while staying within my storage budget" is a real answer.

---

## Alert Notifications

Wire up alerts to go somewhere actionable. Wazuh supports multiple notification channels.

**Email alerts** (edit `/var/ossec/etc/ossec.conf` on manager):

```xml
<global>
  <email_notification>yes</email_notification>
  <smtp_server>smtp.gmail.com</smtp_server>
  <email_from>wazuh@yourdomain.com</email_from>
  <email_to>you@yourdomain.com</email_to>
  <email_maxperhour>12</email_maxperhour>
</global>

<alerts>
  <email_alert_level>10</email_alert_level>  <!-- Only level 10+ sends email -->
</alerts>
```

**Slack webhook** (better for real-time monitoring):
Use Wazuh's integration module with a Slack incoming webhook URL.

```xml
<integration>
  <name>slack</name>
  <hook_url>https://hooks.slack.com/services/YOUR/WEBHOOK/URL</hook_url>
  <alert_level>10</alert_level>
  <rule_id>100001,100010,100020</rule_id>
</integration>
```

---

## Your First SOC Workflow

Once you have alerts flowing, establish a real triage process:

```
1. ALERT fires
2. Open the alert. Note: rule, level, agent, timestamp.
3. Determine: False Positive or True Positive?
4. If FP: tune the rule or add an exception. Document why.
5. If TP: what's the affected asset? What happened before/after?
6. Open a ticket in TheHive (Layer 9). Document your findings.
7. Remediate. Close the ticket with a post-mortem note.
```

Even if you're the only person doing this, the discipline of working alerts like a professional is exactly what sets homelab experience apart.

---

## Interview Talking Points

- "I've written custom Wazuh detection rules mapped to MITRE ATT&CK techniques, including detections for privilege escalation, off-hours logins, and unexpected listening ports."
- "I built dashboards in OpenSearch to visualize authentication patterns, FIM changes, and alert trends over time."
- "I have a triage workflow for alerts: assess, classify FP/TP, document, remediate, and close. I track everything in TheHive."

---

## Next Step

→ [Layer 6: Network Monitoring & IDS](06-network-monitoring.md)
