#!/usr/bin/env bash
# Build+run the certificate-CHAIN handshake test. Reuses the already-built
# pqc-tls-cert-test:latest image (ubuntu:25.04 + oqs-provider) — NO rebuild.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; cd "$HERE"
IMAGE="pqc-tls-cert-test:latest"
if ! docker image inspect "$IMAGE" >/dev/null 2>&1; then
  echo "Image $IMAGE not found. Run the pqc-tls-cert-test setup once first."; exit 1
fi
mkdir -p results
docker run --rm -v "$HERE:/work" -w /work --entrypoint bash "$IMAGE" measure_cert_chain.sh
echo ">>> Done. See results/tls_cert_chain.csv"
