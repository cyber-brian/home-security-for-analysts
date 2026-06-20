# Layer 3: Identity & Access Management with Authentik

## Why IAM Is a Security Fundamental

Identity is the new perimeter. In a world where networks are not trusted by default (Zero Trust), the question "who are you and can you prove it?" is the primary security control. Every enterprise uses an identity provider (IdP) — Okta, Azure AD, Ping — and so will you.

**Authentik** is a free, self-hosted identity provider that supports:
- Single Sign-On (SSO) via OAuth2, OIDC, SAML
- Multi-Factor Authentication (TOTP, WebAuthn/passkeys)
- LDAP for legacy application support
- Automated user lifecycle (provisioning/deprovisioning)
- Fine-grained access policies

After this layer, you will not have individual passwords for each service. You will log in with one identity, prove it with MFA, and have access governed by policy.

---

## Installing Authentik

Create `/opt/authentik/docker-compose.yml`. First generate required secrets:

```bash
mkdir -p /opt/authentik && cd /opt/authentik

# Generate a secure secret key
echo "PG_PASS=$(openssl rand -base64 36 | tr -d '\n')" >> .env
echo "AUTHENTIK_SECRET_KEY=$(openssl rand -base64 60 | tr -d '\n')" >> .env
echo "AUTHENTIK_ERROR_REPORTING__ENABLED=false" >> .env
```

Then create `docker-compose.yml`:

```yaml
services:
  postgresql:
    image: docker.io/library/postgres:16-alpine
    restart: unless-stopped
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -d $${POSTGRES_DB} -U $${POSTGRES_USER}"]
      start_period: 20s
      interval: 30s
      timeout: 5s
    volumes:
      - database:/var/lib/postgresql/data
    environment:
      POSTGRES_PASSWORD: ${PG_PASS}
      POSTGRES_USER: authentik
      POSTGRES_DB: authentik

  redis:
    image: docker.io/library/redis:alpine
    restart: unless-stopped
    healthcheck:
      test: ["CMD-SHELL", "redis-cli ping | grep PONG"]

  server:
    image: ghcr.io/goauthentik/server:latest
    restart: unless-stopped
    command: server
    environment:
      AUTHENTIK_REDIS__HOST: redis
      AUTHENTIK_POSTGRESQL__HOST: postgresql
      AUTHENTIK_POSTGRESQL__USER: authentik
      AUTHENTIK_POSTGRESQL__NAME: authentik
      AUTHENTIK_POSTGRESQL__PASSWORD: ${PG_PASS}
      AUTHENTIK_SECRET_KEY: ${AUTHENTIK_SECRET_KEY}
    ports:
      - "9000:9000"
      - "9443:9443"
    depends_on:
      - postgresql
      - redis

  worker:
    image: ghcr.io/goauthentik/server:latest
    restart: unless-stopped
    command: worker
    environment:
      AUTHENTIK_REDIS__HOST: redis
      AUTHENTIK_POSTGRESQL__HOST: postgresql
      AUTHENTIK_POSTGRESQL__USER: authentik
      AUTHENTIK_POSTGRESQL__NAME: authentik
      AUTHENTIK_POSTGRESQL__PASSWORD: ${PG_PASS}
      AUTHENTIK_SECRET_KEY: ${AUTHENTIK_SECRET_KEY}
    depends_on:
      - postgresql
      - redis

volumes:
  database:
```

```bash
docker compose up -d
```

Access the setup wizard at `https://192.168.99.30:9443/if/flow/initial-setup/`.

---

## Core Concepts You're Practicing

Before configuring, understand the model:

| Concept | What It Means | Enterprise Parallel |
|---|---|---|
| **Provider** | How an app authenticates (OIDC, SAML) | Okta app integrations |
| **Application** | The service being protected | Any app in your SSO portal |
| **Flow** | The steps a user goes through to authenticate | Login policies |
| **Policy** | Rules that control access | Okta group rules, Conditional Access |
| **Stage** | A single step in a flow (MFA, password, consent) | Individual auth factors |

