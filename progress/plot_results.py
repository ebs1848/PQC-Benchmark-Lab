#!/usr/bin/env python3
"""
Generate charts from the measurement CSVs.
Usage:
  python plot_results.py --timings results/timings-*.csv --sizes results/sizes-*.csv --out-dir figures
"""
import argparse
import csv
import glob
import os

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import numpy as np
from matplotlib.patches import Patch

FAMILY_COLORS = {
    "ML-KEM": "#4C72B0", "ML-DSA": "#55A868", "Falcon": "#C44E52",
    "SLH-DSA": "#8172B3", "RSA": "#CCB974", "ECDSA": "#64B5CD", "other": "#999999",
}


def pretty(name):
    return name.replace("SLH_DSA_PURE_SHA2_", "SLH-DSA-")


def family(alg):
    for key in ("ML-KEM", "ML-DSA", "Falcon", "RSA", "ECDSA"):
        if alg.startswith(key):
            return key
    if "SLH" in alg:
        return "SLH-DSA"
    return "other"


def load_csv(path):
    with open(path, newline="") as f:
        return list(csv.DictReader(f))


def resolve(pattern):
    hits = sorted(glob.glob(pattern))
    if not hits:
        raise SystemExit(f"File not found: {pattern}")
    return hits[-1]  # newest (name order = timestamp)


def legend_handles(families):
    return [Patch(facecolor=FAMILY_COLORS[f], label=f) for f in families]


def chart_sig_sizes(sizes, out):
    rows = [r for r in sizes if r["signature"]]
    rows.sort(key=lambda r: int(r["signature"]))
    labels = [pretty(r["algorithm"]) for r in rows]
    vals = [int(r["signature"]) for r in rows]
    cols = [FAMILY_COLORS[family(r["algorithm"])] for r in rows]
    fig, ax = plt.subplots(figsize=(11, 5))
    bars = ax.bar(labels, vals, color=cols)
    ax.set_yscale("log")
    ax.set_ylabel("Signature size (bytes, log scale)")
    ax.set_title("Signature Size Comparison — PQC vs Classical")
    for b, v in zip(bars, vals):
        ax.text(b.get_x() + b.get_width() / 2, v, f"{v:,}", ha="center", va="bottom", fontsize=8)
    ax.set_xticklabels(labels, rotation=45, ha="right")
    fams = list(dict.fromkeys(family(r["algorithm"]) for r in rows))
    ax.legend(handles=legend_handles(fams), title="Family", fontsize=8)
    fig.tight_layout()
    fig.savefig(os.path.join(out, "sig_sizes.png"), dpi=150)
    plt.close(fig)


def chart_pk_sizes(sizes, out):
    rows = [r for r in sizes if r["public_key"]]
    rows.sort(key=lambda r: int(r["public_key"]))
    labels = [pretty(r["algorithm"]) for r in rows]
    vals = [int(r["public_key"]) for r in rows]
    cols = [FAMILY_COLORS[family(r["algorithm"])] for r in rows]
    fig, ax = plt.subplots(figsize=(11, 5))
    bars = ax.bar(labels, vals, color=cols)
    ax.set_ylabel("Public key size (bytes)")
    ax.set_title("Public Key Size Comparison")
    for b, v in zip(bars, vals):
        ax.text(b.get_x() + b.get_width() / 2, v, f"{v:,}", ha="center", va="bottom", fontsize=8)
    ax.set_xticklabels(labels, rotation=45, ha="right")
    fams = list(dict.fromkeys(family(r["algorithm"]) for r in rows))
    ax.legend(handles=legend_handles(fams), title="Family", fontsize=8)
    fig.tight_layout()
    fig.savefig(os.path.join(out, "pk_sizes.png"), dpi=150)
    plt.close(fig)


def build_time_map(timings):
    m = {}
    for r in timings:
        m.setdefault(r["algorithm"], {})[r["operation"]] = float(r["median_ms"])
    return m


def grouped_times(tmap, algs, ops, title, out, fname):
    algs = [a for a in algs if a in tmap]
    x = np.arange(len(algs))
    w = 0.8 / len(ops)
    fig, ax = plt.subplots(figsize=(13, 6))
    for i, op in enumerate(ops):
        vals = [tmap[a].get(op, np.nan) for a in algs]
        ax.bar(x + i * w - 0.4 + w / 2, vals, w, label=op)
    ax.set_yscale("log")
    ax.set_xticks(x)
    ax.set_xticklabels([pretty(a) for a in algs], rotation=45, ha="right")
    ax.set_ylabel("Time (ms, log scale)")
    ax.set_title(title)
    ax.legend(title="Operation")
    ax.grid(axis="y", which="both", alpha=0.25)
    fig.tight_layout()
    fig.savefig(os.path.join(out, fname), dpi=150)
    plt.close(fig)


def chart_tradeoff(sizes, tmap, out):
    fig, ax = plt.subplots(figsize=(10, 6))
    seen = set()
    for r in sizes:
        if not r["signature"]:
            continue
        alg = r["algorithm"]
        if alg not in tmap or "sign" not in tmap[alg]:
            continue
        x = int(r["signature"])
        y = tmap[alg]["sign"]
        fam = family(alg)
        ax.scatter(x, y, color=FAMILY_COLORS[fam], s=70, zorder=3,
                   label=fam if fam not in seen else None)
        seen.add(fam)
        ax.annotate(pretty(alg), (x, y), fontsize=7, xytext=(4, 4),
                    textcoords="offset points")
    ax.set_xscale("log")
    ax.set_yscale("log")
    ax.set_xlabel("Signature size (bytes, log)")
    ax.set_ylabel("Signing time (ms, log)")
    ax.set_title("Size–Speed Trade-off (signature schemes)")
    ax.grid(True, which="both", alpha=0.25)
    ax.legend(title="Family", fontsize=8)
    fig.tight_layout()
    fig.savefig(os.path.join(out, "tradeoff.png"), dpi=150)
    plt.close(fig)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--timings", default="results/timings-*.csv")
    ap.add_argument("--sizes", default="results/sizes-*.csv")
    ap.add_argument("--out-dir", default="figures")
    args = ap.parse_args()

    timings = load_csv(resolve(args.timings))
    sizes = load_csv(resolve(args.sizes))
    os.makedirs(args.out_dir, exist_ok=True)
    tmap = build_time_map(timings)

    chart_sig_sizes(sizes, args.out_dir)
    chart_pk_sizes(sizes, args.out_dir)
    grouped_times(tmap, ["ML-KEM-512", "ML-KEM-768", "ML-KEM-1024", "RSA-2048", "RSA-3072"],
                  ["keygen", "encaps", "decaps"],
                  "KEM Operation Times (ML-KEM vs RSA-OAEP)", args.out_dir, "kem_times.png")
    grouped_times(tmap, ["ML-DSA-44", "ML-DSA-65", "ML-DSA-87", "Falcon-512", "Falcon-1024",
                         "SLH_DSA_PURE_SHA2_128F", "SLH_DSA_PURE_SHA2_128S",
                         "SLH_DSA_PURE_SHA2_192F", "SLH_DSA_PURE_SHA2_256F",
                         "RSA-2048", "RSA-3072", "ECDSA-P256", "ECDSA-P384"],
                  ["keygen", "sign", "verify"],
                  "Signature Operation Times (PQC vs Classical)", args.out_dir, "sig_times.png")
    chart_tradeoff(sizes, tmap, args.out_dir)
    print(f"Charts written: {args.out_dir}/ (sig_sizes, pk_sizes, kem_times, sig_times, tradeoff)")


if __name__ == "__main__":
    main()
