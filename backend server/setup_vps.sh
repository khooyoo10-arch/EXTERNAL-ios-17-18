#!/usr/bin/env bash
# ============================================================================
# AUTOMATED VPS SERVER SETUP SCRIPT (Ubuntu / Debian)
# Run on your VPS: bash setup_vps.sh
# ============================================================================

set -e

echo "=============================================="
echo "  Setting up JUSTPLAY FF External VPS Server  "
echo "=============================================="

# 1. Update and install packages
echo "[+] Updating system packages..."
sudo apt update -y
sudo apt install -y python3 python3-pip python3-venv ufw curl git

# 2. Setup Python virtual environment
DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" >/dev/null 2>&1 && pwd )"
cd "$DIR"

echo "[+] Creating Python virtual environment in $DIR/venv..."
python3 -m venv venv
source venv/bin/activate

# 3. Install requirements
echo "[+] Installing Python dependencies..."
pip install --upgrade pip
pip install python-telegram-bot==21.3 flask==3.0.3 requests==2.32.3 python-dotenv==1.0.1 Pillow

# 4. Check for .env file
if [ ! -f .env ]; then
    echo "[!] .env file not found. Creating from .env.example..."
    cp .env.example .env
    echo "[!] Please edit .env with your BOT_TOKEN, VPS_URL, and ADMIN_IDS:"
    echo "    nano .env"
fi

# 5. Open port in firewall if ufw is active
PORT=$(grep -E '^PORT=' .env | cut -d '=' -f2 || echo "9002")
echo "[+] Opening port $PORT in firewall..."
sudo ufw allow $PORT/tcp 2>/dev/null || true

# 6. Create Systemd Service for 24/7 background running & auto-restart on boot
SERVICE_FILE="/etc/systemd/system/justplayff-server.service"
echo "[+] Creating systemd service at $SERVICE_FILE..."

sudo bash -c "cat <<EOF > $SERVICE_FILE
[Unit]
Description=JUSTPLAY FF External API and Telegram Bot
After=network.target

[Service]
Type=simple
User=$(whoami)
WorkingDirectory=$DIR
ExecStart=$DIR/venv/bin/python3 $DIR/server.py
Restart=always
RestartSec=5
StandardOutput=syslog
StandardError=syslog
SyslogIdentifier=justplayff-server

[Install]
WantedBy=multi-user.target
EOF"

# 7. Enable and start service
echo "[+] Reloading systemd and enabling service..."
sudo systemctl daemon-reload
sudo systemctl enable justplayff-server
sudo systemctl restart justplayff-server

echo "=============================================="
echo "  Setup Complete! Server is running in background! "
echo "=============================================="
echo "Check status: sudo systemctl status justplayff-server"
echo "View logs:    sudo journalctl -u justplayff-server -f"
echo "Restart:      sudo systemctl restart justplayff-server"
echo "Stop:         sudo systemctl stop justplayff-server"
