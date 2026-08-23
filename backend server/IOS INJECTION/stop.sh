#!/bin/bash
screen -S zex-server -X quit 2>/dev/null && echo "✅ Stopped" || echo "Not running"
