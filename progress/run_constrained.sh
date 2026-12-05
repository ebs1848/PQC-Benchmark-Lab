#!/usr/bin/env bash
# Resource-constrained PQC benchmark: runs the same test under different CPU/RAM limits.
# Prerequisite: Docker Desktop running (WSL2 integration enabled).
# Usage:  bash run_constrained.sh      (from the progress/ folder)
#
# This script must be in the SAME folder as bench_core.py and Dockerfile.
set -euo pipefail

# The folder with this script (and bench_core.py + Dockerfile) = Docker build context
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$HERE"

IMAGE="pqc-lab-constrained:latest"

echo ">>> Building Docker image (liboqs will be compiled; first run may take a few min)..."
docker build -t "$IMAGE" -f Dockerfile .

# Representative subset to measure (one per family; no classical, to stay fast under constraints)
ARGS=(--iters 100 --out-dir results --kems ML-KEM-768 \
      --sigs ML-DSA-65,Falcon-512,SLH_DSA_PURE_SHA2_128F --no-classical)

# Configurations: "cpus  mem  label"  (strongest to weakest)
CONFIGS=(
  "4   4g   cpu4"
  "2   2g   cpu2"
  "1   1g   cpu1"
  "0.5 512m cpu05"
)

for cfg in "${CONFIGS[@]}"; do
  read -r cpus mem label <<< "$cfg"
  outdir="results/constrained/$label"
  mkdir -p "$outdir"
  echo ">>> Run: $label  (cpus=$cpus, memory=$mem)"
  docker run --rm --cpus="$cpus" --memory="$mem" \
    -v "$HERE/$outdir:/lab/results" "$IMAGE" "${ARGS[@]}"
done

echo ""
echo ">>> Done. Results under progress/results/constrained/{cpu4,cpu2,cpu1,cpu05}/"
echo ">>> Each folder will contain timings-*.csv + sizes-*.csv"
