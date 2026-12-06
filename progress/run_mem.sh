#!/usr/bin/env bash
# Measure real working memory (peak heap + stack) per algorithm via valgrind massif.
# Reuses pqc-tls-cert-test:latest (has gcc + liboqs in /usr/local). Deterministic.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; cd "$HERE"
IMAGE="pqc-tls-cert-test:latest"
docker image inspect "$IMAGE" >/dev/null 2>&1 || { echo "Run pqc-tls-cert-test setup once first."; exit 1; }
mkdir -p results
docker run --rm -v "$HERE:/work" -w /work --entrypoint bash "$IMAGE" -c '
  apt-get update -qq >/dev/null 2>&1 && apt-get install -y -qq valgrind >/dev/null 2>&1
  gcc mem_probe.c -I/usr/local/include -L/usr/local/lib -loqs -o /tmp/mem_probe
  probe(){ LD_LIBRARY_PATH=/usr/local/lib valgrind --tool=massif --stacks=yes --massif-out-file=/tmp/m.out /tmp/mem_probe "$1" "$2" >/dev/null 2>&1
    h=$(grep mem_heap_B /tmp/m.out|sed "s/mem_heap_B=//"|sort -n|tail -1); s=$(grep mem_stacks_B /tmp/m.out|sed "s/mem_stacks_B=//"|sort -n|tail -1)
    printf "%s,%s,%s,%s\n" "$2" "$1" "$h" "$s"; }
  echo "algorithm,kind,heap_peak_B,stack_peak_B" > results/mem_work.csv
  for a in ML-KEM-512 ML-KEM-768 ML-KEM-1024; do probe kem "$a"; done >> results/mem_work.csv
  for a in ML-DSA-44 ML-DSA-65 ML-DSA-87 Falcon-512 Falcon-1024 SLH_DSA_PURE_SHA2_128F SLH_DSA_PURE_SHA2_128S SLH_DSA_PURE_SHA2_192F SLH_DSA_PURE_SHA2_256F; do probe sig "$a"; done >> results/mem_work.csv
  cat results/mem_work.csv'
echo ">>> Done. results/mem_work.csv"
