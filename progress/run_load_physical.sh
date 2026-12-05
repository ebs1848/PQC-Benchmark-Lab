#!/usr/bin/env bash
# Load scaling pinned to ONE logical CPU per PHYSICAL core (removes the
# hyperthreading confound). Reuses the pqc-lab-constrained image.
# Prereq: Docker Desktop running; run from the progress/ folder.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; cd "$HERE"
IMAGE="pqc-lab-constrained:latest"
docker image inspect "$IMAGE" >/dev/null 2>&1 || { echo "Build pqc-lab-constrained first (run_constrained.sh)."; exit 1; }

# one logical id per physical core (dedupe thread_siblings groups)
mapfile -t groups < <(for d in /sys/devices/system/cpu/cpu[0-9]*; do cat "$d/topology/thread_siblings_list" 2>/dev/null; done | sort -u -V)
phys=(); for g in "${groups[@]}"; do phys+=("${g%%[,-]*}"); done
echo ">>> physical cores detected: ${#phys[@]} -> ${phys[*]}"
[ "${#phys[@]}" -ge 2 ] || { echo "Topology not exposed (WSL); cannot pin. Abort."; exit 1; }

OUT="results/load-physical"; mkdir -p "$OUT"
ALG=ML-DSA-65; OP=sign
echo "alg,op,workers,ops_per_sec" > "$OUT/summary.csv"
for W in 1 2 4 8 16; do
  [ "$W" -le "${#phys[@]}" ] || break
  sel=$(IFS=,; echo "${phys[*]:0:$W}")
  echo ">>> workers=$W  pinned cpus=$sel"
  line=$(docker run --rm --cpuset-cpus="$sel" -v "$HERE:/work" -w /work --entrypoint python "$IMAGE" \
    bench_load.py --alg $ALG --op $OP --duration 3 --workers "$W" --out-dir "$OUT/tmp" 2>/dev/null | grep -i 'ops/s' | tail -1)
  ops=$(echo "$line" | sed -E 's/.*-> *([0-9.]+) ops.*/\1/')
  echo "   $line"
  echo "$ALG,$OP,$W,$ops" >> "$OUT/summary.csv"
done
echo ">>> Done:"; cat "$OUT/summary.csv"
