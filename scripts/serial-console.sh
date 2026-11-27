#!/usr/bin/env bash
set -euo pipefail

# Open a 115200 8N1 serial console to Intel Edison (J3 console USB port).
PORT="${1:-}"
BAUD="115200"

if [[ -z "${PORT}" ]]; then
    PORT="$(ls /dev/ttyUSB* 2>/dev/null | head -n 1 || true)"
fi

if [[ -z "${PORT}" ]] || [[ ! -e "${PORT}" ]]; then
    echo "No /dev/ttyUSB* device found." >&2
    echo "Please connect the Edison serial console Micro-USB port (J3) and try again." >&2
    echo "Usage: $(basename "$0") [/dev/ttyUSB0]" >&2
    exit 1
fi

echo "Connecting to Intel Edison serial console on ${PORT} (${BAUD} 8N1)..."
if command -v screen >/dev/null 2>&1; then
    echo "Tip: To exit screen, press Ctrl-A then K, then Y."
    exec screen "${PORT}" "${BAUD}"
elif command -v minicom >/dev/null 2>&1; then
    exec minicom -D "${PORT}" -b "${BAUD}" -o
else
    echo "Error: Neither 'screen' nor 'minicom' is installed." >&2
    exit 1
fi
