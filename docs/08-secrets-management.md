# Layer 8: Secrets Management with HashiCorp Vault

## The Problem With Passwords in Config Files

Look at your `docker-compose.yml` files from earlier in this guide. How many of them have passwords in plaintext? How many scripts have API keys hardcoded? In enterprise environments, this is a critical security control gap — and it's one of the most common findings in security assessments.

HashiCorp Vault solves this. It is a secrets management platform that:
- Stores secrets encrypted at rest
- Controls who can access which secrets with fine-grained policies
- Provides dynamic secrets (generates credentials on demand, revokes them automatically)
- Logs every access to every secret
- Enforces TTLs so secrets rotate automatically

The open-source version is free and full-featured. It's the same codebase that enterprises pay for.

---

## Installing Vault

```bash
wget -O - https://apt.releases.hashicorp.com/gpg | gpg --dearmor \
  -o /usr/share/keyrings/hashicorp-archive-keyring.gpg

echo "deb [arch=$(dpkg --print-architecture) signed-by=/usr/share/keyrings/hashicorp-archive-keyring.gpg] \
  https://apt.releases.hashicorp.com $(lsb_release -cs) main" \
  > /etc/apt/sources.list.d/hashicorp.list

apt update && apt install vault -y
```

Create `/etc/vault.d/vault.hcl`:

```hcl
ui = true

storage "file" {
  path = "/opt/vault/data"
}

listener "tcp" {
  address     = "0.0.0.0:8200"
  tls_cert_file = "/etc/vault.d/tls/vault.crt"
  tls_key_file  = "/etc/vault.d/tls/vault.key"
}

api_addr = "https://192.168.99.50:8200"
```

Generate a self-signed cert for TLS (Vault should always run over HTTPS):
```bash
mkdir -p /etc/vault.d/tls
openssl req -x509 -newkey rsa:4096 -keyout /etc/vault.d/tls/vault.key \
  -out /etc/vault.d/tls/vault.crt -days 365 -nodes \
  -subj "/CN=vault.lab.home" \
  -addext "subjectAltName=IP:192.168.99.50,DNS:vault.lab.home"

chown -R vault:vault /etc/vault.d/tls
systemctl enable vault --now
```

### Initialization and Unsealing

Vault starts in a sealed state — no data is accessible until it's unsealed with key shares.

```bash
export VAULT_ADDR='https://192.168.99.50:8200'
export VAULT_SKIP_VERIFY=true  # for self-signed cert

vault operator init -key-shares=3 -key-threshold=2
```

This outputs:
- 3 **unseal keys** — store each one separately (different password managers, offline)
- 1 **root token** — treat this like your root password

```bash
# Unseal Vault (need any 2 of the 3 keys)
vault operator unseal  # paste first key
vault operator unseal  # paste second key

# Log in with root token
vault login  # paste root token
```

> **Critical:** In a real environment, you'd distribute unseal keys to different people (Shamir's Secret Sharing). At home, store them in 3 separate password manager entries. The point is to practice the concept.

---

## Core Vault Concepts

| Concept | What It Is | Example |
|---|---|---|
| **Secret Engine** | A plugin that handles a type of secret | KV store, database, PKI |
| **Path** | Where a secret lives | `secret/data/homelab/wazuh` |
| **Policy** | Who can do what to which paths | "wazuh-app can read `secret/data/homelab/wazuh`" |
| **Auth Method** | How an identity proves itself to Vault | Token, AppRole, LDAP |
| **Lease** | How long a secret is valid | Dynamic DB creds expire in 1 hour |

---

## Storing and Retrieving Secrets

Enable the KV (key-value) secrets engine:
```bash
vault secrets enable -path=homelab kv-v2
```

Store your first secret:
```bash
vault kv put homelab/wazuh \
  admin_password="$(openssl rand -base64 32)" \
  api_key="$(openssl rand -hex 32)"
```

Read it back:
```bash
vault kv get homelab/wazuh
vault kv get -field=admin_password homelab/wazuh
```

