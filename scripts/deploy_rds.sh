#!/usr/bin/env bash
# =============================================================================
# UniConsult - AWS EC2 Deployment & RDS Switchover Helper Script
# =============================================================================
set -eo pipefail

APP_DIR="/home/ubuntu/uniconsult"
BACKEND_DIR="$APP_DIR/backend"
CA_BUNDLE="/etc/ssl/certs/global-bundle.pem"
PUBLIC_HOST="${1:-}"

if [[ ! "$PUBLIC_HOST" =~ ^[a-zA-Z0-9]([a-zA-Z0-9.-]*[a-zA-Z0-9])?$ ]]; then
    echo "Usage: $0 <public hostname>" >&2
    exit 1
fi

for tls_file in fullchain.pem privkey.pem; do
    if ! sudo test -s "/etc/nginx/tls/uniconsult/$tls_file"; then
        echo "Missing TLS file: /etc/nginx/tls/uniconsult/$tls_file" >&2
        exit 1
    fi
done

echo "======================================================================"
echo " Starting UniConsult AWS RDS & EC2 Deployment Setup"
echo "======================================================================"

# 1. Download official Amazon RDS Global CA Bundle for verified TLS
echo "--> [1/6] Installing Amazon RDS Global CA Certificate Bundle..."
if [ ! -f "$CA_BUNDLE" ]; then
    sudo curl -fsSL -o "$CA_BUNDLE" https://truststore.pki.rds.amazonaws.com/global/global-bundle.pem
    sudo chmod 644 "$CA_BUNDLE"
    echo "    ✓ Downloaded CA bundle to $CA_BUNDLE"
else
    echo "    ✓ CA bundle already present at $CA_BUNDLE"
fi

# 2. Secure Firebase Credentials
echo "--> [2/6] Securing Firebase Credentials..."
if [ -f "$BACKEND_DIR/config/firebase_credentials.json" ]; then
    chmod 600 "$BACKEND_DIR/config/firebase_credentials.json"
    echo "    ✓ Set permissions to 600 (owner read/write only)"
fi

# 3. Update Systemd Service Unit
echo "--> [3/6] Configuring Systemd Service (Gunicorn gthread + localhost)..."
sudo cp "$APP_DIR/scripts/uniconsult.service" /etc/systemd/system/uniconsult.service
sudo systemctl daemon-reload
sudo systemctl enable uniconsult
sudo systemctl restart uniconsult
echo "    ✓ uniconsult.service restarted"

# 4. Update Nginx Reverse Proxy
echo "--> [4/6] Updating Nginx configuration..."
sed "s/__UNICONSULT_HOST__/$PUBLIC_HOST/g" "$APP_DIR/scripts/nginx_uniconsult.conf" |
    sudo tee /etc/nginx/sites-available/uniconsult >/dev/null
sudo ln -sf /etc/nginx/sites-available/uniconsult /etc/nginx/sites-enabled/uniconsult
sudo rm -f /etc/nginx/sites-enabled/default
sudo nginx -t
sudo systemctl restart nginx
echo "    ✓ Nginx restarted"

# 5. Service Status Check
echo "--> [5/6] Verifying backend process status..."
sleep 2
sudo systemctl status uniconsult --no-pager -l

# 6. Read-Only RDS Integrity Verification
echo "--> [6/6] Running read-only RDS verification script..."
"$BACKEND_DIR/venv/bin/python" "$BACKEND_DIR/scripts/verify_rds_data.py" || true

echo "======================================================================"
echo " UniConsult EC2 Deployment Ready!"
echo " Admin Web Portal: https://$PUBLIC_HOST/"
echo " REST API Health:  https://$PUBLIC_HOST/api/health"
echo "======================================================================"
