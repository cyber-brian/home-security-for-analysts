# Layer 10: Putting It All Together

## You've Built Something Real

If you've worked through this guide, you now have:

| Layer | Control | Status |
|---|---|---|
| Network segmentation | OPNsense + VLANs | ✓ |
| DNS filtering + privacy | Pi-hole + Unbound | ✓ |
| Centralized identity | Authentik SSO + MFA | ✓ |
| Endpoint detection | Wazuh agents on all hosts | ✓ |
| Log management & SIEM | Wazuh Manager + OpenSearch | ✓ |
| Network IDS | Suricata + Zeek | ✓ |
| Vulnerability management | Greenbone (weekly scans) | ✓ |
| Secrets management | HashiCorp Vault | ✓ |
| Incident response | TheHive + Cortex + runbooks | ✓ |

This is a security program. A small one, over a modest environment — but structurally identical to what you'd find in a mid-size enterprise.

---

## The Full Architecture

```
                            ┌─────────────────────────────────────────────────────┐
                            │                 MGMT VLAN (192.168.99.0/24)          │
                            │                                                       │
 [INTERNET]                 │  ┌──────────┐  ┌──────────┐  ┌───────────┐          │
     │                      │  │  Wazuh   │  │ Authentik│  │ Greenbone │          │
  [WAN]                     │  │  .99.20  │  │  .99.30  │  │  .99.40  │          │
     │                      │  └────┬─────┘  └────┬─────┘  └───────────┘          │
[OPNsense]──────────────────┤       │ alerts       │ SSO                          │
  Firewall                  │  ┌────┴─────┐  ┌────┴─────┐  ┌───────────┐          │
  Suricata IDS              │  │  TheHive │  │ Pi-hole  │  │   Vault   │          │
  NAT/VLAN routing          │  │  .99.60  │  │  .99.10  │  │  .99.50  │          │
     │                      │  └──────────┘  └──────────┘  └───────────┘          │
     ├── LAN VLAN ──────────┘                                                      │
     │   (192.168.10.0/24)                                                         │
     │   Laptops, phones,                                                          │
     │   trusted devices                                                           │
     │   [Wazuh agent on each]                                                     │
     │                                                                             │
     └── IOT VLAN ──────────────────────────────────────────────────────────────  │
         (192.168.20.0/24)                                                         │
         Smart TVs, cameras,                                                       │
         printers                                                                  │
         [No agents, monitored by Suricata]                                        │
```

---

## Your Daily/Weekly Security Routine

A security program only works if it's practiced regularly. Build this into your week:

### Daily (5–10 minutes)
- Check Wazuh Security Events — anything Level 10+ that wasn't auto-closed?
- Scan Authentik event log — any unexpected logins?
- Glance at Pi-hole query log — anything unusual?

### Weekly (30–60 minutes)
- Review and close open TheHive cases
- Check Wazuh vulnerability dashboard — new CVEs on your hosts?
- Review new Greenbone scan results
- Check Zeek conn.log for anomalies (large transfers, unusual destinations)
- Update container images: `docker compose pull && docker compose up -d`

### Monthly
- Run a full authenticated Greenbone scan
- Review and update firewall rules — is anything open that shouldn't be?
- Check Authentik for inactive accounts and revoke them
- Rotate any static credentials still not in Vault
- Review your Wazuh rules — are there false positives to tune? Coverage gaps to fill?

---

## Exercises to Build Real Skills

These are exercises you can do in your own environment to build demonstrable experience:

### Exercise 1: Threat Hunt for Persistence
Search your Wazuh logs for indicators of common persistence mechanisms:
- New cron jobs or systemd services created in the last 30 days
- Changes to `~/.bashrc`, `~/.profile`, `/etc/profile.d/`
- New SUID/SGID binaries

```bash
# In OpenSearch Dashboards, search:
rule.groups: syscheck AND data.path: ("/etc/cron*" OR "/.bashrc" OR "/.profile")
```

Document what you find and why each finding is or isn't suspicious.

### Exercise 2: Test Your Detections
Run benign versions of attacker techniques against your own machines and verify they alert:

