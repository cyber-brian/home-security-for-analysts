# 🔐 Start Closest to Yourself: A Production Cybersecurity Lab at Home

> "The best place to learn to protect an environment is the one you already have."

Most home lab guides tell you to spin up VMs, run intentionally vulnerable machines, and practice attacking them. That's useful, but it misses what most professionals do day to day.

**This guide takes a different approach.**

Start by protecting your own network. Build useful detection, respond to real alerts, and manage real identities. Do it with free tools and the devices you already own.

When you walk into an interview and say "I run Wazuh on my home network, I forward logs to a SIEM, and last month I triaged an alert that turned out to be a neighbor probing my router" you will stand out. Real experience with real telemetry matters.

---

## 🧭 The Philosophy

Every security program, big or small, is built on the same practical foundations:

| Domain | Enterprise Tool | Your Free Equivalent |
|---|---|---|
| Firewall / Network Segmentation | Palo Alto, Fortinet | OPNsense |
| SIEM & Log Management | Splunk, Sentinel | Wazuh + OpenSearch |
| Endpoint Detection & Response | CrowdStrike, SentinelOne | Wazuh Agent |
| Vulnerability Management | Tenable, Qualys | Greenbone (OpenVAS) |
| Identity & Access Management | Okta, Azure AD | Authentik |
| Secrets Management | HashiCorp Vault Enterprise | HashiCorp Vault OSS |
| Network Monitoring / IDS | Darktrace, ExtraHop | Suricata + Zeek |
| DNS Security | Cisco Umbrella | Pi-hole + Unbound |
| Incident Response | ServiceNow, TheHive Enterprise | TheHive Community |
| Asset Inventory | ServiceNow CMDB | Snipe-IT |

The tools change, but the work stays the same. If you can solve these problems at home, you can explain and demonstrate those skills in a professional setting.

---

## 🗺️ The Lab Roadmap

This is not a checklist. Move through each layer in order; each one builds on the previous.

```
Layer 0: Prerequisites & Mindset
Layer 1: Network Foundation (OPNsense)
Layer 2: DNS Security (Pi-hole + Unbound)
Layer 3: Identity & Access Management (Authentik)
Layer 4: Endpoint Security (Wazuh Agents)
Layer 5: Centralized Logging & SIEM (Wazuh Manager + OpenSearch)
Layer 6: Network Monitoring & IDS (Suricata / Zeek)
Layer 7: Vulnerability Management (Greenbone)
Layer 8: Secrets Management (Vault)
Layer 9: Incident Response Workflow (TheHive)
Layer 10: Putting It All Together
```

---

## 📁 Repository Structure

```
docs/
  00-prerequisites.md         # What you need before you start
  01-network-foundation.md    # OPNsense firewall + VLANs
  02-dns-security.md          # Pi-hole + Unbound recursive DNS
  03-identity-access.md       # Authentik SSO + MFA
  04-endpoint-security.md     # Wazuh agents on every device
  05-logging-siem.md          # Wazuh Manager + OpenSearch dashboard
  06-network-monitoring.md    # Suricata IDS + Zeek
  07-vulnerability-mgmt.md    # Greenbone / OpenVAS scanning
  08-secrets-management.md    # HashiCorp Vault
  09-incident-response.md     # TheHive + alert workflow
  10-putting-it-together.md   # Full environment walkthrough

scripts/                      # Setup helper scripts
configs/                      # Example config files
diagrams/                     # Network & architecture diagrams
```

---

## 💻 Minimum Hardware

You don't need a rack. Here's a realistic minimum setup:

| Option | Cost | What to Run |
|---|---|---|
| Old desktop or laptop | Free (you probably have one) | Proxmox or bare Ubuntu, run services as VMs or containers |
| Raspberry Pi 4 (4GB) | ~$55 | Pi-hole, Unbound, lightweight Wazuh agent |
| Spare router | Free or ~$40 used | Flash with OPNsense (x86) or use as a managed switch |

**Ideal setup:** A small mini PC (Beelink, Minisforum, etc.) with 16GB RAM running Proxmox. You can often find one used for $150-200 on eBay and it can run the full stack.

---

## 🏆 What This Builds Toward

By completing this lab you'll gain hands-on experience with:

- Firewall policy design and network segmentation using VLANs
- SIEM alert triage with events from your own network
- EDR deployment and agent management
- Vulnerability scanning and tracking remediation
- Identity federation with SSO and MFA
- Secrets rotation and Vault policy work
- Incident response workflow from alert to closure

Each of these skills maps directly to roles in security operations, security engineering, or GRC.

---

## 🤝 Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md). Contributions are welcome, especially for tool updates, config improvements, and extra platform coverage.

---

## ⚖️ License

MIT. Use, adapt, and share.
