#!/usr/bin/env bash
# Resource-constrained comparison INCLUDING classical algorithms (RSA, ECDSA)
# alongside PQC references, to show how classical key generation (especially RSA)
# degrades under tight CPU limits compared with PQC. Reuses the existing
# pqc-lab-constrained image (built by run_constrained.sh).
# Prereq: Docker Desktop running; run from the progress/ folder.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; cd "$HERE"
IMAGE="pqc-lab-constrained:latest"

# Build the image if it does not exist yet.
if ! docker image inspect "$IMAGE" >/dev/null 2>&1; then
  echo ">>> Image not found; building (first time, a few min)..."
  docker build -t "$IMAGE" -f Dockerfile .
fi

# Include classical (note: no --no-classical); keep PQC references for contrast.
ARGS=(--iters 100 --out-dir results --kems ML-KEM-768 --sigs ML-DSA-65,Falcon-512)
CONFIGS=(
  "4   4g   cpu4"
  "2   2g   cpu2"
  "1   1g   cpu1"
  "0.5 512m cpu05"
)
for cfg in "${CONFIGS[@]}"; do
  read -r cpus mem label <<< "$cfg"
  outdir="results/constrained-classical/$label"
  mkdir -p "$outdir"
  echo ">>> Run: $label  (cpus=$cpus, memory=$mem)  [PQC + classical]"
  docker run --rm --cpus="$cpus" --memory="$mem" \
    -v "$HERE/$outdir:/lab/results" "$IMAGE" "${ARGS[@]}"
done
echo ">>> Done. Results: results/constrained-classical/{cpu4,cpu2,cpu1,cpu05}/"
echo ">>> Look at RSA-2048/3072 keygen rows vs ML-KEM/ML-DSA as CPU drops."
