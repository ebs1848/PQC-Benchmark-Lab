#!/usr/bin/env bash
# TLS/PKI reproducibility scenario: builds the oqs-provider image and produces the measurements.
# Prerequisite: Docker Desktop running.
# Usage:  bash run_tls_pki.sh      (from the tls-pki/ folder)
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$HERE"
IMAGE="pqc-tls-pki:latest"

echo ">>> Building oqs-provider Docker image (liboqs + oqs-provider compiled; first run ~10 min)..."
docker build -t "$IMAGE" -f Dockerfile .

mkdir -p results
echo ">>> Running measurements..."
docker run --rm -v "$HERE/results:/work/results" "$IMAGE"

echo ""
echo ">>> Done. Under results/tls-pki/: cert_sizes.csv + tls_handshake.csv"