Check who accessed this secret — Vault logs everything:
```bash
vault audit enable file file_path=/var/log/vault/audit.log
# All access to any secret will now be logged
```

---

## Writing Policies

Policies are HCL files that define what paths a token can access and what operations are allowed.

Create `/etc/vault.d/policies/wazuh-policy.hcl`:
```hcl
# Wazuh app: read-only access to its own secrets
path "homelab/data/wazuh" {
  capabilities = ["read"]
}

# Can renew its own token
path "auth/token/renew-self" {
  capabilities = ["update"]
}

# Cannot read other apps' secrets
path "homelab/data/*" {
  capabilities = ["deny"]
}
```

```bash
vault policy write wazuh-app /etc/vault.d/policies/wazuh-policy.hcl
```

Now create a token with only this policy:
```bash
vault token create -policy=wazuh-app -ttl=24h -renewable=true
```

This token can only read the Wazuh path. It cannot read Authentik secrets, Greenbone secrets, or anything else. This is least-privilege access applied to secrets management.

---

## AppRole Authentication: How Services Authenticate

Hard-coding a Vault token in a script is barely better than hard-coding the secret itself. AppRole is the proper way for applications to authenticate to Vault.

```bash
# Enable AppRole auth method
vault auth enable approle

# Create a role for the Wazuh app
vault write auth/approle/role/wazuh-app \
  token_policies="wazuh-app" \
  token_ttl=1h \
  token_max_ttl=4h \
  secret_id_ttl=24h

# Get the RoleID (not secret, can be embedded in config)
vault read auth/approle/role/wazuh-app/role-id

# Generate a SecretID (secret, generated fresh each time)
vault write -f auth/approle/role/wazuh-app/secret-id
```

An application authenticates with both values to get a short-lived token:
```bash
vault write auth/approle/login \
  role_id="<role-id>" \
  secret_id="<secret-id>"
```

The returned token expires in 1 hour. Even if it's stolen, the damage window is limited.

---

## Dynamic Database Credentials

This is the most powerful Vault feature. Instead of static passwords for your databases, Vault generates credentials on demand and revokes them after a TTL.

```bash
vault secrets enable database

vault write database/config/wazuh-db \
  plugin_name=mysql-database-plugin \
  connection_url="{{username}}:{{password}}@tcp(192.168.99.20:3306)/" \
  allowed_roles="wazuh-readonly" \
  username="vault-admin" \
  password="your-admin-password"

vault write database/roles/wazuh-readonly \
  db_name=wazuh-db \
  creation_statements="CREATE USER '{{name}}'@'%' IDENTIFIED BY '{{password}}'; GRANT SELECT ON wazuh.* TO '{{name}}'@'%';" \
  default_ttl="1h" \
  max_ttl="24h"
```

Now, instead of a static `wazuh_db_password`, each application request gets a unique credential that auto-expires:
```bash
vault read database/creds/wazuh-readonly
# Returns a unique username and password, valid for 1 hour
```

---

## Audit Logging: Every Secret Access Is Recorded

Vault's audit log records every request and response. This is critical — if a secret is leaked, you can determine when it was accessed and by which token.

```bash
tail -f /var/log/vault/audit.log | python3 -m json.tool
```

Forward this log to Wazuh for centralized SIEM correlation:
```xml
<!-- In Wazuh agent on the Vault host: -->
<localfile>
  <log_format>json</log_format>
  <location>/var/log/vault/audit.log</location>
</localfile>
```

---

## Interview Talking Points

- "I use HashiCorp Vault to manage all credentials in my lab. No plaintext passwords in config files — services authenticate via AppRole and receive short-lived tokens."
- "I've implemented dynamic database credentials so that each application connection uses a unique credential that expires automatically."
- "Vault's audit log feeds into my Wazuh SIEM, so I can alert on unexpected secret access attempts."
- "I practice the unsealing ceremony with split key shares — understanding key custody is important in any secrets management program."

---

## Next Step

→ [Layer 9: Incident Response](09-incident-response.md)
