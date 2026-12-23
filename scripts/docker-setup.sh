#!/usr/bin/env bash
set -euo pipefail

data_root="${1:?usage: docker-setup.sh <data-root>}"

# GHCR cache layers exceed the root disk, so docker data lives on the big volume.
sudo systemctl stop docker || true
sudo mkdir -p "$data_root" /etc/docker
printf '{"data-root": "%s"}\n' "$data_root" | sudo tee /etc/docker/daemon.json >/dev/null
sudo systemctl start docker
docker info --format '{{.DockerRootDir}}'
