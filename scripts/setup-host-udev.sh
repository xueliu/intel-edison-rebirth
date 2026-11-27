#!/usr/bin/env bash
set -euo pipefail

# Configure Linux udev rules for Intel Edison USB DFU, xFSTK recovery, and FTDI serial console.
RULES_FILE="/etc/udev/rules.d/99-intel-edison.rules"

echo "Installing Intel Edison udev rules to ${RULES_FILE} (requires sudo)..."
sudo tee "${RULES_FILE}" >/dev/null <<'EOF'
# Intel Edison USB DFU mode (U-Boot)
SUBSYSTEM=="usb", ATTR{idVendor}=="8087", ATTR{idProduct}=="0a99", MODE="0666", GROUP="plugdev"

# Intel Edison DnX / xFSTK recovery mode
SUBSYSTEM=="usb", ATTR{idVendor}=="8086", ATTR{idProduct}=="e005", MODE="0666", GROUP="plugdev"

# Intel Edison Composite USB Gadget (CDC-ACM / RNDIS / Mass Storage)
SUBSYSTEM=="usb", ATTR{idVendor}=="8087", ATTR{idProduct}=="0a9e", MODE="0666", GROUP="plugdev"

# FTDI USB-to-Serial (Edison Arduino / Mini Breakout Console on J3)
SUBSYSTEM=="tty", ATTRS{idVendor}=="0403", ATTRS{idProduct}=="6001", MODE="0666", GROUP="dialout"
EOF

sudo udevadm control --reload-rules
sudo udevadm trigger

echo "Adding current user (${USER}) to dialout and plugdev groups..."
sudo usermod -aG dialout,plugdev "${USER}" || true

echo "Done! Re-plug your Edison USB cables (and re-login if group membership changed)."
