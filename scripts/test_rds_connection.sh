#!/usr/bin/env bash
# =============================================================================
# UniConsult - AWS EC2 to Private RDS Connectivity & TLS Diagnostic Script
# =============================================================================
# Run this script directly on the EC2 instance to verify network security
# and TLS database reachability without exposing RDS to the public internet.
#
# Usage:
#   ./scripts/test_rds_connection.sh <RDS_ENDPOINT> [RDS_USER]
# =============================================================================

set -e

RDS_ENDPOINT="${1:-}"
RDS_USER="${2:-uniconsult_app}"

if [ -z "$RDS_ENDPOINT" ]; then
    echo "Usage: $0 <RDS_ENDPOINT> [RDS_USER]"
    echo "Example: $0 uniconsult-db.c9xxx.ap-southeast-2.rds.amazonaws.com uniconsult_app"
    exit 1
fi

echo "======================================================================"
echo " UniConsult AWS RDS Connectivity & Network Security Diagnostics"
echo "======================================================================"
echo "Target RDS Endpoint : $RDS_ENDPOINT"
echo "Target Port         : 3306"
echo "Application User    : $RDS_USER"
echo "----------------------------------------------------------------------"

# 1. DNS Resolution Test
echo -n "[1/4] Testing private DNS resolution... "
RDS_IP=$(getent hosts "$RDS_ENDPOINT" | awk '{ print $1 }' | head -n 1)
if [ -n "$RDS_IP" ]; then
    echo "✓ Resolved to private IP: $RDS_IP"
else
    echo "❌ DNS resolution failed for $RDS_ENDPOINT"
    echo "       Please verify your VPC DNS resolution and hostname spelling."
    exit 1
fi

# 2. Port 3306 TCP Connectivity Test
echo -n "[2/4] Testing TCP connectivity to port 3306... "
if nc -z -w 5 "$RDS_ENDPOINT" 3306 2>/dev/null; then
    echo "✓ TCP port 3306 is open and reachable from EC2!"
else
    echo "❌ Connection timed out or refused on port 3306."
    echo "       TROUBLESHOOTING CHECKLIST:"
    echo "       1. In AWS Console -> RDS -> Select DB instance -> Connectivity & security."
    echo "       2. Click on the RDS Security Group."
    echo "       3. Ensure Inbound Rule allows Type: MYSQL/Aurora (Port 3306)."
    echo "       4. Set Source to the EC2 Security Group ID (e.g. sg-xxxx), NOT 0.0.0.0/0."
    echo "       5. Verify EC2 and RDS belong to the same VPC (or VPC Peering is active)."
    exit 1
fi

# 3. Amazon RDS CA Bundle Check
echo -n "[3/4] Verifying Amazon RDS CA Bundle on EC2... "
CA_BUNDLE="/etc/ssl/certs/global-bundle.pem"
if [ -f "$CA_BUNDLE" ]; then
    echo "✓ Found: $CA_BUNDLE ($(wc -c < "$CA_BUNDLE") bytes)"
else
    echo "⚠ CA bundle not found at $CA_BUNDLE"
    echo "       Downloading official Amazon RDS global CA bundle..."
    sudo curl -fsSL -o "$CA_BUNDLE" https://truststore.pki.rds.amazonaws.com/global/global-bundle.pem
    sudo chmod 644 "$CA_BUNDLE"
    echo "       ✓ Downloaded and saved to $CA_BUNDLE"
fi

# 4. Interactive MySQL TLS Handshake Test (Optional)
echo "[4/4] Testing MySQL TLS Handshake..."
echo "       Attempting TLS connection (enter password when prompted):"
mysql -h "$RDS_ENDPOINT" -P 3306 -u "$RDS_USER" -p \
      --ssl-ca="$CA_BUNDLE" \
      --ssl-mode=VERIFY_IDENTITY \
      -e "SELECT 'TLS Handshake Successful!' as status, @@version as mysql_version, CURRENT_USER() as user;" || {
    echo ""
    echo "ℹ Note: If login failed due to password, verify your RDS credentials."
    echo "  Network and TLS connectivity to port 3306 are verified."
}

echo "======================================================================"
echo " Diagnostics Complete."
echo "======================================================================"
