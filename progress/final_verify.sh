#!/usr/bin/env bash
# Final verification pass (comprehensive, single run = last).
#  - timing-variable metrics (core, load, TLS/PKI): repeated R times -> mean/std
#  - deterministic metrics (session resumption, working memory): measured once
#  (packet loss is its own high-N=150 experiment, see run_loss.sh)
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; cd "$HERE"
R=${1:-3}
VROOT="results/verify"; mkdir -p "$VROOT"
CIMG="pqc-lab-constrained:latest"
TIMG="pqc-tls-pki:latest"
docker image inspect "$CIMG" >/dev/null 2>&1 || { echo ">>> building $CIMG"; docker build -t "$CIMG" -f Dockerfile .; }
docker image inspect "$TIMG" >/dev/null 2>&1 || { echo ">>> building $TIMG (~10-15 min first time)"; docker build -t "$TIMG" -f tls-pki/Dockerfile tls-pki; }

for i in $(seq 1 "$R"); do
  echo "================= REPEAT $i / $R (timing-variable) ================="
  mkdir -p "$VROOT/core/run$i" "$VROOT/load/run$i" "$VROOT/tlspki/run$i"
  echo "  [core]"
  docker run --rm -v "$HERE/$VROOT/core/run$i:/lab/results" "$CIMG" --iters 200 --out-dir /lab/results >/dev/null
  echo "  [load]"
  docker run --rm -v "$HERE:/work" -w /work --entrypoint python "$CIMG" bench_load.py --alg ML-DSA-65  --op sign   --duration 3 --out-dir "$VROOT/load/run$i" >/dev/null
  docker run --rm -v "$HERE:/work" -w /work --entrypoint python "$CIMG" bench_load.py --alg ML-KEM-768 --op decaps --duration 3 --out-dir "$VROOT/load/run$i" >/dev/null
  echo "  [tls/pki]"
  docker run --rm -v "$HERE/$VROOT/tlspki/run$i:/work/results/tls-pki" "$TIMG" >/dev/null
done

echo "================= DETERMINISTIC METRICS (single pass) ================="
mkdir -p "$VROOT/resumption" "$VROOT/mem"
echo "  [session resumption]"
docker run --rm -v "$HERE:/work" -w /work/tls-pki --entrypoint bash "$TIMG" measure_resumption.sh >/dev/null 2>&1 || true
cp "tls-pki/results/tls_resumption.csv" "$VROOT/resumption/" 2>/dev/null || true
echo "  [working memory (valgrind massif)]"
docker run --rm -v "$HERE:/work" -w /work --entrypoint bash "$TIMG" -c '
  apt-get update -qq >/dev/null 2>&1 && apt-get install -y -qq valgrind >/dev/null 2>&1
  gcc mem_probe.c -I/usr/local/include -L/usr/local/lib -loqs -o /tmp/mp
  probe(){ LD_LIBRARY_PATH=/usr/local/lib valgrind --tool=massif --stacks=yes --massif-out-file=/tmp/m.out /tmp/mp "$1" "$2" >/dev/null 2>&1
    h=$(grep mem_heap_B /tmp/m.out|sed "s/mem_heap_B=//"|sort -n|tail -1); s=$(grep mem_stacks_B /tmp/m.out|sed "s/mem_stacks_B=//"|sort -n|tail -1)
    printf "%s,%s,%s,%s\n" "$2" "$1" "$h" "$s"; }
  echo "algorithm,kind,heap_peak_B,stack_peak_B" > results/verify/mem/mem_work.csv
  for a in ML-KEM-512 ML-KEM-768 ML-KEM-1024; do probe kem "$a"; done >> results/verify/mem/mem_work.csv
  for a in ML-DSA-44 ML-DSA-65 ML-DSA-87 Falcon-512 Falcon-1024 SLH_DSA_PURE_SHA2_128F SLH_DSA_PURE_SHA2_128S SLH_DSA_PURE_SHA2_192F SLH_DSA_PURE_SHA2_256F; do probe sig "$a"; done >> results/verify/mem/mem_work.csv
' || true

echo ">>> aggregating..."
python3 aggregate_verify.py "$VROOT" "$R"
