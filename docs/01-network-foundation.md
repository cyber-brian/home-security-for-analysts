# Layer 1: Network Foundation (OPNsense)

This layer walks through setting up a solid network foundation using OPNsense. We'll cover firewall rules, VLANs, and how to structure your network so you can separate trusted devices from IoT and guest devices.

Why this matters

A clear network layout and simple firewall policies make troubleshooting and detection much easier. If you segment devices by role, you can limit blast radius when something goes wrong and get more useful logs.

Quick goals

- Install OPNsense as a virtual appliance or on x86 hardware
- Create VLANs for at least LAN, IOT, and Management
- Implement basic firewall rules that allow expected traffic and log unexpected traffic

Installing OPNsense

Download the ISO from https://opnsense.org and install it as a VM in Proxmox or on bare metal. Assign the WAN and LAN interfaces and set a static IP for management.

Basic VLAN plan

- VLAN 10 — LAN (trusted devices)
- VLAN 20 — IOT (smart devices)
- VLAN 30 — Management (servers and admin workstations)

Firewall rule basics

Start with a default deny posture: allow only what you need. Log denied traffic so you can see attempts from unexpected devices.

Example rules to get started:

- Allow LAN to access the internet on common ports (HTTP, HTTPS, DNS)
- Block IOT from initiating connections to LAN devices
- Allow the Management VLAN to reach the SIEM and update servers

Logging and monitoring

Enable logging for rule matches and use remote syslog to forward logs to your SIEM (Wazuh/OpenSearch). Make sure your firewall's clock is correct so logs line up with other telemetry.

NAT and port forwarding

Only expose services to the internet when you must. Prefer a reverse proxy or VPN for remote access rather than opening ports directly.

Testing and validation

- From a device in IOT, try to access a LAN host — it should be blocked
- From a management workstation, confirm you can reach your VMs and the SIEM

Interview talking points

- Explain why network segmentation reduces risk
- Describe a simple, practical firewall rule you implemented
- Explain how firewall logs helped you investigate an alert
