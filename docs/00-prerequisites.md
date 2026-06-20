# Layer 0: Prerequisites & Mindset

## Before You Touch a Tool

This guide assumes you want to build security skills that transfer to real work — not just pass a test or collect CTF points. That means treating your home setup like a small, real environment.

That means:
- Document what you build (this is essential — see the lab journal section)
- Understand why a control exists, not just how to install it
- Treat alerts as real until you confirm they're safe
- Keep a changelog of what you changed and when

The habit of documenting your work will set you apart. Most junior candidates can't explain what a SIEM does beyond "it collects logs". You'll be able to explain what your SIEM detected last week.

---

## Skills You Should Have First

This guide is not a beginner's course on Linux or networking. Be comfortable with:

- Linux CLI — navigating the filesystem, editing files, reading logs with `tail -f`, `grep`, and `journalctl`
- Basic networking — IP addressing, subnets, DNS, DHCP, and default gateways
- Docker basics — pulling images, `docker compose up -d`, and reading a `docker-compose.yml`

If any of those feel shaky, spend a week brushing up:
- Linux fundamentals → [OverTheWire: Bandit](https://overthewire.org/wargames/bandit/)
- Networking → [Professor Messer's Network+ (free)](https://www.professormesser.com/network-plus/n10-008/n10-008-video/n10-008-training-course/)
- Docker → [Play with Docker](https://labs.play-with-docker.com/)

---

## The Right Mental Model

Think of your home network as a small enterprise with three zones:

```
         [INTERNET]
              |
           [WAN]
              |
         [FIREWALL]  <- Your security posture starts here
              |
    ┌─────────┴─────────────┐
    │                       │
[LAN - Trusted]       [IOT - Untrusted]
Laptops, phones,      Smart TVs, bulbs,
servers you manage    printers, cameras
```

Treat devices in the IOT zone as potentially hostile — because many of them are. Devices in the LAN should have logging enabled and be monitored the way you'd monitor servers at work.

---

## Virtualization: Proxmox VE

Almost everything in this guide runs as a VM or a container. We'll use [Proxmox VE](https://proxmox.com) as the free hypervisor.

Recommended install steps:
1. Download the ISO from https://proxmox.com/en/downloads
2. Flash it to a USB with Balena Etcher (https://etcher.balena.io/)
3. Boot your machine and follow the installer; set a static IP
4. Open the web UI at `https://YOUR_IP:8006`

> Proxmox shows a "No valid subscription" warning on login. This is cosmetic — the core features are free. To dismiss it permanently, run:
> ```bash
> sed -i.bak "s/Ext.Msg.show(\({[^}]*title: gettext('No valid sub/void(\1/g" \
>   /usr/share/javascript/proxmox-widget-toolkit/proxmoxlib.js
> systemctl restart pveproxy
> ```

Recommended VM layout:

| VM | vCPUs | RAM | Disk | Purpose |
|---|---|---|---|---|
| opnsense | 2 | 2 GB | 16 GB | Firewall / Router |
| pihole | 1 | 512 MB | 8 GB | DNS security |
| authentik | 2 | 2 GB | 20 GB | IAM / SSO / MFA |
| wazuh | 4 | 8 GB | 100 GB | SIEM + EDR manager |
| greenbone | 2 | 4 GB | 40 GB | Vulnerability scanner |
| thehive | 2 | 4 GB | 40 GB | Incident response |

A 16 GB host can run the core stack (OPNsense, Pi-hole, Wazuh) comfortably. Add Greenbone and TheHive as you move forward.

---

## Your Most Important Habit: The Lab Journal

Start a private repo called `homelab-journal` or an Obsidian vault now. Every time you:

- Install or configure something
- Change a firewall rule
- Triage an alert
- Break something and fix it

Write a short entry. Date it. Include what you did and why.

This journal becomes your portfolio. Instead of saying "I set up a SIEM at home," you can say something like: "I tuned 14 false-positive rules in Wazuh after two weeks of data, including one that fired on my cron jobs."

The person who can give specific examples gets the callback.

---

## Next Step

→ [Layer 1: Network Foundation](01-network-foundation.md)
