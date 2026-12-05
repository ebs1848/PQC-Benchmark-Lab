#!/usr/bin/env bash
# Load / concurrency scenario: runs PQC operations with increasing parallel workers and measures throughput.
# Reuses the existing 'pqc-lab-constrained' Docker image (no new build needed).
# Prerequisite: Docker Desktop running; run_constrained.sh has been run at least once (image exists).
# Usage:  bash run_load.sh      (from the progress/ folder)
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$HERE"
IMAGE="pqc-lab-constrained:latest"
mkdir -p results/load

# Note: no --cpus; the container sees all cores (required for the scaling test).
echo ">>> Load test 1/2: ML-DSA-65 signing (concurrency scaling)"
docker run --rm -v "$HERE:/work" -w /work --entrypoint python "$IMAGE" \
  bench_load.py --alg ML-DSA-65 --op sign --duration 3 --out-dir results/load

echo ">>> Load test 2/2: ML-KEM-768 decaps (concurrency scaling)"
docker run --rm -v "$HERE:/work" -w /work --entrypoint python "$IMAGE" \
  bench_load.py --alg ML-KEM-768 --op decaps --duration 3 --out-dir results/load

echo ""
echo ">>> Done. Results: load-*.csv under progress/results/load/"
