#!/usr/bin/env bash
set -euo pipefail

if [[ ! -d /workspace/meta-intel-edison ]]; then
    cat <<'EOF'
========================================================================
 Intel Edison Docker Build Environment (Ubuntu 24.04 / Yocto Scarthgap)
========================================================================
Workspace /workspace is not initialized yet. Run:

  git clone --branch scarthgap https://github.com/edison-fw/meta-intel-edison.git
  ln -sf meta-intel-edison/utils/Makefile.mk Makefile
  make setup

Then build images:
  make image        # Build Yocto Scarthgap + U-Boot + Linux 6.12 LTS
  make postbuild    # Package toFlash/ + Btrfs snapshot
  make debian       # Build Debian 12 (Bookworm) rootfs image
========================================================================
EOF
else
    cat <<'EOF'
========================================================================
 Intel Edison Docker Build Environment (Ubuntu 24.04 / Yocto Scarthgap)
========================================================================
Quick commands in /workspace:
  make setup        # First-time setup (downloads Yocto layers)
  make update       # Pull latest layer updates without wiping out/
  make image        # Build Yocto image + U-Boot + kernel
  make postbuild    # Package toFlash/ + Btrfs snapshot
  make debian       # Build Debian 12 (Bookworm) image
========================================================================
EOF
fi

exec "$@"