```bash
# Test brute force detection (will trigger Wazuh rule 5763):
for i in $(seq 1 10); do ssh wronguser@192.168.10.X 2>/dev/null; done

# Test FIM detection:
echo "test" >> /etc/hosts
# Should alert in Wazuh within the FIM scan interval

# Test Suricata rule (benign EICAR test):
curl -O http://www.eicar.org/download/eicar.com.txt
```

Check that each generates an alert. If it doesn't, investigate why and fix the gap.

### Exercise 3: Simulate a Compromised IoT Device
From a VM on your IOT VLAN, attempt to:
1. Reach the MGMT VLAN (should be blocked by firewall rules)
2. Do a DNS lookup for a known-bad domain from your blocklist
3. Make an outbound connection on a non-standard port

Verify each attempt generates the expected alert or block. Triage those alerts in TheHive.

### Exercise 4: Secret Rotation
Change a password that's currently used in a running service:
1. Generate a new password in Vault
2. Update the service configuration to use the new secret
3. Verify the service still works
4. Check Vault's audit log to confirm the access pattern

This is exactly how on-call security engineers handle credential rotation during incidents.

---

## Mapping to Security Job Functions

| What You Built | Job Title | Interview Topic |
|---|---|---|
| SIEM rules, alert triage | SOC Analyst (L1/L2) | "Walk me through your alert triage process" |
| Firewall rules, VLANs | Network Security Engineer | "How do you approach network segmentation?" |
| IAM, MFA policies | Identity Engineer | "How do you enforce least privilege?" |
| Vulnerability scanning, remediation tracking | Vulnerability Management Analyst | "How do you prioritize your vulnerability backlog?" |
| Incident response workflow | Incident Responder | "Walk me through a recent incident you handled" |
| Secrets management, policy writing | Security Engineer | "How do you handle credential management?" |
| Detection rule writing | Detection Engineer | "How do you map detections to MITRE ATT&CK?" |

You're not pigeonholed into one of these — this lab gives you foundation for all of them.

---

## Presenting This Work

### On Your Resume

Don't just say "homelab." Be specific:

> **Home Security Lab** | Ongoing
> - Designed and implemented a segmented home network (OPNsense, VLANs) with IOT isolation and forced DNS through Pi-hole for network-wide filtering
> - Deployed Wazuh SIEM across all devices; wrote custom detection rules mapped to MITRE ATT&CK, maintained <5% false positive rate after tuning
> - Managed vulnerability program using Greenbone; tracked findings in risk register and verified remediation with authenticated follow-up scans
> - Implemented HashiCorp Vault for secrets management; eliminated hardcoded credentials across all services using AppRole authentication

### In an Interview

When asked "do you have any hands-on experience?", the answer is yes — and you can be specific:

- "The most interesting alert I've investigated was..." (tell a real story)
- "I tuned a detection rule because I noticed..." (show your thought process)
- "The hardest part of the vulnerability management piece was prioritizing..." (show judgment)
- "I made a mistake when I..." (shows self-awareness and learning)

The story of building this, breaking things, and fixing them is more valuable than a clean theoretical answer.

---

## Where to Go Next

This guide covers the foundations. Once it's running:

- **Threat intelligence:** Deploy [MISP](https://www.misp-project.org/) and feed IOCs into your Wazuh rules
- **Cloud security:** Mirror these controls in AWS Free Tier (CloudTrail → Wazuh, Security Hub)
- **Container security:** Add [Trivy](https://trivy.dev/) to scan your Docker images for CVEs
- **Red team practice:** Run [Atomic Red Team](https://github.com/redcanaryco/atomic-red-team) tests against your environment and improve detection coverage
- **Compliance mapping:** Map your controls to CIS Benchmarks or NIST CSF to practice GRC documentation

---

## A Final Note

Security is not a certification. It is not a score on a practice exam. It is the accumulated judgment of someone who has configured things, broken things, investigated things, and fixed things — preferably in a real environment with real consequences.

Your home network is real. The alerts are real. The vulnerabilities are real.

Start closest to yourself. Then go protect everything else.

---

*Contributions welcome. See [CONTRIBUTING.md](../CONTRIBUTING.md).*
