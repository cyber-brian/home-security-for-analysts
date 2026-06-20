#!/bin/bash
# network-test.sh
# Validates VLAN segmentation is working correctly.
# Run from a host on the LAN VLAN after firewall rules are in place.
#
# Expected results:
#   LAN → MGMT:    PASS (ports 443, 8006, 9000, etc.)
#   LAN → IOT:     FAIL (blocked)
#   IOT → MGMT:    FAIL (blocked) — run from an IOT device to verify
#   IOT → Internet: PASS

set -euo pipefail

MGMT_HOST="${1:-192.168.99.10}"   # Pi-hole by default
IOT_GATEWAY="192.168.20.1"
INTERNET_HOST="1.1.1.1"

pass() { echo "  [PASS] $1"; }
fail() { echo "  [FAIL] $1"; }
info() { echo "  [INFO] $1"; }

echo ""
echo "=== Network Segmentation Test ==="
echo ""

echo "--- LAN → MGMT ---"
if ping -c 1 -W 2 "${MGMT_HOST}" &>/dev/null; then
  pass "Can reach MGMT (${MGMT_HOST})"
else
  fail "Cannot reach MGMT (${MGMT_HOST}) — check firewall rules"
fi

echo ""
echo "--- LAN → IOT Gateway ---"
if ping -c 1 -W 2 "${IOT_GATEWAY}" &>/dev/null; then
  fail "Can reach IOT gateway — should be blocked for non-management traffic"
else
  pass "Cannot reach IOT gateway (expected)"
fi

echo ""
echo "--- Internet ---"
if ping -c 1 -W 3 "${INTERNET_HOST}" &>/dev/null; then
  pass "Can reach internet (${INTERNET_HOST})"
else
  fail "Cannot reach internet"
fi

echo ""
echo "--- DNS (Pi-hole) ---"
if dig +short google.com @"${MGMT_HOST}" &>/dev/null; then
  pass "DNS resolves through Pi-hole"
else
  fail "DNS not resolving — check Pi-hole"
fi

echo ""
echo "=== Test complete. Review any FAIL entries above. ==="
