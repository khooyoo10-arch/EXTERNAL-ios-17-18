#!/bin/bash
source venv/bin/activate 2>/dev/null || true
echo "🚀 Starting ZEX Server..."
screen -dmS zex-server python3 server.py
sleep 2
screen -list | grep zex-server && echo "✅ Server running! (screen -r zex-server)" || echo "❌ Failed"
