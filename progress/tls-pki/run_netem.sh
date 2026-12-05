#!/usr/bin/env bash
# Build+run the network-simulation handshake test. Reuses pqc-tls-cert-test:latest
# (ubuntu:25.04 + oqs-provider), installs iproute2 at runtime, needs NET_ADMIN.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; cd "$HERE"
IMAGE="pqc-tls-cert-test:latest"
docker image inspect "$IMAGE" >/dev/null 2>&1 || { echo "Run the pqc-tls-cert-test setup once first."; exit 1; }
mkdir -p results
docker run --rm --cap-add=NET_ADMIN -v "$HERE:/work" -w /work --entrypoint bash "$IMAGE" \
  -c "apt-get update -qq >/dev/null 2>&1 && apt-get install -y -qq iproute2 >/dev/null 2>&1 && bash /work/measure_netem.sh"
echo ">>> Done. See results/tls_netem.csv"
