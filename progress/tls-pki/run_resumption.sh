#!/usr/bin/env bash
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; cd "$HERE"
IMAGE="pqc-tls-cert-test:latest"
docker image inspect "$IMAGE" >/dev/null 2>&1 || { echo "Run pqc-tls-cert-test setup once first."; exit 1; }
mkdir -p results
docker run --rm -v "$HERE:/work" -w /work --entrypoint bash "$IMAGE" measure_resumption.sh
echo ">>> Done. See results/tls_resumption.csv"
