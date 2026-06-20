#!/bin/bash
# vault-init-setup.sh
# Initializes Vault and sets up base structure for the homelab
# Run ONCE after Vault is first installed.
# Saves unseal keys and root token to ~/vault-keys.txt — SECURE THIS FILE.

set -euo pipefail

export VAULT_ADDR="${VAULT_ADDR:-https://192.168.99.50:8200}"
export VAULT_SKIP_VERIFY=true

echo "[*] Initializing Vault at ${VAULT_ADDR}"
echo "[!] This will generate unseal keys and a root token."
echo "[!] Store the output of this script in a secure location."
echo ""
read -rp "Continue? [y/N] " confirm
[[ "${confirm}" =~ ^[Yy]$ ]] || exit 1

# Initialize with 3 key shares, threshold of 2
vault operator init -key-shares=3 -key-threshold=2 | tee ~/vault-keys.txt

echo ""
echo "[*] Vault initialized. Keys saved to ~/vault-keys.txt"
echo "[!] SECURE THIS FILE. It contains your unseal keys and root token."
echo ""
echo "[*] To unseal Vault, run:"
echo "    vault operator unseal  # Run twice with two different keys"
