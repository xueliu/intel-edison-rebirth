#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
DOCKER_DIR="${REPO_ROOT}/docker"
WORKSPACE_DIR="${REPO_ROOT}/build-workspace"

usage() {
    cat <<EOF
Usage: $(basename "$0") [command]

Commands:
  build          Build the Ubuntu 24.04 Docker image for Intel Edison (Scarthgap)
  shell          Start the container and open an interactive bash shell (default)
  init-workspace Clone edison-fw/meta-intel-edison (scarthgap) into build-workspace/
  help           Show this help message

Note:
  Building Yocto from scratch requires ~50 GB free disk space and ~1 GB RAM per CPU core.
EOF
}

CMD="${1:-shell}"

mkdir -p "${WORKSPACE_DIR}"

export USER_UID="$(id -u)"
export USER_GID="$(id -g)"

# Prefer `docker compose` plugin, fallback to `docker-compose`
if docker compose version >/dev/null 2>&1; then
    COMPOSE=(docker compose)
elif command -v docker-compose >/dev/null 2>&1; then
    COMPOSE=(docker-compose)
else
    echo "Error: Neither 'docker compose' nor 'docker-compose' was found." >&2
    exit 1
fi

case "${CMD}" in
    build)
        echo "Building Intel Edison Docker image (UID=${USER_UID}, GID=${USER_GID})..."
        "${COMPOSE[@]}" -f "${DOCKER_DIR}/docker-compose.yml" build
        ;;
    init-workspace)
        if [[ -d "${WORKSPACE_DIR}/meta-intel-edison" ]]; then
            echo "Workspace already initialized at ${WORKSPACE_DIR}/meta-intel-edison"
        else
            echo "Cloning edison-fw/meta-intel-edison (branch: scarthgap)..."
            git clone --branch scarthgap https://github.com/edison-fw/meta-intel-edison.git "${WORKSPACE_DIR}/meta-intel-edison"
        fi
        ln -sf meta-intel-edison/utils/Makefile.mk "${WORKSPACE_DIR}/Makefile"
        echo "Workspace initialized! Run './scripts/docker-build-env.sh shell' and execute 'make setup'."
        ;;
    shell)
        if ! docker image inspect intel-edison-builder:scarthgap-ubuntu24.04 >/dev/null 2>&1; then
            echo "Docker image not found locally. Building it first..."
            "${COMPOSE[@]}" -f "${DOCKER_DIR}/docker-compose.yml" build
        fi
        exec "${COMPOSE[@]}" -f "${DOCKER_DIR}/docker-compose.yml" run --rm edison-builder
        ;;
    -h|--help|help)
        usage
        ;;
    *)
        echo "Error: Unknown command '${CMD}'." >&2
        usage
        exit 1
        ;;
esac
