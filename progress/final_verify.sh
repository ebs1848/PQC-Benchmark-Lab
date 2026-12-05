#!/usr/bin/env bash
# Final verification pass: repeats the key experiments R times on a unified
# environment, then aggregates mean +/- std. Closes (a) the OpenSSL version split
# (all TLS/PKI on the 3.4 image) and (b) the single-run limitation (confidence via
# repeats). Prereq: Docker Desktop; run from the progress/ folder.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; cd "$HERE"
R=${1:-3}
VROOT="results/verify"; mkdir -p "$VROOT"
CIMG="pqc-lab-constrained:latest"
TIMG="pqc-tls-pki:latest"

docker image inspect "$CIMG" >/dev/null 2>&1 || { echo ">>> building $CIMG"; docker build -t "$CIMG" -f Dockerfile .; }
docker image inspect "$TIMG" >/dev/null 2>&1 || { echo ">>> building $TIMG (ubuntu:25.04 + oqs-provider, ~10-15 min first time)"; docker build -t "$TIMG" -f tls-pki/Dockerfile tls-pki; }

for i in $(seq 1 "$R"); do
  echo "================= REPEAT $i / $R ================="
  mkdir -p "$VROOT/core/run$i" "$VROOT/load/run$i" "$VROOT/tlspki/run$i"
  echo "  [core] bench_core (iters=200, unconstrained)"
  docker run --rm -v "$HERE/$VROOT/core/run$i:/lab/results" "$CIMG" --iters 200 --out-dir /lab/results >/dev/null
  echo "  [load] ML-DSA-65 sign + ML-KEM-768 decaps"
  docker run --rm -v "$HERE:/work" -w /work --entrypoint python "$CIMG" bench_load.py --alg ML-DSA-65  --op sign   --duration 3 --out-dir "$VROOT/load/run$i" >/dev/null
  docker run --rm -v "$HERE:/work" -w /work --entrypoint python "$CIMG" bench_load.py --alg ML-KEM-768 --op decaps --duration 3 --out-dir "$VROOT/load/run$i" >/dev/null
  echo "  [tls/pki] handshake bytes + cert sizes + PQC cert (OpenSSL 3.4)"
  docker run --rm -v "$HERE/$VROOT/tlspki/run$i:/work/results/tls-pki" "$TIMG" >/dev/null
done
echo ">>> aggregating (mean +/- std over $R runs)..."
python3 aggregate_verify.py "$VROOT" "$R"
