# Network Architecture Diagrams

## Full Lab Architecture

```
                        [INTERNET]
                             │
                         ┌───┴───┐
                         │  ISP  │
                         │Modem  │
                         └───┬───┘
                             │ WAN
                    ┌────────┴─────────┐
                    │    OPNsense       │
                    │  192.168.x.1 GW  │
                    │  Suricata IDS     │
                    │  VLAN Routing     │
                    └──┬──────┬─────┬──┘
                       │      │     │
          ┌────────────┘      │     └─────────────────┐
          │                   │                        │
    VLAN 10 LAN         VLAN 99 MGMT             VLAN 20 IOT
  192.168.10.0/24      192.168.99.0/24          192.168.20.0/24
          │                   │                        │
  ┌───────┴──────┐    ┌────────┴──────────────┐  ┌────┴──────┐
  │  Your Devices│    │   Security Stack       │  │IOT Devices│
  │              │    │                        │  │           │
  │ - Laptop     │    │ .10  Pi-hole           │  │ Smart TV  │
  │ - Phone      │    │ .20  Wazuh Manager     │  │ Printer   │
  │ - Desktop    │    │ .30  Authentik         │  │ Bulbs     │
  │              │    │ .40  Greenbone         │  │ Cameras   │
  │ Wazuh agents │    │ .50  Vault             │  │           │
  │ on each      │    │ .60  TheHive+Cortex    │  │ No agents │
  └──────────────┘    │ .70  Zeek sensor       │  │ Monitored │
                      └────────────────────────┘  │ by IDS    │
                                                   └───────────┘
```

## Traffic Flow: Normal Browsing

```
[Laptop] → Pi-hole (DNS) → Unbound → Root servers → NXDOMAIN (if blocked) OR
[Laptop] → Pi-hole (DNS) → Unbound → Root servers → Answer
[Laptop] → OPNsense → Internet
```

## Traffic Flow: Alert Lifecycle

```
[Endpoint event]
      │
[Wazuh Agent]
      │ encrypted / port 1514
[Wazuh Manager] ──decodes──► [Rules engine]
      │                            │
      │                       Rule match?
      │                            │
      │                    ┌───────┴───────┐
      │                   Yes              No
      │                    │               │
      │              Alert created    Event stored
      │                    │           (no alert)
      │                    │
      ├──► [OpenSearch] (indexed, searchable)
      │
      └──► [TheHive] (if level ≥ 10 → auto-case)
                │
           [Analyst triages]
                │
        ┌───────┴───────┐
       FP               TP
        │                │
   Tune rule         Contain →
   Document          Eradicate →
                     Recover →
                     Post-mortem
```

## Authentication Flow (Authentik SSO)

```
[User browser]
      │
      └──► Service (e.g., Wazuh Dashboard)
                    │
               Redirect to Authentik
                    │
              ┌─────┴─────┐
         New session    Existing session
              │               │
         Username +      Check TTL
         Password             │
              │          Valid? → Allow
         MFA required
              │
         TOTP / WebAuthn
              │
         Policy check
              │
       ┌──────┴──────┐
      Pass           Deny
       │              │
   Issue token    403 response
       │          Log denial
   Redirect to    in event log
   original app
```
