#!/usr/bin/env python3
"""
Load / concurrency benchmark — Post-Quantum Cryptography
====================================================
Runs a single PQC operation (signature or KEM) with an increasing number of
parallel workers (processes) and measures total throughput (ops/second).
Goal: see how PQC algorithms scale on a multi-core system as concurrency grows.

Usage:
  python bench_load.py --alg ML-DSA-65 --op sign --duration 3
  python bench_load.py --alg ML-KEM-768 --op decaps --duration 3 --workers 1,2,4,8,16,32
"""
import argparse
import csv
import os
import time
from concurrent.futures import ProcessPoolExecutor
from datetime import datetime, timezone

import oqs


def worker(payload):
    alg, op, duration = payload
    msg = b"x" * 1024
    count = 0
    if op in ("sign", "verify"):
        with oqs.Signature(alg) as s:
            pk = s.generate_keypair()
            sig = s.sign(msg)
            end = time.perf_counter() + duration          # setup not counted
            if op == "sign":
                while time.perf_counter() < end:
                    s.sign(msg); count += 1
            else:
                while time.perf_counter() < end:
                    s.verify(msg, sig, pk); count += 1
    else:  # encaps / decaps
        with oqs.KeyEncapsulation(alg) as k:
            pk = k.generate_keypair()
            ct, _ = k.encap_secret(pk)
            end = time.perf_counter() + duration
            if op == "encaps":
                while time.perf_counter() < end:
                    k.encap_secret(pk); count += 1
            else:
                while time.perf_counter() < end:
                    k.decap_secret(ct); count += 1
    return count


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--alg", default="ML-DSA-65")
    ap.add_argument("--op", default="sign", choices=["sign", "verify", "encaps", "decaps"])
    ap.add_argument("--duration", type=float, default=3.0, help="measurement duration per worker (s)")
    ap.add_argument("--workers", default="1,2,4,8,16,32", help="comma-separated worker counts")
    ap.add_argument("--out-dir", default="results")
    args = ap.parse_args()

    worker_counts = [int(w) for w in args.workers.split(",")]
    os.makedirs(args.out_dir, exist_ok=True)
    cores = os.cpu_count()
    print(f"# {args.alg} / {args.op} | duration={args.duration}s/worker | cores={cores}")

    rows = []
    base = None
    for w in worker_counts:
        payloads = [(args.alg, args.op, args.duration)] * w
        t0 = time.perf_counter()
        with ProcessPoolExecutor(max_workers=w) as ex:
            total = sum(ex.map(worker, payloads))
        wall = time.perf_counter() - t0
        ops_sec = total / wall
        if base is None:
            base = ops_sec
        speedup = ops_sec / base
        rows.append({"alg": args.alg, "op": args.op, "workers": w,
                     "ops_per_sec": round(ops_sec, 1), "speedup_vs_1": round(speedup, 2)})
        print(f"  workers={w:>2}  ->  {ops_sec:>12.1f} ops/s   (speedup vs 1: {speedup:.2f}x)")

    stamp = datetime.now(timezone.utc).strftime("%Y%m%d-%H%M%S")
    path = os.path.join(args.out_dir, f"load-{args.alg}-{args.op}-{stamp}.csv")
    with open(path, "w", newline="") as f:
        wr = csv.DictWriter(f, fieldnames=["alg", "op", "workers", "ops_per_sec", "speedup_vs_1"])
        wr.writeheader(); wr.writerows(rows)
    print(f"# Written: {path}")


if __name__ == "__main__":
    main()
