#!/usr/bin/env python3
"""
Resource-constrained key generation: classical vs PQC.
Plots median keygen time per algorithm across Docker CPU limits, showing that
PQC (and ECDSA) keygen stays flat while RSA keygen is slow and degrades sharply.
Reads results/constrained-classical/{cpu4,cpu2,cpu1,cpu05}/timings-*.csv.
Usage: python plot_constrained_classical.py --out-dir ../figures [--lang en|tr]
"""
import argparse
import csv
import glob
import os

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

CONFIGS = [("cpu4", "4 CPU"), ("cpu2", "2 CPU"), ("cpu1", "1 CPU"), ("cpu05", "0.5 CPU")]
ALGOS = [("RSA-3072", "#CCB974", "o-"), ("RSA-2048", "#B59a3c", "s--"),
         ("Falcon-512", "#C44E52", "^-"), ("ML-DSA-65", "#55A868", "D-"),
         ("ML-KEM-768", "#4C72B0", "v-"), ("ECDSA-P256", "#64B5CD", "x-")]
LAB = {
    "en": {"t": "Key Generation Under CPU Limits — Classical vs PQC",
           "y": "Median keygen time (ms, log scale)", "x": "CPU limit (strongest to weakest)"},
    "tr": {"t": "CPU Kısıtı Altında Anahtar Üretimi — Klasik vs PQC",
           "y": "Medyan keygen süresi (ms, log ölçek)", "x": "CPU limiti (güçlüden zayıfa)"},
}


def keygen_med(cfgdir, alg):
    hits = sorted(glob.glob(os.path.join(cfgdir, "timings-*.csv")))
    if not hits:
        return None
    for r in csv.DictReader(open(hits[-1])):
        if r["algorithm"] == alg and r["operation"] == "keygen":
            return float(r["median_ms"])
    return None


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--base", default="results/constrained-classical")
    ap.add_argument("--out-dir", default="../figures")
    ap.add_argument("--lang", default="en", choices=["en", "tr"])
    a = ap.parse_args()
    xs = list(range(len(CONFIGS)))
    fig, ax = plt.subplots(figsize=(9, 5.5))
    for alg, col, st in ALGOS:
        ys = [keygen_med(os.path.join(a.base, c[0]), alg) for c in CONFIGS]
        ax.plot(xs, ys, st, color=col, label=alg, linewidth=2, markersize=7)
    ax.set_yscale("log")
    ax.set_xticks(xs)
    ax.set_xticklabels([c[1] for c in CONFIGS])
    L = LAB[a.lang]
    ax.set_title(L["t"]); ax.set_ylabel(L["y"]); ax.set_xlabel(L["x"])
    ax.grid(axis="y", which="both", alpha=0.25)
    ax.legend(fontsize=9)
    os.makedirs(a.out_dir, exist_ok=True)
    fig.tight_layout()
    fig.savefig(os.path.join(a.out_dir, "constrained_classical.png"), dpi=150)
    plt.close(fig)
    print("wrote", os.path.join(a.out_dir, "constrained_classical.png"))


if __name__ == "__main__":
    main()
