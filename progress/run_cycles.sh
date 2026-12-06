#!/usr/bin/env bash
# CPU cycles per operation via rdtsc (TSC). Deterministic method, hardware-specific.
# Reuses pqc-tls-cert-test:latest (gcc + liboqs in /usr/local).
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; cd "$HERE"
IMAGE="pqc-tls-cert-test:latest"
docker image inspect "$IMAGE" >/dev/null 2>&1 || { echo "Run pqc-tls-cert-test setup once first."; exit 1; }
mkdir -p results
docker run --rm -v "$HERE:/work" -w /work --entrypoint bash "$IMAGE" -c '
  gcc cyc_probe.c -O2 -I/usr/local/include -L/usr/local/lib -loqs -o /tmp/cyc
  run(){ LD_LIBRARY_PATH=/usr/local/lib /tmp/cyc "$@"; }
  echo "algorithm,kind,operation,median_cycles" > results/cycles.csv
  for a in ML-KEM-512 ML-KEM-768 ML-KEM-1024; do run kem "$a" keygen 300; run kem "$a" decaps 300; done >> results/cycles.csv
  for a in ML-DSA-44 ML-DSA-65 ML-DSA-87; do run sig "$a" keygen 300; run sig "$a" sign 300; done >> results/cycles.csv
  for a in Falcon-512 Falcon-1024; do run sig "$a" keygen 40; run sig "$a" sign 300; done >> results/cycles.csv
  for a in SLH_DSA_PURE_SHA2_128F SLH_DSA_PURE_SHA2_192F SLH_DSA_PURE_SHA2_256F; do run sig "$a" keygen 60; run sig "$a" sign 15; done >> results/cycles.csv
  run sig SLH_DSA_PURE_SHA2_128S keygen 10 >> results/cycles.csv; run sig SLH_DSA_PURE_SHA2_128S sign 5 >> results/cycles.csv
  cat results/cycles.csv'
echo ">>> Done. results/cycles.csv"
