#!/bin/bash
set -e
echo "🔧 ZEX INJECTION Server Setup"

# Dependencies
apt-get update -qq
apt-get install -y python3 python3-pip python3-venv screen -qq

# Python packages
python3 -m venv venv
source venv/bin/activate
pip install -r requirements.txt -q

# Create folders
mkdir -p slot_files/option1 slot_files/option2 slot_files/option3

# Config
cp .env.example .env
echo ""
echo "✅ Done! Ab .env file fill karo:"
echo "   nano .env"
echo ""
echo "🚀 Start:"
echo "   bash run.sh"
echo ""
echo "🔍 Check:"
echo "   curl http://144.172.105.169:9000/health"