---

## Enforcing MFA for Everything

This is non-negotiable. Every account should require MFA.

1. **Directory → Users** → create your admin account (not the default `akadmin`)
2. **Flows and Stages → Stages** → find the `default-authentication-mfa-validation` stage
3. Edit it: set **Not configured action** to "Force the user to configure an authenticator"
4. **Directory → Users → [your user] → Authenticators** → enroll TOTP (use Aegis on Android or Raivo on iOS — not Google Authenticator)

For WebAuthn (hardware key or passkey):
- **Flows and Stages → Stages → Create → Authenticator WebAuthn Setup Stage**
- Add it after the TOTP stage in your default authentication flow

---

## Integrating Your First Application: Proxmox

Protecting Proxmox with SSO means even if someone reaches the Proxmox UI, they need a valid Authentik session with MFA.

**In Authentik:**
1. **Applications → Providers → Create** → choose **OAuth2/OpenID Provider**
2. Name: `Proxmox`, Client type: `Confidential`
3. Copy the Client ID and Client Secret
4. Redirect URIs: `https://192.168.99.2:8006`

**In Proxmox:**
1. **Datacenter → Permissions → Realms → Add → OpenID Connect Server**
2. Issuer URL: `https://authentik.lab.home/application/o/proxmox/`
3. Client ID / Secret: from above
4. Username claim: `email`

Now Proxmox login has an "OpenID Connect" option that routes through Authentik and your MFA.

---

## Access Policies: Who Can Reach What

This is where it gets genuinely interesting. Authentik's policy engine lets you make statements like:

- "Only users in the `admins` group can access Proxmox"
- "Access to Wazuh requires MFA completed in the last 12 hours"
- "The `readonly` group can see dashboards but not change configurations"

**Create a group-based policy:**
1. **Customisation → Policies → Create → Expression Policy**
2. Name: `require-admin-group`
3. Expression:
```python
return ak_is_group_member(request.user, name="admins")
```
4. Bind this policy to the Proxmox application under **Applications → [Proxmox] → Policy Bindings**

Now a user not in the `admins` group gets denied at the identity layer — before they ever reach Proxmox.

---

## Other Applications to Integrate

| Application | Protocol | Notes |
|---|---|---|
| Wazuh Dashboard | SAML | Built-in SSO support |
| Grafana | OIDC | Native Authentik integration |
| Portainer | OAuth2 | For managing Docker |
| TheHive | OIDC | Incident response platform |
| Pi-hole | Not SSO-capable | Use a strong unique password + VPN access |

Work through integrating each one. The process — create provider, configure application, set redirect URIs, bind policies — is the same every time. That repetition is intentional. It's the same workflow you'll use with Okta or Azure AD on day one of a real job.

---

## Audit Logs: Your New Best Friend

Every authentication event in Authentik is logged. **Events → Log** shows:

- Successful logins (who, when, from what IP)
- Failed logins (wrong password, failed MFA)
- Policy denials
- User creation/deletion
- Configuration changes

Check these regularly. Set up log forwarding to Wazuh later (Layer 5). An unexpected successful login from an unusual source IP is an incident. A series of failed logins followed by a success is a potential credential stuffing attack. You will see both of these happen in real life on your own environment.

---

## Interview Talking Points

- "I run Authentik as an SSO identity provider for all my home lab services. Every application is behind OIDC or SAML, and MFA is enforced by policy."
- "I use Authentik's expression policies to implement role-based access — my admin group can reach management interfaces, but a read-only group only has dashboard access."
- "I review Authentik's event log as part of my regular security review. I've caught my own misconfigurations this way — a policy that was supposed to deny access was set to warn instead of deny."

---

## Next Step

→ [Layer 4: Endpoint Security](04-endpoint-security.md)
