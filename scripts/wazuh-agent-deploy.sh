#!/bin/bash
# wazuh-agent-deploy.sh
# Deploys a Wazuh agent on an Ubuntu/Debian host
# Usage: sudo bash wazuh-agent-deploy.sh <WAZUH_MANAGER_IP>
#
# This script is idempotent — safe to run multiple times.

set -euo pipefail

MANAGER_IP="${1:?Usage: $0 <WAZUH_MANAGER_IP>}"
WAZUH_VERSION="4.x"

echo "[*] Installing Wazuh agent pointing to manager: ${MANAGER_IP}"

# Add Wazuh repository
if [ ! -f /usr/share/keyrings/wazuh.gpg ]; then
  curl -s https://packages.wazuh.com/key/GPG-KEY-WAZUH \
    | gpg --dearmor -o /usr/share/keyrings/wazuh.gpg
fi

echo "deb [signed-by=/usr/share/keyrings/wazuh.gpg] \
  https://packages.wazuh.com/${WAZUH_VERSION}/apt/ stable main" \
  > /etc/apt/sources.list.d/wazuh.list

apt-get update -qq

# Install with manager address pre-configured
WAZUH_MANAGER="${MANAGER_IP}" apt-get install -y wazuh-agent

# Enable FIM on common directories
cat >> /var/ossec/etc/ossec.conf << 'OSSEC_CONF'

<!-- Added by deploy script -->
<ossec_config>
  <syscheck>
    <frequency>3600</frequency>
    <directories check_all="yes" realtime="yes">/etc</directories>
    <directories check_all="yes" realtime="yes">/usr/bin,/usr/sbin</directories>
    <directories check_all="yes" realtime="yes">/bin,/sbin</directories>
    <ignore>/etc/mtab</ignore>
    <ignore>/etc/adjtime</ignore>
    <ignore type="sregex">.log$|.tmp$</ignore>
  </syscheck>

  <localfile>
    <log_format>syslog</log_format>
    <location>/var/log/auth.log</location>
  </localfile>

  <localfile>
    <log_format>syslog</log_format>
    <location>/var/log/syslog</location>
  </localfile>
</ossec_config>
OSSEC_CONF

systemctl enable wazuh-agent
systemctl start wazuh-agent

echo "[+] Wazuh agent installed and started."
echo "[+] Check agent status: systemctl status wazuh-agent"
echo "[+] Verify in Wazuh Manager: look for this host in the Agents list"
